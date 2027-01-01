"""Đóng gói dữ liệu cho app từ tài liệu đã tải về.

  python tool/build_assets.py <thư mục nguồn> <thư mục project>

Nguồn cần có: dl/sgk/s.pdf, dl/fc/f.pdf, dl/a1/x/**/Track NNN.mp3,
dl/words/uN/*.mp3, fluent/*.png, fonts/*. Cần pymupdf + Pillow.
"""
import glob, math, os, shutil, struct, sys, wave
S, P = sys.argv[1], sys.argv[2]
sys.path.insert(0, S + '/lib')
import pymupdf
from PIL import Image, ImageChops
sys.stdout.reconfigure(encoding='utf-8')
A = P + '/assets'
for d in ('book/pages', 'book/words', 'book/audio', 'book/say', 'art', 'sfx', 'fonts'):
    os.makedirs(f'{A}/{d}', exist_ok=True)

def img(page, dpi):
    x = page.get_pixmap(dpi=dpi)
    return Image.frombytes('RGB', (x.width, x.height), x.samples)

# Hình từ vựng: mặt hình nằm ngay trước mặt chữ trong bộ flashcard
fc = pymupdf.open(S + '/dl/fc/f.pdf')
RENAME = {'run': 'running', 'wash': 'washing'}
n = 0
for i, p in enumerate(fc):
    t = ' '.join(p.get_text().split())
    w = t.split('Unit')[0].strip() or t.split('/')[-1][1:].strip()
    if i == 0 or not w or not w.islower():
        continue
    w = RENAME.get(w, w).replace(' ', '_')
    im = img(fc[i - 1], 110)
    im = im.crop((0, 0, im.width, int(im.height * .912)))
    box = ImageChops.difference(im, Image.new('RGB', im.size, 'white')).convert('L').point(lambda v: 255 if v > 12 else 0).getbbox()
    im = im.crop(box); s = int(max(im.size) * 1.06)
    sq = Image.new('RGB', (s, s), 'white'); sq.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    sq.resize((480, 480), Image.LANCZOS).save(f'{A}/book/words/{w}.jpg', quality=88); n += 1
print('hình từ:', n)

bk = pymupdf.open(S + '/dl/sgk/s.pdf')
for i in range(6, 74):
    im = img(bk[i], 100)
    im.resize((1000, round(im.height * 1000 / im.width)), Image.LANCZOS).save(f'{A}/book/pages/p{i}.jpg', quality=80)

for f in glob.glob(S + '/dl/a1/x/**/Track *.mp3', recursive=True):
    shutil.copy(f, f'{A}/book/audio/t{int(os.path.basename(f)[6:9])}.mp3')
FIX = {'foodball': 'football'}
for f in glob.glob(S + '/dl/words/u*/*.mp3'):
    b = os.path.basename(f)[:-4]
    if b.startswith('Track'):
        continue
    if len(b) == 2 and b[0].isupper():
        b = 'letter_' + b[1]
    shutil.copy(f, f"{A}/book/say/{FIX.get(b, b).replace(' ', '_').lower()}.mp3")

for f in glob.glob(S + '/fluent/*.png'):
    shutil.copy(f, A + '/art/' + os.path.basename(f).replace('-', '_'))
for f in glob.glob(S + '/fonts/*'):
    shutil.copy(f, A + '/fonts/')

def tone(name, notes, vol=.35):
    R = 22050; out = []
    for hz, sec in notes:
        for k in range(int(R * sec)):
            t = k / R; e = min(1, t * 120) * math.exp(-5 * t / sec)
            out.append(e * (math.sin(6.28318 * hz * t) + .3 * math.sin(12.56637 * hz * t)) * vol)
    with wave.open(f'{A}/sfx/{name}.wav', 'wb') as w:
        w.setparams((1, 2, R, 0, 'NONE', '')); w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, v)) * 32000)) for v in out))
tone('yes', [(784, .11), (1047, .3)]); tone('no', [(330, .12), (277, .2)], .22)
tone('pop', [(900, .05), (1300, .07)]); tone('win', [(523, .12), (659, .12), (784, .12), (1047, .5)])

# Vở bài tập, phiếu cuối tuần, bài tập bổ trợ, vở luyện từ
os.makedirs(f'{A}/book/paper', exist_ok=True)
for name, f, pages in (('wb', 'wb/wb', range(4, 60)), ('week', 'week/w', range(2, 87)),
                       ('botro', 'botro/b', range(2, 126)), ('luyen', 'luyen/l', range(1, 33))):
    doc = pymupdf.open(f'{S}/dl/{f}.pdf')
    for i in pages:
        x = doc[i].get_pixmap(matrix=pymupdf.Matrix(900 / doc[i].rect.width, 900 / doc[i].rect.width))
        Image.frombytes('RGB', (x.width, x.height), x.samples).save(f'{A}/book/paper/{name}{i}.jpg', quality=72)
for f in glob.glob(S + '/dl/a2/x/**/Track *.mp3', recursive=True):
    shutil.copy(f, f'{A}/book/audio/wb{int(os.path.basename(f)[6:9])}.mp3')
for i in range(1, 19):
    shutil.copy(f"{S}/dl/test/{f'Unit {i}' if i < 17 else f'Final test {i - 16}'}.mp3", f'{A}/book/audio/test{i}.mp3')
