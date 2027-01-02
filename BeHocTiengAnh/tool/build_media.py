"""Nén trang sách, phiếu và băng nghe lớp 2-9 vào assets/book/gN/{p,a}.

  python tool/build_media.py <thư mục nguồn> <thư mục project>

Chạy lại được: file đã có thì bỏ qua. Ghi danh mục ra <nguồn>/media.json cho build_grades.py.
Cần pymupdf, Pillow, imageio-ffmpeg trong <nguồn>/lib.
"""
import glob, io, json, os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
S, P = sys.argv[1], sys.argv[2]
sys.path.insert(0, S + '/lib')
import pymupdf, imageio_ffmpeg
from PIL import Image
sys.stdout.reconfigure(encoding='utf-8')
A = P + '/assets/book'

# lớp: (id, tên, file, hình, dạng chia)
# dạng chia: dict bài->trang đầu (khoá 'r1' là ôn tập, 't1' tự kiểm tra, 'key' đáp án) | số trang mỗi phần
def seq(a, b, start, step): return {u: start + (u - a) * step for u in range(a, b + 1)}
B2 = [6, 9, 14, 17, 23, 26, 31, 34, 40, 43, 48, 51, 57, 60, 65, 68]
DOCS = {
 2: [('sgk', 'Sách học sinh', 'g2/Tiếng anh 2*.pdf', 'blue_book', {**{i + 1: p for i, p in enumerate(B2)}, 'f1': 12, 'r1': 20, 'f2': 29, 'r2': 37, 'f3': 46, 'r3': 54, 'f4': 63, 'r4': 71, 'g': 74}),
     ('mm', 'Sơ đồ từ vựng', 'g2/mindmap*.pdf', 'rainbow', seq(1, 16, 0, 2)),
     ('fc', 'Thẻ hình thêm', 'g2/Flashcards*.pdf', 'puzzle_piece', 20),
     ('bt', 'Bài tập vui', 'g2/paper/GS 2.pdf', 'cupcake', {1: 1, 2: 3, 3: 5, 4: 7, 5: 9, 6: 11, 7: 13, 8: 15, 9: 17, 10: 19, 11: 21, 12: 23, 13: 25, 14: 28, 15: 30, 16: 32})],
 3: [('lv1', 'Luyện viết tập 1', 'g3/extra/Luyện Viết HK1*.pdf', 'pencil', {1: 3, 2: 8, 3: 11, 4: 15, 5: 20, 6: 24, 7: 28, 8: 32, 9: 37, 10: 41}),
     ('lv2', 'Luyện viết tập 2', 'g3/extra/Luyện Viết HK2*.pdf', 'pencil', {11: 0, 12: 6, 13: 11, 14: 15, 15: 20, 16: 26, 17: 30, 18: 34, 19: 38, 20: 43}),
     ('ls1', 'Luyện chuyên sâu tập 1', 'g3/extra/Ngu phap*.pdf', 'books', 12), ('ls2', 'Luyện chuyên sâu tập 2', 'g3/extra/Luyen Chuyen*.pdf', 'books', 12),
     ('rc', 'Luyện đọc hiểu', 'g3/extra/*Reading*.pdf', 'blue_book', 99), ('tt', 'Bài thuyết trình mẫu', 'g3/extra/*Presentation*.pdf', 'microphone', 99)],
 4: [('lv', 'Luyện viết', 'g4/extra/LUYỆN VIẾT*.pdf', 'pencil', {1: 1, 2: 4, 3: 7, 4: 10, 5: 14, 6: 18, 7: 20, 8: 23, 9: 25, 10: 26, 11: 28, 12: 30, 13: 32, 14: 34, 15: 37, 16: 39, 17: 42, 18: 45, 19: 48, 20: 51}),
     ('ls1', 'Luyện chuyên sâu tập 1', 'g4/extra/*SÂU 4 TẬP 1.pdf', 'books', 12), ('ls2', 'Luyện chuyên sâu tập 2', 'g4/extra/*SÂU 4 TẬP 2.pdf', 'books', 12),
     ('rc', 'Luyện đọc hiểu', 'g4/extra/Reading*.pdf', 'blue_book', 99),
     ('tt', 'Bài thuyết trình mẫu', 'g4/extra/Presentation*.pdf', 'microphone', {**seq(1, 15, 1, 1), 16: 17, 17: 18, 18: 20, 19: 21, 20: 22})],
 5: [('sgk1', 'Sách học sinh tập 1', 'g5/Student book Tập 1.pdf', 'blue_book', {**seq(1, 5, 11, 6), 'r1': 41, **seq(6, 10, 45, 6), 'r2': 75, 'g': 79}),
     ('sgk2', 'Sách học sinh tập 2', 'g5/Student book - Tập 2.pdf', 'blue_book', {**seq(11, 15, 6, 6), 'r3': 36, **seq(16, 20, 40, 6), 'r4': 70, 'g': 74}),
     ('mm', 'Sơ đồ tư duy', 'g5/Mind map*.pdf', 'rainbow', {1: 1, 2: 4, 3: 7, 4: 9, 5: 12, 6: 15, 7: 18, 8: 21, 9: 24, 10: 27}),
     ('lv', 'Luyện viết', 'g5/extra/Luyện viết*.pdf', 'pencil', {1: 1, 2: 4, 3: 6, 4: 10, 5: 14, 6: 20, 7: 23, 8: 27, 9: 31, 10: 33, 'end': 36}),
     ('kt', 'Kiểm tra từ vựng', 'g5/extra/Luyện viết*.pdf', 'trophy', seq(1, 10, 37, 2)),
     ('the', 'Thẻ từ bài 1', 'g5/extra/The tu*.pdf', 'puzzle_piece', 99), ('mt', 'Sơ đồ thuyết trình', 'g5/extra/Mindmap*.pdf', 'speech_balloon', 99),
     ('tt', 'Bài thuyết trình mẫu', 'g5/extra/Thuyet*.pdf', 'microphone', 99), ('key', 'Đáp án phiếu bài tập', 'g5/paper/Answer*.pdf', 'books', 'parents')],
 6: [('sgk1', 'Sách học sinh tập 1', 'g6/SGK*Tap 1*.pdf', 'blue_book', {1: 6, 2: 16, 3: 26, 'r1': 36, 4: 38, 5: 48, 6: 58, 'r2': 68, 'g': 70}),
     ('sgk2', 'Sách học sinh tập 2', 'g6/SGK*Tap 2*.pdf', 'blue_book', {7: 6, 8: 16, 9: 26, 'r3': 36, 10: 38, 11: 48, 12: 58, 'r4': 68, 'g': 70}),
     ('wb1', 'Sách bài tập tập 1', 'g6/*WB1.pdf', 'pencil', {1: 2, 2: 9, 3: 15, 't1': 21, 4: 25, 5: 32, 6: 39, 't2': 47, 'key': 51, 'end': 62}),
     ('wb2', 'Sách bài tập tập 2', 'g6/*WB2.pdf', 'pencil', {7: 2, 8: 8, 9: 15, 't3': 21, 10: 25, 11: 31, 12: 39, 't4': 48, 'key': 52, 'end': 63}),
     ('mm', 'Sơ đồ tư duy', 'g6/Mind Map*.pdf', 'rainbow', 10),
     ('lv', 'Luyện viết từ vựng', 'g6/Luyện viết*.pdf', 'crayon', {1: 1, 2: 25, 3: 50, 4: 70, 5: 90, 6: 106, 7: 119, 8: 128, 9: 142, 10: 146, 12: 157}),
     ('tt', 'Bài thuyết trình mẫu', 'g6/Presentation*.pdf', 'microphone', 99)],
 7: [('sgk', 'Sách học sinh', 'g7/SGK*.pdf', 'blue_book', {1: 8, 2: 18, 3: 28, 'r1': 38, 4: 40, 5: 50, 6: 60, 'r2': 70, 7: 72, 8: 82, 9: 92, 'r3': 102, 10: 104, 11: 114, 12: 124, 'r4': 134, 'g': 136, 'end': 140}),
     ('wb', 'Sách bài tập', 'g7/WB 7.pdf', 'pencil', {1: 2, 2: 9, 3: 15, 't1': 23, 4: 27, 5: 34, 6: 41, 't2': 48, 7: 52, 8: 59, 9: 65, 't3': 72, 10: 76, 11: 83, 12: 91, 't4': 98, 'key': 101, 'end': 125}),
     ('lv', 'Luyện viết từ vựng', 'g7/LUYỆN*.pdf', 'crayon', {1: 0, 2: 8, 3: 17, 4: 24, 5: 32, 6: 43, 7: 49, 8: 63, 9: 69, 10: 75, 11: 82, 12: 89}),
     ('tt', 'Bài thuyết trình mẫu', 'g7/*prsentation*.pdf', 'microphone', seq(1, 12, 1, 2))],
 8: [('wb', 'Sách bài tập', 'g8/SBT*.pdf', 'pencil', 'PINK'),
     ('lv', 'Luyện viết từ vựng', 'g8/Luyện*.pdf', 'crayon', {1: 1, 2: 6, 3: 11, 4: 16, 5: 21, 6: 26, 7: 32, 8: 36, 9: 41, 10: 47, 11: 54, 12: 59})],
 9: [('sgk', 'Sách học sinh', 'g9/Tiếng Anh 9*.pdf', 'blue_book', {1: 6, 2: 16, 3: 26, 'r1': 36, 4: 38, 5: 48, 6: 58, 'r2': 68, 7: 70, 8: 80, 9: 90, 'r3': 100, 10: 102, 11: 112, 12: 122, 'r4': 132, 'g': 134, 'end': 138}),
     ('wb', 'Sách bài tập', 'g9/WB 9.pdf', 'pencil', {1: 4, 2: 12, 3: 21, 't1': 29, 4: 33, 5: 40, 6: 49, 't2': 56, 7: 60, 8: 67, 9: 74, 't3': 82, 10: 85, 11: 93, 12: 101, 't4': 110, 'g': 115, 'end': 119})],
}
DOCS[8].insert(0, ('sgk', 'Sách học sinh', 'g8/SGK 8.pdf', 'blue_book', {1: 9, 2: 19, 3: 29, 'r1': 39, 4: 41, 5: 51, 6: 61, 'r2': 71, 7: 73, 8: 83, 9: 93, 'r3': 103, 10: 105, 11: 115, 12: 125, 'r4': 135, 'g': 137, 'end': 141}))
DOCS[8][1] = DOCS[8][1][:4] + ({1: 3, 2: 11, 3: 18, 't1': 26, 4: 29, 5: 37, 6: 44, 't2': 51, 7: 55, 8: 62, 9: 69, 't3': 76, 10: 79, 11: 87, 12: 95, 't4': 102, 'end': 106},)
NAME = {'r': 'Ôn tập', 'f': 'Giải trí', 't': 'Tự kiểm tra'}
def label(k):
    if isinstance(k, int): return f'Bài {k}'
    return {'g': 'Bảng từ', 'key': 'Đáp án'}.get(k) or f'{NAME[k[0]]} {k[1:]}'

