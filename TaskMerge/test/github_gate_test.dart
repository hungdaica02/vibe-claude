import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/app_state.dart';
import 'package:task_merge/core/github_api.dart';
import 'package:task_merge/core/github_gate.dart';

http.Response json(Object? body, {int status = 200, Map<String, String>? h}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8', ...?h},
    );

void main() {
  group('nút sửa lỗi', () {
    const names = ['a', 'b', 'c', 'd', 'e', 'f'];
    late AppState s;
    late DateTime clock;
    late List<String> calls;
    late http.Response? Function(String path) fault;

    setUp(() {
      clock = DateTime.utc(2026, 12, 29, 8);
      calls = [];
      fault = (_) => null;
      final gate = GithubGate(now: () => clock);
      final client = MockClient((req) async {
        final path = Uri.decodeComponent(req.url.path);
        calls.add(path);
        final f = fault(path);
        if (f != null) return f;
        if (path == '/graphql') return json({'data': {}});
        if (path.endsWith('/branches')) {
          return json([
            for (final n in names) {'name': 'feat/hung.vu/$n'},
          ]);
        }
        if (path.contains('/compare/')) {
          return json({
            'ahead_by': 1,
            'total_commits': 1,
            'commits': [
              {
                'sha': path,
                'commit': {'message': 'Việc'},
              },
            ],
          });
        }
        return json([]);
      });
      s = AppState()
        ..reposText = 'me/repo:dev\nme/khac:dev'
        ..githubToken = 't'
        ..branchHandle = 'hung.vu'
        ..githubApi = (t) => GithubApi(t, client: client, gate: gate);
    });

    List<String> compares() =>
        calls.where((c) => c.contains('/compare/')).toList();

    test('không lỗi thì không có phần nào cần sửa', () async {
      await s.refresh();
      expect(s.branches, hasLength(12));
      expect(s.failedScans, isEmpty);
      expect(s.errors, isEmpty);
    });

    test('một nhánh lỗi: nhánh khác vẫn hiện, nút chỉ tải nhánh đó', () async {
      fault = (p) => p.contains('/me/repo/compare/') && p.endsWith('/c')
          ? json({'message': 'hỏng'}, status: 500)
          : null;
      await s.refresh();
      expect(s.branches, hasLength(11));
      expect(s.failedScans.single.branch, 'feat/hung.vu/c');
      expect(s.errors, hasLength(1));

      fault = (_) => null;
      calls.clear();
      await s.retryFailed();
      expect(compares(), ['/repos/me/repo/compare/dev...feat/hung.vu/c']);
      expect(calls.where((c) => c.endsWith('/branches')), isEmpty);
      expect(s.branches, hasLength(12));
      expect(s.branches.map((b) => b.key).toSet(), hasLength(12));
      expect(s.failedScans, isEmpty);
      expect(s.errors, isEmpty);
    });

    test('hết lượt giữa chừng: bấm nút sau giờ mở lại thì đủ PR', () async {
      var left = 9;
      fault = (p) => p == '/graphql' || left-- > 0
          ? null
          : json(
              {'message': 'API rate limit exceeded'},
              status: 403,
              h: {
                'x-ratelimit-remaining': '0',
                'x-ratelimit-reset':
                    '${clock.add(const Duration(minutes: 9)).millisecondsSinceEpoch ~/ 1000}',
              },
            );
      await s.refresh();
      expect(s.errors, hasLength(1), reason: 'gom thành 1 dòng');
      final missing = s.failedScans.length;
      expect(missing, greaterThan(0));

      // Bấm khi chưa tới giờ: không tốn lượt nào, không mất gì.
      final shown = s.branches.length;
      calls.clear();
      await s.retryFailed();
      expect(calls.where((c) => c != '/graphql'), isEmpty);
      expect(s.branches, hasLength(shown));
      expect(s.failedScans, hasLength(missing));

      fault = (_) => null;
      clock = clock.add(const Duration(minutes: 10));
      await s.retryFailed();
      expect(s.branches.map((b) => b.key).toSet(), hasLength(12));
      expect(s.failedScans, isEmpty);
    });

    test('tải lại mà cả repo lỗi thì giữ nhánh đang hiện', () async {
      await s.refresh();
      fault = (p) => p == '/repos/me/khac/branches'
          ? json({'message': 'hỏng'}, status: 502)
          : null;
      await s.refresh();
      expect(s.branches, hasLength(12));
      expect(s.failedScans.single.branch, isNull);
      expect(s.failedScans.single.repo.name, 'khac');
    });
  });

  test('ETag: lần sau gửi If-None-Match, 304 dùng lại dữ liệu cũ', () async {
    final sent = <String?>[];
    final api = GithubApi(
      't',
      client: MockClient((req) async {
        sent.add(req.headers['If-None-Match']);
        return sent.last == '"v1"'
            ? http.Response('', 304)
            : json({'login': 'hung'}, h: {'etag': '"v1"'});
      }),
    );
    expect(await api.login(), 'hung');
    expect(await api.login(), 'hung');
    expect(await api.login(), 'hung');
    expect(sent, [null, '"v1"', '"v1"']);
  });

  test('không quá 4 lượt gọi cùng lúc, và chạy hết hàng đợi', () async {
    var now = 0, max = 0, total = 0;
    final api = GithubApi(
      't',
      client: MockClient((req) async {
        now++;
        total++;
        if (now > max) max = now;
        await Future<void>.delayed(const Duration(milliseconds: 2));
        now--;
        return json({'login': 'x'});
      }),
    );
    await Future.wait([for (var i = 0; i < 40; i++) api.login()]);
    expect(max, GithubGate.maxParallel);
    expect(total, 40);
  });

  test('hết hạn mức: ngừng gọi tới giờ mở lại rồi tự chạy tiếp', () async {
    var clock = DateTime.utc(2026, 12, 29, 8);
    var calls = 0;
    var out = true;
    final api = GithubApi(
      't',
      gate: GithubGate(now: () => clock),
      client: MockClient((req) async {
        calls++;
        if (!out) return json({'login': 'hung'});
        return json(
          {'message': 'API rate limit exceeded for user ID 1.'},
          status: 403,
          h: {
            'x-ratelimit-remaining': '0',
            'x-ratelimit-reset':
                '${clock.add(const Duration(minutes: 9)).millisecondsSinceEpoch ~/ 1000}',
          },
        );
      }),
    );
    final primary = throwsA(
      isA<RateLimitException>().having((e) => e.secondary, 'phụ', isFalse),
    );
    await expectLater(api.login(), primary);
    await expectLater(api.login(), primary);
    expect(calls, 1);
    out = false;
    clock = clock.add(const Duration(minutes: 10));
    expect(await api.login(), 'hung');
  });

  test('chặn phụ: còn lượt vẫn bị chặn, chờ theo retry-after', () async {
    final clock = DateTime.utc(2026, 12, 29, 8);
    final api = GithubApi(
      't',
      gate: GithubGate(now: () => clock),
      client: MockClient(
        (req) async => json(
          {'message': 'You have exceeded a secondary rate limit.'},
          status: 403,
          h: {'retry-after': '120', 'x-ratelimit-remaining': '4000'},
        ),
      ),
    );
    await expectLater(
      api.login(),
      throwsA(
        isA<RateLimitException>()
            .having((e) => e.secondary, 'phụ', isTrue)
            .having(
              (e) => e.until,
              'until',
              clock.add(const Duration(minutes: 2)),
            ),
      ),
    );
  });
}
