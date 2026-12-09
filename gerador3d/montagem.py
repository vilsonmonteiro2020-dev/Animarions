"""Junta quadros renderizados + legendas palavra a palavra + sobreposições + áudio -> vídeo final.
Uso: python3 montagem.py saida.mp4 [quadro_ini quadro_fim]"""
import os, sys, re, subprocess, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tempo import WORDS, LINES, starts, ends, FPS, NFRAMES, wt

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1080, 1920
F_CAP = ImageFont.truetype(os.path.join(HERE, 'fontes', 'montserrat-800.ttf'), 76)
F_NUM = ImageFont.truetype(os.path.join(HERE, 'fontes', 'montserrat-900.ttf'), 96)
YEL, PUR = (255, 214, 40), (190, 140, 255)

CAPS = []  # (t0, t1, texto, cor)
for i, ws in enumerate(WORDS):
    keys = [k.lower() for k in LINES[i]['key']]
    col = YEL if i % 2 == 0 else PUR
    for j, w in enumerate(ws):
        txt = re.sub(r"[^\wÀ-ÿ\-]", '', w['w'])
        t0 = starts[i] + w['s']
        t1 = starts[i] + ws[j + 1]['s'] if j + 1 < len(ws) else ends[i] + 0.3
        if i + 1 < len(starts):
            t1 = min(t1, starts[i + 1] + WORDS[i + 1][0]['s'])
        CAPS.append((t0, t1, txt, col if txt.lower() in keys else (255, 255, 255)))

_cache = {}


