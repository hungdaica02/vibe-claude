"""Đọc .docx thành danh sách khối gọn nhẹ cho app.

Khối: chuỗi (một đoạn) | ['t', [[ô, ...], ...]] (bảng) | ['i', tên hình].
Trong chuỗi: \\x02 đậm, \\x03 gạch chân, \\x04 nghiêng, \\x05 tô màu (bật/tắt), \\t cách cột.
"""
import re, zipfile
from lxml import etree
W = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
R = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}'
A = '{http://schemas.openxmlformats.org/drawingml/2006/main}'
V = '{urn:schemas-microsoft-com:vml}'
MC = '{http://schemas.openxmlformats.org/markup-compatibility/2006}'
PARSER = etree.XMLParser(resolve_entities=False, huge_tree=True, recover=True)
B, U, I, C = '\x02\x03\x04\x05'
SYM = {'F0E0': '→', 'F0DF': '←', 'F0F0': '→', 'F0D8': '➢', 'F0FC': '✓', 'F0A8': '□', 'F06F': '□', 'F0B7': '•', 'F0A7': '▪', 'F04A': '☺', 'F0FE': '☒', 'F0E8': '→'}

def roman(n):
    o = ''
    for v, s in ((1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), (90, 'XC'), (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')):
        while n >= v: o += s; n -= v
    return o
def num(n, f):
    if f in ('upperLetter', 'lowerLetter'):
        s = chr(65 + (n - 1) % 26) * ((n - 1) // 26 + 1); return s if f[0] == 'u' else s.lower()
    if f in ('upperRoman', 'lowerRoman'): s = roman(n); return s if f[0] == 'u' else s.lower()
    return '' if f == 'none' else str(n)
on = lambda e: e is not None and e.get(W + 'val', '1') not in ('0', 'false', 'none', 'off')

class Doc:
    def __init__(s, path):
        s.z = zipfile.ZipFile(path); names = set(s.z.namelist())
        rd = lambda n: etree.fromstring(s.z.read(n), PARSER) if n in names else None
        s.body = rd('word/document.xml').find(W + 'body')
        rel = rd('word/_rels/document.xml.rels'); s.rel = {r.get('Id'): r.get('Target') for r in rel} if rel is not None else {}
        s.st = {}
        x = rd('word/styles.xml')
        for e in x.iter(W + 'style') if x is not None else []: s.st[e.get(W + 'styleId')] = e
        s.num, s.abs, s.cnt = {}, {}, {}
        x = rd('word/numbering.xml')
        if x is not None:
            for a in x.iter(W + 'abstractNum'):
                s.abs[a.get(W + 'abstractNumId')] = {int(l.get(W + 'ilvl')): l for l in a.iter(W + 'lvl')}
            for n in x.findall(W + 'num'):
                a = n.find(W + 'abstractNumId'); ov = {}
                for o in n.findall(W + 'lvlOverride'):
                    v = o.find(W + 'startOverride')
                    if v is not None: ov[int(o.get(W + 'ilvl'))] = int(v.get(W + 'val'))
                if a is not None: s.num[n.get(W + 'numId')] = (a.get(W + 'val'), ov)
        s.pics = []

    def style(s, sid, tag, part):  # tìm thuộc tính theo chuỗi kế thừa style
        for _ in range(8):
            e = s.st.get(sid)
            if e is None: return None
            p = e.find(W + part); v = p.find(W + tag) if p is not None else None
            if v is not None: return v
            b = e.find(W + 'basedOn'); sid = b.get(W + 'val') if b is not None else None

    def label(s, p, sid):
        pr = p.find(W + 'pPr'); n = pr.find(W + 'numPr') if pr is not None else None
        if n is None: n = s.style(sid, 'numPr', 'pPr')
        if n is None: return ''
        i = n.find(W + 'numId'); l = n.find(W + 'ilvl')
        if i is None or i.get(W + 'val') not in s.num: return ''
        nid = i.get(W + 'val'); l = int(l.get(W + 'val')) if l is not None else 0
        aid, ov = s.num[nid]; L = s.abs.get(aid, {})
        if l not in L: return ''
        def start(k):
            e = L[k].find(W + 'start') if k in L else None; return int(e.get(W + 'val')) if e is not None else 1
        c = s.cnt.setdefault(aid, {})
        if ov and ('seen', nid) not in s.cnt:
            s.cnt[('seen', nid)] = 1
            for k, v in ov.items(): c[k] = v - 1
        c[l] = c.get(l, start(l) - 1) + 1
        for k in list(c):
            if k > l: del c[k]
        fmt = lambda k: (L[k].find(W + 'numFmt').get(W + 'val') if k in L and L[k].find(W + 'numFmt') is not None else 'decimal')
        if fmt(l) == 'bullet': return '• '
        t = L[l].find(W + 'lvlText'); t = t.get(W + 'val') or '' if t is not None else ''
        t = re.sub(r'%(\d)', lambda m: num(c.get(int(m[1]) - 1, start(int(m[1]) - 1)), fmt(int(m[1]) - 1)), t)
        return t + ' ' if t.strip() else ''

    def run(s, r, sid):
        pr = r.find(W + 'rPr'); g = lambda t: pr.find(W + t) if pr is not None else None
        rs = g('rStyle'); rs = rs.get(W + 'val') if rs is not None else None
        def flag(t):
            e = g(t)
            if e is None and rs: e = s.style(rs, t, 'rPr')
            if e is None: e = s.style(sid, t, 'rPr')
            return on(e)
        if on(g('vanish')): return []
        col = g('color'); col = (col.get(W + 'val') or '').upper() if col is not None else ''
        hi = g('highlight'); hi = hi is not None and hi.get(W + 'val') not in ('none', 'white')
        sh = g('shd'); hi = hi or (sh is not None and (sh.get(W + 'fill') or '').upper() in ('FFFF00', '00FFFF', '00FF00'))  # tô nền kiểu shading
        def warm(c): return len(c) == 6 and re.fullmatch('[0-9A-F]{6}', c) and int(c[:2], 16) > 170 and int(c[2:4], 16) < 110 and int(c[4:], 16) < 110
        f = (B if flag('b') else '') + (U if flag('u') else '') + (I if flag('i') else '') + (C if hi or warm(col) else '')
        out = []
        for e in r:
            if e.tag == W + 't': out.append((f, e.text or ''))
            elif e.tag in (W + 'tab', W + 'ptab'): out.append(('', '\t'))
            elif e.tag in (W + 'br', W + 'cr'): out.append(('', '\n'))
            elif e.tag == W + 'noBreakHyphen': out.append((f, '-'))
            elif e.tag == W + 'sym': out.append((f, SYM.get((e.get(W + 'char') or '').upper(), '')))
            elif e.tag in (W + 'drawing', W + 'pict', W + 'object', MC + 'AlternateContent'): out += s.draw(e)
        return out

    def draw(s, e):
        out = []
        if e.tag == MC + 'AlternateContent': e = e.find(MC + 'Choice') if e.find(MC + 'Choice') is not None else e
        for b in e.iter(A + 'blip', V + 'imagedata'):
            i = b.get(R + 'embed') or b.get(R + 'id')
            if i in s.rel: out.append(('IMG', s.rel[i].lstrip('/').removeprefix('word/')))
        for t in e.iter(W + 'txbxContent'):  # khung chữ
            if any(x.tag == W + 'txbxContent' for x in t.iterancestors() if x is not t and e in x.iterancestors()): continue
            for b in s.blocks(t): out.append(('BLK', b))
            break
        return out

    def para(s, p):
        pr = p.find(W + 'pPr'); x = pr.find(W + 'pStyle') if pr is not None else None
        sid = x.get(W + 'val') if x is not None else 'Normal'
        runs = []
        def walk(n):
            for e in n:
                if e.tag == W + 'r': runs.extend(s.run(e, sid))
                elif e.tag in (W + 'hyperlink', W + 'ins', W + 'smartTag', W + 'sdt', W + 'sdtContent', W + 'fldSimple'): walk(e)
        walk(p)
        txt = [(f, t) for f, t in runs if f not in ('IMG', 'BLK')]
        after = [['i', t] for f, t in runs if f == 'IMG'] + [t for f, t in runs if f == 'BLK']
        lab = s.label(p, sid) if any(t.strip() for _, t in txt) else ''
        return join([('', lab)] + txt), after

    def blocks(s, root):
        out = []
        for e in root:
            if e.tag == W + 'p':
                t, after = s.para(e)
                out += [x for x in t.split('\n')] + after
            elif e.tag == W + 'tbl':
                rows = []
                for r in e.iter(W + 'tr'):
                    if next(r.iterancestors(W + 'tbl')) is not e: continue
                    row = []
                    for c in r.iterchildren(W + 'tc'):
                        bl = s.blocks(c); tx = []
                        for b in bl:
                            if isinstance(b, str): tx.append(b)
                            elif b[0] == 't': tx += [' | '.join(r2) for r2 in b[1]]
                            else: tx.append('\x06' + b[1] + '\x06')
                        row.append('\n'.join(x for x in tx if x.strip()))
                    if row: rows.append(row)
                if rows: out.append(['t', rows])
            elif e.tag in (W + 'sdt',): out += s.blocks(e.find(W + 'sdtContent')) if e.find(W + 'sdtContent') is not None else []
        return out

    def read(s): return tidy(s.blocks(s.body))

def join(runs):
    """Gộp các đoạn chữ cùng kiểu thành chuỗi có dấu bật/tắt."""
    out, cur = '', ''
    for f, t in runs:
        if not t: continue
        if not t.strip(): f = ''.join(c for c in cur if c in cur) if t == ' ' or U in cur and set(t) == {' '} else ('' if '\n' in t or '\t' in t else cur)
        for c in cur:
            if c not in f: out += c
        for c in f:
            if c not in cur: out += c
        cur = f; out += t.replace('\xa0', ' ')
    return out + cur

def tidy(bl):
    out = []
    for b in bl:
        if isinstance(b, str):
            # dấu bật/tắt không được vắt qua dòng (đã tách ở blocks): cân lại từng dòng
            b = re.sub(r'([\x02-\x05])(\s*)\1', r'\2', b); b = re.sub(r' {3,}', '  ', b).strip(' \t')
            for c in '\x02\x03\x04\x05':
                if b.count(c) % 2: b = b.replace(c, '')
            if not re.sub('[\x02-\x05\\s]', '', b):
                if out and out[-1] != '': out.append('')
                continue
        elif b[0] == 't' and len(b[1]) == 1 and len(b[1][0]) == 1:  # khung một ô
            out += [x for x in b[1][0][0].split('\n')]; continue
        out.append(b)
    while out and out[-1] == '': out.pop()
    return out
