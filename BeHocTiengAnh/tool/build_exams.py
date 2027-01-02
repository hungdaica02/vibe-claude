"""Kho đề và phiếu lớp 3-9: Word, PDF -> assets/book/gN/{exams.json, t/, i/}.

  python tool/build_exams.py <thư mục nguồn> <thư mục project> parse   đọc từng file (có lưu tạm, chạy lại được)
  python tool/build_exams.py <thư mục nguồn> <thư mục project> write   lọc trùng, ghép đáp án, xếp loại, ghi ra

Nguồn: <nguồn>/files.json = [[đường dẫn trên Drive, file trên máy], ...] gồm cả file nghe.
"""
import collections, zlib, glob, hashlib, io, json, os, pickle, re, shutil, sys, unicodedata
from concurrent.futures import ProcessPoolExecutor
S, P, MODE = sys.argv[1:4]
sys.path[:0] = [S + '/lib', P + '/tool']
sys.stdout.reconfigure(encoding='utf-8')
import docx_text, exam as X
TMP = S + '/parsed'; A = P + '/assets/book'
N = lambda s: unicodedata.normalize('NFC', s)
def asc(s): return re.sub(r'[^a-z0-9]+', ' ', ''.join(c for c in unicodedata.normalize('NFD', s.lower().replace('đ', 'd')) if not unicodedata.combining(c))).strip()
FILES = [(N(p), f) for p, f in json.load(open(S + '/files.json', encoding='utf-8'))]
hid = lambda p: hashlib.sha1(p.encode()).hexdigest()[:10]
AUD = ('.mp3', '.wav', '.wma', '.m4a', '.mp4')

VER = hashlib.sha1(open(X.__file__, 'rb').read()).hexdigest()

def pdf_blocks(path):
    import pymupdf
    pymupdf.TOOLS.mupdf_display_errors(False)
    d = pymupdf.open(path); out = []; chars = 0
    for p in d:
        L = []
        for b in p.get_text('dict')['blocks']:
            for l in b.get('lines', []):
                t = ''.join((X.B + s['text'] + X.B if s['flags'] & 16 and s['text'].strip() else s['text']) for s in l['spans'])
                if t.strip(): L.append([round(l['bbox'][1]), l['bbox'][0], l['bbox'][2], t, l['bbox'][3] - l['bbox'][1]])
        L.sort(key=lambda x: (x[0], x[1])); rows = []
        for l in L:
            if rows and abs(rows[-1][0][0] - l[0]) < .5 * l[4]: rows[-1].append(l)
            else: rows.append([l])
        right = max((l[2] for l in L), default=0); prev = None
        for r in rows:
            r.sort(key=lambda x: x[1]); t = r[0][3]
            for a, b in zip(r, r[1:]): t += ('\t' if b[1] - a[2] > 9 else '') + b[3]
            t = t.replace(X.B + X.B, ''); chars += len(t)
            pl = X.plain(t).strip()
            if re.fullmatch(r'\W*(?:page|trang)?\W*\d{1,3}\W*', pl, re.I): continue
            # dòng nối tiếp của đoạn trước
            if out and prev and isinstance(out[-1], str) and prev[0] > right - 45 and not re.match(r'\W*(?:\d{1,3}|[A-E]|[IVX]+)\s*[.):]', pl) and '\t' not in t: out[-1] += ' ' + t
            else: out.append(t)
            prev = (r[-1][2],)
        out.append('')
    return docx_text.tidy(out), len(d), chars

def parse(job):
    path, f = job; o = f'{TMP}/{hid(path)}.pkl'
    if os.path.exists(o):
        r = pickle.load(open(o, 'rb'))
        if r.get('v') == VER: return None
        if 'raw' in r:  # bộ tách câu đổi thì không cần đọc lại file
            r['parts'] = X.build(r['raw']) if r.get('chars', 1) > 350 * r.get('pdf', 0) else []; r['v'] = VER
            pickle.dump(r, open(o + '.t', 'wb')); os.replace(o + '.t', o); return None
    try:
        if f.lower().endswith('.pdf'):
            bl, n, ch = pdf_blocks(f)
            r = {'pdf': n, 'chars': ch, 'parts': X.build(bl) if ch > 350 * n else []}
        else: bl = docx_text.Doc(f).read(); r = {'parts': X.build(bl)}
        r['raw'] = bl; r['v'] = VER
    except Exception as e: return path, repr(e)[:160]
    pickle.dump(r, open(o + '.t', 'wb')); os.replace(o + '.t', o)