def cap_img(txt, col):
    k = (txt, col)
    if k not in _cache:
        bb = F_CAP.getbbox(txt, stroke_width=9)
        im = Image.new('RGBA', (bb[2] - bb[0] + 40, bb[3] - bb[1] + 50), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        # sombra
        sh = Image.new('RGBA', im.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((20 - bb[0] + 4, 20 - bb[1] + 7), txt, font=F_CAP, fill=(0, 0, 0, 150), stroke_width=9,
                                stroke_fill=(0, 0, 0, 150))
        sh = sh.filter(ImageFilter.GaussianBlur(4))
        im.alpha_composite(sh)
        d.text((20 - bb[0], 20 - bb[1]), txt, font=F_CAP, fill=col + (255,), stroke_width=9, stroke_fill=(0, 0, 0, 255))
        _cache[k] = im
    return _cache[k]


def caption(img, T):
    for t0, t1, txt, col in CAPS:
        if t0 <= T < t1:
            im = cap_img(txt, col)
            a = min(1.0, (T - t0) / 0.09)
            s = 1.18 - 0.18 * (1 - (1 - a) ** 2)
            if abs(s - 1) > 0.01:
                im = im.resize((int(im.width * s), int(im.height * s)), Image.LANCZOS)
            img.alpha_composite(im, (W // 2 - im.width // 2, 330 - im.height // 2))
            return


def contador(img, T):
    """'300 m' caindo (como o '30 m' do original)."""
    a, b = wt(13, 'Trezentos') - 0.1, starts[14] - 0.1
    if not (a <= T < b):
        return
    f = (T - a) / (b - a)
    v = int(300 * (1 - f) ** 1.3)
    txt = f'{v} m'
    d = ImageDraw.Draw(img)
    x, y = 150, 560
    d.text((x, y), txt, font=F_NUM, fill=(94, 224, 255, 255), stroke_width=8, stroke_fill=(10, 30, 60, 255), anchor='lm')
    for k in range(10):  # linha pontilhada
        yy = y + 70 + k * 34
        d.rounded_rectangle((x + 10, yy, x + 22, yy + 18), 5, fill=(94, 224, 255, 230))


def icon(kind, size):
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = size
    if kind == 'like':
        d.rounded_rectangle((6, 6, s - 6, s - 6), s // 6, fill=(30, 30, 30, 255), outline=(255, 255, 255, 255), width=8)
        u = s / 100
        d.rounded_rectangle((26 * u, 46 * u, 38 * u, 78 * u), 3 * u, fill='white')
        d.rounded_rectangle((42 * u, 44 * u, 76 * u, 78 * u), 8 * u, fill='white')
        d.polygon([(42 * u, 48 * u), (54 * u, 22 * u), (62 * u, 24 * u), (60 * u, 46 * u)], fill='white')
    else:
        d.rounded_rectangle((6, 6, s - 6, s - 6), s // 6, fill=(232, 72, 72, 255), outline=(255, 255, 255, 255), width=8)
        u = s / 100
        d.pieslice((30 * u, 24 * u, 70 * u, 64 * u), 180, 360, fill='white')
        d.rectangle((30 * u, 44 * u, 70 * u, 64 * u), fill='white')
        d.polygon([(24 * u, 70 * u), (30 * u, 60 * u), (70 * u, 60 * u), (76 * u, 70 * u)], fill='white')
        d.ellipse((44 * u, 70 * u, 56 * u, 80 * u), fill='white')
        d.ellipse((46 * u, 17 * u, 54 * u, 25 * u), fill='white')
    return im


ICONS = {k: icon(k, 220) for k in ('like', 'sino')}


def cta(img, T):
    for kind, t0, x in (('like', wt(17, 'Curte'), 250), ('sino', wt(17, 'inscreve'), 830)):
        if T < t0:
            continue
        a = min(1.0, (T - t0) / 0.25)
        s = 0.2 + 0.8 * (1 + 0.25 * math.sin(a * math.pi)) * a
        wob = math.sin((T - t0) * 9) * 8 * max(0, 1 - (T - t0) / 1.2) if kind == 'sino' else 0
        im = ICONS[kind].resize((max(8, int(220 * s)),) * 2, Image.LANCZOS).rotate(wob, resample=Image.BICUBIC, expand=True)
        img.alpha_composite(im, (x - im.width // 2, 640 - im.height // 2))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'videos', 'a-cada-100-anos-gravidade.mp4')
    a = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    b = int(sys.argv[3]) if len(sys.argv) > 3 else NFRAMES
    mix = os.path.join(HERE, 'build', 'mix.wav')
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
           '-ss', f'{a / FPS:.3f}', '-t', f'{(b - a) / FPS:.3f}', '-i', mix,
           '-c:v', 'libx264', '-preset', 'slow', '-crf', '15', '-profile:v', 'high', '-pix_fmt', 'yuv420p',
           '-x264-params', 'aq-mode=3', '-c:a', 'aac', '-b:a', '256k', '-ar', '48000',
           '-af', 'loudnorm=I=-14:TP=-1.2:LRA=11', '-movflags', '+faststart', '-shortest', out]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    import cenas  # só para os cortes (motion blur não atravessa corte)
    cuts = {int(round(t0 * FPS)) for t0, fn, t1 in cenas.shot_table()}
    last, prev = None, None
    for f in range(a, b):
        path = os.path.join(HERE, 'build', 'quadros', f'{f:05d}.png')
        if os.path.exists(path):
            fr = Image.open(path).convert('RGB').resize((W, H), Image.LANCZOS)
            fr = fr.filter(ImageFilter.UnsharpMask(radius=1.6, percent=55, threshold=2))
            cur = np.asarray(fr, np.float32)
            if prev is not None and f not in cuts:  # motion blur leve (mistura com o quadro anterior)
                fr = Image.fromarray(np.clip(cur * 0.7 + prev * 0.3, 0, 255).astype(np.uint8))
            prev = cur
            last = fr
        else:
            fr = last if last is not None else Image.new('RGB', (W, H))
        img = fr.convert('RGBA')
        T = f / FPS
        contador(img, T)
        cta(img, T)
        caption(img, T)
        p.stdin.write(img.convert('RGB').tobytes())
    p.stdin.close()
    p.wait()
    print('ok', out)


if __name__ == '__main__':
    main()
