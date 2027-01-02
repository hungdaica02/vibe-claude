"""Thu sẵn lời giảng của "Tự dạy" bằng Piper, chạy ngay trên máy, không gửi gì ra ngoài.
  1. flutter test --no-pub tool/voice_list.dart        -> build/voice/list.json
  2. python tool/build_voice.py <thư mục giọng> [số tiến trình]   -> assets/book/v/*.bin
Thư mục giọng có lib/ (pip piper-tts), lame/ (pip lameenc) và v/ với hai giọng:
  vi_VN-vais1000-medium (VAIS1000, CC BY 4.0), en_US-ljspeech-medium (LJ Speech, phạm vi công cộng).
Lời đã thu nằm ở build/voice/clips nên chạy lại chỉ thu phần mới."""
import sys,os,json,re,struct,time,warnings
from multiprocessing import Pool
T=os.path.abspath(sys.argv[1]); OUT='build/voice/clips'; SCALE={'vi':1.15,'en':1.25}
def start():
    global V
    warnings.simplefilter('ignore'); sys.path[:0]=[T+'/lib',T+'/lame']
    import onnxruntime as o; make=o.SessionOptions
    def opt(): x=make(); x.intra_op_num_threads=2; return x
    o.SessionOptions=opt
    from piper import PiperVoice
    V={l:PiperVoice.load(f'{T}/v/{f}.onnx') for l,f in (('vi','vi_VN-vais1000-medium'),('en','en_US-ljspeech-medium'))}
def spoken(l,t):
    if t.strip()=='-': return 'no word.'  # đáp án "không điền gì"
    if l=='en' and '=' in t:
        t=re.sub(r'(?<=\w) - (?=\w)',' minus ',t)
        t=t.replace('=','equals') if re.search(r'\+|minus|%',t) else re.sub(r'[."”]*\s*=\s*',', ',t)
    t=t.replace('Nghĩa là: ','Có nghĩa là ')   # nghe rõ hơn hẳn khi thử bằng máy nhận dạng giọng nói
    t=re.sub(r'["“”]','',t).strip(' ,')
    return t if re.search(r'[.!?]$',t) else t+'.'
def one(a):
    import numpy as np,lameenc
    from piper import SynthesisConfig
    i,l,t=a; f=f'{OUT}/{i}.mp3'
    if os.path.exists(f): return 0
    s=np.concatenate([c.audio_int16_array for c in V[l].synthesize(spoken(l,t),syn_config=SynthesisConfig(length_scale=SCALE[l],**({'noise_scale':.4,'noise_w_scale':.5} if l=='vi' else {})))])
    loud=np.flatnonzero(np.abs(s.astype(int))>250)
    if not len(loud): raise ValueError(f'im lặng: {a}')
    s=np.concatenate([np.zeros(1100,np.int16),s[max(0,loud[0]-2500):loud[-1]+2500],np.zeros(1700,np.int16)])
    e=lameenc.Encoder(); e.set_bit_rate(32); e.set_in_sample_rate(22050); e.set_out_sample_rate(22050); e.set_channels(1); e.set_quality(2); e.silence()
    d=bytes(e.encode(s.tobytes())+e.flush())
    open(f+'.tmp','wb').write(d); os.replace(f+'.tmp',f); return 1
if __name__=='__main__':
    P=json.load(open('build/voice/list.json',encoding='utf-8')); os.makedirs(OUT,exist_ok=True)
    J=sorted({(i,*x) for d in P.values() for i,x in d.items()}); t=time.time(); n=0
    with Pool(int(sys.argv[2]) if len(sys.argv)>2 else 3,start) as p:
        for k,x in enumerate(p.imap_unordered(one,J,chunksize=20)):
            n+=x
            if k%2000==0: print(k,len(J),round(time.time()-t),'s',flush=True)
    D='assets/book/v'; os.makedirs(D,exist_ok=True); size=0
    for f in os.listdir(D):
        if f[:-4] not in P: os.remove(f'{D}/{f}')
    for p,d in P.items():
        ix={}; b=b''
        for i in d: c=open(f'{OUT}/{i}.mp3','rb').read(); ix[i]=[len(b),len(c)]; b+=c
        h=json.dumps(ix,separators=(',',':')).encode(); x=struct.pack('<I',len(h))+h+b; size+=len(x); f=f'{D}/{p}.bin'
        if not os.path.exists(f) or open(f,'rb').read()!=x: open(f,'wb').write(x)   # gói không đổi thì giữ nguyên, khỏi khoá lại
    print('thu mới',n,'trong',round(time.time()-t),'s;',len(P),'gói',round(size/1e6,1),'MB, to nhất',max(os.path.getsize(f'{D}/{f}') for f in os.listdir(D)))
