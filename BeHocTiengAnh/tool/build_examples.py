"""Hai câu ví dụ cho mỗi từ (lớp 1-9), ghi vào mục "ex" của assets/book/gN/data.json. Chạy sau tool/build_grades.py và tool/build_hints.py:  python tool/build_examples.py
tool/content/examples*.txt: "@LOẠI" rồi các mục cách nhau bằng |, mỗi mục là "từ ~ cụm tiếng Anh ~ nghĩa" (bỏ trống thì lấy từ và nghĩa sẵn có).
@H là câu viết tay, mỗi dòng: từ | câu Anh = câu Việt | câu Anh = câu Việt."""
import json,re,sys,glob,zlib
T={ # {a}: a/an + cụm; {w}: cụm; {v}: nghĩa
'O':['This is my {w}.=Đây là {v} của mình.','I have {a}.=Mình có {v}.','Where is my {w}?=Mình để {v} ở đâu nhỉ?','I need {a}.=Mình cần {v}.','Can I borrow your {w}?=Cho mình mượn {v} của bạn nhé?','She has a new {w}.=Cô ấy có {v} mới.','There is {a} in the room.=Có {v} ở trong phòng.','My father bought {a} yesterday.=Hôm qua bố mình mua {v}.'],
'OP':['These are my {w}.=Đây là {v} của mình.','Where are my {w}?=Mình để {v} ở đâu nhỉ?','I like these {w}.=Mình thích {v} này.','My mother bought some new {w}.=Mẹ mình mua {v} mới.','There are some {w} in the room.=Có {v} ở trong phòng.'],
'N':['Look at the {w}!=Nhìn {v} kìa!','I can see {a}.=Mình nhìn thấy {v}.','There is {a} in the picture.=Có {v} trong bức tranh.','This is {a}.=Đây là {v}.','He is drawing {a}.=Cậu ấy đang vẽ {v}.','Can you see the {w} over there?=Bạn có thấy {v} ở đằng kia không?'],
'A':['Look at the {w}!=Nhìn {v} kìa!','I can see {a}.=Mình nhìn thấy {v}.','There is {a} in the picture.=Có {v} trong bức tranh.','The {w} is very cute.={v} rất dễ thương.','Do you like the {w}?=Bạn có thích {v} không?','This is {a}.=Đây là {v}.'],
'AP':['I like {w}.=Mình thích {v}.','Look at the {w}!=Nhìn {v} kìa!','My sister loves {w}.=Chị mình rất thích {v}.','Do you like {w}?=Bạn có thích {v} không?'],
'F':['I like {w}.=Mình thích {v}.','Do you want some {w}?=Bạn có muốn dùng {v} không?','We have {w} at home.=Nhà mình có {v}.','My mother is buying some {w}.=Mẹ mình đang mua {v}.','I want some {w}, please.=Cho mình xin {v} nhé.','I had some {w} yesterday.=Hôm qua mình đã dùng {v}.'],
'FC':['I want {a}, please.=Cho mình xin {v} nhé.','This {w} is very good.={v} này ngon lắm.','He is eating {a}.=Cậu ấy đang ăn {v}.','Would you like {a}?=Bạn có muốn ăn {v} không?','There is {a} on the table.=Có {v} ở trên bàn.'],
'L':["Let's go to the {w}.=Chúng mình cùng đi đến {v} nhé.",'This is the way to the {w}.=Đây là đường đến {v}.','The {w} is near my house.=Gần nhà mình có {v}.','I went to the {w} last Sunday.=Chủ nhật tuần trước mình đã đến {v}.','Where is the {w}?=Cho mình hỏi {v} ở đâu?','I often go to the {w}.=Mình hay đến {v}.'],
'PN':['I want to visit {w}.=Mình muốn đến thăm {v}.','We took many photos at {w}.=Chúng mình đã chụp nhiều ảnh ở {v}.','My family went to {w} last summer.=Mùa hè năm ngoái gia đình mình đã đến {v}.','Many tourists visit {w} every year.=Mỗi năm nhiều du khách đến thăm {v}.'],
'CO':['I want to visit {w}.=Mình muốn đến thăm {v}.','My friend comes from {w}.=Bạn mình đến từ {v}.','She lives in {w}.=Cô ấy sống ở {v}.','Have you ever been to {w}?=Bạn đã bao giờ đến {v} chưa?','There are many beautiful places in {w}.=Có nhiều nơi đẹp ở {v}.'],
'NM':['{w} is my friend.={v} là bạn của mình.','I sit next to {w} in class.=Trong lớp mình ngồi cạnh {v}.','{w} is good at English.={v} học giỏi tiếng Anh.','I often play with {w}.=Mình thường chơi với {v}.','This letter is for {w}.=Lá thư này là gửi cho {v}.'],
'J':['She is {a}.=Cô ấy là {v}.','He is {a}.=Anh ấy là {v}.','I can see {a} over there.=Mình nhìn thấy {v} ở đằng kia.','The {w} is very friendly.={v} này rất thân thiện.','I talked to the {w} yesterday.=Hôm qua mình đã nói chuyện với {v}.','Is he {a}?=Có phải anh ấy là {v} không?'],
'M':['I love my {w}.=Mình yêu {v}.','This is a photo of my {w}.=Đây là ảnh của {v} mình.','I am with my {w} now.=Bây giờ mình đang ở cùng {v}.','I often help my {w}.=Mình thường giúp đỡ {v}.'],
'B':['Touch your {w}.=Bạn hãy chạm vào {v}.','This is my {w}.=Đây là {v} của mình.','Wash your {w}, please.=Bạn hãy rửa sạch {v} nhé.','Look at my {w}.=Nhìn {v} của mình này.'],
'NUM':['I can count to {w}.=Mình đếm được đến {v}.','There are {w} books on the shelf.=Có {v} quyển sách trên kệ.','I have {w} pencils.=Mình có {v} cái bút chì.','She is counting {w} stars.=Cô ấy đang đếm {v} ngôi sao.'],
'DAY':['Today is {w}.=Hôm nay là {v}.','We have English on {w}.=Chúng mình học tiếng Anh vào {v}.','See you on {w}.=Hẹn gặp bạn vào {v}.'],
'MON':['My birthday is in {w}.=Sinh nhật mình vào {v}.','We are going to the beach in {w}.=Chúng mình sẽ đi biển vào {v}.','It is {w} now.=Bây giờ là {v}.'],
'COL':['My school bag is {w}.=Cặp sách của mình {v}.','I have {a} hat.=Mình có cái mũ {v}.','Her dress is {w}.=Váy của cô ấy {v}.','Colour the star {w}.=Bạn hãy tô ngôi sao {v}.'],
'SUB':['We have {w} today.=Hôm nay chúng mình học {v}.','I like {w}.=Mình thích {v}.','She is good at {w}.=Cô ấy học giỏi {v}.','My favourite subject is {w}.=Mình thích nhất {v}.'],
'SP':['We play {w} after school.=Chúng mình chơi {v} sau giờ học.',"Let's play {w}.=Chúng mình cùng chơi {v} nhé.",'He is good at {w}.=Cậu ấy giỏi {v}.','Do you like {w}?=Bạn có thích {v} không?'],
'G':['I like {w}.=Mình thích {v}.','My sister enjoys {w}.=Chị mình rất thích {v}.','His hobby is {w}.=Sở thích của cậu ấy là {v}.','Do you like {w}?=Bạn có thích {v} không?','They are {w} now.=Bây giờ họ đang {v}.'],
'V':['I want to {w}.=Mình muốn {v}.','We are going to {w} tomorrow.=Ngày mai chúng mình sẽ {v}.','I can {w}.=Mình có thể {v}.','Can you {w}?=Bạn có thể {v} không?','They like to {w}.=Họ thích {v}.','It is fun to {w}.=Thật vui khi được {v}.'],
'S':['We should {w}.=Chúng ta nên {v}.','Please {w}.=Xin hãy {v}.','It is good to {w}.=Thật tốt khi {v}.','Remember to {w}.=Hãy nhớ {v}.','We need to {w}.=Chúng ta cần {v}.'],
'D':["Don't {w}.=Đừng {v}.","You shouldn't {w}.=Bạn không nên {v}.",'It is not good to {w}.=Thật không tốt khi {v}.'],
'T':['It can {w}.=Nó có thể {v}.','This may {w}.=Điều này có thể {v}.','I think it will {w}.=Mình nghĩ nó sẽ {v}.','Sometimes these things {w}.=Đôi khi những thứ này {v}.'],
'PA':['My friend is very {w}.=Bạn mình rất {v}.','She looks {w}.=Cô ấy trông {v}.','Are you {w}?=Bạn có {v} không?','He is {w} today.=Hôm nay cậu ấy {v}.','Our teacher is never {w}.=Cô giáo mình không bao giờ {v}.'][:4],
'TA':['It is very {w}.=Nó rất {v}.','I think it is {w}.=Mình nghĩ nó {v}.','This one looks {w}.=Cái này trông {v}.','Is it {w}?=Nó có {v} không?','It looks {w} to me.=Mình thấy nó có vẻ {v}.'],
'U':['We are talking about {w}.=Chúng mình đang nói về {v}.','Today we learn about {w}.=Hôm nay chúng mình tìm hiểu về {v}.','This book is about {w}.=Quyển sách này viết về {v}.','What do you know about {w}?=Bạn biết gì về {v}?','I want to know more about {w}.=Mình muốn biết thêm về {v}.','She wrote a story about {w}.=Cô ấy đã viết một câu chuyện về {v}.'],
'C':['I like this {w}.=Mình thích {v} này.','Tell me about the {w}.=Kể cho mình nghe về {v} đi.','We need {a}.=Chúng mình cần {v}.','Do you have {a}?=Bạn có {v} không?','They have a new {w}.=Họ có {v} mới.','Let me show you the {w}.=Để mình cho bạn xem {v}.'],
}
def say(en):
    t=re.sub(r'\([^)]*\)',' ',en); x=[p for p in re.split(r'\s*[/=–]\s*',t) if p.strip()]; return ' '.join((x[0] if x else en).split())
