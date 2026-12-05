"""Gera a narração (edge-tts) e os tempos de cada palavra -> audio/lNN.mp3 + audio/words.json"""
import asyncio, json, os, edge_tts
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "audio"); os.makedirs(OUT, exist_ok=True)
LINES = json.load(open(os.path.join(HERE, "lines.json")))
VOZ = os.environ.get("VOZ", "pt-BR-ThalitaMultilingualNeural")  # voz mais humana
RATE = os.environ.get("RATE", "+14%")
PROXY = os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy")
async def one(i, text):
    c = edge_tts.Communicate(text, VOZ, rate=RATE, boundary="WordBoundary", proxy=PROXY)
    audio = b""; words = []
    async for ch in c.stream():
        if ch["type"] == "audio": audio += ch["data"]
        elif ch["type"] == "WordBoundary":
            words.append({"w": ch["text"], "s": ch["offset"]/1e7, "d": ch["duration"]/1e7})
    open(f"{OUT}/l{i:02d}.mp3", "wb").write(audio)
    return words
async def main():
    res = [await one(i, l["text"]) for i, l in enumerate(LINES)]
    json.dump(res, open(f"{OUT}/words.json", "w"), ensure_ascii=False, indent=0)
asyncio.run(main())
