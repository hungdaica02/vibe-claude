import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'book_crypto.dart';

/// Có ở bản đưa lên GitHub Pages (tool/build_github.py): nội dung sách đọc từ ../book_enc và giải mã bằng khoá này.
const _key = String.fromEnvironment('BOOK_KEY');
const _prefix = 'assets/book/';

const _host = 'hungdaica02.github.io';
final _heavy = RegExp(r'^(g\d/(a/|p/x)|v/)');

/// Băng nghe lớp 2-9, trang ảnh của kho đề và giọng giảng của Tự dạy không nằm trên trang web (giới hạn 1 GB) mà đọc thẳng từ repo,
/// xem bước xoá trong .github/workflows/pages.yml.
Uri bookUri(Uri base, String name) => base.host == _host && _heavy.hasMatch(name)
    ? Uri.parse('https://raw.githubusercontent.com/hungdaica02/vibe-claude/main/BeHocTiengAnh/book_enc/$name.enc')
    : base.resolve('../book_enc/$name.enc');

/// Chuyển mọi yêu cầu assets/book/ sang file mã hoá, phần còn lại giữ nguyên.
class BookBundle extends CachingAssetBundle {
  final BookCrypto crypto;
  final Future<Uint8List> Function(String name) fetch;
  BookBundle(this.crypto, [this.fetch = _download]);

  static Future<Uint8List> _download(String name) async {
    final r = await http.get(bookUri(Uri.base, name));
    if (r.statusCode != 200) throw StateError('Không tải được $name (${r.statusCode})');
    return r.bodyBytes;
  }

  Future<Uint8List> bytes(String key) async {
    final name = key.substring(_prefix.length);
    return crypto.unlock(name, await fetch(name));
  }

  @override
  Future<ByteData> load(String key) async =>
      key.startsWith(_prefix) ? ByteData.sublistView(await bytes(key)) : rootBundle.load(key);
}

final AssetBundle bookBundle = _key.isEmpty ? rootBundle : BookBundle(BookCrypto(base64Decode(_key)));