def gloss(vi):
    v=re.sub(r'\([^)]*\)?',' ',vi); v=next((p.strip() for p in re.split(r'[,;/><]',v) if p.strip()),vi).strip(' .:'); v=' '.join(v.split())
    return v if re.match(r'(Ma-|Xin|Úc)',v) else v[:1].lower()+v[1:]
def one(v): return 'một '+v if re.match(r'(cái|con|quả|chiếc|quyển|cuốn|bức|ngôi|cây|hình|người|buổi|bài|câu|cuộc|chuyến|bữa|toà|căn|tấm|tờ|lá|đôi|cục|miếng|cốc|hộp|chai|bông|hòn|ngọn|dòng|con|đoạn|trang|mẩu|phòng|giải|kì|thẻ|dự án|ý tưởng|câu lạc bộ|trận|cơn|khu|vị|nhà|chú|bé|cậu|cô|ông|diễn viên|ca sĩ|bác sĩ|giáo viên)(?= )',v) else v
def an(w): return ('an ' if re.match(r'(?i)(?!uni|use|euro|one|uk|ufo)([aeiou]|hour|MP|X)',w) else 'a ')+w
def up(s): return s[:1].upper()+s[1:]
key=lambda s:' '.join(s.lower().split())
E={}; H={}; bad=[]
CASE={'IT','March','Miss','May','Mark'} # viết hoa là từ khác hẳn: tra đúng chữ hoa
for f in sorted(glob.glob('tool/content/examples*.txt')):
    c=None
    for l in open(f,encoding='utf-8'):
        l=l.strip()
        if not l: continue
        if l[0]=='@': c=l[1:]; assert c=='H' or c in T,c; continue
        p=[x.strip() for x in l.split(' | ')]
        if c=='H':
            s=[tuple(y.strip() for y in x.rsplit(' = ',1)) for x in p[1:]]
            if len(s)!=2 or any(len(x)!=2 for x in s): bad.append(l[:80]); continue
            H[p[0] if p[0] in CASE else key(p[0])]=s
        else:
            for x in l.split('|'):
                q=[y.strip() for y in x.split('~')]
                if q[0]: E.setdefault(q[0] if q[0] in CASE else key(q[0]),(c,q[1] if len(q)>1 else '',q[2] if len(q)>2 else ''))
