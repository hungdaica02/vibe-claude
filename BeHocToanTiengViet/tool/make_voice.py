"""Thu lời giảng của chế độ "Tự dạy" thành mp3 trong web_app/voice/.

  flutter test test/teach_test.dart --plain-name "kịch bản"   ghi danh sách lời vào build/voice.json
  pip install edge-tts
  python tool/make_voice.py                                    chỉ thu lời còn thiếu, xoá lời không dùng nữa

Giọng HoaiMy của Microsoft Edge, cần mạng. Chỉ gửi đi lời bài giảng.
"""
import asyncio, json, os, re, sys
import edge_tts

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT = 'web_app/voice'
os.makedirs(OUT, exist_ok=True)
say = json.load(open('build/voice.json', encoding='utf-8'))
have = {f[:-4] for f in os.listdir(OUT) if f.endswith('.mp3')}
for k in have - say.keys():
    os.remove(f'{OUT}/{k}.mp3')
todo = [k for k in say if k not in have]
bad = []

async def one(k, gate):
    async with gate:
        text = re.sub(r'\s*\n\s*', ', ', say[k])
        for turn in range(5):
            try:
                await asyncio.wait_for(edge_tts.Communicate(text, 'vi-VN-HoaiMyNeural', rate='-18%').save(f'{OUT}/{k}.tmp'), 60)
                if os.path.getsize(f'{OUT}/{k}.tmp') < 2000:
                    raise ValueError('file quá ngắn')
                os.replace(f'{OUT}/{k}.tmp', f'{OUT}/{k}.mp3')
                return
            except Exception as e:
                err = e
                await asyncio.sleep(2 * (turn + 1))
        bad.append((say[k], repr(err)))

async def main():
    gate = asyncio.Semaphore(8)
    await asyncio.gather(*(one(k, gate) for k in todo))

asyncio.run(main())
for f in os.listdir(OUT):
    if f.endswith('.tmp'):
        os.remove(f'{OUT}/{f}')
print(f'Thu {len(todo) - len(bad)}/{len(todo)} đoạn, tổng {len(os.listdir(OUT))} file, {sum(os.path.getsize(f"{OUT}/{f}") for f in os.listdir(OUT)) / 1e6:.1f} MB')
for b in bad[:10]:
    print('LỖI', b)
sys.exit(bool(bad))
