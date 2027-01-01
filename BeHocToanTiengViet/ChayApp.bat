@echo off
cd /d "%~dp0"
if not exist build\web\index.html call flutter build web --release --no-web-resources-cdn
python tool\serve.py
pause
