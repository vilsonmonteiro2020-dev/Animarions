"""Gera a narração (uma faixa por fala) com marcação de tempo palavra a palavra."""
import asyncio, json, os, edge_tts
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'build', 'audio'); os.makedirs(OUT, exist_ok=True)
PROXY = os.environ.get('HTTPS_PROXY') or os.environ.get('https_proxy')
VOZ, RATE, PITCH = 'pt-BR-AntonioNeural', '+22%', '+4Hz'
LINES = json.load(open(os.path.join(HERE, 'falas.json')))

async def one(i, text):
    for tent in range(5):
        try:
            c = edge_tts.Communicate(text, VOZ, rate=RATE, pitch=PITCH, boundary='WordBoundary', proxy=PROXY)
            audio, words = b'', []
            async for ch in c.stream():
                if ch['type'] == 'audio': audio += ch['data']
                elif ch['type'] == 'WordBoundary':
                    words.append({'w': ch['text'], 's': ch['offset'] / 1e7, 'd': ch['duration'] / 1e7})
            open(f'{OUT}/l{i:02d}.mp3', 'wb').write(audio)
            return words
        except Exception as e:
            print('retry', i, e); await asyncio.sleep(3)
    raise SystemExit('tts falhou')

async def main():
    res = [await one(i, l['text']) for i, l in enumerate(LINES)]
    json.dump(res, open(f'{OUT}/words.json', 'w'), ensure_ascii=False, indent=0)
asyncio.run(main())
