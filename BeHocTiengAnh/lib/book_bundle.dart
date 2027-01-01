import 'dart:convert';
import 'package:cryptography/cryptography.dart' show SecretBoxAuthenticationError;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'book_crypto.dart';

/// true ở bản đưa lên GitHub Pages: nội dung sách nằm ở ../book_enc và cần mã mở khoá.
const locked = bool.fromEnvironment('LOCKED');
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

AssetBundle bookBundle = rootBundle;

/// Mở bằng khoá đã nhớ trên máy. Trả về false nếu cần nhập mã.
Future<bool> openSaved() async {
  final saved = (await SharedPreferences.getInstance()).getString('bookKey');
  return saved != null && await _open(base64Decode(saved));
}

Future<bool> openWithCode(String code) async {
  final key = await BookCrypto.deriveKey(code);
  if (!await _open(key)) return false;
  await (await SharedPreferences.getInstance()).setString('bookKey', base64Encode(key));
  return true;
}

Future<bool> _open(List<int> key) async {
  final b = BookBundle(BookCrypto(key));
  try {
    await b.bytes('$_prefix${BookCrypto.checkName}');
  } on SecretBoxAuthenticationError {
    return false;
  }
  bookBundle = b;
  return true;
}
