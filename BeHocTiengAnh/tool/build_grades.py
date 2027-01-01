"""Gộp nội dung tự soạn (tool/content) với từ vựng trong tài liệu thành assets/book/gN/data.json.

  python tool/build_grades.py <thư mục nguồn> <thư mục project>     (chạy build_media.py trước)
"""
import glob, io, json, os, re, sys, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
S, P = sys.argv[1], sys.argv[2]
sys.path.insert(0, S + '/lib')
import docx, pymupdf
from PIL import Image
sys.stdout.reconfigure(encoding='utf-8')
A = P + '/assets'; C = P + '/tool/content'
D = lambda f: f'{S}/dl/{f}'

# ---------- nội dung tự soạn
def parse(g):
    U = []
    for l in open(f'{C}/g{g}.txt', encoding='utf-8'):
        l = l.strip()
        if not l: continue
        t, x = l[0], l[1:].strip()
        if t == '#':
            p = [v.strip() for v in x.split('|')]
            U.append({'no': int(p[0]), 'title': p[1] if len(p) > 1 else '', 'vi': p[2] if len(p) > 1 else '', 'art': p[-1], 'letter': p[3] if len(p) == 5 else '', 'words': [], 'sents': [], 'qs': [], 'reads': []})
        elif t == 'w': U[-1]['words'] += [[a.strip(), '', b.strip()] for a, b in (v.split('=') for v in x.split(';'))]
        elif t == 's': U[-1]['sents'].append([v.strip() for v in x.split(' = ')])
        elif t == 'q': U[-1]['qs'].append([v.strip() for v in x.split('|')])
        elif t == 'r': U[-1]['reads'].append({'text': x, 'qs': []})
        elif t == 'a': U[-1]['reads'][-1]['qs'].append([v.strip() for v in x.split('|')])
        else: raise SystemExit(f'g{g}: {l}')
    return U
G = {g: parse(g) for g in range(1, 10)}
for l in open(C + '/extra_read.txt', encoding='utf-8'):
    if not l.strip(): continue
    h, *qs = l.strip().split(' | '); m = re.match(r'(\d) (\d+) (.+)', h)
    G[int(m[1])][int(m[2]) - 1]['reads'].append({'text': m[3], 'qs': [[v.strip() for v in q.split(' ; ')] for q in qs]})

# ---------- từ vựng trong tài liệu
NUM = {}
def clean(s): return ' '.join(str(s).replace('\u200b', '').split()).strip(' .:;,-–')
def add(g, u, en, ipa, vi):
    en, vi = clean(en).strip('= '), clean(vi); ipa = re.sub(r'\(\w+ form\) ', '', clean(ipa)).split(', ')[0].replace('’', 'ˈ').replace('‘', 'ˈ').replace("'", 'ˈ').strip('/[] ')
    en = re.sub(r'\s*\((?:n|v|adj|adv|pro|prep|conj|idiom|phr|phr v|np|vp|n phr|v phr|[a-z]{1,4}\.?(?:[,/ ]+[a-z]{1,4}\.?)*)\)\s*$', '', en)
    if not en or not vi or not re.search('[a-zA-Z]', en): return False
    L = G[g][u - 1]['words']
    for w in L:
        if w[0].lower() == en.lower():
            if not w[1]: w[1] = ipa
            return False
    if not re.match(r"(I|Viet|Asia|Africa|Europe|Mars|Earth|[A-Z]{2})", en) and en[0].isupper() and en[1:2].islower() and NUM.get((g, 'cap')): en = en[0].lower() + en[1:]
    L.append([en, ipa, vi]); return True
for k, f in ((0, 'WORD LIST TA5T1'), (10, 'WORD LIST TA5T2')):
    for i, t in enumerate(docx.Document(D(f'g5/extra/{f}.docx')).tables):
        for r in t.rows[1:]: add(5, k + i + 1, *[c.text for c in r.cells][:3])