jobs = []  # (pdf, trang, file ra)
def pages(g, doc, f, rng):
    out = []
    for i in rng:
        jobs.append((f, i, f'{A}/g{g}/p/{doc}{i}.webp')); out.append(f'{doc}{i}')
    return out
def one(pat):
    r = glob.glob(f'{S}/dl/{pat}'); assert len(r) == 1, (pat, r); return r[0]
def unit_of(f): return int(re.search(r'un(?:it|ti)\s*(\d+)', os.path.basename(f), re.I)[1])

songs = []  # (nguồn, file ra)
def snd(g, src, name):
    songs.append((src, f'{A}/g{g}/a/{name}.mp3')); return name
def numbered(pat):
    return {int(re.findall(r'\d+', re.sub(r'\.(mp3|wav)$', '', os.path.basename(f)))[0]): f for f in glob.glob(f'{S}/{pat}', recursive=True) if f.endswith(('.mp3', '.wav'))}

M = {}
for g, docs in DOCS.items():
    M[g] = {'docs': [], 'tracks': {}}
    for doc, title, pat, art, cut in docs:
        f = one(pat); n = len(pymupdf.open(f)); sets = []
        if cut == 'parents': sets = [{'k': 'key', 'label': 'Đáp án', 'pages': pages(g, doc, f, range(n))}]
        elif isinstance(cut, int):
            for a in range(0, n, cut):
                b = min(n, a + cut); sets.append({'k': '', 'label': 'Cả tập' if n <= cut else f'Trang {a + 1}-{b}', 'pages': pages(g, doc, f, range(a, b))})
        else:
            st = sorted(cut.items(), key=lambda x: x[1]); end = cut.get('end', n)
            for (k, a), b in zip(st, [x[1] for x in st[1:]] + [end]):
                if k != 'end': sets.append({'k': k, 'label': label(k), 'pages': pages(g, doc, f, range(a, b))})
        M[g]['docs'].append({'id': doc, 'title': title, 'art': art, 'sets': sets})
    def files(doc, title, art, items):  # items: (k, label, [pdf], [(tên, file nghe)])
        sets = []
        for n, (k, lab, fs, au) in enumerate(items):
            ps = []
            for j, f in enumerate(fs): ps += pages(g, f'{doc}{n}_{j}_', f, range(len(pymupdf.open(f))))
            sets.append({'k': k, 'label': lab, 'pages': ps, 'tracks': [[t, snd(g, s, f'{doc}{n}_{j}')] for j, (t, s) in enumerate(au)]})
        M[g]['docs'].append({'id': doc, 'title': title, 'art': art, 'sets': sets})
    gl = lambda p: sorted(glob.glob(f'{S}/dl/g{g}/{p}'))
    T = M[g]['tracks']
    def book(num, pre, starts, last, lab='Băng nghe'):
        st = list(starts.items())
        for (k, a), b in zip(st, [x[1] for x in st[1:]] + [last + 1]):
            if k != 'end': T[str(k)] = [[f'{lab} {i - a + 1}', snd(g, num[i], f'{pre}{i}')] for i in range(a, b) if i in num]
    if g == 2:
        files('ph', 'Phiếu theo bài', 'sunflower', [(u, f'Bài {u}', [f], []) for u, f in sorted((unit_of(f), f) for f in gl('paper/Unit*.pdf'))])
        it = []
        for s in (1, 2):
            for t in ('MID-TERM TEST', *[f'END-OF-TERM TEST {i}' for i in range(1, 6)]):
                au = [a for a in gl('test/AUDIO*.mp3') if t in a and f'SEMESTER {s}' in a]
                lab = ('Giữa kì ' if 'MID' in t else 'Cuối kì ') + str(s) + ('' if 'MID' in t else f' số {t[-1]}')
                it.append(('t', lab, gl(f'test/{t} (SEMESTER {s}).pdf'), [('Bài nghe', au[0])]))
                it.append(('key', lab + ' đáp án', gl(f'test/Answer*{t} (SEMESTER {s}).pdf'), []))
        files('de', 'Đề kiểm tra', 'trophy', it)
        num = numbered('dl/g2/audio/**/*')
        book(num, 's', {**seq(1, 4, 2, 5), 'r1': 22, **seq(5, 8, 25, 5), 'r2': 45, **seq(9, 12, 48, 5), 'r3': 68, **seq(13, 16, 71, 5), 'r4': 91}, 93)
        for k, v in T.items():
            for i, x in enumerate(v): x[0] = ['Nghe và nhắc lại', 'Bài vè', 'Nghe và đánh dấu', 'Mẫu câu', 'Bài hát'][i] if k.isdigit() else f'Bài nghe {i + 1}'
    if g == 3:
        ex = {unit_of(f): f for f in gl('paper/*.mp3')}
        def u3(f): return int(re.search(r'Unit\s*(\d+)', f)[1])
        files('ph', 'Phiếu theo bài', 'sunflower', [(u, f'Bài {u}', [f], [('Bài nghe', ex[u])] if u in ex else []) for u, f in sorted((u3(os.path.basename(f)), f) for f in gl('paper/*.pdf'))])
        files('de', 'Đề kiểm tra', 'trophy', [('t', f'Học kì 2 số {i}', [one(f'g3/test/*số {i}*.pdf')], [(f'Phần {j}', one(f'g3/test/Test {i} part {j}.mp3')) for j in (1, 2, 3)]) for i in (1, 2)])
        for f in gl('audio/**') + gl('audio/**/*.mp3'):
            m = re.search(r'unit (\d+)\s*-\s*part (\d)', f, re.I)
            if m and f.endswith('.mp3'): T.setdefault(m[1], []).append([f'Bài nghe {m[2]}', snd(g, f, f's{m[1]}_{m[2]}')])
        for v in T.values(): v.sort()
    if g == 4:
        voc = {}
        for f in gl('vocab/*.pdf'): voc.setdefault(unit_of(f), []).append(f)
        files('tv', 'Phiếu từ vựng', 'sunflower', [(u, f'Bài {u}', fs, []) for u, fs in sorted(voc.items())])
        files('de', 'Đề kiểm tra', 'trophy', [('t', f'Học kì 2 số {i}', [one(f'g4/test/*số {i}*.pdf')], [(f'Phần {j}', one(f'g4/test/Đề {i} part {j}.mp3')) for j in (1, 2, 3)]) for i in (1, 2, 3)])
        book(numbered('dl/g4/audio1/**/*'), 's', {'mở đầu': 1, **seq(1, 5, 6, 10), 'r1': 56, **seq(6, 10, 57, 10), 'r2': 107}, 107)
        book(numbered('dl/g4/audio2/**/*'), 'k', {**seq(11, 15, 1, 10), 'r3': 51, **seq(16, 20, 52, 10), 'r4': 102}, 102)
    if g == 5:
        files('ph', 'Phiếu theo bài', 'sunflower', [(u, f'Bài {u}', [one(f'g5/paper/Unit {u}' + (' ' if u == 1 else '') + '.pdf')], [('Bài nghe', one(f'g5/paper/Unit {u}.mp3'))]) for u in range(1, 21)])
        book(numbered('dl/g5/audio1/**/*'), 's', {'mở đầu': 1, **seq(1, 5, 5, 10), 'r1': 55, **seq(6, 10, 56, 10), 'r2': 106}, 106)
        book(numbered('dl/g5/audio2/**/*'), 'k', {**seq(11, 15, 1, 10), 'r3': 51, **seq(16, 20, 52, 10), 'r4': 102}, 102)
    if g == 6:
        book(numbered('x/g6a/HK1/*'), 's', {1: 2, 2: 10, 3: 16, 'r1': 22, 4: 23, 5: 31, 6: 38, 'r2': 44}, 45)
        book(numbered('x/g6a/HK2/*'), 'k', {7: 2, 8: 8, 9: 15, 'r3': 21, 10: 23, 11: 31, 12: 37, 'r4': 45}, 47)
    if g == 7:  # số băng in ngay trên trang sách
        book(numbered('dl/g7/book/*'), 's', {'mở đầu': 1, 1: 2, 2: 8, 3: 14, 'r1': 20, 4: 22, 5: 30, 6: 38, 'r2': 44, 7: 47, 8: 54, 9: 61, 'r3': 68, 10: 69, 11: 75, 12: 82, 'r4': 88}, 89)
    if g == 8:  # mỗi băng tự giới thiệu bài và trang ở câu đầu
        book(numbered('dl/g8/book/*'), 's', {'mở đầu': 0, 1: 1, 2: 7, 3: 13, 'r1': 19, 4: 20, 5: 26, 6: 32, 'r2': 38, 7: 40, 8: 46, 9: 53, 'r3': 60, 10: 62, 11: 68, 12: 74, 'r4': 80}, 81)
        for i, u in enumerate((1, 2, 2, 3, 4, 4, 5, 5, 6, 7, 7, 7, 8, 8, 8, 9, 9, 9, 10, 10, 11, 11, 12, 12), 1): T[str(u)].append([f'Từ vựng {sum(x[0].startswith("Từ") for x in T[str(u)]) + 1}', snd(g, one(f'g8/words/{i:02}.mp3'), f'v{i}')])
    if g == 9:
        book(numbered('dl/g9/audio/**/*'), 's', {1: 1, 2: 8, 3: 14, 'r1': 20, 4: 21, 5: 27, 6: 33, 'r2': 39, 7: 41, 8: 47, 9: 53, 'r3': 59, 10: 61, 11: 67, 12: 73, 'r4': 78}, 79)
    for f in gl('extra/*.mp3') + gl('*.mp3'):
        u = unit_of(f); T.setdefault(str(u), []).append(['Thuyết trình mẫu', snd(g, f, f'tt{u}')])

