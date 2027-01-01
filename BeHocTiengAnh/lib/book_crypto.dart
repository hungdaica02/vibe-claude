import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// Mã hoá nội dung sách (có bản quyền) để để được trong repo công khai.
/// Dùng chung cho app web và tool/book.dart. File: 12 byte nonce + dữ liệu + 16 byte MAC.
class BookCrypto {
  static final _aes = AesGcm.with256bits();
  static final _salt = utf8.encode('be-hoc-tieng-anh/book/v1');
  static const checkName = 'check';
  final SecretKey key;
  BookCrypto(List<int> bytes) : key = SecretKey(bytes);

  static String clean(String code) => code.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  static Future<List<int>> deriveKey(String code) async {
    final k = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256)
        .deriveKey(secretKey: SecretKey(utf8.encode(clean(code))), nonce: _salt);
    return k.extractBytes();
  }

  /// Nonce suy ra từ nội dung, nên file không đổi thì bản mã cũng không đổi (git gọn).
  Future<Uint8List> lock(String name, List<int> data) async {
    final mac = await Hmac.sha256().calculateMac([...utf8.encode('$name\n'), ...data], secretKey: key);
    final box = await _aes.encrypt(data, secretKey: key, nonce: mac.bytes.sublist(0, 12), aad: utf8.encode(name));
    return Uint8List.fromList(box.concatenation());
  }

  /// Ném [SecretBoxAuthenticationError] nếu sai mã hoặc file hỏng.
  Future<Uint8List> unlock(String name, List<int> data) async {
    final box = SecretBox.fromConcatenation(data, nonceLength: 12, macLength: 16);
    return Uint8List.fromList(await _aes.decrypt(box, secretKey: key, aad: utf8.encode(name)));
  }
}
