"""Cắt bộ đề PDF thành câu hỏi + hình, kèm đáp án chính thức."""
import sys,re,json,os; S,OUT=sys.argv[1:3]; sys.path.insert(0,S+'/lib'); sys.stdout.reconfigure(encoding='utf-8')
import pymupdf
from PIL import Image
os.makedirs(OUT,exist_ok=True)
KEYS={}
for f in ('answerkeys','answerkeys2'):
    t='\n'.join(p.get_text('text',sort=True) for p in pymupdf.open(f'{S}/dl/test/{f}.pdf'))
    parts=re.split(r'((?:Unit|Final) Test\s+\d+)',t)
    for h,b in zip(parts[1::2],parts[2::2]):
        ks=[re.findall(r'\d\. ([a-z]+)',l.replace('\t',' ')) for l in re.sub(r'[ \t]+',' ',b).splitlines() if re.match(r'\s*(Key:|1\. [a-d] )',l)]
        KEYS[' '.join(h.split()).lower()]=ks
KEYS['unit test 3'][0]=['a','a']  # đáp án in sai (ghi b); lời đọc cả hai câu là /æ/
KEYS['unit test 1'][2][0]='c'  # đáp án in sai (ghi b là quả bóng); câu hỏi là a book
res=[]
def crop(p,r,name):
    r=pymupdf.Rect(r)+(3,3,-3,-3)
    if name.startswith('t3_r'): r.y1=r.y0+48  # đề 3: khung chứa cả ô đánh dấu
    x=p.get_pixmap(clip=r,dpi=300); im=Image.frombytes('RGB',(x.width,x.height),x.samples); im.thumbnail((440,440)); im.save(f'{OUT}/{name}.jpg',quality=86); return name
for n,(title,file) in enumerate([(f'unit test {i}',f'unit test {i}') for i in range(1,17)]+[('final test 1','final test1'),('final test 2','final test2')],1):
    d=pymupdf.open(f'{S}/dl/test/{file}.pdf'); K=KEYS[title]; fin=n>16; P0=d[0]
    words=P0.get_text('words'); ylc=[w[1] for w in words if w[4]=='circle.'][0]
    L=sorted([w for w in words if re.fullmatch('[a-z]',w[4]) and ylc+15<w[1]<ylc+48],key=lambda w:w[0]); assert len(L)==4,(title,L)
    letters=[[L[0][4],L[1][4]],[L[2][4],L[3][4]]]
    boxes=[]
    for pi,p in enumerate(d):
        bs=[]
        for g in p.get_drawings():
            r=g['rect']
            if 70<=r.width<=112 and 40<=r.height<=82 and not any(abs(r.x0-b.x0)<15 and abs(r.y0-b.y0)<15 for b in bs): bs.append(r)
        rows={}
        for b in sorted(bs,key=lambda b:b.y0):
            k=next((k for k in rows if abs(k-b.y0)<14),b.y0); rows.setdefault(k,[]).append(b)
        boxes+=[(pi,sorted(v,key=lambda b:b.x0)) for v in rows.values()]
    ltick=[]
    if fin: ltick=boxes[:4]; rest=boxes[4:]
    else: pi,r=boxes[0]; assert len(r)==4,(title,len(r)); ltick=[(pi,r[:2]),(pi,r[2:])]; rest=boxes[1:]
    it=dict(no=n,final=fin,letters=[dict(o=o,k=k) for o,k in zip(letters,K[0])],listen=[],read=[],write=[])
    for o,k in zip(letters,K[0]): assert k in o,(title,o,k)
    for q,((pi,r),k) in enumerate(zip(ltick,K[1])): it['listen'].append(dict(pics=[crop(d[pi],b,f't{n}_l{q}{"abcd"[j]}') for j,b in enumerate(r)],k='abcd'.index(k)))
    kr=K[2]
    if n==5:
        pics=[crop(d[pi],r[0],f't5_m{"abcd"[j]}') for j,(pi,r) in enumerate(rest)]
        for s,k in zip(['I like fish.','I like chicken.','I like chips.','I like milk.'],kr): it['read'].append(dict(text=s,pics=pics,k='abcd'.index(k)))
    else:
        for q,((pi,r),k) in enumerate(zip(rest,kr)):
            top=r[0].y0; ws=[w for w in d[pi].get_text('words') if top-32<(w[1]+w[3])/2<top+2]
            t=' '.join(w[4] for w in sorted(ws,key=lambda w:w[0])); t=re.sub(r'^.*?\d\.\s*','',t).replace('fve','five').replace('fsh','fish').replace('nooldes','noodles')
            it['read'].append(dict(text=t,pics=[crop(d[pi],b,f't{n}_r{q}{"abcd"[j]}') for j,b in enumerate(r)],k='abcd'.index(k)))
    if fin: it['write']=[dict(word=w,pic=None if w=='nine' else w) for w in K[3]]
    assert len(it['read'])==4,title
    res.append(it); print(title,K,'L',[len(x['pics']) for x in it['listen']],'R',[(x['text'],len(x['pics']),x['k']) for x in it['read']])
json.dump(res,open(OUT+'/../tests.json','w',encoding='utf-8'),ensure_ascii=False)
