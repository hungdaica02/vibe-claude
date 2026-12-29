import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/error_log.dart';
import 'package:task_merge/core/github_api.dart';
import 'package:task_merge/core/request_gate.dart';

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('tm_gate');
    ErrorLog.directory = dir;
    RequestGate.second = const Duration(milliseconds: 1);
  });
  tearDown(() async {
    await ErrorLog.idle;
    ErrorLog.directory = null;
    RequestGate.second = const Duration(seconds: 1);
    dir.deleteSync(recursive: true);
  });

  http.Response ok() => http.Response(jsonEncode({'login': 'hung'}), 200);
  http.Response blocked(Map<String, String> h) =>
      http.Response(jsonEncode({'message': 'blocked'}), 403, headers: h);

  test('280 lượt từ nhiều GithubApi: tối đa 20 cùng lúc, tự chạy hết', () async {
    var now = 0, peak = 0, calls = 0;
    final client = MockClient((_) async {
      calls++;
      if (++now > peak) peak = now;
      await Future<void>.delayed(const Duration(milliseconds: 1));
      now--;
      return ok();
    });
    final r = await Future.wait([
      for (var i = 0; i < 280; i++) GithubApi('t', client: client).login(),
    ]);
    expect(r, hasLength(280));
    expect(calls, 280);
    expect(peak, 20);
  });

  test('bị chặn giữa chừng: tự chờ, gọi lại, không mất lượt nào', () async {
    var calls = 0;
    final client = MockClient(
      (_) async => ++calls % 10 == 0 ? blocked({'retry-after': '1'}) : ok(),
    );
    final r = await Future.wait([
      for (var i = 0; i < 100; i++) GithubApi('t', client: client).login(),
    ]);
    expect(r, everyElement('hung'));
    expect(calls, greaterThan(100));
  });

  test('chặn mãi thì dừng và báo lỗi, không gọi vô hạn', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return blocked({'retry-after': '1'});
    });
    await expectLater(
      GithubApi('t', client: client).login(),
      throwsA(predicate((e) => '$e'.contains('blocked'))),
    );
    expect(calls, RequestGate.maxRetries + 1);
  });

  test('hết lượt/giờ, bắt chờ quá lâu, hoặc 403 thường: báo ngay', () async {
    for (final h in [
      {'retry-after': '1', 'x-ratelimit-remaining': '0'},
      {'retry-after': '3600'},
      <String, String>{},
    ]) {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return blocked(h);
      });
      await expectLater(
        GithubApi('t', client: client).login(),
        throwsA(anything),
      );
      expect(calls, 1);
    }
  });

  test('lượt bị mất mạng vẫn trả chỗ cho lượt sau', () async {
    final bad = MockClient((_) async => throw http.ClientException('x'));
    for (var i = 0; i < 12; i++) {
      await expectLater(
        GithubApi('t', client: bad).login(),
        throwsA(anything),
      );
    }
    final good = GithubApi('t', client: MockClient((_) async => ok()));
    expect(await good.login(), 'hung');
  });
}
