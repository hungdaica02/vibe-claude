"""Thu lời giảng thành mp3 trong web_app/voice/, kèm times.json: mốc thời gian từng từ để hình và chữ chạy theo lời.

  flutter test test/teach_test.dart --plain-name "kịch bản"   ghi danh sách lời vào build/voice.json
  pip install edge-tts
  python tool/make_voice.py                                    chỉ thu lời còn thiếu, xoá lời không dùng nữa

Giọng HoaiMy của Microsoft Edge, cần mạng. Chỉ gửi đi lời bài giảng. Dừng giữa chừng thì chạy lại là tiếp tục.
"""
import asyncio, json, os, re, sys, time
import edge_tts

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT, TIMES = 'web_app/voice', 'web_app/voice/times.json'
os.makedirs(OUT, exist_ok=True)
say = json.load(open('build/voice.json', encoding='utf-8'))
times = json.load(open(TIMES)) if os.path.exists(TIMES) else {}
times = {k: v for k, v in times.items() if k in say}
have = {f[:-4] for f in os.listdir(OUT) if f.endswith('.mp3')}
for k in have - say.keys():
    os.remove(f'{OUT}/{k}.mp3')
todo = [k for k in say if k not in have]
bad, odd, last = [], [], time.time()

def save():
    with open(TIMES + '.tmp', 'w') as h:
        json.dump(dict(sorted(times.items())), h, separators=(',', ':'))
    os.replace(TIMES + '.tmp', TIMES)

def align(text, marks):
    """Mốc bắt đầu (phần trăm giây) của từng từ, từ cách nhau bởi khoảng trắng."""
    words = [(m.start(), m.end()) for m in re.finditer(r'\S+', text)]
    at, pos, low = [None] * len(words), 0, text.lower()
    for t, w in marks:
        p = low.find(w.lower(), pos)
        if p < 0:
            continue
        pos = p + len(w)
        for i, (a, b) in enumerate(words):
            if a < pos and b > p and at[i] is None:
                at[i] = t
    hit = sum(x is not None for x in at)
    prev = 0
    for i, x in enumerate(at):
        prev = at[i] = prev if x is None else max(prev, x)
    return at, hit / max(1, len(words))

def guess(text, size):
    """Mốc ước lượng từ độ dài file (48 kbit/s) khi không có mốc thật: mỗi tiếng một nhịp, dấu câu nghỉ thêm."""
    words, at, t = text.split(), [], 0
    for w in words:
        at.append(t)
        t += (1 + .06 * len(w)) * (len(w) if w.strip('.,?!').isdigit() and len(w.strip('.,?!')) > 1 else 1) + (PAUSE_DOT if w[-1] in '.?!:' else PAUSE if w[-1] in ',;' else 0)
    total = size / 60 - HEAD - TAIL
    t -= PAUSE_DOT if words[-1][-1] in '.?!:' else 0
    return [round(HEAD + x * total / t) for x in at]

HEAD, TAIL, PAUSE, PAUSE_DOT = 10, 105, 1.5, 3  # chỉnh theo 68 file có mốc thật: lệch trung bình 0,11 giây

async def worker(q):
    global last, calm
    while q:
        await asyncio.sleep(max(0, calm - time.time()))
        k = q.pop(0)
        text = re.sub(r'\s*\n\s*', ', ', say[k])
        audio, marks = bytearray(), []
        try:
            async def pull():
                async for c in edge_tts.Communicate(text, 'vi-VN-HoaiMyNeural', rate='-18%', boundary='WordBoundary').stream():
                    if c['type'] == 'audio':
                        audio.extend(c['data'])
                    elif c['type'] == 'WordBoundary':
                        marks.append((round(c['offset'] / 1e5), c['text']))
            await asyncio.wait_for(pull(), 45)
            if len(audio) < 2000:
                raise ValueError('file quá ngắn')
        except Exception as e:
            # Máy chủ từ chối nghĩa là mình gọi quá dày: cả đội cùng nghỉ, lâu dần tới 5 phút.
            tries[k] = tries.get(k, 0) + 1
            if tries[k] < 12:
                q.insert(4, k)  # thử lại sớm để câu hỏi được thu trọn
            else:
                bad.append((say[k], repr(e)))
            if time.time() > calm:
                wait[0] = min(300, wait[0] * 1.6)
                calm = time.time() + wait[0]
            continue
        wait[0] = max(8, wait[0] * .8)
        with open(f'{OUT}/{k}.mp3.tmp', 'wb') as h:
            h.write(audio)
        os.replace(f'{OUT}/{k}.mp3.tmp', f'{OUT}/{k}.mp3')
        times[k], fit = align(text, marks)
        if fit < .6:
            odd.append((text, fit))
        if time.time() - last > 30:
            last = time.time()
            save()
            print(time.strftime('%H:%M:%S'), 'còn', len(q), 'từ chối', sum(tries.values()), flush=True)

calm, wait, tries = 0, [8], {}

async def main():
    q = list(todo)
    await asyncio.gather(*(worker(q) for _ in range(2)))

if __name__ == '__main__':
    for k in have & say.keys() - times.keys():
        times[k] = guess(say[k], os.path.getsize(f'{OUT}/{k}.mp3'))
    save()
    asyncio.run(main())
    save()
    mp3 = [f for f in os.listdir(OUT) if f.endswith('.mp3')]
    print(f'Thu {len(todo) - len(bad)}/{len(todo)} đoạn, tổng {len(mp3)} file, {sum(os.path.getsize(f"{OUT}/{f}") for f in mp3) / 1e6:.1f} MB, times.json {os.path.getsize(TIMES) / 1e3:.0f} KB, khớp kém {len(odd)}')
    for b in bad[:10] + odd[:10]:
        print('XEM', b)
    sys.exit(bool(bad))
