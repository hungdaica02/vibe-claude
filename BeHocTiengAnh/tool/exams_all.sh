#!/bin/sh
# Vẽ thử TẤT CẢ đề ở màn 320x568 (khoảng 15-20 phút). Chạy sau khi đổi dữ liệu kho đề: sh tool/exams_all.sh
mkdir -p build/all_exams
for i in 0 1 2 3 4 5 6 7 8 9 10 11; do
  printf "import '../../test/exams_test.dart' as t;\nvoid main() => t.main(null, '%s/12');\n" $i > build/all_exams/part${i}_test.dart
done
flutter test --no-pub -j 3 --name 'không tràn' build/all_exams