last = 1
for t in docx.Document(D('g5/TỪ VỰNG VÀ NGỮ PHÁP TA5 GS.docx')).tables:
    if len(t.columns) != 5 or 'English' not in t.rows[0].cells[1].text: continue
    R = [[c.text for c in r.cells] for r in t.rows[1:]]; E = {clean(r[1]).lower() for r in R}
    score = {u: len(E & {w[0].lower() for w in G[5][u - 1]['words']}) for u in range(1, 21)}
    u = max(score, key=lambda k: (score[k], -abs(k - last - 1))); last = u if score[u] else last + 1
    n = sum(add(5, last, r[1], r[3], r[4]) for r in R); print('L5 bảng ngữ pháp -> bài', last, 'trùng', score[u], 'thêm', n)
voc = json.load(open(S + '/voc.json', encoding='utf-8'))
NUM[(8, 'cap')] = True
for g in (6, 8, 9):
    for u, L in voc[str(g)].items():
        for w in L: add(g, int(u), w[0], w[1], w[2])
for f in glob.glob(D('g8/hk2/UNIT*.docx')):
    u = int(re.search(r'UNIT (\d+)', f)[1])
    for r in docx.Document(f).tables[0].rows:
        c = [x.text.strip() for x in r.cells]
        if c[1].lower().startswith('word'): continue
        e, i, v = ([y.strip() for y in x.split('\n') if y.strip()] for x in (c[1], c[3], c[4]))
        if len(e) != len(i) and len(c[1].split()) == len(i): e = c[1].split()
        if len(e) == len(i) == len(v): [add(8, u, *x) for x in zip(e, i, v)]
        else: add(8, u, ' / '.join(e), ' / '.join(x.strip('/ ') for x in i), ', '.join(v))
for u, L in voc['8w'].items():
    for en, vi, ipa in L: add(8, int(u), en, ipa, vi)
T7 = [p.get_text() for p in pymupdf.open(D('g7/LUYỆN VIẾT TỪ VỰNG TIẾNG ANH 7 GLOBAL SUCCESS.pdf'))]
for i, t in enumerate(T7):  # trang từ vựng không ghi số bài thì theo trang luyện viết kế tiếp
    u = next(int(m[1]) for x in T7[i:] + T7[::-1] for m in [re.search(r'english 7 unit (\d+)', x, re.I)] if m)
    L = [x.strip() for x in t.split('\n') if x.strip() and not re.search(r'Global kids|^TỪ VỰNG|^PHIÊN|^Ý NGHĨA|^english 7|https', x.strip(), re.I)]
    ix = [k for k, x in enumerate(L) if re.match(r'/.*', x) and k]
    for a, k in enumerate(ix):
        e = k
        while not L[e].endswith('/') and e < k + 2 and e + 1 < len(L): e += 1
        nx = ix[a + 1] - 1 if a + 1 < len(ix) else len(L)
        en = L[k - 1]
        if en.startswith('('): en = (L[k - 2] if k > 1 else '') + ' ' + en
        add(7, u, en, ' '.join(L[k:e + 1]), ' '.join(L[e + 1:nx]))

# ---------- phiên âm cho lớp 2-4, lấy từ danh sách các lớp trên
IPA = {}
for g in range(9, 4, -1):
    for x in G[g]:
        for w in x['words']:
            if w[1]: IPA[w[0].lower()] = w[1]
for m in re.finditer(r"Word\('([^']+)', '/([^']+)/'", open(P + '/lib/data.dart', encoding='utf-8').read()): IPA[m[1].lower()] = m[2]
for l in open(C + '/ipa.txt', encoding='utf-8') if os.path.exists(C + '/ipa.txt') else []:
    if '=' in l: a, b = l.split('='); IPA[a.strip().lower()] = b.strip()
miss = {}
for g in range(2, 10):
    for x in G[g]:
        for w in x['words']:
            if not w[1]: w[1] = IPA.get(w[0].lower(), '')
            if not w[1]: miss.setdefault(g, []).append(w[0])