UNITS = {3: 20, 4: 20, 5: 20, 6: 12, 7: 12, 8: 12, 9: 12}
def unit(s, g):
    a = asc(s)
    if re.search(r'units? ?\d+ (?:to |den |unit )?\d+|unit \d+ (?:va|and) ', a): return 0
    m = re.findall(r'\b(?:unit|unti|bai|u) ?0?(\d{1,2})\b', a); m = {int(x) for x in m if 1 <= int(x) <= UNITS[g]}
    return m.pop() if len(m) == 1 else 0
def term(s):
    a = ' ' + asc(s) + ' '
    k = None
    m = re.search(r'(?:hoc k[iy]|hk|k[iy]|semester|term|ck|gk|ghk|hoc ki) ?(1|2|ii|i)\b', a) or re.search(r'\b(?:hk|ghk|gk|ck)(1|2|ii|i)\b', a)
    if m: k = 2 if m[1] in ('2', 'ii') else 1
    half = bool(re.search(r'giua|mid term|midterm|\bgk|ghk|giua k', a))
    return k, half

GROUPS = [('unit', 'Phiếu theo bài', 'sunflower'), ('tu', 'Kiểm tra theo bài', 'artist_palette'), ('15', 'Đề 15 phút', 'rocket'), ('gk1', 'Giữa kì 1', 'trophy'), ('ck1', 'Cuối kì 1', 'trophy'), ('gk2', 'Giữa kì 2', 'trophy'), ('ck2', 'Cuối kì 2', 'trophy'),
          ('nghe', 'Luyện nghe', 'headphone'), ('noi', 'Luyện nói', 'microphone'), ('np', 'Ngữ pháp, chuyên đề', 'books'), ('dc', 'Ôn tập, đề cương', 'rainbow'), ('hsg', 'Học sinh giỏi', 'crown'), ('10', 'Ôn thi vào 10', 'crown'), ('khac', 'Bài tập tổng hợp', 'pencil'), ('key', 'Đáp án (bố mẹ xem)', 'books')]
ONE = {'unit': 'Phiếu', 'tu': 'Kiểm tra', '15': 'Đề 15 phút số', 'gk1': 'Giữa kì 1 số', 'ck1': 'Cuối kì 1 số', 'gk2': 'Giữa kì 2 số', 'ck2': 'Cuối kì 2 số', 'nghe': 'Bài nghe', 'noi': 'Bài nói', 'np': 'Chuyên đề', 'dc': 'Ôn tập', 'hsg': 'Đề học sinh giỏi', '10': 'Đề ôn vào 10 số', 'khac': 'Bài tập', 'key': 'Đáp án'}
def kind(path, title, g, head):
    full = asc(path); name = asc(path.split('/')[-1]); t = asc(title); u = unit(title, g) or (unit(path.split('/')[-1], g) or unit('/'.join(path.split('/')[-2:-1]), g) if not re.match(r'(practice )?test|de ', t) else 0)
    test = bool(re.search(r'\btest|\bde\b|kiem tra|exam', t + ' ' + name)) and not re.search('tu vung|ngu phap', name)
    if re.search(r'vao (?:lop )?10', full): return '10', 0
    if re.search(r'hsg|hoc sinh gioi|boi duong|olympic', full) and not u: return 'hsg', 0
    if re.search(r'speaking|luyen noi', full): return 'noi', u
    if re.search(r'15 ?(?:phut|minutes|p\b|_)|15 min', t + ' ' + full): return '15', u
    if re.search(r'luyen nghe|listening practice', full) and not u: return 'nghe', 0
    if u: return ('tu' if test else 'unit'), u
    for s in (title, path.split('/')[-1], *path.split('/')[-2:0:-1], head):
        k, half = term(s)
        if k and (test or re.search(r'\bde\b|kiem tra|test', full)) and not re.search('de cuong|on tap', name + ' ' + t): return ('gk' if half else 'ck') + str(k), 0
    if re.search('de cuong|on tap|revision|review|on he', full + ' ' + t): return 'dc', 0
    if re.search('ngu phap|grammar|chuyen de|ngu am|trong am|tu vung|vocab|word form|wordform|phonetic|chuyen sau', full): return 'np', 0
    return 'khac', 0

