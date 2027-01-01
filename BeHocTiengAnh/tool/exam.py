"""Biến các khối đọc từ Word thành đề có câu trắc nghiệm bấm được, đáp án tách riêng.

Khối ra: chuỗi | ['t', hàng] | ['i', hình] | ['q', câu dẫn, [phương án], đáp án hoặc -1]
Dấu \\x05 còn lại trong chuỗi = đáp án in sẵn, app che lại, chạm mới hiện.
"""
import re, unicodedata
B, U, I, C = '\x02\x03\x04\x05'
ST = re.compile('[\x02-\x05]')
plain = lambda s: ST.sub('', s)
OPT = re.compile(r'(?:(?<=^)|(?<=[\s\x02-\x05.…_]))(?P<m>[\x02-\x05]*)(?P<l>[A-Ea-e])(?P<e>[\x02-\x05]*\s?[.)/])(?![A-Za-z]\.)')
NUMB = re.compile(r'^[\s\x02-\x05]*(?:(?:Question|Câu|Q)\s*)?(\d{1,3})[\x02-\x05]*\s*[.):/]?', re.I)
ADS = re.compile(r'(?:\+?84|0)\d{2,3}[ .]?\d{3}[ .]?\d{3}|facebook|zalo|www\.|https?:|global kids|\.com\b|@|thuvienhoclieu|vndoc|bản quyền|liên hệ|mua tài liệu|file word', re.I)
KEY = re.compile(r'^\W*(?:(?:hướng dẫn chấm|đáp án|answers?\b(?: keys?)?|keys?\b|the keys?\b|suggested answers?|lời giải|tape ?scripts?|audio ?scripts?|listening scripts?|transcripts?|scripts?\b|biểu điểm)(?!\s*[a-z]+\s*(?:the|questions|following)))', re.I)
HEAD = re.compile(r'^\W*(?:(?:practice|progress|mini|unit|end-of-term|mid-term|semester|sample)\s+)?(?:unit|test(?: yourself)?|đề(?: số| thi số| kiểm tra số)?|review|bài kiểm tra(?: số)?|chuyên đề|week|tuần|topic)\s*(?:số|no\.?)?\s*[:.]?\s*\d{1,2}\b', re.I)
MATRIX = re.compile(r'nhận biết|thông hiểu|vận dụng|ma trận|đặc tả|chuẩn kiến thức|mức độ', re.I)

def bal(s):
    """Cân dấu bật/tắt trong một mẩu chữ cắt ra từ dòng."""
    for c in (B, U, I, C):
        if s.count(c) % 2: s = s + c if s.rfind(c) < len(s) - 1 and s.strip()[-1:] != c else s[::-1].replace(c, '', 1)[::-1]
    return s.strip()
def styles(s, pos):
    """Các kiểu đang bật tại vị trí pos."""
    return {c for c in (B, U, I, C) if s[:pos].count(c) % 2}

def options(s):
    """Tách 'câu dẫn A. x B. y C. z' -> (câu dẫn, [phương án], [kiểu chữ cái]) hoặc None."""
    ms = list(OPT.finditer(s)); best = None
    for a, m in enumerate(ms):
        if m['l'] not in 'Aa': continue
        seq = [m]; up = m['l'] == 'A'
        for n in ms[a + 1:]:
            if n['l'] == chr(ord(seq[-1]['l']) + 1): seq.append(n)
        if len(seq) >= 2 and (up or len(seq) >= 3) and (best is None or len(seq) > len(best)): best = seq
    for a, m in enumerate(ms):  # xếp hai cột: A C / B D
        for k in (4, 3):
            w = ms[a:a + k]
            if m['l'] == 'A' and len(w) == k and sorted(x['l'] for x in w) == list('ABCD'[:k]) and (not best or len(best) < k): best = w
    if not best: return None
    out, st = [], []
    for m, n in zip(best, best[1:] + [None]):
        st.append(styles(s, m.start('l')))
        on = ''.join(styles(s, m.end()))
        out.append(bal(re.sub(r'^([\x02-\x05]*)\s+', r'\1', on + s[m.end():n.start() if n else len(s)])))
    z = sorted(range(len(best)), key=lambda i: best[i]['l'])
    return bal(s[:best[0].start()]), [out[i] for i in z], [st[i] for i in z]

def norm(s): return re.sub(r'\W+', ' ', unicodedata.normalize('NFC', plain(s)).lower()).strip()

TWO = re.compile(r'(?:\t+| {2,})(?=[\x02-\x05]*\d{1,3}[\x02-\x05]*\s?[.:)]\s*[\x02-\x05]*A[\x02-\x05]*\s?[.)])')
TWO = re.compile(r'(?:^|\t+| {2,})(?=[\x02-\x05]*\d{1,3}[\x02-\x05]*\s?[.:)]?\s*[\x02-\x05]*A[\x02-\x05]*\s?[.)])')
ANS = re.compile(r'^\W*(?:đáp án(?: đúng)?(?: là)?|answers?|key|chọn(?: đáp án)?|=>|→)\W*(?:chọn|đáp án)?\W*([A-E])(?![a-zA-Z])', re.I)

