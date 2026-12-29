import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/app_state.dart';

void main() {
  test('nút sửa lỗi chỉ quét lại repo bị lỗi, giữ repo đã tải được', () async {
    var broken = true;
    final calls = <String>[];
    http.Response json(Object? b, [int status = 200]) => http.Response(
      jsonEncode(b),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final client = MockClient((req) async {
      final path = Uri.decodeComponent(req.url.path);
      if (path == '/graphql') return json({'data': {}});
      calls.add(path);
      if (broken && path.startsWith('/repos/me/hong/')) {
        return json({'message': 'lỗi'}, 500);
      }
      if (path.endsWith('/branches')) {
        return json([
          {'name': 'feat/hung.vu/a'},
          {'name': 'fix/hung.vu/b'},
        ]);
      }
      if (path.contains('/compare/')) {
        return json({
          'ahead_by': 1,
          'total_commits': 1,
          'commits': [
            {
              'sha': 'c1',
              'commit': {'message': 'Việc'},
            },
          ],
        });
      }
      return json([]);
    });
    await http.runWithClient(() async {
      final s = AppState()
        ..reposText = 'me/tot:dev\nme/hong:dev'
        ..githubToken = 't'
        ..branchHandle = 'hung.vu';
      await s.refresh();
      expect(s.branches.map((b) => b.repo.name), ['tot', 'tot']);
      expect(s.failedRepos.map((r) => r.name), ['hong']);

      // Nhánh vừa merge ở repo không lỗi: bấm sửa lỗi không được reset nó.
      final done = s.branches.first;
      s.records[done.key] = MergeRecord(prUrl: 'https://x/pull/1')
        ..merged = true;

      broken = false;
      calls.clear();
      await s.retryFailed();
      expect(calls, isNotEmpty);
      expect(calls.every((c) => c.startsWith('/repos/me/hong/')), isTrue);
      expect(s.branches.map((b) => b.key).toSet(), hasLength(4));
      expect(s.records[done.key]!.merged, isTrue);
      expect(s.failedRepos, isEmpty, reason: 'hết lỗi thì nút mất');
      expect(s.errors, isEmpty);
    }, () => client);
  });
}
