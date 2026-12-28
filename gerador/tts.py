import asyncio, json, sys, os, edge_tts
OUT = sys.argv[1]
LINES = json.load(open(os.path.join(os.path.dirname(__file__), f"lines{os.environ.get('PARTE', '')}.json")))
async def one(i, text):
    c = edge_tts.Communicate(text, "pt-BR-AntonioNeural", rate="+8%", boundary="WordBoundary",
                             proxy=os.environ.get("HTTPS_PROXY"))
    audio = b""; words = []
    async for ch in c.stream():
        if ch["type"] == "audio": audio += ch["data"]
        elif ch["type"] == "WordBoundary":
            words.append({"w": ch["text"], "s": ch["offset"]/1e7, "d": ch["duration"]/1e7})
    open(f"{OUT}/l{i:02d}.mp3", "wb").write(audio)
    return words
async def main():
    res = []
    for i, l in enumerate(LINES):
        for tent in range(6):  # o serviço às vezes derruba a conexão
            try:
                res.append(await one(i, l["text"])); break
            except Exception as e:
                print(i, tent, type(e).__name__)
                if tent == 5: raise
                await asyncio.sleep(2 * 2 ** tent)
    json.dump(res, open(f"{OUT}/words.json", "w"), ensure_ascii=False, indent=0)
asyncio.run(main())
