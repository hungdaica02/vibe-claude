import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'book_crypto.dart';

/// Có ở bản đưa lên GitHub Pages (tool/build_github.py): nội dung sách đọc từ ../book_enc và giải mã bằng khoá này.
const _key = String.fromEnvironment('BOOK_KEY');
const _prefix = 'assets/book/';

/// Chuyển mọi yêu cầu assets/book/ sang file mã hoá, phần còn lại giữ nguyên.
class BookBundle extends CachingAssetBundle {
  final BookCrypto crypto;
  final Future<Uint8List> Function(String name) fetch;
  BookBundle(this.crypto, [this.fetch = _download]);

  static Future<Uint8List> _download(String name) async {
    final r = await http.get(Uri.base.resolve('../book_enc/$name.enc'));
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
