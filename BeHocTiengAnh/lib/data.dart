import 'package:flutter/material.dart';

class Word {
  final String en, ipa, vi;
  const Word(this.en, this.ipa, this.vi);
  String get key => en.replaceAll(' ', '_');
  String get image => 'assets/book/words/$key.jpg';
  String get sound => 'book/say/$key.mp3';
}

class Unit {
  final int no, page, track;
  final String title, vi, letter, art;
  final List<String> sentences;
  final List<Word> words;
  const Unit(this.no, this.title, this.vi, this.letter, this.art, this.page,
      this.track, this.sentences, this.words);
  String get letterSound => 'book/say/letter_${letter.toLowerCase()}.mp3';
  Color get color => unitColors[(no - 1) % unitColors.length];
}

const unitColors = [
  Color(0xFFFF7EB6), Color(0xFFB388FF), Color(0xFFFF9E80), Color(0xFF4DB6E8),
  Color(0xFFF06292), Color(0xFF4DBFA5), Color(0xFF9575CD), Color(0xFFFFA726),
];

/// Trang sách in trùng chỉ số ảnh pN.jpg; track là số track đầu tiên của bài.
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
}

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
];

const starsPerSticker = 5;
const stickers = [
  'rabbit_face', 'cupcake', 'ribbon', 'butterfly', 'strawberry', 'panda',
  'rainbow', 'lollipop', 'tulip', 'hamster', 'crown', 'ice_cream', 'dolphin',
  'rose', 'koala', 'gem_stone', 'penguin', 'cherry_blossom', 'dress', 'swan',
  'ferris_wheel', 'flamingo', 'hatching_chick', 'bouquet', 'princess',
  'peacock', 'castle', 'unicorn', 'trophy',
];
