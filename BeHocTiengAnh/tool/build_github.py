"""Build bản cho GitHub Pages vào web_app/. Nội dung sách KHÔNG nằm trong đó
(app tải bản mã hoá ở book_enc/, khoá giải mã được gắn sẵn lúc build nên không hỏi mã).

  dart run tool/book.dart lock <mã>     nếu có sửa assets/book
  python tool/build_github.py [mã]      không ghi mã thì đọc từ ___Key/
"""
import base64, hashlib, os, re, shutil, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
KEY_FILE = '../___Key/BeHocTiengAnh_ma_mo_khoa.txt'
if len(sys.argv) < 2 and not os.path.exists(KEY_FILE):
    sys.exit('Cach dung: python tool/build_github.py <ma>')
code = sys.argv[1] if len(sys.argv) > 1 else open(KEY_FILE, encoding='utf-8-sig').read()
# Giống BookCrypto.deriveKey
key = base64.b64encode(hashlib.pbkdf2_hmac('sha256', re.sub('[^a-z0-9]', '', code.lower()).encode(),
                                           b'be-hoc-tieng-anh/book/v1', 600000)).decode()
OUT, SRC = 'web_app', 'build/github_src'
# Build từ một bản sao không khai báo assets/book: nhanh hơn nhiều và danh mục file app tải lúc mở nhỏ hơn.
if os.path.exists(SRC):
    shutil.rmtree(SRC)
for d in ('lib', 'web', 'assets'):
    shutil.copytree(d, f'{SRC}/{d}', ignore=lambda r, fs: ['book'] if r == 'assets' else [])
shutil.copy('pubspec.lock', SRC)
with open('pubspec.yaml', encoding='utf-8') as h, open(SRC + '/pubspec.yaml', 'w', encoding='utf-8') as o:
    o.writelines(l for l in h if not l.strip().startswith('- assets/book'))
TMP = SRC + '/build/web'
subprocess.run(['flutter', 'pub', 'get', '--offline'], check=True, shell=os.name == 'nt', cwd=SRC)
subprocess.run(['flutter', 'build', 'web', '--release', '--no-pub', '--dart-define=BOOK_KEY=' + key,
                '--base-href', '/vibe-claude/BeHocTiengAnh/web_app/'], check=True, shell=os.name == 'nt', cwd=SRC)
if os.path.exists(TMP + '/assets/assets/book'):
    sys.exit('Con noi dung sach trong ban build')   # tuyệt đối không đưa bản gốc lên
shutil.rmtree(TMP + '/canvaskit')            # bản này lấy từ CDN của Flutter
left = [f for r, _, fs in os.walk(TMP) for f in fs if f.endswith(('.mp3', '.jpg')) or f == 'tests.json']
if left:
    sys.exit(f'Con noi dung sach trong ban build: {left[:5]}')
# Gắn phiên bản vào tên file để trình duyệt không dùng lại bản cũ.
ver = hashlib.sha256(open(TMP + '/main.dart.js', 'rb').read()).hexdigest()[:10]
for f, old, new in (('flutter_bootstrap.js', '"mainJsPath":"main.dart.js"', f'"mainJsPath":"main.dart.js?v={ver}"'),
                    ('index.html', 'src="flutter_bootstrap.js"', f'src="flutter_bootstrap.js?v={ver}"')):
    with open(f'{TMP}/{f}', encoding='utf-8', newline='') as h:
        text = h.read()
    if text.count(old) != 1:
        sys.exit(f'Khong gan duoc phien ban vao {f}')
    with open(f'{TMP}/{f}', 'w', encoding='utf-8', newline='') as h:
        h.write(text.replace(old, new))
if os.path.exists(OUT):
    shutil.rmtree(OUT)
shutil.copytree(TMP, OUT)
print('Xong:', OUT)
