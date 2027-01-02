import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Word {
  final String en, ipa, vi;
  final String? hint; // hình gợi ý: chỉ hiện cạnh nghĩa, không dùng để đố
  final String? pic; // hình trong assets/, chỉ cho từ nạp từ data.json
  final bool own; // từ của lớp 1, có sẵn hình và file đọc
  const Word(this.en, this.ipa, this.vi) : pic = null, hint = null, own = true;
  const Word.doc(this.en, this.ipa, this.vi, [this.pic, this.hint]) : own = false;
  /// Hình để xem khi có nghĩa bên cạnh.
  String? get drawing => image ?? (hint == null ? null : 'assets/$hint');
  String get key => en.replaceAll(' ', '_');
  String? get image => own ? 'assets/book/words/$key.jpg' : pic == null ? null : 'assets/$pic';

  /// Phần đọc thành tiếng: bỏ chú thích trong ngoặc và các từ đồng nghĩa phía sau.
  String get say {
    final t = en.replaceAll(RegExp(r'\([^)]*\)'), ' ').split(RegExp(r'\s*[/=–]\s*')).firstWhere((x) => x.trim().isNotEmpty, orElse: () => en);
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  String get sound => own ? 'book/say/$key.mp3' : 'tts:$say';

  /// Từ đủ gọn để ghép chữ và gõ lại.
  bool get spellable => say == en && RegExp(r"^[A-Za-z][A-Za-z' -]*$").hasMatch(en) && en.length <= 14;
}

/// Câu tiếng Anh kèm nghĩa; câu hỏi là [câu hỏi, đáp án đúng, các đáp án sai].
typedef Sentence = (String en, String vi);
class Reading {
  final String text;
  final List<List<String>> qs;
  const Reading(this.text, this.qs);
}

const partSize = 6;

class Unit {
  final int no, page, track, grade, part;
  final String title, vi, letter, art;
  final List<String> sentences;
  final List<Word> words;
  final List<Sentence> sents;
  final List<List<String>> qs;
  final List<Reading> reads;
  final List<Track> tracks;
  const Unit(this.no, this.title, this.vi, this.letter, this.art, this.page,
      this.track, this.sentences, this.words, {this.grade = 1, this.part = 0,
      this.sents = const [], this.qs = const [], this.reads = const [], this.tracks = const []});
  String get letterSound => grade == 1 ? 'book/say/letter_${letter.toLowerCase()}.mp3' : 'tts:$letter';
  Color get color => unitColors[(no - 1) % unitColors.length];
  String get route => grade == 1 ? '/u/$no' : '/g/$grade/u/$no';
  String key(String activity) => '${grade == 1 ? '' : 'g$grade/'}$no/$activity${part == 0 ? '' : '~$part'}';

  // Bài vè, mẫu câu, bài hát: thứ tự track cố định trong sách lớp 1 và 2.
  String trackAt(int i) => grade == 1 ? 'book/audio/t${track + i}.mp3' : tracks[i].asset;
  bool get hasSongs => grade <= 2;
  String get patternSound => hasSongs ? trackAt(3) : 'tts:${sentences.join(' ')}';

  int get parts => (words.length / partSize).ceil().clamp(1, 999);

  /// Nhóm từ thứ [i], chia đều để không có nhóm quá ít từ.
  Unit partOf(int i) {
    int at(int k) => (words.length * k / parts).round();
    return _with(words: words.sublist(at(i), at(i + 1)), part: i);
  }
  Unit _with({List<Word>? words, int? part, List<Sentence>? sents, List<List<String>>? qs, List<Reading>? reads}) =>
      Unit(no, title, vi, letter, art, page, track, sentences, words ?? this.words, grade: grade, part: part ?? this.part,
          sents: sents ?? this.sents, qs: qs ?? this.qs, reads: reads ?? this.reads, tracks: tracks);
}

const unitColors = [
  Color(0xFFFF7EB6), Color(0xFFB388FF), Color(0xFFFF9E80), Color(0xFF4DB6E8),
  Color(0xFFF06292), Color(0xFF4DBFA5), Color(0xFF9575CD), Color(0xFFFFA726),
];

/// Trang sách in trùng chỉ số ảnh pN.jpg; track là số track đầu tiên của bài.
const units1 = units;
const units = <Unit>[
  Unit(1, 'In the school playground', 'Ở sân trường', 'B', 'balloon', 6, 2,
      ["Hi, I'm Bill.", 'Bye, Bill.'], [
    Word('ball', '/bɔːl/', 'quả bóng'),
    Word('bike', '/baɪk/', 'xe đạp'),
    Word('book', '/bʊk/', 'quyển sách'),
  ]),
  Unit(2, 'In the dining room', 'Trong phòng ăn', 'C', 'shortcake', 9, 7,
      ['I have a car.'], [
    Word('cake', '/keɪk/', 'cái bánh'),
    Word('car', '/kɑː(r)/', 'xe ô tô'),
    Word('cat', '/kæt/', 'con mèo'),
    Word('cup', '/kʌp/', 'cái chén'),
  ]),
  Unit(3, 'At the street market', 'Ở chợ', 'A', 'red_apple', 14, 12,
      ['This is my bag.'], [
    Word('apple', '/ˈæpl/', 'quả táo'),
    Word('bag', '/bæɡ/', 'cái túi'),
    Word('can', '/kæn/', 'lon đồ uống'),
    Word('hat', '/hæt/', 'cái mũ'),
  ]),
  Unit(4, 'In the bedroom', 'Trong phòng ngủ', 'D', 'dog_face', 17, 17,
      ['This is a dog.'], [
    Word('desk', '/desk/', 'cái bàn học sinh'),
    Word('dog', '/dɒɡ/', 'con chó'),
    Word('door', '/dɔː(r)/', 'cửa ra vào'),
    Word('duck', '/dʌk/', 'con vịt'),
  ]),
  Unit(5, 'At the fish and chip shop', 'Ở tiệm cá và khoai tây', 'I',
      'french_fries', 23, 26, ['I like milk.'], [
    Word('chicken', '/ˈtʃɪkɪn/', 'thịt gà'),
    Word('chips', '/tʃɪps/', 'khoai tây chiên'),
    Word('fish', '/fɪʃ/', 'cá'),
    Word('milk', '/mɪlk/', 'sữa'),
  ]),
  Unit(6, 'In the classroom', 'Trong lớp học', 'E', 'pencil', 26, 31,
      ["It's a red pen."], [
    Word('bell', '/bel/', 'cái chuông'),
    Word('pen', '/pen/', 'bút mực'),
    Word('pencil', '/ˈpensl/', 'bút chì'),
    Word('red', '/red/', 'màu đỏ'),
  ]),
  Unit(7, 'In the garden', 'Trong vườn', 'G', 'sunflower', 31, 36,
      ["There's a garden."], [
    Word('garden', '/ˈɡɑːdn/', 'khu vườn'),
    Word('gate', '/ɡeɪt/', 'cổng ra vào'),
    Word('girl', '/ɡɜːl/', 'cô bé'),
    Word('goat', '/ɡəʊt/', 'con dê'),
  ]),
  Unit(8, 'In the park', 'Trong công viên', 'H', 'carousel_horse', 34, 41,
      ['Touch your hair.'], [
    Word('hair', '/heə(r)/', 'tóc'),
    Word('hand', '/hænd/', 'bàn tay'),
    Word('head', '/hed/', 'đầu'),
    Word('horse', '/hɔːs/', 'con ngựa'),
  ]),
  Unit(9, 'In the shop', 'Trong cửa hàng', 'O', 'shopping_bags', 40, 50,
      ['How many clocks?', 'Two.'], [
    Word('clocks', '/klɒks/', 'những cái đồng hồ'),
    Word('locks', '/lɒks/', 'những ổ khoá'),
    Word('mops', '/mɒps/', 'những cây lau nhà'),
    Word('pots', '/pɒts/', 'những cái nồi'),
  ]),
  Unit(10, 'At the zoo', 'Ở sở thú', 'M', 'monkey_face', 43, 55,
      ["That's a monkey."], [
    Word('mango', '/ˈmæŋɡəʊ/', 'quả xoài'),
    Word('monkey', '/ˈmʌŋki/', 'con khỉ'),
    Word('mother', '/ˈmʌðə(r)/', 'mẹ'),
    Word('mouse', '/maʊs/', 'con chuột'),
  ]),
  Unit(11, 'At the bus stop', 'Ở trạm xe buýt', 'U', 'bus', 48, 60,
      ["He's running.", "She's running."], [
    Word('bus', '/bʌs/', 'xe ô tô buýt'),
    Word('running', '/ˈrʌnɪŋ/', 'đang chạy'),
    Word('sun', '/sʌn/', 'mặt trời'),
    Word('truck', '/trʌk/', 'ô tô tải'),
  ]),
  Unit(12, 'At the lake', 'Ở hồ nước', 'L', 'lemon', 51, 65,
      ['Look at the lemons.'], [
    Word('lake', '/leɪk/', 'hồ nước'),
    Word('leaf', '/liːf/', 'lá cây'),
    Word('lemons', '/ˈlemənz/', 'những quả chanh'),
  ]),
  Unit(13, 'In the school canteen', 'Trong căng tin trường', 'N',
      'steaming_bowl', 57, 74, ["She's having noodles."], [
    Word('bananas', '/bəˈnɑːnəz/', 'những quả chuối'),
    Word('noodles', '/ˈnuːdlz/', 'mì'),
    Word('nuts', '/nʌts/', 'hạt lạc'),
  ]),
  Unit(14, 'In the toy shop', 'Trong tiệm đồ chơi', 'T', 'teddy_bear', 60, 79,
      ['I can see a tiger.'], [
    Word('teddy bear', '/ˈtedi beə(r)/', 'con gấu bông'),
    Word('tiger', '/ˈtaɪɡə(r)/', 'con hổ'),
    Word('top', '/tɒp/', 'con quay'),
    Word('turtle', '/ˈtɜːtl/', 'con rùa'),
  ]),
  Unit(15, 'At the football match', 'Ở trận bóng đá', 'F', 'soccer_ball', 65,
      84, ['Point to your hand.'], [
    Word('face', '/feɪs/', 'mặt'),
    Word('father', '/ˈfɑːðə(r)/', 'bố'),
    Word('foot', '/fʊt/', 'bàn chân'),
    Word('football', '/ˈfʊtbɔːl/', 'quả bóng đá'),
  ]),
  Unit(16, 'At home', 'Ở nhà', 'W', 'house_with_garden', 68, 89,
      ['How many windows can you see?', 'I can see six.'], [
    Word('washing', '/ˈwɒʃɪŋ/', 'đang lau rửa'),
    Word('water', '/ˈwɔːtə(r)/', 'nước'),
    Word('window', '/ˈwɪndəʊ/', 'cửa sổ'),
  ]),
];

final allWords = [for (final u in units) ...u.words];

class Track {
  final int no;
  final String label, art;
  final String? file;
  const Track(this.no, this.label, this.art, [this.file]);
  String get asset => file ?? 'book/audio/t$no.mp3';
}

const reviewPages = {20: 22, 37: 46, 54: 70, 71: 94};
const firstPage = 6, lastPage = 73;

/// Các bài nghe nằm trên một trang sách.
List<Track> tracksOn(int page) {
  for (final u in units) {
    final t = u.track;
    if (page == u.page) return [Track(t, 'Nghe và nhắc lại', 'headphone')];
    if (page == u.page + 1) {
      return [Track(t + 1, 'Bài vè', 'microphone'), Track(t + 2, 'Nghe và đánh dấu', 'ear')];
    }
    if (page == u.page + 2) {
      return [Track(t + 3, 'Mẫu câu', 'speech_balloon'), Track(t + 4, 'Bài hát', 'musical_notes')];
    }
  }
  for (final e in reviewPages.entries) {
    if (page == e.key) return [Track(e.value, 'Nghe truyện', 'headphone')];
    if (page == e.key + 1) {
      return [for (var i = 1; i < 4; i++) Track(e.value + i, 'Bài nghe $i', 'ear')];
    }
  }
  return const [];
}

class Activity {
  final String id, label, art;
  const Activity(this.id, this.label, this.art);
  bool get hasStar => id != 'papers' && id != 'audio' && id != 'exams';
}

/// Bốn kĩ năng và câu hỏi tổng hợp, lớp nào cũng có.
const skillActivities = [
  Activity('ear', 'Luyện nghe', 'ear'),
  Activity('speak', 'Luyện nói', 'microphone'),
  Activity('read', 'Luyện đọc', 'blue_book'),
  Activity('write', 'Luyện viết', 'pencil'),
  Activity('quiz', 'Đố vui', 'joker'),
];

const activities = [
  Activity('learn', 'Học từ mới', 'books'),
  Activity('listen', 'Nghe và chọn', 'headphone'),
  Activity('bubble', 'Bong bóng', 'balloon'),
  Activity('match', 'Kéo thả', 'wrapped_gift'),
  Activity('memory', 'Lật thẻ', 'puzzle_piece'),
  Activity('trace', 'Tập tô chữ', 'crayon'),
  Activity('spell', 'Ghép chữ', 'magic_wand'),
  Activity('movie', 'Rạp phim', 'party_popper'),
  Activity('book', 'Sách của bé', 'blue_book'),
  Activity('work', 'Vở bài tập', 'artist_palette'),
  Activity('test', 'Kiểm tra', 'trophy'),
  ...skillActivities,
];

/// Trò chơi theo từng nhóm từ (lớp 2 trở lên).
List<Activity> wordActivities(Unit part) => [
  for (final a in activities.take(7))
    if (a.id != 'trace' && (a.id != 'spell' || part.words.any((w) => w.spellable))) a,
];

/// Hoạt động chung của cả bài (lớp 2 trở lên).
List<Activity> unitActivities(Unit u) => [
  ...skillActivities,
  if (u.hasSongs && u.letter.length == 1) activities[5],
  if (u.hasSongs) activities[7],
  const Activity('papers', 'Sách và phiếu', 'books'),
  if (u.grade > 2) const Activity('exams', 'Kho đề, phiếu', 'trophy'),
  if (u.tracks.isNotEmpty) const Activity('audio', 'Băng nghe', 'musical_notes'),
];

int unitTotal(Unit u) => u.grade == 1 ? activities.length
    : unitActivities(u).where((a) => a.hasStar).length +
        [for (var i = 0; i < u.parts; i++) wordActivities(u.partOf(i)).length].fold(0, (a, b) => a + b);

// ---------------------------------------------------------------- sách, phiếu

class PaperSet {
  final String label, title, doneKey;
  final List<String> pages;
  final List<Track> tracks;
  final bool parents;
  final int unit; // 0 nếu không thuộc riêng bài nào
  const PaperSet(this.label, this.title, this.pages, {this.doneKey = '', this.tracks = const [], this.parents = false, this.unit = 0});
}

class Collection {
  final String id, title, note, art;
  final Color color;
  final List<PaperSet> sets;
  const Collection(this.id, this.title, this.note, this.art, this.color, this.sets);
}

String pageAsset(String page) => page.contains('/') ? 'assets/book/$page.webp' : 'assets/book/paper/$page.jpg';

// ---------------------------------------------------------------- các lớp

class Grade {
  final int no;
  final List<Unit> units;
  final List<Collection> docs;
  final List<(String, List<Track>)> audio;
  final Map<String, List<Sentence>> _ex; // hai câu ví dụ soạn riêng cho mỗi từ
  Grade(this.no, this.units, [this.docs = const [], this.audio = const [], this._ex = const {}]);
  late final List<Word> words = [for (final u in units) ...u.words];

  /// Mọi mẫu câu theo chữ tiếng Anh. Câu trong tài liệu được ưu tiên khi trùng.
  late final Map<String, Sentence> sentences = () {
    final m = <String, Sentence>{};
    for (final u in units) { for (final s in u.sents) { m.putIfAbsent(s.$1, () => s); } }
    for (final l in _ex.values) { for (final s in l) { m.putIfAbsent(s.$1, () => s); } }
    return m;
  }();

  final _with = <String, List<Sentence>>{};
  /// Các câu có từ [w]: một câu trong tài liệu nếu có, rồi hai câu soạn riêng.
  List<Sentence> examples(Word w) => _with[w.en] ??= () {
    final find = RegExp('\\b${RegExp.escape(w.say)}\\b', caseSensitive: false);
    final doc = [for (final u in units) ...u.sents].where((s) => s.$1 != w.say && s.$1.length <= 60 && find.hasMatch(s.$1)).firstOrNull;
    return {if (doc != null) sentences[doc.$1]!, for (final s in _ex[w.en] ?? const <Sentence>[]) sentences[s.$1]!}.toList();
  }();

  factory Grade.parse(int no, String json) {
    final d = jsonDecode(json) as Map<String, dynamic>;
    List<List<String>> rows(dynamic l) => [for (final r in l as List) List<String>.from(r as List)];
    final heard = (d['tracks'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, [
          for (final (i, t) in rows(v).indexed) Track(i, t[0], t[0].startsWith('Thuyết') ? 'microphone' : 'headphone', 'book/g$no/a/${t[1]}.mp3'),
        ]));
    final list = <Unit>[];
    for (final (i, u) in (d['units'] as List).indexed) {
      final sents = [for (final s in rows(u['sents'])) (s[0], s[1])];
      final reads = [for (final r in u['reads'] as List) Reading(r['text'] as String, rows(r['qs']))];
      if (no == 1) {
        list.add(units1[i]._with(sents: sents, qs: rows(u['qs']), reads: reads));
        continue;
      }
      list.add(Unit(u['no'] as int, u['title'] as String, u['vi'] as String, u['letter'] as String, u['art'] as String, 0, 0,
          [for (final s in sents) s.$1], [for (final w in rows(u['words'])) Word.doc(w[0], w[1], w[2], w.length > 3 && w[3].isNotEmpty ? w[3] : null, w.length > 4 ? w[4] : null)],
          grade: no, sents: sents, qs: rows(u['qs']), reads: reads, tracks: heard['${u['no']}'] ?? const []));
    }
    final docs = <Collection>[];
    for (final (i, c) in (d['docs'] as List? ?? []).indexed) {
      final id = c['id'] as String;
      final sets = c['sets'] as List;
      docs.add(Collection(id, c['title'] as String, sets.length > 1 ? '${sets.length} phần' : '', c['art'] as String, unitColors[i % unitColors.length], [
        for (final s in sets)
          PaperSet(s['label'] as String, '${c['title']}: ${s['label']}', [for (final p in s['pages'] as List) 'g$no/p/$p'],
              doneKey: 'g$no/$id/${s['label']}', parents: s['k'] == 'key', unit: s['k'] is int ? s['k'] as int : 0,
              tracks: id.startsWith('sgk') ? heard['${s['k']}'] ?? const []
                  : [for (final t in rows(s['tracks'] ?? const [])) Track(0, t[0], 'headphone', 'book/g$no/a/${t[1]}.mp3')]),
      ]));
    }
    String name(String k) => int.tryParse(k) != null ? 'Bài $k' : k[0] == 'r' ? 'Ôn tập ${k.substring(1)}' : 'Mở đầu';
    final order = heard.keys.toList()..sort((a, b) => _rank(a).compareTo(_rank(b)));
    return Grade(no, list, docs, [for (final k in order) (name(k), heard[k]!)],
        (d['ex'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, [for (final s in rows(v)) (s[0], s[1])])));
  }

  static double _rank(String k) => double.tryParse(k) ?? (k[0] == 'r' ? 100 + double.parse(k.substring(1)) : 0);
}

final grades = <int, Grade>{};

/// Lớp đang mở, để lấy từ gây nhiễu đúng trình độ.
Grade? currentGrade;

Future<Grade> loadGrade(AssetBundle bundle, int no) async =>
    grades[no] ??= Grade.parse(no, await bundle.loadString('assets/book/g$no/data.json'));

const starsPerSticker = 5;
const stickers = [
  'rabbit_face', 'cupcake', 'ribbon', 'butterfly', 'strawberry', 'panda',
  'rainbow', 'lollipop', 'tulip', 'hamster', 'crown', 'ice_cream', 'dolphin',
  'rose', 'koala', 'gem_stone', 'penguin', 'cherry_blossom', 'dress', 'swan',
  'ferris_wheel', 'flamingo', 'hatching_chick', 'bouquet', 'princess',
  'peacock', 'castle', 'unicorn', 'trophy',
];
