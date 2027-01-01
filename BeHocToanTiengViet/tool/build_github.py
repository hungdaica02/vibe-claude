"""Build bản cho GitHub Pages vào web_app/:  python tool/build_github.py"""
import hashlib, os, shutil, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT, TMP = 'web_app', 'build/web_github'
subprocess.run(['flutter', 'build', 'web', '--release', '--no-pub', '-o', TMP, '--base-href', '/vibe-claude/BeHocToanTiengViet/web_app/'],
               check=True, shell=os.name == 'nt')
shutil.rmtree(TMP + '/canvaskit')  # bản này lấy từ CDN của Flutter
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