def parse(bl):
    """Khối thô -> khối có câu hỏi. Mỗi câu kèm kiểu chữ cái để dò đáp án."""
    flat = []
    for b in bl:
        if isinstance(b, list) and b[0] == 't':
            rows = b[1]
            tx = ' '.join(c for r in rows for c in r)
            if len(MATRIX.findall(tx)) >= 3: continue
            # bảng chỉ để canh cột phương án
            one = [r for r in rows if any(c.strip() for c in r)]
            j = ['\t'.join(c.replace('\n', '\t') for c in r if c.strip()) for r in one]
            if one and '\x06' not in tx and sum(options(x) is not None for x in j) >= .8 * len(one): flat += j; continue
            if one and '\x06' not in tx and all(len(r) >= 2 and re.fullmatch(r'\W*[A-E]\W*.*', plain(r[0]) or '-') and len(plain(x)) < 90 for r in one for x in [r[0]]) and re.match(r'\W*A\W', plain(j[0])) and len(one) in (3, 4): flat += j; continue
        if isinstance(b, str) and len(TWO.findall(b)) > 1: flat += [x for x in TWO.split(b) if x.strip()]; continue
        flat.append(b)
    out = []; i = 0; why = []
    while i < len(flat):
        b = flat[i]
        if not isinstance(b, str): out.append(b); i += 1; continue
        if ADS.search(plain(b)) and len(plain(b)) < 220: i += 1; continue
        if out and isinstance(out[-1], list) and out[-1][0] == 'q' or out and out[-1] == '' and len(out) > 1 and isinstance(out[-2], list) and out[-2][0] == 'q':
            q = out[-1] if out[-1] != '' else out[-2]; j = i; seen = []; hit = None
            while j < len(flat) and j < i + 9 and isinstance(flat[j], str) and options(flat[j]) is None and not (NUMB.match(plain(flat[j])) and re.match(r'\W*(?:question|câu)?\W*\d', plain(flat[j]), re.I)):
                m = ANS.match(plain(flat[j])); seen.append(flat[j]); j += 1
                if m:
                    hit = ord(m[1]) - 65
                    break
            if hit is not None and hit < len(q[2]):
                while j < len(flat) and isinstance(flat[j], str) and re.match(r'\W*(?:giải thích|dịch|lời giải|tạm dịch|explanation)', plain(flat[j]), re.I): seen.append(flat[j]); j += 1
                q.append(hit); why.append('%s %s' % (plain(q[1])[:60].strip(), ' '.join(plain(x).strip() for x in seen if x.strip()))); i = j; continue
        o = options(b)
        if o is None and re.match(r'^[\s\x02-\x05]*A[\x02-\x05]*\s?[.)]', b):  # mỗi phương án một dòng
            j = i; acc = []
            while j < len(flat) and isinstance(flat[j], str) and len(acc) < 5:
                if flat[j] == '': j += 1; continue
                if re.match(r'^[\s\x02-\x05]*%s[\x02-\x05]*\s?[.)]' % 'ABCDE'[len(acc)], flat[j]) and (not acc or options(flat[j]) is None): acc.append(flat[j]); j += 1
                else: break
            if len(acc) >= 2: o = options('\t'.join(acc)); i = j - 1 if o else i
        elif o and not (o[0]) and len(o[1]) < 4:  # A. B. một dòng, C. D. dòng sau
            j = i + 1
            while j < len(flat) and flat[j] == '': j += 1
            if j < len(flat) and isinstance(flat[j], str) and re.match(r'^[\s\x02-\x05]*%s[\x02-\x05]*\s?[.)]' % 'ABCDE'[len(o[1])], flat[j]):
                p = options(b + '\t' + flat[j])
                if p and len(p[1]) > len(o[1]): o = p; i = j
        elif o and len(o[1]) in (2, 3):
            j = i + 1
            if j < len(flat) and isinstance(flat[j], str) and re.match(r'^[\s\x02-\x05]*%s[\x02-\x05]*\s?[.)]' % 'ABCDE'[len(o[1])], flat[j]):
                p = options(b + '\t' + flat[j])
                if p and len(p[1]) > len(o[1]): o = p; i = j
        if o and all(len(plain(x)) < 260 for x in o[1]) and sum(bool(plain(x).strip()) for x in o[1]) == len(o[1]):
            stem, ops, st = o
            if not NUMB.match(plain(stem) or ' ') or not plain(stem)[NUMB.match(plain(stem)).end():].strip():  # câu dẫn nằm dòng trên
                k = len(out) - 1
                while k >= 0 and out[k] == '': k -= 1
                if k >= 0 and isinstance(out[k], str) and NUMB.match(plain(out[k])) and not plain(stem).strip(): stem = out[k]; del out[k:]
            out.append(['q', stem, ops, st])
        else: out.append(b)
        i += 1
    parse.why = why
    return out

