"""Hình gợi ý cho từ chưa có hình (lớp 2-9). Chạy sau tool/build_grades.py:  python tool/build_hints.py <emoji_tree.json>
Bảng từ=hình ở tool/content/hints.txt. Hình này chỉ hiện cạnh nghĩa tiếng Việt, không dùng làm câu đố "Đây là gì?",
nên được phép gợi ý thay vì vẽ đúng hẳn. Ghi vào phần tử thứ 5 của mỗi từ trong data.json."""
import io,json,re,sys,os,urllib.request,urllib.parse
from concurrent.futures import ThreadPoolExecutor
from PIL import Image,ImageDraw,ImageFont
P={}
for x in json.load(open(sys.argv[1],encoding='utf-8'))['tree']:
    p=x['path']
    if p.endswith('.png') and '/3D/' in p and ('/Default/' in p or p.count('/')==3): P[p.split('/')[1].lower()]=p
A={}; NOT={}
for l in open('tool/content/hints.txt',encoding='utf-8'):
    l=l.rstrip('\n')
    if l.startswith('!'): k,v=l[1:].split('|'); NOT.setdefault(k,[]).append(v)      # !từ|nghĩa: nghĩa này thì không dùng hình
    elif '=' in l: k,v=l.rsplit('=',1); A[k.strip().lower()]=v.strip()
UNIT='zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty'.split()
NUM={w:i for i,w in enumerate(UNIT)}|{'thirty':30,'forty-five':45,'thirty-eight':38,'twenty-three':23,'ninety-three':93,'thousand':1000,'million':1000000,'forty (40)':40,'twenty-nine (29)':29,'one hundred (100)':100,'one hundred and twenty-nine (129)':129}
MONTH='january february march april may june july august september october november december'.split()
def F(s): f=ImageFont.truetype('assets/fonts/Baloo2.ttf',s); f.set_variation_by_axes([700]); return f
def card(t,top=''):
    im=Image.new('RGBA',(400,400),(0,0,0,0)); d=ImageDraw.Draw(im); d.rounded_rectangle((20,20,380,380),60,'#FFE3F0',outline='#FF6FAE',width=12)
    if top: d.rounded_rectangle((20,20,380,120),60,'#FF6FAE'); d.rectangle((20,80,380,120),fill='#FF6FAE'); d.text((200,72),top,font=F(64),fill='white',anchor='mm')
    s=230
    while d.textlength(t,font=F(s))>300: s-=10
    d.text((200,235 if top else 205),t,font=F(s),fill='#5B3A6B',anchor='mm'); return im.resize((200,200),Image.LANCZOS)
def flag(k):
    im=Image.new('RGB',(300,200),'white'); d=ImageDraw.Draw(im)
    def h(*c):
        y=0; T=sum(n for _,n in c)
        for a,n in c: d.rectangle((0,y,300,y+200*n/T),fill=a); y+=200*n/T
    def v(*c):
        for i,a in enumerate(c): d.rectangle((i*100,0,i*100+100,200),fill=a)
    import math
    def star(x,y,r,c): d.polygon([(x+(r if i%2==0 else r*.382)*math.sin(i*math.pi/5),y-(r if i%2==0 else r*.382)*math.cos(i*math.pi/5)) for i in range(10)],fill=c)
    if k=='vn': h(('#DA251D',1)); star(150,100,60,'#FFFF00')
    if k=='jp': d.ellipse((90,40,210,160),fill='#BC002D')
    if k=='th': h(('#A51931',1),('#F4F5F8',1),('#2D2A4A',2),('#F4F5F8',1),('#A51931',1))
    if k=='id': h(('#CE1126',1),('white',1))
    if k=='ru': h(('white',1),('#0039A6',1),('#D52B1E',1))
    if k=='ro': v('#002B7F','#FCD116','#CE1126')
    if k=='se': h(('#006AA7',1)); d.rectangle((94,0,131,200),fill='#FECC00'); d.rectangle((0,80,300,120),fill='#FECC00')
    if k=='en': d.rectangle((130,0,170,200),fill='#CE1124'); d.rectangle((0,80,300,120),fill='#CE1124')
    if k=='ch': h(('#DA291C',1)); d.rectangle((130,40,170,160),fill='white'); d.rectangle((90,80,210,120),fill='white')
    o=Image.new('RGBA',(200,200),(0,0,0,0)); m=Image.new('L',(300,200),0); ImageDraw.Draw(m).rounded_rectangle((0,0,299,199),24,255)
    o.paste(im.resize((192,128)),(4,36),m.resize((192,128))); ImageDraw.Draw(o).rounded_rectangle((4,36,195,163),15,outline='#00000033',width=2); return o
FLAG={'vietnam':'vn','viet nam':'vn','vietnamese':'vn','japan':'jp','japanese':'jp','thailand':'th','thai':'th','indonesia':'id','russia':'ru','russian':'ru','romania':'ro','sweden':'se','swedish':'se','england':'en','switzerland':'ch'}
made={}; need={}; n=0; miss=set()
def pic(en,vi):
    k=en.lower().strip()
    if k in NUM: f='w_num_%d'%NUM[k]; made[f]=lambda:card(f'{NUM[k]:,}'.replace(',','.')); return f
    if k in MONTH and 'tháng' in vi.lower(): i=MONTH.index(k); f=f'w_month_{i+1}'; made[f]=lambda:card(str(i+1),'Tháng'); return f
    if k in FLAG: f='w_flag_'+FLAG[k]; made[f]=lambda:flag(FLAG[k]); return f
    if k not in A or any(x in vi.lower() for x in NOT.get(k,[])): return
    if A[k] not in P: miss.add(A[k]); return
    f='w_'+re.sub(r'[^a-z0-9]+','_',A[k]).strip('_'); need[f]=P[A[k]]; return f
for g in range(2,10):
    p=f'assets/book/g{g}/data.json'; d=json.load(open(p,encoding='utf-8')); c=0; t=0
    for u in d['units']:
        for w in u['words']:
            t+=1; del w[4:]
            if len(w)>3 and not w[3]: del w[3:]
            if len(w)>3: c+=1; continue
            f=pic(w[0],w[2])
            if f: w+=['','art/'+f+'.webp']; c+=1
    json.dump(d,open(p,'w',encoding='utf-8'),ensure_ascii=False,separators=(',',':')); print('lớp',g,c,'/',t,'từ có hình')
print('tên hình sai:',miss)
def get(a):
    f,p=a; o=f'assets/art/{f}.webp'
    if os.path.exists(o): return 0
    b=urllib.request.urlopen('https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/'+urllib.parse.quote(p),timeout=40).read()
    Image.open(io.BytesIO(b)).convert('RGBA').resize((200,200),Image.LANCZOS).save(o,'WEBP',quality=82); return 1
with ThreadPoolExecutor(10) as x: print('hình tải mới',sum(x.map(get,need.items())))
for f,m in made.items(): m().save(f'assets/art/{f}.webp','WEBP',quality=88)
print('hình tự vẽ',len(made))