def text(body, ul=False):
    o = []
    for b in body:
        if isinstance(b, str): o.append(b)
        elif b[0] == 't': o += [c for r in b[1] for c in r]
        elif b[0] == 'q': o += [b[1], *b[2]]
    return o
qkey = X.qkey

if MODE == 'parse' and __name__ == '__main__':
    os.makedirs(TMP, exist_ok=True)
    J = sorted([j for j in FILES if j[1].lower().endswith(('.docx', '.pdf'))], key=lambda j: -os.path.getsize(j[1]))
    with ProcessPoolExecutor(6) as ex: bad = [r for r in ex.map(parse, J, chunksize=4) if r]
    print(len(J), 'file; loi', len(bad), *bad[:25], sep='\n'); sys.exit()

def label(e):
    s = e['title'] or os.path.splitext(e['path'].split('/')[-1])[0]
    s = re.sub(r'[\[\]_]+', ' ', s); s = re.sub(r'\b(?:BẢN )?(?:GV|HS|key|file word|global success|global|tiếng anh|anh|có key|final|full|copy|new)\b', ' ', s, flags=re.I)
    s = re.sub(r'\(\s*\d*\s*\)|\s{2,}', ' ', s).strip(' -.,:_()'); s = X.plain(s)
    return (s[:1].upper() + (s[1:].lower() if s.isupper() else s[1:]))[:64]