def mark(bl):
    """Dò đáp án tô sẵn trên phương án; trả về số câu có đáp án."""
    Q = [b for b in bl if isinstance(b, list) and b[0] == 'q']; best = None
    for c in (C, U, B):
        hit = {}
        for n, q in enumerate(Q):
            on = [k for k, s in enumerate(q[3]) if c in s]
            if not on:  # tô cả phương án chứ không tô chữ cái
                on = [k for k, x in enumerate(q[2]) if c == C and x.strip().startswith(C) and plain(x).strip() and x.strip().endswith(C)]
            if len(on) == 1: hit[n] = on[0]
        need = .25 if c == C else .7
        if len(hit) >= max(3 if c == C else 5, need * len(Q)) and len(set(hit.values())) > 1 and (best is None or len(hit) > len(best[1])):
            best = (c, hit)
            if c == C: break
    for n, q in enumerate(Q):
        said = q.pop() if len(q) > 4 else -1
        q[3] = best[1].get(n, said) if best else said
        q[2] = [(re.sub(C + ('|' + best[0] if best else ''), '', x)).strip() for x in q[2]]; q[1] = q[1].replace(C, '') if q[3] >= 0 else q[1]
    return sum(q[3] >= 0 for q in Q)

PAIR = re.compile(r'(?:question|câu)?\s*(?<![\d.,])(\d{1,3})\s*[.):\-–/]?\s*([A-E])(?![a-zA-Z’\'])')
def pairs(key):
    """Các cặp (số câu, chữ cái) theo đúng thứ tự, hiểu cả bảng đáp án xếp cột."""
    o = []
    for b in key:
        if isinstance(b, str): o += PAIR.findall(plain(b))
        elif b[0] == 't':
            rows = [[plain(c).strip() for c in r] for r in b[1]]; got = []
            for x, y in zip(rows, rows[1:]):  # hàng số câu, hàng chữ cái
                z = [(re.sub(r'\D', '', p), q) for p, q in zip(x, y) if re.fullmatch(r'(?:câu|question)?\s*\d{1,3}\W*', p, re.I) and re.fullmatch('[A-E]', q)]
                if len(z) >= 3: got += z
            if not got:
                for r in rows:  # cột số câu, cột chữ cái
                    got += [(p.strip('. '), q) for p, q in zip(r, r[1:]) if re.fullmatch(r'\d{1,3}\W*', p) and re.fullmatch('[A-E]', q)]
            if not got: got = PAIR.findall('\n'.join('\t'.join(r) for r in rows))
            n = [int(x) for x, _ in got]
            if len(set(n)) == len(n): got.sort(key=lambda x: int(x[0]))
            o += got
        elif b[0] == 'q': o += PAIR.findall(plain(b[1]))
    return [(int(a), ord(l) - 65) for a, l in o]

def keyed(bl, key):
    """Ghép phần đáp án '1. A 2. C ...' với từng bài có dãy số câu trùng khớp."""
    Q = [b for b in bl if isinstance(b, list) and b[0] == 'q']
    if len(Q) < 3 or not key: return 0
    ks = pairs(key); qs = []
    for q in Q:
        m = NUMB.match(plain(q[1])); qs.append(int(m[1]) if m else None)
    for i in range(1, len(qs)):  # câu mất số: suy từ câu trước
        if qs[i] is None and qs[i - 1] and (i + 1 == len(qs) or qs[i + 1] in (None, qs[i - 1] + 2)): qs[i] = qs[i - 1] + 1
    def runs(v):
        o = [[0]] if v else []
        for i in range(1, len(v)):
            if v[i] is not None and v[i - 1] is not None and v[i] == v[i - 1] + 1: o[-1].append(i)
            else: o.append([i])
        return [r for r in o if len(r) >= 3]
    a, b = runs(qs), runs([n for n, _ in ks])
    def same(r, z):
        x = [qs[i] for i in r]; y = [ks[i][0] for i in z]; n = min(len(x), len(y))
        return x[:n] == y[:n] and n >= .8 * max(len(x), len(y)) and all(ks[j][1] < len(Q[i][2]) for i, j in zip(r, z))
    fw, p = {}, 0
    for i, r in enumerate(a):
        z = next((z for z in range(p, len(b)) if same(r, b[z])), None)
        if z is not None: fw[i] = z; p = z + 1
    bw, p = {}, len(b) - 1
    for i in range(len(a) - 1, -1, -1):
        z = next((z for z in range(p, -1, -1) if same(a[i], b[z])), None)
        if z is not None: bw[i] = z; p = z - 1
    n = 0
    for i, z in fw.items():
        if bw.get(i) != z: continue  # còn cách ghép khác thì không đoán
        for q, k in zip(a[i], b[z]):
            if Q[q][3] < 0: Q[q][3] = ks[k][1]; n += 1
    return n

