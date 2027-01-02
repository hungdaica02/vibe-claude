"""Build bản cho GitHub Pages vào web_app/:  python tool/build_github.py"""
import hashlib, os, shutil, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT, TMP = 'web_app', 'build/web_github'
subprocess.run(['flutter', 'build', 'web', '--release', '--no-pub', '-o', TMP, '--base-href', '/vibe-claude/BeHocToanTiengViet/web_app/'],
               check=True, shell=os.name == 'nt')
# Flutter đôi khi dùng lại bản biên dịch cũ: báo lỗi thay vì đưa nhầm bản cũ lên mạng.
newest = max(os.path.getmtime(os.path.join(d, f)) for d, _, fs in os.walk('lib') for f in fs)
if os.path.getmtime(TMP + '/main.dart.js') < newest:
    sys.exit('Ban build cu hon ma nguon: xoa .dart_tool/flutter_build roi build lai')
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
# web_app/voice là mp3 lời giảng do tool/make_voice.py thu, không nằm trong bản build: giữ lại.
if os.path.exists(OUT):
    for name in os.listdir(OUT):
        if name != 'voice':
            p = os.path.join(OUT, name)
            shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)
shutil.copytree(TMP, OUT, dirs_exist_ok=True)
print('Xong:', OUT)