def main():
    # ---------------------------------------------------------------- ghi ra
    src = dict(FILES); E = []; PDFS = []
    for path, f in FILES:
        o = f'{TMP}/{hid(path)}.pkl'
        if not os.path.exists(o) or not path[0].isdigit() or path[0] not in '3456789': continue
        r = pickle.load(open(o, 'rb')); g = int(path[0]); parts = r['parts']
        if 'pdf' in r and not parts: PDFS.append((path, f, r['pdf'])); continue
        merged = []
        for title, body, key in parts:
            nq = sum(isinstance(b, list) and b[0] == 'q' for b in body)
            h = re.sub(r'\D*(\d+).*', r'\1', title) if title else ''; w = asc(title).split(' ')[0] if title else ''
            if nq < 3 and h:  # phần đáp án cuối sách, trùng số với phần đề ở trên
                tw = next((m for m in merged if m['h'] == (w, h) and m['nq'] >= 3), None)
                pairs = len(X.PAIR.findall(X.plain('\n'.join(text(body)))))
                if tw and pairs >= 4:
                    if not tw['key']: tw['key'] = body + key
                    X.keyed(tw['body'], body + key); continue
            merged.append({'path': path, 'f': f, 'g': g, 'title': title, 'body': body, 'key': key, 'nq': nq, 'h': (w, h), 'pdf': 'pdf' in r})
        for n, m in enumerate(merged): m['n'] = n
        E += merged
    print('phần', len(E), 'PDF ảnh', len(PDFS))

    # file đáp án để riêng -> ghép vào đề cùng thư mục
    isk = lambda e: bool(re.search(r'\b(key|dap an|huong dan cham|hdc|answer|tapescript|tape script|transcript|tapescrip|script|noi dung bai nghe)\b', asc(e['path'].split('/')[-1]))) and e['nq'] < 5
    by = collections.defaultdict(list)
    for e in E: by[os.path.dirname(e['path'])].append(e)
    drop = set()
    for d, l in by.items():
        K = [e for e in l if isk(e)]; T = [e for e in l if not isk(e) and not re.search('ma tran|dac ta', asc(e['path'].split('/')[-1]))]
        for k in K:
            nums = set(re.findall(r'\d+', asc(k['path'].split('/')[-1]))); c = T if len(T) == 1 else [t for t in T if nums and nums == set(re.findall(r'\d+', asc(t['path'].split('/')[-1])))]
            if len(c) == 1:
                c[0]['key'] = c[0]['key'] + [''] + k['body'] + k['key'] if c[0]['key'] else k['body'] + k['key']; X.keyed(c[0]['body'], k['body'] + k['key'])
            drop.add(id(k))
    E = [e for e in E if id(e) not in drop]

    # đáp án chung: cùng một câu ở file khác có đáp án thì dùng lại
    votes = collections.defaultdict(collections.Counter)
    for e in E:
        for b in e['body']:
            if isinstance(b, list) and b[0] == 'q' and b[3] >= 0: votes[qkey(b)][b[3]] += 1
    own = sum(sum(v.values()) for v in votes.values()); got = clash = 0
    for e in E:
        for b in e['body']:
            if isinstance(b, list) and b[0] == 'q':
                v = votes.get(qkey(b))
                if not v: continue
                (k, n), t = v.most_common(1)[0], sum(v.values())
                if n / t < .7: clash += b[3] >= 0; b[3] = -1  # các file không thống nhất thì không chấm
                else: got += b[3] < 0; b[3] = k
    print('đáp án có sẵn', own, 'mượn thêm', got, 'bỏ vì mâu thuẫn', clash)

    # lọc trùng
    def shingles(e):
        w = X.norm(' '.join(text(e['body']))).split(); return {zlib.crc32(' '.join(w[i:i + 5]).encode()) for i in range(len(w) - 4)}
    def score(e):
        hide = sum(s.count(X.C) for s in text(e['body'])) / 2; ans = sum(b[3] >= 0 for b in e['body'] if isinstance(b, list) and b[0] == 'q')
        return (-(hide > 3), not e['pdf'], ans, bool(e['key']), -len(e['path']))
    ok = []
    for e in E:
        tx = text(e['body']); n = sum(len(X.plain(t)) for t in tx); al = ' '.join(tx)
        blanks = len(re.findall(r'_{3,}|\.{5,}|…{2,}|\(\s*\)', al)); ex = len(re.findall(r'\b(?:choose|complete|circle|fill|rewrite|reorder|rearrange|match|listen|read the|write|find|put the|underline|answer|look|supply|khoanh|điền|chọn|viết|nối|sắp xếp|đặt câu|dịch|tô màu)\b', al, re.I))
        vi = len(re.findall(r'giáo viên|mục tiêu|tiến trình|hoạt động của|năng lực|phẩm chất', al, re.I))
        if n < 250 or vi > 14 or (e['nq'] < 3 and blanks < 4 and ex < 2): continue
        e['sh'] = shingles(e); ok.append(e)
    ok.sort(key=score, reverse=True)
    idx = collections.defaultdict(list); keep = []
    for e in ok:
        sk = sorted(e['sh'])[:64]; c = collections.Counter(j for h in sk for j in idx[h]); dup = None
        for j, n in c.most_common(6):
            k = keep[j]; inter = len(k['sh'] & e['sh'])
            if k['g'] == e['g'] and inter / max(1, min(len(k['sh']), len(e['sh']))) > .8 and len(e['sh']) < 1.35 * len(k['sh']): dup = k; break
        if dup:
            dup.setdefault('alt', []).append(e['path']); dup['key'] = dup['key'] or e['key']
            continue
        for h in sk: idx[h].append(len(keep))
        keep.append(e)
    print('đủ nội dung', len(ok), 'còn lại sau lọc trùng', len(keep))

    # file nghe cùng thư mục
    aud = collections.defaultdict(list)
    for p, f in FILES:
        if p.lower().endswith(AUD): aud[os.path.dirname(p)].append(p)
    ndoc = collections.Counter(os.path.dirname(p) for p in {e['path'] for e in E})
    def nums(s): return [int(x) for x in re.findall(r'\d+', s)]
    def sounds(e):
        for path in [e['path'], *e.get('alt', [])]:
            d, f = os.path.split(path); stem = asc(os.path.splitext(f)[0])
            here = aud.get(d, []); sub = [a for k, l in aud.items() if k.startswith(d + '/') and '/' not in k[len(d) + 1:] and re.search('audio|nghe|mp3|listen|cd', asc(k[len(d) + 1:])) for a in l]
            if here and ndoc[d] - sum(1 for _ in ()) <= 3 and not e['title'] and len(here) <= 6: return sorted(here)
            pool = here + sub
            same = [a for a in pool if asc(os.path.splitext(a.split('/')[-1])[0]).startswith(stem) and len(stem) > 2]
            if same: return sorted(same)[:6]
            for s in (e['title'], os.path.splitext(f)[0]):
                m = re.search(r'(unit|test|de|practice test|review|bai)(?: thi| so| kiem tra)* ?0?(\d{1,2})\b', asc(s))
                if not m: continue
                w = m[1].split()[-1]; r = [a for a in pool if re.search(r'\b(?:%s|track|u|t)(?: so)? ?0?%s\b' % ({'de': 'de|test', 'test': 'test|de'}.get(w, w), m[2]), asc(a.split('/')[-1]))]
                if r and (k := [a for a in r if not re.search('track', asc(a.split('/')[-1]))] or []): return sorted(k)[:6]
        return []
    need = {}
    for e in keep:
        e['snd'] = sounds(e)
        for a in e['snd']: need[a] = src[a]
    json.dump([[a, f] for a, f in need.items()], open(S + '/need_audio.json', 'w', encoding='utf-8'), ensure_ascii=False)

    # xếp loại, đặt tên
    for e in keep:
        head = ' '.join(X.plain(t) for t in text(e['body'])[:12])[:400]; e['kind'], e['u'] = kind(e['path'], e['title'], e['g'], head)
    if MODE == 'stat':
        for g in range(3, 10):
            l = [e for e in keep if e['g'] == g]; c = collections.Counter(e['kind'] for e in l)
            q = sum(e['nq'] for e in l); a = sum(b[3] >= 0 for e in l for b in e['body'] if isinstance(b, list) and b[0] == 'q')
            print(g, len(l), 'phần', q, 'câu', a, 'có đáp án; nghe', sum(bool(e['snd']) for e in l), dict(c))
        print('file nghe cần', len(need)); 
        for e in keep[::max(1, len(keep) // 60)]: print(e['g'], e['kind'], e['u'], '|', label(e), '|', e['path'][:110], '|', e['nq'], len(e['snd']))
        print('PDF ảnh', sum(n for *_, n in PDFS), 'trang'); [print('  ', p[:130], n) for p, _, n in PDFS]
        sys.exit()
    emit(keep, PDFS, src)

def emit(keep, PDFS, src):
    import subprocess, zipfile
    from concurrent.futures import ThreadPoolExecutor
    sys.path.insert(0, S + '/lib')
    import imageio_ffmpeg, pymupdf
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    for g in range(3, 10):
        for k in 'ti': shutil.rmtree(f'{A}/g{g}/{k}', ignore_errors=True); os.makedirs(f'{A}/g{g}/{k}')
        for k in 'ap':
            os.makedirs(f'{A}/g{g}/{k}', exist_ok=True)
            for f in glob.glob(f'{A}/g{g}/{k}/x*'): os.remove(f)  # file của lần chạy trước, tên bắt đầu bằng x
    # ---- file nghe: 24 kbps một kênh, đủ rõ cho giọng đọc; file giống hệt nhau chỉ giữ một bản
    SND = S + '/snd'; os.makedirs(SND, exist_ok=True)
    def sound(a):
        f = src[a]
        if f.startswith('drive:'): f = f'{S}/more_audio/{f[6:]}{os.path.splitext(a)[1].lower()}'
        if not os.path.exists(f): return a, None
        h = hashlib.sha1(open(f, 'rb').read()).hexdigest()[:10]; o = f'{SND}/{h}.mp3'; t = f'{SND}/{hid(a)}.tmp'
        if not os.path.exists(o):
            r = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-y', '-v', 'error', '-i', f, '-map', '0:a:0', '-map_metadata', '-1', '-ac', '1', '-ar', '22050', '-c:a', 'libmp3lame', '-b:a', '24k', '-f', 'mp3', t], capture_output=True, text=True, errors='ignore')
            if r.returncode: print('LOI nghe', a[-80:], r.stderr[:90]); return a, None
            os.replace(t, o)
        return a, h
    with ThreadPoolExecutor(6) as ex: H = dict(ex.map(sound, sorted({a for e in keep for a in e['snd']})))
    print('nghe', len(H), 'thiếu', [a for a, h in H.items() if not h][:20])
    # ---- hình trong đề
    refs = lambda e: {b[1] for b in e['body'] + e['key'] if isinstance(b, list) and b[0] == 'i'} | {r for t in text(e['body'] + e['key']) for r in re.findall('\x06([^\x06]+)\x06', t)}
    want, pic, count = collections.defaultdict(set), {}, collections.Counter()
    for e in keep:
        if not e['pdf'] and (w := refs(e)): want[e['f']] |= w
    os.makedirs(S + '/imgc', exist_ok=True)
    with ProcessPoolExecutor(6) as ex:
        for f, d in ex.map(shrink, want.items(), chunksize=4):
            for k, v in d.items(): pic[f, k] = v
    image = lambda e, r: pic.get((e['f'], r))
    for e in keep:  # lần một: đếm để bỏ logo lặp ở nhiều đề
        for h in {p[0] for r in refs(e) for p in [image(e, r)] if p}: count[h, e['g']] += 1
    limit = 1 + max(12, 0)
    def fix(e, bl):
        def put(r):
            p = image(e, r)
            if not p or count[p[0], e['g']] > limit: return None
            o = f"{A}/g{e['g']}/i/{p[0]}.webp"
            if not os.path.exists(o): open(o, 'wb').write(p[1])
            return p[0]
        tx = lambda s: re.sub('\x06([^\x06]*)\x06', lambda m: f'\x06{put(m[1])}\x06' if put(m[1]) else '', s)
        out = []
        for b in bl:
            if isinstance(b, str): out.append(tx(b))
            elif b[0] == 'i':
                n = put(b[1])
                if n: out.append(['i', n])
            elif b[0] == 't':
                rows = [[tx(c).strip() for c in r] for r in b[1]]; n = max(len(r) for r in rows)
                use = [c for c in range(n) if any(c < len(r) and r[c] for r in rows)]  # bỏ cột, hàng trống hoàn toàn
                rows = [r for r in ([r[c] if c < len(r) else '' for c in use] for r in rows) if any(r)]
                if rows: out.append(['t', rows])
            else: out.append(['q', tx(b[1]), [tx(o) for o in b[2]], b[3]])
        return docx_text.tidy(out)
    # ---- xếp nhóm, đặt tên, ghi
    order = {k: i for i, (k, *_) in enumerate(GROUPS)}; total = collections.Counter()
    first = {}
    for i, e in enumerate(E_ORDER(keep)): first[id(e)] = i
    for g in range(3, 10):
        groups = collections.defaultdict(list); seen = set()
        for e in sorted((e for e in keep if e['g'] == g), key=lambda e: (order[e['kind']], e['u'], first[id(e)])):
            body = fix(e, e['body']); key = fix(e, parse_key(e['key']))
            i = hashlib.sha1((e['path'] + '|' + e['title'] + str(e.get('n', 0))).encode()).hexdigest()[:7]
            while i in seen: i = hashlib.sha1(i.encode()).hexdigest()[:7]
            seen.add(i); q = [b for b in body if isinstance(b, list) and b[0] == 'q']; a = sum(b[3] >= 0 for b in q)
            json.dump({'b': body, **({'k': key} if key else {})}, open(f'{A}/g{g}/t/{i}.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
            tr = []
            for s in e['snd']:
                h = H.get(s)
                if not h or h in [x[1][1:] for x in tr]: continue
                o = f'{A}/g{g}/a/x{h}.mp3'
                if not os.path.exists(o): shutil.copy(f'{SND}/{h}.mp3', o)
                tr.append([f'Bài nghe {len(tr) + 1}', 'x' + h])
            if len(tr) == 1: tr[0][0] = 'Bài nghe'
            no = sum(x['unit'] == e['u'] for x in groups[e['kind']]) + 1; nt = label(e)
            if not tr and re.search(r'\blisten', ' '.join(X.plain(t) for t in text(body)), re.I): nt += ' · phần nghe chưa có file'
            groups[e['kind']].append({'id': i, 'title': (f"Bài {e['u']} · {ONE[e['kind']]} {no}" if e['u'] else f"{ONE[e['kind']]} {no}"), 'note': nt, 'unit': e['u'], 'q': len(q), 'a': a, 'tracks': tr})
            total['q', g] += len(q); total['a', g] += a; total['n', g] += 1; total['s', g] += bool(tr)
        # phiếu dạng trang ảnh
        for path, f, n in PDFS:
            if int(path[0]) != g or not picked(path): continue
            d = pymupdf.open(f); u = unit(path.split('/')[-1], g); step = 24; ky = iskey(path); nm = label({'title': next((d for d in path.split('/')[-2:0:-1] if len(asc(d)) > 12 and 'FILE RIENG' not in d), '') if ky else '', 'path': path})
            keep_p = [j for j in range(n) if g <= 5 or j not in BLANK.get(f, ())]; n = len(keep_p)  # bỏ trang trắng; lớp 3-5 giữ nguyên vì bé có thể đã vẽ lên
            for k, a in enumerate(range(0, n, step)):
                b = min(n, a + step); i = 'x' + hashlib.sha1((path + str(a)).encode()).hexdigest()[:7]
                for j in range(a, b): PAGES.append((f, keep_p[j], f'{A}/g{g}/p/{i}_{j - a}.webp'))
                kd = 'key' if ky else 'unit' if u else kind(path, '', g, '')[0]; no = sum(x['unit'] == u for x in groups[kd]) + 1
                groups[kd].append({'id': i, 'title': (f'Bài {u} · {ONE[kd]} {no}' if u else f'{ONE[kd]} {no}'), 'note': nm + (f' · trang {a + 1}-{b}' if n > step else ''), 'unit': u, 'p': b - a, 'tracks': []})
                total['p', g] += b - a
        for v in groups.values(): v.sort(key=lambda x: x['unit'])
        json.dump([{'title': t, 'art': art, 'exams': groups[k]} for k, t, art in GROUPS if groups[k]], open(f'{A}/g{g}/exams.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
        sz = lambda k: round(sum(os.path.getsize(f) for f in glob.glob(f'{A}/g{g}/{k}')) / 1e6, 1)
        print(f"lớp {g}: {total['n', g]} đề/phiếu, {total['q', g]} câu, {total['a', g]} có đáp án, {total['s', g]} có bài nghe, {total['p', g]} trang ảnh | MB chữ {sz('t/*')} hình {sz('i/*')} nghe {sz('a/x*')}")
    json.dump(PAGES, open(S + '/pages.json', 'w'))

def shrink(job):
    """Thu nhỏ các hình được dùng của một file Word; trả về {tên: (mã, dữ liệu webp) hoặc None}."""
    import zipfile
    from PIL import Image
    f, names = job; o = f'{S}/imgc/{hid(f)}.pkl'; d = pickle.load(open(o, 'rb')) if os.path.exists(o) else {}
    todo = [n for n in names if n not in d]
    if not todo: return f, d
    z = zipfile.ZipFile(f)
    for n in todo:
        d[n] = None
        try: im = Image.open(io.BytesIO(z.read(n if n.startswith('word/') else 'word/' + n))); im.load()
        except Exception: continue
        if min(im.size) < 28 or im.width > 14 * im.height: continue
        if im.mode in ('RGBA', 'LA', 'P', 'PA'):
            im = im.convert('RGBA'); bg = Image.new('RGB', im.size, 'white'); bg.paste(im, mask=im.getchannel('A')); im = bg
        im = im.convert('RGB'); big = im.width > 700 and im.height > 420
        im.thumbnail((760, 1000) if big else (300, 300), Image.LANCZOS)
        if all(b - a < 6 for a, b in im.resize((8, 8)).getextrema()): continue  # ô trống
        b = io.BytesIO(); im.save(b, 'WEBP', quality=45 if big else 50, method=4); b = b.getvalue(); d[n] = (hashlib.sha1(b).hexdigest()[:11], b)
    pickle.dump(d, open(o + '.t', 'wb')); os.replace(o + '.t', o); return f, d

PAGES = []
def E_ORDER(keep): return sorted(keep, key=lambda e: (e['path'].count('/') > 99, e['path'].rsplit('/', 1)[0], [int(x) if x.isdigit() else x for x in re.split(r'(\d+)', e['path'])] and e['path'], e.get('n', 0)))
def parse_key(k): return k
SKIP_PDF = re.compile(r'student book|sgk tieng anh 9|mind ?map|reading compreh|luyen chuyen sau|ngu phap tu vung|the tu |key|dap an|bai tap tu vung global 4|de hkii global success|tieng anh \d global success')
# twin.json: mức giống nhau giữa PDF ảnh và file Word giống nhất (nhận dạng chữ 8 trang mẫu). Từ .33 là cùng một cuốn, đã có dạng chữ.
TWIN = {p: (s, h) for s, _, _, p, _, h in json.load(open(S + '/twin.json', encoding='utf-8'))} if os.path.exists(S + '/twin.json') else {}
BOOK = re.compile(r'sach giao vien|sgk|sach bai tap|\bsbt\b|mind ?map|student book|^tieng anh \d global success pdf$')
KEY = re.compile(r'\bkeys?\d*\b|dap an|\bda pdf$|\bd a pdf$')
iskey = lambda path: bool(KEY.search(asc(path.split('/')[-1])))
once = set()
BLANK = json.load(open(S + '/blank.json')) if os.path.exists(S + '/blank.json') else {}  # {file: [trang trắng]}
def picked(path):
    s, h = TWIN.get(path, (1, ''))
    if int(path[0]) <= 5 and not iskey(path): return not SKIP_PDF.search(asc(path))
    if s >= .33 or h in once or (BOOK.search(asc(path.split("/")[-1])) and not iskey(path)) or 'sach bai tap gs9' in asc(path): return False
    once.add(h); return True

def draw(ch):
    import pymupdf
    from PIL import Image
    pymupdf.TOOLS.mupdf_display_errors(False); d = {}
    for f, i, o in ch:
        if os.path.exists(o): continue
        if f not in d: d = {f: pymupdf.open(f)}
        p = d[f][i]; z = 820 / p.rect.width; x = p.get_pixmap(matrix=pymupdf.Matrix(z, z)); im = Image.frombytes('RGB', (x.width, x.height), x.samples) if x.n == 3 else Image.open(io.BytesIO(x.tobytes('png'))).convert('RGB')
        im.save(o + '.t', 'WEBP', quality=34, method=5); os.replace(o + '.t', o)

if __name__ == '__main__':
    if MODE == 'pages':
        J = json.load(open(S + '/pages.json')); ch = [J[i:i + 20] for i in range(0, len(J), 20)]
        with ProcessPoolExecutor(6) as ex: list(ex.map(draw, ch))
        print(len(J), 'trang', round(sum(os.path.getsize(o) for *_, o in J) / 1e6, 1), 'MB')
    else: main()