def qkey(q):
    """Khoá nhận ra cùng một câu hỏi ở hai file."""
    op = '|'.join(re.sub(r'\s+', ' ', re.sub('[\x02\x04\x05]', '', o)).strip(' .').lower() for o in q[2])
    st = norm(re.sub(r'^\s*(?:question|câu)?\s*\d+\s*[.:)]?', '', plain(q[1]), flags=re.I)); return st + '#' + (op if not st or '\x03' in op else '|'.join(norm(o) for o in q[2]))

def cover(bl):
    """Giữ \\x05 chỉ ở chỗ là đáp án nằm xen trong câu; tiêu đề đỏ thì bỏ."""
    al = sum(len(plain(b)) for b in bl if isinstance(b, str)) or 1
    red = sum(len(x) for b in bl if isinstance(b, str) for x in b.split(C)[1::2])
    def f(s):
        if C not in s: return s
        p = s.split(C); r = ''.join(p[1::2]).strip(); w = ''.join(p[0::2])
        arrow = re.match(r'\W*(?:→|=>|⇒|➔|➢)', plain(r))
        if red > .5 * al or (not plain(w).strip(' .:\t') and not arrow) or NUMB.fullmatch(plain(r).strip() or '-'): return s.replace(C, '')
        return s
    return [f(b) if isinstance(b, str) else [b[0], [['\n'.join(f(l) for l in c.split('\n')) for c in r] for r in b[1]]] if b[0] == 't' else [b[0], f(b[1]), *b[2:]] if b[0] == 'q' else b for b in bl]

def split(bl, big=260):
    """Cắt file gộp nhiều bài/đề thành từng phần theo tiêu đề."""
    if len(bl) < big: return [('', bl)]
    cut = [i for i, b in enumerate(bl) if isinstance(b, str) and len(plain(b)) < 90 and HEAD.match(plain(b)) and not options(b) and '...' not in b and '\t' not in plain(b).strip()]
    keep = []
    for a, i in enumerate(cut):
        nx = cut[a + 1] if a + 1 < len(cut) else len(bl)
        if nx - i >= 25: keep.append(i)
    if len(keep) < 2: return [('', bl)]
    if keep[0] > 25: keep = [0] + keep
    else: keep[0] = 0
    o = []
    for i, j in zip(keep, keep[1:] + [len(bl)]):
        h = next((plain(b).strip() for b in bl[i:j] if isinstance(b, str) and HEAD.match(plain(b))), ''); o.append((re.sub(r'\s+', ' ', h)[:80], bl[i:j]))
    return o

def key_at(bl):
    """Các chỗ có thể bắt đầu phần đáp án."""
    o = []
    for i, b in enumerate(bl):
        t = plain(b) if isinstance(b, str) else plain(' '.join(b[1][0])) if b[0] == 't' else ''
        if i > .3 * len(bl) and len(t) < 90 and KEY.match(t) and not ANS.match(t) and not re.search(r'\?|the (?:key|answer) (?:to|for) (?:each|the)|choose|circle|\((?:n|v|adj)\)', t, re.I): o.append(i)
    return o[:12]

def build(raw):
    """-> [(tiêu đề phần, khối, đáp án)]"""
    out = []
    for title, part in split(raw):
        body = key = None
        for k in key_at(part):
            kb = parse(part[k:]); kq = [b for b in kb if isinstance(b, list) and b[0] == 'q']
            if len(kq) >= 4:  # đáp án chép lại câu hỏi, hoặc thật ra vẫn là đề
                bd = parse(part[:k]); mark(kb); know = {qkey(q): q[3] for q in kq}; hit = [q for q in bd if isinstance(q, list) and q[0] == 'q' and qkey(q) in know]
                if len(hit) < .3 * len(kq): continue
                mark(bd)
                for q in hit:
                    if q[3] < 0: q[3] = know[qkey(q)]
                body, key = bd, part[k:]
            else: body, key = parse(part[:k]), part[k:]; mark(body)
            break
        if body is None: body, key = parse(part), list(getattr(parse, 'why', [])); mark(body)
        key = [b for b in key if not (isinstance(b, str) and ADS.search(plain(b)))]
        keyed(body, key); body = cover(body)
        key = [b.replace(C, '') if isinstance(b, str) else [b[0], [[c.replace(C, '') for c in r] for r in b[1]]] if b[0] == 't' else b for b in key]
        while body and body[0] == '': body.pop(0)
        out.append((title, body, key))
    return out