print('thiếu phiên âm', {g: len(v) for g, v in miss.items()}); print('L2', miss.get(2)); print('L3', miss.get(3)); print('L4', miss.get(4))

# ---------- hình: lớp 2 cắt từ sơ đồ từ vựng, còn lại dùng hình 3D Fluent Emoji (MIT)
W2 = 'pasta,pizza,popcorn,papaya/kite,koala,bike,kitten/sail,sea,sand,saw/rainbow,river,rain,road/question,queen,square,quiz/box,fox,ax,ox/juice,jelly,jacket,jam/village,van,violin,volleyball/yogurt,yams,yellow beans,yo-yos/zip,zoo,zebu,zebra/hiking,driving,riding,sliding/baby,grapes,table,cake/fifteen,eleven,fourteen,thirteen/brother,sister,father,grandmother/sharks,shirts,shorts,shoes/turtle,tent,blanket,teapot'
# khung hình trên trang sơ đồ, theo trang rộng 567
BOX = [((74, 39, 150, 92), (408, 41, 496, 91), (72, 192, 171, 237), (400, 204, 504, 249)),
       ((76, 20, 180, 92), (392, 8, 478, 90), (90, 180, 186, 265), (382, 180, 454, 260)),
       ((108, 4, 184, 84), (374, 12, 460, 100), (60, 192, 198, 246), (370, 214, 466, 260)),
       ((84, 8, 196, 72), (446, 14, 534, 104), (66, 176, 160, 266), (444, 210, 532, 300)),
       ((84, 10, 142, 92), (445, 8, 522, 126), (70, 182, 158, 270), (440, 200, 522, 286)),
       ((78, 4, 182, 101), (415, 8, 520, 124), (74, 184, 184, 274), (412, 194, 520, 298)),
       ((118, 12, 194, 118), (366, 20, 492, 92), (78, 170, 158, 268), (388, 184, 474, 286)),
       ((66, 24, 210, 104), (370, 40, 488, 106), (96, 162, 164, 268), (362, 194, 448, 282)),
       ((86, 6, 184, 108), (376, 14, 492, 98), (58, 186, 186, 268), (362, 206, 512, 282)),
       ((100, 16, 198, 110), (374, 6, 476, 102), (90, 180, 184, 274), (376, 190, 450, 282)),
       ((84, 2, 182, 100), (380, 10, 500, 102), (92, 164, 176, 266), (380, 186, 476, 272)),
       ((100, 4, 184, 104), (366, 8, 470, 102), (68, 174, 184, 270), (374, 186, 470, 282)),
       ((86, 24, 180, 108), (372, 12, 458, 104), (84, 176, 184, 266), (362, 184, 456, 272)),
       ((60, 4, 200, 104), (368, 4, 518, 104), (64, 164, 198, 270), (380, 164, 432, 272)),
       ((62, 30, 196, 112), (370, 14, 486, 102), (78, 170, 196, 270), (370, 186, 476, 270)),
       ((82, 14, 196, 110), (360, 10, 496, 102), (82, 184, 192, 272), (360, 184, 484, 272))]
have = {}
paths = {}
for x in json.load(open(S + '/emoji_tree.json', encoding='utf-8'))['tree']:
    p = x['path']
    if p.endswith('.png') and '/3D/' in p and ('/Default/' in p or p.count('/') == 3): paths[p.split('/')[1].lower()] = p
ALIAS = dict((l.strip().split('=')[0].lower(), l.strip().split('=')[1]) for l in open(C + '/emoji.txt', encoding='utf-8') if '=' in l) if os.path.exists(C + '/emoji.txt') else {}
SKIP = set(open(C + '/emoji_skip.txt', encoding='utf-8').read().split(';')) if os.path.exists(C + '/emoji_skip.txt') else set()
def emoji(w):
    w = w.lower()
    if w in ALIAS:
        if ALIAS[w] not in paths: print('KHONG CO EMOJI', ALIAS[w]); return None
        return ALIAS[w]
    if w in SKIP: return None
    for c in (w, w[:-1] if w.endswith('s') else w, w[:-2] if w.endswith('es') else w):
        if c in paths: return c