used=set()
def make(en,vi):
    for k in ((en,) if en in CASE else (key(en),key(say(en)))):
        if k in H: used.add(k); return H[k]
        if k in E:
            used.add(k); c,w,v=E[k]; w=w or say(en); v=v or gloss(vi)
            if c not in('NM','CO','PN','DAY','MON','SUB','F','PA','TA','U') and w[:1].isupper() and not re.match(r'[A-Z]{2}|[A-Z]\S*\s+[A-Z]|X-',w) and not (len(E[k][1]) and w==E[k][1]): w=w[:1].lower()+w[1:]
            l=T[c]; n=zlib.crc32(k.encode()); i=n%len(l); j=(i+1+(n//97)%(len(l)-1))%len(l)
            if c=='NUM': v=re.sub(r'^số ','',v)
            if c=='NM' and '(' in v: v=w   # nghĩa chỉ ghi "(tên riêng)" thì gọi bằng tên
            if c=='COL' and not v.startswith('màu'): v='màu '+v
            return [(up(e.replace('{a}',an(w)).replace('{w}',w)),up(t.replace('{v}',one(v) if '{a}' in e and not t.startswith('{v}') else v).replace(' có có ',' có '))) for e,t in (l[x].split('=') for x in sorted((i,j)))]
def words():
    for m in re.finditer(r"Word\('((?:[^'\\]|\\.)*)',\s*'[^']*',\s*'([^']*)'\)",open('lib/data.dart',encoding='utf-8').read()): yield 1,m[1],m[2]
    for g in range(2,10):
        for u in json.load(open(f'assets/book/g{g}/data.json',encoding='utf-8'))['units']:
            for w in u['words']: yield g,w[0],w[2]
if __name__=='__main__':
    O={}; miss={}; odd=[]
    for g,en,vi in words():
        r=make(en,vi)
        if not r: miss.setdefault(en,(g,vi)); continue
        t=re.sub(r'[^a-z0-9]+',' ',say(en).lower()).strip()
        for s in r:
            if t not in re.sub(r'[^a-z0-9]+',' ',s[0].lower()): odd.append(f'{en}: {s[0]}')
        O.setdefault(g,{})[en]=[list(x) for x in r]
    print('đủ câu',sum(map(len,O.values())),'| thiếu',len(miss),'| câu không chứa nguyên từ',len(odd),'| mục thừa',sorted((set(E)|set(H))-used)[:40]); print('dòng sai:',bad)
    if '-v' in sys.argv: print(odd); print(' | '.join(f'{k}:{v[1][:22]}' for k,v in miss.items()))
    if miss or bad: sys.exit('Chưa ghi: còn thiếu câu')
    for g,d in O.items():
        f=f'assets/book/g{g}/data.json'; j=json.load(open(f,encoding='utf-8')); j['ex']=d
        json.dump(j,open(f,'w',encoding='utf-8'),ensure_ascii=False,separators=(',',':'))