def draw(chunk):
    d = {}
    for f, i, out in chunk:
        if os.path.exists(out): continue
        if f not in d: d[f] = pymupdf.open(f)
        p = d[f][i]; z = 900 / p.rect.width
        if p.rect.width > p.rect.height * 1.15: z = 1100 / p.rect.width
        x = p.get_pixmap(matrix=pymupdf.Matrix(z, z)); im = Image.frombytes('RGB', (x.width, x.height), x.samples)
        im.save(out + '.tmp', 'WEBP', quality=42, method=5); os.replace(out + '.tmp', out)
def cut(j):
    src, out = j
    if os.path.exists(out): return
    r = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-y', '-v', 'error', '-i', src, '-map', '0:a:0', '-map_metadata', '-1', '-ac', '1', '-ar', '22050', '-c:a', 'libmp3lame', '-q:a', '8', '-f', 'mp3', out + '.tmp'], capture_output=True, text=True, errors='ignore')
    if r.returncode: return print('LOI', src, r.stderr[:200])
    os.replace(out + '.tmp', out)

if __name__ == '__main__':
    for g in DOCS:
        for k in 'pa': os.makedirs(f'{A}/g{g}/{k}', exist_ok=True)
    assert len({j[2] for j in jobs}) == len(jobs) and len({s[1] for s in songs}) == len(songs)
    json.dump(M, open(S + '/media.json', 'w', encoding='utf-8'), ensure_ascii=False)
    print(len(jobs), 'trang', len(songs), 'bang')
    jobs.sort(key=lambda j: j[:2]); ch = [jobs[i:i + 25] for i in range(0, len(jobs), 25)]
    with ThreadPoolExecutor(3) as t, ProcessPoolExecutor(4) as p:
        a = t.map(cut, songs); list(p.map(draw, ch)); list(a)
    for g in DOCS: print(g, *(round(sum(os.path.getsize(f) for f in glob.glob(f'{A}/g{g}/{k}/*')) / 1e6, 1) for k in 'pa'), 'MB (trang, tieng)')
