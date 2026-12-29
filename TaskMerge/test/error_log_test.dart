import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/app_state.dart';
import 'package:task_merge/core/error_log.dart';
import 'package:task_merge/core/github_api.dart';
import 'package:task_merge/core/request_gate.dart';

const secondary =
    'You have exceeded a secondary rate limit. Please wait a few minutes.';

void main() {
  late Directory dir;
  late File log;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tm_log');
    ErrorLog.directory = dir;
    RequestGate.second = const Duration(milliseconds: 1);
    log = File('${dir.path}/${ErrorLog.fileName}');
  });
  tearDown(() async {
    await ErrorLog.idle;
    ErrorLog.directory = null;
    RequestGate.second = const Duration(seconds: 1);
    ErrorLog.maxBytes = 1024 * 1024;
    dir.deleteSync(recursive: true);
  });

  Future<void> flush() => ErrorLog.idle;

  GithubApi api(int status, Object body, [Map<String, String> h = const {}]) =>
      GithubApi(
        'ghp_bimat',
        client: MockClient(
          (_) async => http.Response(jsonEncode(body), status, headers: h),
        ),
      );

  test('không lỗi thì không tạo file', () async {
    await api(200, {'login': 'hung'}).login();
    await flush();
    expect(log.existsSync(), isFalse);
  });

  test(
    'lỗi: báo nguyên văn GitHub, ghi file kèm header, không có token',
    () async {
      await expectLater(
        api(
          403,
          {'message': secondary},
          {'retry-after': '60', 'x-ratelimit-remaining': '4321'},
        ).login(),
        throwsA(
          predicate(
            (e) => '$e'.contains(secondary) && '$e'.contains('chờ 60 giây'),
          ),
        ),
      );
      await flush();
      final text = log.readAsStringSync();
      expect(text, contains('GET https://api.github.com/user → HTTP 403'));
      expect(text, contains(secondary));
      expect(text, contains('"x-ratelimit-remaining":"4321"'));
      expect(text, isNot(contains('ghp_bimat')));
    },
  );

  test('còn lượt và GitHub không gửi giờ chờ thì không đoán giờ', () async {
    await expectLater(
      api(
        403,
        {'message': secondary},
        {'x-ratelimit-remaining': '4321', 'x-ratelimit-reset': '1798543920'},
      ).login(),
      throwsA(predicate((e) => '$e'.endsWith(secondary))),
    );
    await flush();
  });

  test('mất mạng cũng được ghi', () async {
    final gh = GithubApi(
      't',
      client: MockClient((_) async => throw http.ClientException('mất mạng')),
    );
    await expectLater(gh.login(), throwsA(anything));
    await flush();
    expect(log.readAsStringSync(), contains('mất mạng'));
  });

  test('file quá cỡ thì chuyển sang .1', () async {
    ErrorLog.maxBytes = 10;
    for (var i = 0; i < 3; i++) {
      await ErrorLog.failure('GET', Uri.parse('https://x/$i'), 'lỗi');
    }
    expect(log.readAsLinesSync(), hasLength(1));
    expect(File('${log.path}.1').existsSync(), isTrue);
  });

  test('mọi repo cùng bị chặn: hiện 1 dòng nguyên văn', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'message': secondary}),
        403,
        headers: {'retry-after': '60'},
      ),
    );
    await http.runWithClient(() async {
      final s = AppState()
        ..reposText = 'me/a:dev\nme/b:dev'
        ..githubToken = 't'
        ..branchHandle = 'hung.vu';
      await s.refresh();
      expect(s.errors, [
        'GitHub: HTTP 403 — $secondary\nGitHub yêu cầu chờ 60 giây.',
      ]);
    }, () => client);
    await flush();
  });
}
