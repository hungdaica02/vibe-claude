"""Tạo tiếng tạm cho những lời chưa thu được bằng giọng chính (tool/make_voice.py), chạy ngay trên máy, không cần mạng.

  pip install piper-tts lameenc
  python tool/make_standin.py <đường dẫn vi_VN-vais1000-medium.onnx>

Giọng VAIS-1000 (CC BY 4.0) của Piper. Bài âm, vần lớp 1 (build/voice_best.json) không dùng giọng này vì đọc chưa chuẩn âm.
Tên các đoạn tạm ghi ở tool/standin.json; make_voice.py thu được đoạn nào bằng giọng chính thì thay đoạn đó.
Không chạy cùng lúc với make_voice.py vì cả hai cùng ghi times.json.
"""
import json, os, re, sys, time
from multiprocessing import Pool
import numpy as np

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tool')
from voice_guess import guess

OUT, TIMES, MARK = 'web_app/voice', 'web_app/voice/times.json', 'tool/standin.json'
voice = None


def start(path):
    global voice
    os.environ['OMP_NUM_THREADS'] = '1'
    import onnxruntime as ort
    from piper import PiperVoice
    voice = PiperVoice.load(path)
    opt = ort.SessionOptions()
    opt.intra_op_num_threads = 1
    voice.session = ort.InferenceSession(path, sess_options=opt, providers=['CPUExecutionProvider'])


def make(job):
    import lameenc
    from piper import SynthesisConfig
    name, text = job
    text = re.sub(r'\s*\n\s*', ', ', text)
    rate = voice.config.sample_rate
    parts = []
    for c in voice.synthesize(text, syn_config=SynthesisConfig(length_scale=1.7)):
        parts += [c.audio_int16_array, np.zeros(int(rate * .35), np.int16)]
    pcm = np.concatenate([np.zeros(int(rate * .05), np.int16)] + parts)
    enc = lameenc.Encoder()
    enc.set_bit_rate(24); enc.set_in_sample_rate(rate); enc.set_channels(1); enc.set_quality(2); enc.silence()
    data = bytes(enc.encode(pcm.tobytes()) + enc.flush())
    if len(pcm) < rate * .5 or len(data) < 900:
        return name, None, text
    with open(f'{OUT}/{name}.mp3.tmp', 'wb') as h:
        h.write(data)
    os.replace(f'{OUT}/{name}.mp3.tmp', f'{OUT}/{name}.mp3')
    return name, guess(job[1], len(pcm) / rate * 100, 8, 38), text


def save(path, data):
    with open(path + '.tmp', 'w') as h:
        json.dump(data, h, separators=(',', ':'), sort_keys=True)
    os.replace(path + '.tmp', path)


if __name__ == '__main__':
    say = json.load(open('build/voice.json', encoding='utf-8'))
    best = set(json.load(open('build/voice_best.json')))
    times = {k: v for k, v in json.load(open(TIMES)).items() if k in say}
    marks = set(json.load(open(MARK))) if os.path.exists(MARK) else set()
    have = {f[:-4] for f in os.listdir(OUT) if f.endswith('.mp3')}
    todo = [(k, v) for k, v in say.items() if k not in have and k not in best]
    limit, t, bad = int(sys.argv[2]) if len(sys.argv) > 2 else len(todo), time.time(), []
    with Pool(5, start, (sys.argv[1],)) as pool:
        for i, (k, at, text) in enumerate(pool.imap_unordered(make, todo[:limit], 8), 1):
            if at is None:
                bad.append(text)
                continue
            times[k] = at
            marks.add(k)
            if i % 1000 == 0:
                save(TIMES, times); save(MARK, sorted(marks))
                print(i, '/', len(todo), round(time.time() - t), 'giây', flush=True)
    save(TIMES, times); save(MARK, sorted(marks & say.keys()))
    print(f'Tạo {min(limit, len(todo)) - len(bad)}/{len(todo)} đoạn trong {time.time() - t:.0f} giây, lỗi {bad[:10]}')
