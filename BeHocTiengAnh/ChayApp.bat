@echo off
cd /d "%~dp0"
if exist assets\book\g9\exams.json goto :build
set /p MA=Nhap ma mo khoa noi dung sach: 
call flutter pub get
call dart run tool/book.dart unlock %MA%
if not exist assets\book\g9\exams.json goto :loi
:build
if not exist build\web\index.html call flutter build web --release --no-web-resources-cdn
python tool\serve.py
pause
exit /b
:loi
echo Chua mo duoc noi dung sach. Kiem tra lai ma.
pause