need = {}
used = {}
for g in range(2, 10):
    for x in G[g]:
        for w in x['words']:
            e = emoji(w[0])
            if g == 2 and w[0].lower() in W2.replace('/', ',').split(','): w.append('book/g2/w/' + w[0].lower().replace(' ', '_').replace('-', '_') + '.webp')
            elif e:
                n = re.sub(r'[^a-z0-9]+', '_', e).strip('_'); w.append('art/w_' + n + '.webp'); need[n] = paths[e]; used.setdefault(e, set()).add(w[0].lower())
print('hình emoji', len(used), '; '.join(f'{k}<{",".join(v)}' for k, v in sorted(used.items())))
def grab(path, out, size, kind):
    if os.path.exists(out): return
    b = urllib.request.urlopen('https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/' + urllib.parse.quote(path), timeout=30).read()
    im = Image.open(io.BytesIO(b)).convert('RGBA')
    im.resize((size, size), Image.LANCZOS).save(out, kind, **({'quality': 82} if kind == 'WEBP' else {}))
todo = [(p, f'{A}/art/w_{n}.webp', 200, 'WEBP') for n, p in need.items()]
ARTNAME = {'traffic_light': 'vertical traffic light', 'spiral_shell': 'spiral shell', 't_shirt': 't-shirt', 'globe_showing_asia_australia': 'globe showing asia-australia'}
for g in range(2, 10):
    for x in G[g]:
        if not os.path.exists(f"{A}/art/{x['art']}.png"): todo.append((paths[ARTNAME.get(x['art'], x['art'].replace('_', ' '))], f"{A}/art/{x['art']}.png", 256, 'PNG'))
with ThreadPoolExecutor(12) as t: list(t.map(lambda a: grab(*a), todo))
os.makedirs(A + '/book/g2/w', exist_ok=True)
mm = pymupdf.open(glob.glob(D('g2/mindmap*.pdf'))[0])
for i, row in enumerate(W2.split('/')):
    x = mm[i * 2].get_pixmap(dpi=130); im = Image.frombytes('RGB', (x.width, x.height), x.samples); w, h = im.size
    for n, b in zip(row.split(','), BOX[i]):
        c = im.crop([int(v * w / 567) for v in b]).convert('RGB')
        light = c.convert('L').point(lambda v: 255 if v > 228 else 0)
        if n not in ('sea', 'river', 'rain', 'road'): c.paste((255, 255, 255), mask=light)  # xoá kẻ ngang của giấy
        m = int(max(c.size) * 1.08); sq = Image.new('RGB', (m, m), 'white'); sq.paste(c, ((m - c.width) // 2, (m - c.height) // 2))
        sq.resize((420, 420), Image.LANCZOS).save(f"{A}/book/g2/w/{n.replace(' ', '_').replace('-', '_')}.webp", 'WEBP', quality=82)

# ---------- kiểm tra và ghi
M = json.load(open(S + '/media.json', encoding='utf-8'))
for g in range(1, 10):
    for x in G[g]:
        for q in x['qs'] + [q for r in x['reads'] for q in r['qs']]:
            assert len(q) >= 3 and len(set(q[1:])) == len(q) - 1 and all(q), (g, x['no'], q)
        assert x['reads'] and x['qs'] and x['sents'], (g, x['no'])
    out = {'units': G[g], **({} if g == 1 else M[str(g)])}
    os.makedirs(f'{A}/book/g{g}', exist_ok=True)
    json.dump(out, open(f'{A}/book/g{g}/data.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    print('LỚP', g, 'bài', len(G[g]), 'từ', [len(x['words']) for x in G[g]], 'câu hỏi', sum(len(x['qs']) for x in G[g]), 'đoạn đọc', sum(len(x['reads']) for x in G[g]))
