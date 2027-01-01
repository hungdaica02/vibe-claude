"""Build bản cho GitHub Pages vào web_app/. Nội dung sách KHÔNG nằm trong đó
(app tải bản mã hoá ở book_enc/ và hỏi mã mở khoá).

  dart run tool/book.dart lock <mã>     nếu có sửa assets/book
  python tool/build_github.py
"""
import os, shutil, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT, TMP = 'web_app', 'build/web_github'
subprocess.run(['flutter', 'build', 'web', '--release', '--no-pub', '--dart-define=LOCKED=true', '-o', TMP,
                '--base-href', '/vibe-claude/BeHocTiengAnh/web_app/'], check=True, shell=os.name == 'nt')
shutil.rmtree(TMP + '/assets/assets/book')   # tuyệt đối không đưa bản gốc lên
shutil.rmtree(TMP + '/canvaskit')            # bản này lấy từ CDN của Flutter
left = [f for r, _, fs in os.walk(TMP) for f in fs if f.endswith(('.mp3', '.jpg')) or f == 'tests.json']
if left:
    sys.exit(f'Con noi dung sach trong ban build: {left[:5]}')
if os.path.exists(OUT):
    shutil.rmtree(OUT)
shutil.copytree(TMP, OUT)
print('Xong:', OUT)
