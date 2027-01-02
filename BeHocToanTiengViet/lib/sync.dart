import 'data/lessons.dart';
import 'data/model.dart';

/// Tiến độ gói trong mã chép sang máy khác.
class SyncData {
  final int stars;
  final Map<Subject, int> start;
  final Map<Subject, String?> today;
  final List<String> learned;
  const SyncData(this.stars, this.start, this.today, this.learned);
}

const _abc = '0123456789ABCDEFGHJKMNPQRSTVWXYZ'; // bỏ I, L, O, U cho đỡ nhầm
final _ids = lessons.map((l) => l.id).toList()..sort();
int _hash(String s, [int n = 1024]) => s.codeUnits.fold(7, (a, c) => (a * 131 + c) % 2147483647) % n;
const _check = 20; // số bit kiểm tra gõ nhầm
String _bits(int v, int n) => v.toRadixString(2).padLeft(n, '0');

/// Mã gồm: dấu vân tay danh sách bài, sao, chặng bắt đầu, bài hôm nay, từng bài đã học (1 bit), số kiểm tra.
String syncEncode(SyncData d) {
  var b = _bits(_hash(_ids.join()), 10) + _bits(d.stars.clamp(0, 4095), 12);
  for (final s in Subject.values) { b += _bits((d.start[s] ?? 1).clamp(0, 63), 6) + _bits(d.today[s] == null ? 1023 : _ids.indexOf(d.today[s]!), 10); }
  b += [for (final id in _ids) d.learned.contains(id) ? '1' : '0'].join();
  b += _bits(_hash(b, 1 << _check), _check);
  b = b.padRight((b.length + 4) ~/ 5 * 5, '0');
  final c = [for (var i = 0; i < b.length; i += 5) _abc[int.parse(b.substring(i, i + 5), radix: 2)]].join();
  return [for (var i = 0; i < c.length; i += 4) c.substring(i, i + 4 > c.length ? c.length : i + 4)].join('-');
}

/// Trả về null kèm lí do nếu mã sai.
(SyncData?, String) syncDecode(String code) {
  final c = code.toUpperCase().replaceAll('O', '0').replaceAll(RegExp('[IL]'), '1').replaceAll(RegExp('[^0-9A-Z]'), '');
  final size = 10 + 12 + 16 * Subject.values.length + _ids.length;
  if (c.split('').any((x) => !_abc.contains(x))) return (null, 'Mã có chữ không hợp lệ.');
  final b = [for (final x in c.split('')) _bits(_abc.indexOf(x), 5)].join();
  if (c.length != (size + _check + 4) ~/ 5) return (null, 'Mã chưa đủ hoặc thừa chữ.');
  if (_hash(b.substring(0, size), 1 << _check) != int.parse(b.substring(size, size + _check), radix: 2)) return (null, 'Mã gõ chưa đúng, bạn xem lại từng chữ nhé.');
  var at = 0;
  int take(int n) { final v = int.parse(b.substring(at, at + n), radix: 2); at += n; return v; }
  if (take(10) != _hash(_ids.join())) return (null, 'Hai máy đang dùng hai phiên bản khác nhau. Hãy tải lại trang trên cả hai máy rồi lấy mã mới.');
  final stars = take(12), start = <Subject, int>{}, today = <Subject, String?>{};
  for (final s in Subject.values) { start[s] = take(6); final k = take(10); today[s] = k < _ids.length ? _ids[k] : null; }
  final learned = [for (final id in _ids) if (take(1) == 1) id]..sort((a, b) => lessonById[a]!.stage - lessonById[b]!.stage);
  return (SyncData(stars, start, today, learned), '');
}
