// Khoá / mở nội dung sách.
//   dart run tool/book.dart unlock <mã>   book_enc/ -> assets/book/   (máy mới)
//   dart run tool/book.dart lock <mã>     assets/book/ -> book_enc/   (trước khi commit)
//   thêm 0/4, 1/4, 2/4, 3/4 vào cuối để chia ra 4 cửa sổ chạy cùng lúc cho nhanh
import 'dart:convert';
import 'dart:io';
import 'package:be_hoc_tieng_anh/book_crypto.dart';

Future<void> main(List<String> a) async {
  if (a.length < 2 || a.length > 3 || !['lock', 'unlock'].contains(a[0])) {
    stderr.writeln('Cach dung: dart run tool/book.dart lock|unlock <ma>');
    exit(2);
  }
  final c = BookCrypto(await BookCrypto.deriveKey(a[1]));
  final plain = Directory('assets/book'), enc = Directory('book_enc');
  final check = File('${enc.path}/${BookCrypto.checkName}.enc');
  if (check.existsSync()) {
    try {
      await c.unlock(BookCrypto.checkName, check.readAsBytesSync());
    } catch (_) {
      stderr.writeln('Sai ma.');
      exit(1);
    }
  }
  final lock = a[0] == 'lock';
  final from = lock ? plain : enc, to = lock ? enc : plain;
  if (!from.existsSync()) { stderr.writeln('Khong thay ${from.path}'); exit(1); }
  final part = a.length == 3 ? [for (final x in a[2].split('/')) int.parse(x)] : [0, 1];
  var n = 0, at = 0;
  for (final f in from.listSync(recursive: true).whereType<File>().toList()..sort((x, y) => x.path.compareTo(y.path))) {
    var name = f.path.substring(from.path.length + 1).replaceAll('\\', '/');
    if (!lock) name = name.replaceFirst(RegExp(r'\.enc$'), '');
    if (name == BookCrypto.checkName) continue;
    if (at++ % part[1] != part[0]) continue;
    final out = File('${to.path}/$name${lock ? '.enc' : ''}')..parent.createSync(recursive: true);
    // File gốc không đổi từ lần khoá trước thì bỏ qua.
    if (lock && out.existsSync() && out.lengthSync() > 0 && out.lastModifiedSync().isAfter(f.lastModifiedSync())) continue;
    final data = f.readAsBytesSync();
    out.writeAsBytesSync(lock ? await c.lock(name, data) : await c.unlock(name, data));
    n++;
  }
  if (lock) {
    check.writeAsBytesSync(await c.lock(BookCrypto.checkName, utf8.encode('ok')));
  }
  stdout.writeln('${lock ? 'Da khoa' : 'Da mo'} $n file.');
}
