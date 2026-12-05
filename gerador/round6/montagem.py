"""Junta os quadros 3D (frames/) com legenda palavra por palavra, efeitos 2D e o áudio -> vídeo final.

uso: python3 montagem.py saida.mp4      |   python3 montagem.py --teste 12.5,40  (salva PNGs em preview/)
"""
import math, os, random, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from timeline import CAPS, SHOTS, FPS, TOTAL, wt, starts, ends

W, H = 1080, 1920
FD = os.path.join(HERE, '..', 'cinetico', 'fonts', 'poppins', 'files')
FONT = lambda w, s: ImageFont.truetype(os.path.join(FD, f'poppins-latin-{w}-normal.woff'), int(s))
YEL, PUR, WHT = (255, 214, 40), (190, 140, 255), (255, 255, 255)
CYAN = (90, 220, 255)


def cl(x):
    return max(0.0, min(1.0, x))


def eob(x):
    x = cl(x)
    return 1 + 2.7 * (x - 1) ** 3 + 1.7 * (x - 1) ** 2


def stroke_text(img, txt, cx, cy, size, fill, w=900, sw=None, scale=1.0, rot=0):
    f = FONT(w, size * scale)
    sw = sw or max(3, int(size * scale * 0.1))
    l, t, r, b = f.getbbox(txt, stroke_width=sw)
    lay = Image.new('RGBA', (r - l + 20, b - t + 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    d.text((10 - l, 10 - t), txt, font=f, fill=fill, stroke_width=sw, stroke_fill=(0, 0, 0))
    if rot:
        lay = lay.rotate(rot, expand=True, resample=Image.BICUBIC)
    sh = lay.split()[3].filter(ImageFilter.GaussianBlur(6))
    shadow = Image.new('RGBA', lay.size, (0, 0, 0, 0))
    shadow.putalpha(sh.point(lambda v: v * 0.5))
    x, y = int(cx - lay.width / 2), int(cy - lay.height / 2)
    img.paste(shadow, (x + 4, y + 6), shadow)
    img.paste(lay, (x, y), lay)


def caption(img, t):
    for a, b, txt, col in CAPS:
        if a <= t < b:
            fill = {'y': YEL, 'p': PUR, 'w': WHT}[col]
            s = 1 + 0.18 * (1 - eob((t - a) / 0.12))
            stroke_text(img, txt, W / 2, 330, 96, fill, scale=s)
            return


def clock_box(img, txt, cx, cy, size=150, p=1.0):
    if p <= 0:
        return
    d = ImageDraw.Draw(img)
    f = FONT(900, size * (0.8 + 0.2 * eob(p)))
    l, t, r, b = d.textbbox((0, 0), txt, font=f)
    w, h = r - l + 70, b - t + 50
    d.rounded_rectangle([cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2], radius=26, fill=(14, 18, 28),
                        outline=(40, 60, 80), width=6)
    d.text((cx, cy), txt, font=f, fill=CYAN, anchor='mm')


def bubble(img, txt, cx, cy, p, size=46, tail=(-1, 1)):
    if p <= 0:
        return
    d = ImageDraw.Draw(img)
    f = FONT(800, size)
    lines = txt.split('\n')
    ws = [d.textlength(l_, font=f) for l_ in lines]
    w, h = max(ws) + 70, len(lines) * size * 1.25 + 46
    s = eob(p)
    w, h = w * s, h * s
    d.polygon([(cx + tail[0] * 40, cy + h / 2 - 8), (cx + tail[0] * 120, cy + h / 2 + 70), (cx + tail[0] * 110, cy + h / 2 - 8)],
              fill=WHT, outline=(0, 0, 0))
    d.rounded_rectangle([cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2], radius=36, fill=WHT, outline=(0, 0, 0),
                        width=6)
    if p > 0.6:
        for k, l_ in enumerate(lines):
            d.text((cx, cy - h / 2 + 23 + size * 0.62 + k * size * 1.25), l_, font=f, fill=(20, 20, 20), anchor='mm')


def confetti(img, t, t0, n=90):
    if t < t0:
        return
    d = ImageDraw.Draw(img)
    rnd = random.Random(3)
    cols = [YEL, PUR, (255, 90, 110), CYAN, (120, 230, 120)]
    for k in range(n):
        x0, sp, ph = rnd.uniform(0, W), rnd.uniform(380, 700), rnd.uniform(0, 6)
        y = -60 + (t - t0) * sp - rnd.uniform(0, 500)
        if y < -40 or y > H:
            continue
        x = x0 + 40 * math.sin((t - t0) * 3 + ph)
        a = (t - t0) * 6 + ph
        w_, h_ = 22 * abs(math.cos(a)) + 4, 12
        d.polygon([(x - w_, y - h_), (x + w_, y - h_ + 6), (x + w_, y + h_), (x - w_, y + h_ - 6)], fill=cols[k % 5])


def like_bell(img, t, t0):
    d = ImageDraw.Draw(img)
    for k, (cx, col) in enumerate(((330, (40, 110, 235)), (750, (235, 40, 50)))):
        p = eob((t - t0 - k * 0.2) / 0.35)
        if p <= 0:
            continue
        s = 130 * p
        cy = 1330 + 10 * math.sin(t * 4 + k)
        d.rounded_rectangle([cx - s, cy - s, cx + s, cy + s], radius=50 * p, fill=col, outline=WHT, width=8)
        if p < 0.7:
            continue
        if k == 0:  # joinha
            d.rounded_rectangle([cx - 55, cy - 10, cx + 60, cy + 75], radius=18, fill=WHT)
            d.rounded_rectangle([cx - 90, cy - 5, cx - 62, cy + 75], radius=8, fill=WHT)
            d.polygon([(cx - 40, cy - 8), (cx - 5, cy - 85), (cx + 25, cy - 80), (cx + 15, cy - 8)], fill=WHT)
        else:  # sino
            d.pieslice([cx - 60, cy - 85, cx + 60, cy + 35], 180, 360, fill=WHT)
            d.polygon([(cx - 60, cy - 25), (cx + 60, cy - 25), (cx + 80, cy + 40), (cx - 80, cy + 40)], fill=WHT)
            d.ellipse([cx - 18, cy + 40, cx + 18, cy + 72], fill=WHT)
            d.ellipse([cx - 10, cy - 100, cx + 10, cy - 80], fill=WHT)


def overlays(img, t):
    name = next((s[0] for s in SHOTS if s[1] <= t < s[2]), 'cta')
    if name == 'boneca':
        ta = wt(5, 'apito')
        if t > ta - 0.1:
            stroke_text(img, 'PRIIII!', 760, 1100, 80, WHT, scale=eob((t - ta + 0.1) / 0.2), rot=12)
        tt = wt(5, 'três')
        if t > tt:
            n = min(3, 1 + int((t - tt) / 0.35))
            clock_box(img, f'0{n}s', 300, 1500, 120, cl((t - tt) / 0.2))
    elif name == 'contou':
        for k, key in enumerate(('um', 'dois', 'três')):
            a = wt(6, key)
            b = wt(6, ('dois', 'três', 'e')[k]) if k < 2 else wt(6, 'corria')
            if a <= t < b:
                clock_box(img, str(k + 1), W / 2, 1450, 230, cl((t - a) / 0.15))
    elif name == 'piada':
        tp = wt(9, 'contou')
        tq = wt(9, 'piada', end=True) + 0.15
        if t < tq:
            bubble(img, 'O que o zero\ndisse pro oito?', 600, 1150, cl((t - tp) / 0.3), 50)
        else:
            bubble(img, 'Que cinto bonito!', 600, 1150, cl((t - tq) / 0.25), 56)
    elif name == 'riram':
        t1 = wt(10, 'riu')
        rnd = random.Random(5)
        for k in range(7):
            a = t1 + k * 0.25
            if t > a:
                stroke_text(img, 'KKKK', rnd.uniform(200, 880), rnd.uniform(650, 1500), rnd.uniform(60, 100),
                            (YEL, WHT, PUR)[k % 3], scale=eob((t - a) / 0.2), rot=rnd.uniform(-20, 20))
        tm = wt(10, 'mexeu')
        if t > tm:
            stroke_text(img, 'SE MEXERAM!', W / 2, 1650, 90, (255, 80, 90), scale=eob((t - tm) / 0.25))
    elif name == 'parado':
        confetti(img, t, SHOTS[[s[0] for s in SHOTS].index('parado')][1])
    elif name == 'cta':
        like_bell(img, t, wt(13, 'curte') - 0.1)
        tm = wt(13, 'não')
        if t > tm:
            stroke_text(img, 'shhh…', W / 2, 1620, 80, WHT, scale=eob((t - tm) / 0.25))


def load_frame(t):
    fi = min(int(round(t * FPS)), int(TOTAL * FPS) - 1)
    p = os.path.join(HERE, 'frames', f'{fi:05d}.png')
    if not os.path.exists(p):
        return Image.new('RGB', (W, H), (30, 30, 30))
    return Image.open(p).convert('RGB').resize((W, H), Image.LANCZOS)


def compose(fi):
    t = fi / FPS
    img = load_frame(t)
    overlays(img, t)
    caption(img, t)
    return np.asarray(img, np.uint8).tobytes()


def main():
    args = sys.argv[1:]
    if '--teste' in args:
        os.makedirs(os.path.join(HERE, 'preview'), exist_ok=True)
        for s in args[args.index('--teste') + 1].split(','):
            t = float(s)
            img = load_frame(t)
            overlays(img, t)
            caption(img, t)
            img.save(os.path.join(HERE, 'preview', f'm{t:05.2f}.png'))
        return
    out = args[0]
    N = int(TOTAL * FPS)
    ff = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}',
                           '-r', str(FPS), '-i', '-', '-i', os.path.join(HERE, 'audio', 'mix.wav'),
                           '-c:v', 'libx264', '-preset', 'medium', '-crf', '19', '-pix_fmt', 'yuv420p',
                           '-c:a', 'aac', '-b:a', '192k', '-shortest', out], stdin=subprocess.PIPE)
    with Pool(3) as pool:
        for b in pool.imap(compose, range(N), chunksize=4):
            ff.stdin.write(b)
    ff.stdin.close()
    ff.wait()


if __name__ == '__main__':
    main()
