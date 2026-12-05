"""Tipografia cinética: fundo branco, letras vermelhas, formas 3D e câmera fluida. Saída 1080x1920.

uso: python3 render.py [saida.mp4] [--frames 10,50,...]  (com --frames salva PNGs de teste)
"""
import functools, math, os, random, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from timeline import SCENES, CUTS, TOTAL, starts, ends, wt, WORDS

HERE = os.path.dirname(os.path.abspath(__file__))
W, H, FPS = 1080, 1920, 30
BG = (244, 243, 240)
GRID = (229, 227, 223)
RED = (226, 18, 22)
INK = (18, 18, 18)
GRAY = (140, 138, 134)
LIGHT = (205, 203, 199)

# ------------------------------------------------------------------ fontes
FD = os.path.join(HERE, 'fonts')
MONO = '/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Bold.ttf'


@functools.lru_cache(maxsize=None)
def F(kind, w, size):
    size = max(6, int(size))
    if kind == 'u':
        return ImageFont.truetype(os.path.join(FD, 'unbounded', 'files', f'unbounded-latin-{w}-normal.woff'), size)
    if kind == 'p':
        return ImageFont.truetype(os.path.join(FD, 'poppins', 'files', f'poppins-latin-{w}-normal.woff'), size)
    return ImageFont.truetype(MONO, size)


# ------------------------------------------------------------------ easing
def cl(x):
    return 0.0 if x < 0 else 1.0 if x > 1 else x


def eo(x):
    x = cl(x)
    return 1 - (1 - x) ** 3


def eio(x):
    x = cl(x)
    return x * x * (3 - 2 * x)


def eob(x):
    x = cl(x)
    c1 = 1.9
    return 1 + (c1 + 1) * (x - 1) ** 3 + c1 * (x - 1) ** 2


def lerp(a, b, x):
    return a + (b - a) * x


def prog(t, t0, d):
    return cl((t - t0) / d)


# ------------------------------------------------------------------ texto
@functools.lru_cache(maxsize=1500)
def runs_layer(runs, kind, w, size, track=0):
    """runs: ((texto, cor), ...) -> camada RGBA justa."""
    f = F(kind, w, size)
    asc, desc = f.getmetrics()
    widths = [f.getlength(tx) + track * len(tx) for tx, _ in runs]
    tw = int(sum(widths)) + 4
    pad = int(size * 0.25)
    img = Image.new('RGBA', (tw + 2 * pad, asc + desc + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = pad
    for (tx, col), wd in zip(runs, widths):
        if track:
            for ch in tx:
                d.text((x, pad), ch, font=f, fill=col)
                x += f.getlength(ch) + track
        else:
            d.text((x, pad), tx, font=f, fill=col)
            x += wd
    return img


def text_w(runs, kind, w, size):
    f = F(kind, w, size)
    return sum(f.getlength(tx) for tx, _ in runs)


def blit(canvas, layer, x, y, anchor='c', alpha=1.0, blur=0.0, rot=0.0, sx=1.0, sy=1.0):
    if alpha <= 0.01:
        return
    L = layer
    if sx != 1 or sy != 1:
        L = L.resize((max(1, int(L.width * sx)), max(1, int(L.height * sy))), Image.BICUBIC)
    if rot:
        L = L.rotate(rot, expand=True, resample=Image.BICUBIC)
    if blur > 0.6:
        pad = int(blur * 2.5)
        big = Image.new('RGBA', (L.width + 2 * pad, L.height + 2 * pad), (0, 0, 0, 0))
        big.paste(L, (pad, pad))
        L = big.filter(ImageFilter.GaussianBlur(blur))
    if alpha < 0.999:
        a = np.asarray(L.getchannel('A'), np.float32) * alpha
        L = L.copy()
        L.putalpha(Image.fromarray(a.astype(np.uint8)))
    if anchor == 'c':
        px, py = x - L.width / 2, y - L.height / 2
    elif anchor == 'l':
        px, py = x - (layer.height * 0.25 if False else 0), y - L.height / 2
    else:  # 'r'
        px, py = x - L.width, y - L.height / 2
    canvas.paste(L, (int(round(px)), int(round(py))), L)


def T(canvas, runs, x, y, size, t, t0, kind='u', w=900, anchor='c', mode='pop', dur=0.38, track=0, maxw=None,
      out=None):
    """Texto animado. mode: pop (escala com blur), up (sobe), slide (vem da esquerda), cut (aparece seco)."""
    if isinstance(runs, str):
        runs = ((runs, INK),)
    if maxw:
        tw = text_w(runs, kind, w, size)
        if tw > maxw:
            size = size * maxw / tw
    p = (t - t0) / dur
    if p <= 0:
        return
    alpha, blur, dx, dy, sc = 1.0, 0.0, 0.0, 0.0, 1.0
    if mode == 'pop':
        sc = lerp(1.55, 1.0, eob(p))
        alpha = cl(p * 3)
        blur = (1 - eo(p)) * 14
    elif mode == 'up':
        dy = (1 - eo(p)) * 70
        alpha = cl(p * 2)
        blur = (1 - eo(p)) * 8
    elif mode == 'slide':
        dx = -(1 - eo(p)) * 160
        alpha = cl(p * 2)
        blur = (1 - eo(p)) * 10
    elif mode == 'smash':
        sc = lerp(3.2, 1.0, eo(p * 1.4))
        alpha = cl(p * 4)
        blur = (1 - eo(p * 1.4)) * 22
    if out is not None and t > out:
        q = cl((t - out) / 0.25)
        alpha *= 1 - q
        blur += q * 12
        dy -= eo(q) * 40
    lay = runs_layer(tuple(runs), kind, w, int(size * sc), track)
    blit(canvas, lay, x + dx, y + dy, anchor=anchor, alpha=alpha, blur=blur)


def typed(full, t, t0, t1):
    n = int(len(full) * cl((t - t0) / max(0.01, t1 - t0)))
    return full[:n]


# ------------------------------------------------------------------ formas
def grid_bg(cam_x=0, cam_y=0, step=72):
    img = Image.new('RGB', (W, H), BG)
    d = ImageDraw.Draw(img)
    ox, oy = int(cam_x) % step, int(cam_y) % step
    for x in range(-step + ox, W + step, step):
        d.line([(x, 0), (x, H)], fill=GRID, width=2)
    for y in range(-step + oy, H + step, step):
        d.line([(0, y), (W, y)], fill=GRID, width=2)
    return img


@functools.lru_cache(maxsize=4)
def burst_layer(n=110, seed=3, r0=300, r1=1300):
    rnd = random.Random(seed)
    S = 2 * r1
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    for k in range(n):
        a = k / n * 2 * math.pi + rnd.uniform(-0.02, 0.02)
        ra = r0 + rnd.uniform(0, 260)
        rb = ra + rnd.uniform(180, 620)
        d.line([(c + ra * math.cos(a), c + ra * math.sin(a)), (c + rb * math.cos(a), c + rb * math.sin(a))],
               fill=RED + (255,), width=rnd.choice([2, 3, 3, 5]))
    return img


def burst(canvas, cx, cy, t, t0, alpha=0.55, speed=6):
    p = cl((t - t0) / 0.5)
    if p <= 0:
        return
    L = burst_layer()
    s = lerp(0.55, 1.0, eo(p))
    rot = (t - t0) * speed
    blit(canvas, L, cx, cy, alpha=alpha * eo(p), rot=rot, sx=s, sy=s)


def ring(d, cx, cy, r, col=LIGHT, w=3):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=col, width=w)


def rrect(d, box, r=18, outline=INK, fill=None, w=4):
    d.rounded_rectangle(box, radius=r, outline=outline, fill=fill, width=w)


def corners(d, x0, y0, x1, y1, L=60, col=GRAY, w=4):
    for (x, y, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        d.line([(x, y), (x + sx * L, y)], fill=col, width=w)
        d.line([(x, y), (x, y + sy * L)], fill=col, width=w)


def check(d, cx, cy, r, p):
    if p <= 0:
        return
    rr = r * eob(p)
    d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=RED)
    if p > 0.4:
        d.line([(cx - rr * 0.45, cy), (cx - rr * 0.1, cy + rr * 0.38), (cx + rr * 0.5, cy - rr * 0.35)],
               fill=(255, 255, 255), width=max(2, int(r * 0.28)), joint='curve')


def arrow(d, x0, y0, x1, y1, p, col=INK, w=4):
    if p <= 0:
        return
    xe, ye = lerp(x0, x1, eo(p)), lerp(y0, y1, eo(p))
    d.line([(x0, y0), (xe, ye)], fill=col, width=w)
    a = math.atan2(ye - y0, xe - x0)
    for s in (2.6, -2.6):
        d.line([(xe, ye), (xe + 16 * math.cos(a + s), ye + 16 * math.sin(a + s))], fill=col, width=w)


def wavy(d, pts, p, amp=14, freq=0.07, col=RED, w=9):
    """linha vermelha ondulada riscando um caminho (lista de pontos) até a fração p."""
    if p <= 0:
        return
    seg = []
    total = sum(math.dist(pts[k], pts[k + 1]) for k in range(len(pts) - 1))
    lim = total * eo(p)
    acc = 0
    for k in range(len(pts) - 1):
        (xa, ya), (xb, yb) = pts[k], pts[k + 1]
        L = math.dist(pts[k], pts[k + 1])
        nx, ny = -(yb - ya) / L, (xb - xa) / L
        s = 0
        while s <= L and acc + s <= lim:
            u = s / L
            o = amp * math.sin((acc + s) * freq)
            seg.append((xa + (xb - xa) * u + nx * o, ya + (yb - ya) * u + ny * o))
            s += 4
        acc += L
    if len(seg) > 1:
        d.line(seg, fill=col, width=w, joint='curve')


def stamp(canvas, text, x, y, t, t0, size=46, rot=-11):
    p = cl((t - t0) / 0.28)
    if p <= 0:
        return
    f = F('u', 900, size)
    tw = int(f.getlength(text))
    L = Image.new('RGBA', (tw + 70, size + 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(L)
    rrect(d, [6, 6, L.width - 6, L.height - 6], r=14, outline=RED, w=7)
    d.text((35, 20), text, font=f, fill=RED)
    s = lerp(2.6, 1.0, eo(p))
    blit(canvas, L, x, y, rot=rot, sx=s, sy=s, alpha=cl(p * 2.5), blur=(1 - p) * 6)


def node(canvas, d, cx, cy, w, h, title, sub, t, t0, red=False, filled=False):
    p = cl((t - t0) / 0.3)
    if p <= 0:
        return
    s = eob(p)
    ww, hh = w * s, h * s
    box = [cx - ww / 2, cy - hh / 2, cx + ww / 2, cy + hh / 2]
    if filled:
        d.rounded_rectangle(box, radius=14, fill=RED)
    else:
        rrect(d, box, r=14, outline=RED if red else INK, w=4, fill=(255, 255, 255))
    if p > 0.5:
        col = (255, 255, 255) if filled else (RED if red else INK)
        if sub:
            T(canvas, ((title, col),), cx, cy - 14, 34, t, t0 + 0.1, w=800, mode='cut', maxw=w - 30)
            T(canvas, ((sub, GRAY if not filled else (255, 220, 220)),), cx, cy + 30, 22, t, t0 + 0.1, kind='m', w=0,
              mode='cut', maxw=w - 30)
        else:
            T(canvas, ((title, col),), cx, cy, 34, t, t0 + 0.1, w=800, mode='cut', maxw=w - 30)


# ------------------------------------------------------------------ 3D
def shape(name):
    if name == 'cube':
        V = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        E = [(a, b) for a in range(8) for b in range(a + 1, 8) if sum(V[a][k] != V[b][k] for k in range(3)) == 1]
    elif name == 'octa':
        V = [(1.3, 0, 0), (-1.3, 0, 0), (0, 1.3, 0), (0, -1.3, 0), (0, 0, 1.3), (0, 0, -1.3)]
        E = [(a, b) for a in range(6) for b in range(a + 1, 6) if a // 2 != b // 2]
    elif name == 'tetra':
        V = [(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)]
        E = [(a, b) for a in range(4) for b in range(a + 1, 4)]
    else:  # anel (torus simplificado como círculo inclinado)
        V = [(1.3 * math.cos(k / 24 * 2 * math.pi), 1.3 * math.sin(k / 24 * 2 * math.pi), 0) for k in range(24)]
        E = [(k, (k + 1) % 24) for k in range(24)]
    return V, E


def draw3d(d, name, cx, cy, size, ax, ay, az=0.0, col=RED, w=4):
    V, E = shape(name)
    P = []
    for x, y, z in V:
        y, z = y * math.cos(ax) - z * math.sin(ax), y * math.sin(ax) + z * math.cos(ax)
        x, z = x * math.cos(ay) + z * math.sin(ay), -x * math.sin(ay) + z * math.cos(ay)
        x, y = x * math.cos(az) - y * math.sin(az), x * math.sin(az) + y * math.cos(az)
        k = 4.5 / (4.5 + z)
        P.append((cx + x * size * k, cy + y * size * k))
    for a, b in E:
        d.line([P[a], P[b]], fill=col, width=w)


def floor(d, t, y0=1350, col=LIGHT):
    vx = W / 2
    for k in range(-12, 13):
        d.line([(vx + k * 40, y0), (vx + k * 260, H + 40)], fill=col, width=2)
    off = (t * 0.8) % 1
    for k in range(12):
        z = (k + off)
        yy = y0 + (H - y0) * (z / 12) ** 2
        d.line([(0, yy), (W, yy)], fill=col, width=2)


# ------------------------------------------------------------------ cenas
def top_badge(canvas):
    """selo do topo: Ae riscado · Claude · Opus 5.5"""
    d = ImageDraw.Draw(canvas)
    y = 128
    x = 330
    d.rounded_rectangle([x, y - 34, x + 68, y + 34], radius=14, fill=(26, 10, 60))
    T(canvas, (('Ae', (160, 130, 255)),), x + 34, y, 34, 1, 0, kind='p', w=700, mode='cut')
    d.line([(x + 6, y + 30), (x + 62, y - 30)], fill=RED, width=7)
    x += 88
    d.rounded_rectangle([x, y - 34, x + 68, y + 34], radius=14, fill=(217, 119, 87))
    for k in range(6):
        a = k * math.pi / 6
        d.line([(x + 34 - 22 * math.cos(a), y - 22 * math.sin(a)), (x + 34 + 22 * math.cos(a), y + 22 * math.sin(a))],
               fill=(255, 255, 255), width=6)
    T(canvas, (('Opus 5.5', INK),), x + 92, y + 2, 46, 1, 0, kind='p', w=700, mode='cut', anchor='l')


def sc_kkk(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    p = (t - t0) / (t1 - t0)
    # risada borrada passando rápido
    rnd = random.Random(int(t * 30))
    for k in range(3):
        x = W / 2 + lerp(700, -700, p) + k * 40 + rnd.uniform(-20, 20)
        T(c, (('kkkkkkkkk', RED),), x, 960 + rnd.uniform(-8, 8), 150, 1, 0, w=900, mode='cut')
    img = c.filter(ImageFilter.BoxBlur(6))
    c.paste(img)
    # glitch: faixas deslocadas
    arr = np.asarray(c).copy()
    for k in range(6):
        y = rnd.randint(700, 1200)
        h = rnd.randint(8, 40)
        arr[y:y + h] = np.roll(arr[y:y + h], rnd.randint(-80, 80), axis=1)
    c.paste(Image.fromarray(arr))


def sc_fala(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 0
    tf, tv, tt = wt(i, 'fala'), wt(i, 'verdade'), wt(i, 'trouxa')
    burst(c, W / 2, 960, t, tf, alpha=0.5)
    ring(d, W / 2, 960, 330 + 30 * eo(prog(t, tf, 0.6)), LIGHT, 3)
    if t < tv - 0.05:
        T(c, (('FALA', INK),), W / 2, 960, 230, t, tf, mode='smash')
    else:
        T(c, (('FALA A VERDADE,', INK),), W / 2, 820 if t > tt - 0.05 else 960, 92, t, tv - 0.05, mode='pop',
          maxw=960)
        T(c, (('TROUXA.', RED),), W / 2, 1010, 170, t, tt - 0.03, mode='smash', maxw=980)


def sc_insta(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 1
    T(c, (('Quanto tempo ', INK), ('você', RED)), 90, 520, 58, t, wt(i, 'quanto'), w=800, anchor='l', mode='slide')
    T(c, (('já passou rolando', INK),), 90, 600, 58, t, wt(i, 'passou'), w=800, anchor='l', mode='slide')
    T(c, (('o ', INK), ('Instagram', RED), ('?', INK)), 90, 680, 58, t, wt(i, 'instagram'), w=800, anchor='l',
      mode='slide')
    # contador
    tc = wt(i, 'quanto') + 0.2
    pc = eo(prog(t, wt(i, 'rolando'), ends[i] - wt(i, 'rolando') + 0.4))
    n = int(round(lerp(4, 63, pc)))
    T(c, (('TEMPO DE TELA · HOJE', GRAY),), 90, 870, 24, t, tc, kind='m', w=0, anchor='l', mode='up')
    T(c, ((f'{n:02d}', INK),), 90, 1010, 230, t, tc, w=900, anchor='l', mode='up')
    T(c, (('HRS', RED),), 90 + F('u', 900, 230).getlength(f'{n:02d}') + 16, 1075, 40, t, tc + 0.1, w=900, anchor='l',
      mode='up')
    # ampulheta
    pa = eo(prog(t, tc, 0.4))
    if pa > 0:
        cx, cy, hw, hh = 800, 1000, 120 * pa, 175 * pa
        f = 1 - 0.85 * pc
        d.rectangle([cx - hw - 20, cy - hh - 14, cx + hw + 20, cy - hh], fill=INK)
        d.rectangle([cx - hw - 20, cy + hh, cx + hw + 20, cy + hh + 14], fill=INK)
        d.polygon([(cx - hw * f, cy - hh * f), (cx + hw * f, cy - hh * f), (cx, cy)], fill=RED)
        hb = 1 - (1 - (1 - f)) ** 0.5 if False else (1 - f) ** 0.6
        yb = cy + hh - hh * hb
        kk = (yb - cy) / hh
        d.polygon([(cx - hw, cy + hh), (cx + hw, cy + hh), (cx + hw * kk, yb), (cx - hw * kk, yb)], fill=RED)
        if pc < 0.999:
            d.line([(cx, cy), (cx, yb)], fill=RED, width=4)
        d.line([(cx - hw, cy - hh), (cx, cy), (cx - hw, cy + hh)], fill=INK, width=8)
        d.line([(cx + hw, cy - hh), (cx, cy), (cx + hw, cy + hh)], fill=INK, width=8)
    # gráfico de barras pequeno
    if t > tc + 0.3:
        for k in range(7):
            v = [0.3, 0.45, 0.4, 0.6, 0.55, 0.8, 1.0][k] * eo(prog(t, tc + 0.3 + k * 0.08, 0.4))
            x = 110 + k * 120
            d.rectangle([x, 1400 - 260 * v, x + 70, 1400], fill=RED if k == 6 else LIGHT)
        d.line([(90, 1402), (990, 1402)], fill=INK, width=3)
        T(c, (('seg  ter  qua  qui  sex  sáb  HOJE', GRAY),), 540, 1440, 26, t, tc + 0.3, kind='m', w=0, mode='cut')


def editor_icon(c, d, cx, cy, s, t, crossed_p=0):
    w, h = 300 * s, 220 * s
    rrect(d, [cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2], r=22 * s, outline=INK, w=6, fill=(255, 255, 255))
    for k, (a, b, col) in enumerate([(0.12, 0.7, INK), (0.3, 0.88, RED), (0.08, 0.5, INK)]):
        y = cy - h * 0.22 + k * h * 0.22
        d.rounded_rectangle([cx - w / 2 + w * a, y - 9 * s, cx - w / 2 + w * b, y + 9 * s], radius=6, fill=col)
    if crossed_p > 0:
        e = eo(crossed_p)
        d.line([(cx - w * 0.7, cy - h * 0.7), (lerp(cx - w * 0.7, cx + w * 0.7, e), lerp(cy - h * 0.7, cy + h * 0.7, e))],
               fill=RED, width=14)
        if crossed_p > 0.5:
            e2 = eo((crossed_p - 0.5) * 2)
            d.line([(cx + w * 0.7, cy - h * 0.7),
                    (lerp(cx + w * 0.7, cx - w * 0.7, e2), lerp(cy - h * 0.7, cy + h * 0.7, e2))], fill=RED, width=14)


def sc_euaqui(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 2
    burst(c, W / 2, 760, t, wt(i, 'postando'), alpha=0.35)
    T(c, (('E EU AQUI,', INK),), W / 2, 520, 70, t, wt(i, 'e'), mode='pop')
    T(c, (('POSTANDO', RED),), W / 2, 680, 150, t, wt(i, 'postando'), mode='smash', maxw=980)
    T(c, (('VÍDEO TODO DIA.', RED),), W / 2, 830, 86, t, wt(i, 'todo'), mode='pop', maxw=980)
    te = wt(i, 'editor')
    s = eob(prog(t, wt(i, 'sem') - 0.1, 0.35))
    if s > 0:
        editor_icon(c, d, W / 2, 1180, s, t, crossed_p=prog(t, te, 0.35))
    T(c, (('editor de vídeo', INK),), W / 2, 1340, 34, t, wt(i, 'sem'), kind='p', w=700, mode='up')
    T(c, (('sem nem abrir', RED),), W / 2, 1395, 40, t, wt(i, 'nem'), kind='p', w=800, mode='up')
    stamp(c, 'NEM ABRI', W / 2 + 190, 1110, t, wt(i, 'abrir'))


def sc_plugin(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 3
    T(c, (('E não,', INK),), 90, 470, 120, t, wt(i, 'e'), anchor='l', mode='slide')
    y = 860
    xs = [205, 540, 875]
    tts = [wt(i, 'claude'), wt(i, 'controlando'), wt(i, 'after')]
    labs = [('CLAUDE', 'o modelo'), ('PLUGIN', 'controle remoto'), ('AFTER FX', 'camadas·keys')]
    corners(d, 60, y - 170, W - 60, y + 170, L=40, col=LIGHT, w=3)
    for k in range(3):
        node(c, d, xs[k], y, 290, 150, labs[k][0], labs[k][1], t, tts[k], red=(k == 0))
        if k:
            arrow(d, xs[k - 1] + 150, y, xs[k] - 150, y, prog(t, tts[k] - 0.1, 0.25), INK, 4)
    # pulso vermelho passando pela corrente
    if tts[0] < t < ends[i]:
        u = ((t - tts[0]) * 0.8) % 1
        px = lerp(60, W - 60, u)
        lay = Image.new('RGBA', (160, 160), (0, 0, 0, 0))
        ImageDraw.Draw(lay).ellipse([30, 30, 130, 130], fill=RED + (90,))
        blit(c, lay, px, y, blur=18)
    T(c, (('não é o ', INK), ('Claude', RED)), 90, 1150, 50, t, wt(i, 'não', 1), w=700, anchor='l', mode='up')
    T(c, (('controlando o ', INK), ('After Effects', RED)), 90, 1220, 50, t, wt(i, 'controlando'), w=700, anchor='l',
      mode='up', maxw=900)
    T(c, (('por ', INK), ('plugin.', RED)), 90, 1290, 50, t, wt(i, 'por'), w=700, anchor='l', mode='up')
    pk = prog(t, wt(i, 'plugin', end=True) - 0.05, 0.3)
    if pk > 0:
        d.line([(60, y + 10), (lerp(60, W - 60, eo(pk)), y - 10)], fill=RED, width=12)


def sc_diretor(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 4
    corners(d, 90, 560, W - 90, 1360, L=70, col=GRAY, w=5)
    if int(t * 2) % 2 == 0:
        d.ellipse([W - 170, 600, W - 140, 630], fill=RED)
    T(c, (('REC', GRAY),), W - 190, 615, 26, t, t0, kind='m', w=0, anchor='r', mode='cut')
    T(c, (('Isso é o ', INK), ('Claude', RED)), W / 2, 760, 64, t, wt(i, 'isso'), w=800, mode='pop')
    tv = wt(i, 'virando')
    T(c, (('+ virando', GRAY),), W / 2, 860, 46, t, tv, kind='p', w=700, mode='up')
    td = wt(i, 'diretor') - 0.05
    burst(c, W / 2, 1000, t, td, alpha=0.3)
    T(c, (('DIRETOR', RED),), W / 2, 1020, 190, t, td, mode='smash', maxw=960)
    # faísca
    pf = prog(t, td, 0.4)
    if 0 < pf < 1:
        for k in range(8):
            a = (k % 4 - 1.5) * 0.22 + (math.pi if k >= 4 else 0)
            r0, r1 = 470 + 60 * eo(pf), 490 + 110 * eo(pf)
            d.line([(W / 2 + r0 * math.cos(a), 1020 + r0 * math.sin(a) * 0.6),
                    (W / 2 + r1 * math.cos(a), 1020 + r1 * math.sin(a) * 0.6)], fill=RED, width=5)


def sc_descreve(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 5
    T(c, (('Você', INK),), 90, 470, 120, t, wt(i, 'você'), anchor='l', mode='slide')
    T(c, (('descreve', INK), (' o que quer.', RED)), 90, 590, 60, t, wt(i, 'descreve'), w=700, anchor='l', mode='slide',
      maxw=900)
    pb = eo(prog(t, wt(i, 'você') + 0.1, 0.35))
    if pb > 0:
        y0 = 760 + (1 - pb) * 80
        rrect(d, [90, y0, W - 90, y0 + 520], r=26, outline=RED, w=5, fill=(255, 255, 255))
        d.ellipse([125, y0 + 35, 149, y0 + 59], fill=RED)
        T(c, (('Claude', INK),), 165, y0 + 47, 30, t, 0, kind='p', w=700, anchor='l', mode='cut')
        msg = typed('quero um vídeo explicando como eu faço vídeo sem editor…', t, wt(i, 'descreve'), t1 - 0.1)
        cur = '|' if int(t * 4) % 2 == 0 else ' '
        lines = wrap_chars(msg + cur, 30)
        for k, ln in enumerate(lines[:4]):
            T(c, ((ln, INK),), 130, y0 + 380 - (len(lines) - 1 - k) * 56, 34, t, 0, kind='m', w=0, anchor='l',
              mode='cut')
        d.ellipse([W - 175, y0 + 440, W - 125, y0 + 490], fill=RED)
        d.polygon([(W - 160, y0 + 452), (W - 160, y0 + 478), (W - 136, y0 + 465)], fill=(255, 255, 255))


def wrap_chars(s, n):
    words, out, cur = s.split(' '), [], ''
    for w_ in words:
        if len(cur) + len(w_) + 1 > n and cur:
            out.append(cur)
            cur = w_
        else:
            cur = (cur + ' ' + w_).strip()
    out.append(cur)
    return out


def sc_resto(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 5
    T(c, (('O ', INK), ('DIRETOR', RED)), 90, 430, 110, t, wt(i, 'o', 1), anchor='l', mode='slide', maxw=900)
    T(c, (('faz o resto.', INK),), 90, 540, 62, t, wt(i, 'faz'), w=700, anchor='l', mode='slide')
    pb = eo(prog(t, wt(i, 'faz'), 0.35))
    if pb <= 0:
        return
    y0 = 650
    rrect(d, [90, y0, W - 90, y0 + 820], r=24, outline=INK, w=4, fill=(255, 255, 255))
    T(c, (('TAREFAS · DIRETOR', GRAY),), 130, y0 + 50, 24, t, 0, kind='m', w=0, anchor='l', mode='cut')
    items = [('Roteiro', 'roteiro'), ('Voz', 'voz'), ('Animação', 'animação'), ('Efeitos sonoros', 'efeitos'),
             ('Legenda', 'legenda'), ('Render', 'render')]
    for k, (lab, key) in enumerate(items):
        yy = y0 + 140 + k * 115
        tk = wt(i, key)
        T(c, ((lab, INK),), 130, yy, 38, t, tk - 0.15, kind='p', w=700, anchor='l', mode='slide')
        x0, x1 = 520, 880
        d.rounded_rectangle([x0, yy - 7, x1, yy + 7], radius=7, fill=(236, 234, 230))
        pr = eo(prog(t, tk - 0.1, 0.45))
        if pr > 0:
            d.rounded_rectangle([x0, yy - 7, lerp(x0 + 14, x1, pr), yy + 7], radius=7, fill=RED)
        check(d, 930, yy, 24, prog(t, tk + 0.25, 0.25))


PROMPT = 'faz um vídeo com fundo branco, letras vermelhas, tipografia cinética, formas 3D e câmera fluida'
PROMPT_RED = {'branco,', 'vermelhas,', 'cinética,', '3D'}


def sc_prompt(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 6
    floor(d, t, 1380)
    T(c, (('Eu dei ', INK), ('esse prompt:', RED)), W / 2, 420, 64, t, wt(i, 'eu'), w=800, mode='pop')
    pb = eo(prog(t, wt(i, 'prompt'), 0.3))
    if pb > 0:
        y0 = 540
        rrect(d, [70, y0, W - 70, y0 + 470], r=18, outline=INK, w=4, fill=(255, 255, 255))
        for k, col in enumerate([(235, 90, 80), (240, 190, 60), (90, 190, 90)]):
            d.ellipse([105 + k * 36, y0 + 28, 127 + k * 36, y0 + 50], fill=col)
        T(c, (('prompt · diretor', GRAY),), W - 110, y0 + 40, 22, t, 0, kind='m', w=0, anchor='r', mode='cut')
        # revela palavra a palavra conforme a narração
        ws = WORDS[i]
        k0 = [k for k, w_ in enumerate(ws) if w_['w'].lower().startswith('faz')][0]
        toks = PROMPT.split(' ')
        shown = 0
        for k, tok in enumerate(toks):
            w_ = ws[min(k0 + k, len(ws) - 1)]
            if t >= starts[i] + w_['s'] - 0.05:
                shown = k + 1
        lines, cur, n = [], [], 0
        for tok in toks[:shown]:
            if n + len(tok) + 1 > 27 and cur:
                lines.append(cur)
                cur, n = [], 0
            cur.append(tok)
            n += len(tok) + 1
        lines.append(cur)
        for li, ln in enumerate(lines):
            runs = [('› ' if li == 0 else '  ', RED)]
            for tok in ln:
                runs.append((tok + ' ', RED if tok in PROMPT_RED else INK))
            if li == len(lines) - 1 and int(t * 4) % 2 == 0:
                runs.append(('|', RED))
            T(c, tuple(runs), 105, y0 + 120 + li * 64, 40, t, 0, kind='m', w=0, anchor='l', mode='cut')
    # palavra-chave grande que pula acima do prompt
    for key, lab in (('branco', 'branco'), ('vermelhas', 'vermelhas'), ('cinética', 'cinética')):
        tk = wt(i, key)
        nxt = {'branco': wt(i, 'vermelhas'), 'vermelhas': wt(i, 'tipografia'), 'cinética': wt(i, 'formas')}[key]
        if tk <= t < nxt + 0.2:
            T(c, ((lab, RED),), W / 2, 1110, 64, t, tk, w=900, mode='pop', out=nxt)
    # formas 3D
    tf = wt(i, 'formas')
    tcam = wt(i, 'câmera')
    spin = (t - tf) * 1.2 + max(0, t - tcam) * 1.6
    for k, (nm, x, y, s) in enumerate([('cube', 260, 1240, 95), ('octa', 560, 1170, 85), ('tetra', 830, 1260, 80),
                                       ('ring', 560, 1420, 70)]):
        ps = eob(prog(t, tf + k * 0.1, 0.4))
        if ps > 0:
            orbit = max(0, t - tcam)
            xo = x + math.sin(orbit * 2 + k) * 30 * cl(orbit)
            draw3d(d, nm, xo, y + math.sin(t * 2 + k) * 12, s * ps, spin + k, spin * 0.7 + k * 2, 0.2 * k, RED, 4)


def sc_porra(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    burst(c, W / 2, 960, t, t0, alpha=0.6, speed=10)
    for k, r in enumerate((260, 360, 470)):
        ring(d, W / 2, 960, r * eo(prog(t, t0 + k * 0.05, 0.4)) + 1, RED if k == 1 else LIGHT, 3)
    T(c, (('PORR*', RED),), W / 2, 960, 230, t, t0, mode='smash', maxw=1000)


def sc_ficha(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i, j = 7, 8
    d.rectangle([80, 400, 90, 460], fill=RED)
    T(c, (('FICHA 2-B', INK),), 110, 430, 52, t, t0, w=900, anchor='l', mode='slide')
    T(c, (('fluxo de produção · antes/depois', GRAY),), 460, 432, 20, t, t0 + 0.1, kind='m', w=0, anchor='l',
      mode='cut')
    d.line([(80, 480), (W - 80, 480)], fill=LIGHT, width=3)
    T(c, (('Seu fluxo, ', INK), ('antes:', RED)), 90, 560, 46, t, wt(i, 'seu'), w=800, anchor='l', mode='slide')
    xL = 300
    keys = [('After Effects', 'after'), ('camadas', 'camadas'), ('keyframes', 'keyframes'),
            ('editor de gráfico', 'editor'), ('render', 'render')]
    for k, (lab, key) in enumerate(keys):
        y = 680 + k * 150
        tk = wt(i, key) - 0.05
        node(c, d, xL, y, 400, 100, lab, None, t, tk)
        if k:
            arrow(d, xL, y - 100, xL, y - 50, prog(t, tk - 0.05, 0.2))
    # risco ondulado
    pw = prog(t, ends[i] - 0.1, 0.6)
    wavy(d, [(70, 640), (530, 820), (70, 1000), (530, 1180), (70, 1360), (530, 1340)], pw, amp=12)
    # agora
    T(c, (('agora:', RED),), 640, 560, 46, t, wt(j, 'agora'), w=800, anchor='l', mode='slide')
    xR = 820
    keys2 = [('CLAUDE', 'claude'), ('prompt', 'prompt'), ('gerar', 'gerar'), ('render', 'render')]
    for k, (lab, key) in enumerate(keys2):
        y = 680 + k * 200
        tk = wt(j, key) - 0.05
        node(c, d, xR, y, 330, 110, lab, None, t, tk, filled=(k == 0))
        if k:
            arrow(d, xR, y - 140, xR, y - 60, prog(t, tk - 0.05, 0.2), RED)
    stamp(c, 'SEM KEYFRAME', W / 2 + 40, 1530, t, wt(j, 'sem') - 0.05, size=56, rot=-8)


def sc_esse(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 9
    T(c, (('E esse ', INK), ('vídeo…', RED)), W / 2, 470, 80, t, wt(i, 'e'), w=900, mode='pop')
    pc = eob(prog(t, wt(i, 'vídeo'), 0.4))
    cx, cy = 690, 820
    if pc > 0:
        w, h = 430 * pc, 300 * pc
        rrect(d, [cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2], r=22, outline=INK, w=5, fill=(255, 255, 255))
        d.polygon([(cx - 40 * pc, cy - 55 * pc), (cx - 40 * pc, cy + 55 * pc), (cx + 60 * pc, cy)], fill=RED)
        T(c, (('esse_video.mp4', GRAY),), cx, cy + h / 2 + 40, 26, t, wt(i, 'vídeo') + 0.2, kind='m', w=0, mode='cut')
    # curva da primeira ideia até o último frame
    tp, tu = wt(i, 'primeira'), wt(i, 'último')
    p = prog(t, tp, (tu - tp) + 0.5)
    sx, sy = 180, 1450
    if t > tp - 0.1:
        r = 22 * eob(prog(t, tp - 0.1, 0.3))
        d.ellipse([sx - r, sy - r, sx + r, sy + r], outline=RED, width=5)
        d.ellipse([sx - 8, sy - 8, sx + 8, sy + 8], fill=RED)
    T(c, (('da primeira ', INK), ('ideia', RED)), sx - 40, sy + 70, 40, t, tp, kind='p', w=800, anchor='l', mode='up')
    if p > 0:
        pts = []
        for k in range(int(60 * eo(p)) + 1):
            u = k / 60
            x = sx + (cx - 220 - sx) * u
            y = sy - (sy - cy) * (1 - (1 - u) ** 2.2) - 260 * math.sin(math.pi * u)
            pts.append((x, y))
        if len(pts) > 1:
            d.line(pts, fill=RED, width=6, joint='curve')
    T(c, (('ao último ', INK), ('frame.', RED)), cx, cy + 230, 44, t, tu, kind='p', w=800, mode='up')
    T(c, (('feito pelo Claude', GRAY),), W / 2, 1650, 30, t, wt(i, 'claude'), kind='m', w=0, mode='up')


def sc_sem(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 10
    for k, r in enumerate((380, 520)):
        ring(d, W / 2, 960, r * eo(prog(t, t0 + k * 0.1, 0.5)) + 1, LIGHT, 3)
    T(c, (('SEM AFTER.', INK),), W / 2, 880, 130, t, wt(i, 'sem'), mode='smash', maxw=980)
    ts = wt(i, 'só')
    burst(c, W / 2, 1040, t, ts, alpha=0.35)
    T(c, (('SÓ CLAUDE.', RED),), W / 2, 1050, 130, t, ts, mode='smash', maxw=980)


def sc_cta(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 11
    # palavra gigante apagada rolando ao fundo
    lay = runs_layer((('GERADOR', (240, 214, 212)),), 'u', 900, 330)
    blit(c, lay, W / 2 - (t - t0) * 120 + 300, 1000, alpha=0.9)
    T(c, (('Comenta', INK),), W / 2, 640, 110, t, wt(i, 'comenta'), mode='pop')
    tg = wt(i, 'gerador')
    burst(c, W / 2, 820, t, tg, alpha=0.4)
    T(c, (('“GERADOR”', RED),), W / 2, 820, 140, t, tg, mode='smash', maxw=1000)
    T(c, (('que eu te mando', INK),), W / 2, 1000, 48, t, wt(i, 'que'), kind='p', w=800, mode='up')
    T(c, (('o código.', RED),), W / 2, 1090, 92, t, wt(i, 'código'), w=900, mode='pop')
    # campo de comentário
    pb = eo(prog(t, wt(i, 'código') + 0.3, 0.4))
    if pb > 0:
        y = 1330 + (1 - pb) * 60
        rrect(d, [170, y - 55, W - 170, y + 55], r=55, outline=INK, w=4, fill=(255, 255, 255))
        d.ellipse([200, y - 26, 252, y + 26], fill=RED)
        txt = typed('GERADOR', t, wt(i, 'código') + 0.5, wt(i, 'código') + 1.2)
        T(c, ((txt + ('|' if int(t * 4) % 2 == 0 else ''), INK),), 280, y, 40, t, 0, w=800, anchor='l', mode='cut')
        ph = prog(t, wt(i, 'código') + 1.35, 0.35)
        hs = 1 + 0.5 * math.sin(ph * math.pi) if ph < 1 else 1 + 0.06 * math.sin(t * 8)
        hx, hy, r = W - 240, y, 20 * hs
        d.ellipse([hx - r, hy - r * 0.8, hx, hy + r * 0.2], fill=RED)
        d.ellipse([hx, hy - r * 0.8, hx + r, hy + r * 0.2], fill=RED)
        d.polygon([(hx - r * 0.97, hy - r * 0.15), (hx + r * 0.97, hy - r * 0.15), (hx, hy + r * 1.0)], fill=RED)


SC = {'kkk': sc_kkk, 'fala': sc_fala, 'insta': sc_insta, 'euaqui': sc_euaqui, 'plugin': sc_plugin,
      'diretor': sc_diretor, 'descreve': sc_descreve, 'resto': sc_resto, 'prompt': sc_prompt, 'porra': sc_porra,
      'ficha': sc_ficha, 'esse': sc_esse, 'sem': sc_sem, 'cta': sc_cta}


# ------------------------------------------------------------------ câmera
def scene_at(t):
    for k, s in enumerate(SCENES):
        if s[1] <= t < s[2]:
            return k
    return len(SCENES) - 1


def render_scene(k, t):
    name, t0, t1 = SCENES[k]
    # câmera fluida: deriva lenta + leve rotação
    u = (t - t0)
    cam_y = -u * 18
    c = grid_bg(cam_x=u * 10, cam_y=cam_y)
    SC[name](c, t, t0, t1)
    z = 1.0 + 0.035 * eio(u / max(0.5, t1 - t0))
    rot = 0.6 * math.sin(t * 0.7 + k)
    if name == 'porra' or (name == 'fala' and t > wt(0, 'trouxa')):
        shake = max(0, 1 - (t - (t0 if name == 'porra' else wt(0, 'trouxa'))) / 0.4)
        rnd = random.Random(int(t * 60))
        dx, dy = rnd.uniform(-1, 1) * 22 * shake, rnd.uniform(-1, 1) * 22 * shake
    else:
        dx = dy = 0
    c = c.rotate(rot, resample=Image.BICUBIC, center=(W / 2, H / 2), translate=(dx, dy), fillcolor=BG)
    if z != 1:
        cw, ch = W / z, H / z
        c = c.resize((W, H), Image.BICUBIC, box=(W / 2 - cw / 2, H / 2 - ch / 2, W / 2 + cw / 2, H / 2 + ch / 2))
    return c


def motion_blur(img, dx, dy, n=7):
    a = np.asarray(img).astype(np.float32)
    acc = np.zeros_like(a)
    for k in range(n):
        f = (k / (n - 1) - 0.5)
        acc += np.roll(np.roll(a, int(dx * f), axis=1), int(dy * f), axis=0)
    return Image.fromarray((acc / n).astype(np.uint8))


def frame(fi):
    t = fi / FPS
    k = scene_at(t)
    img = render_scene(k, t)
    # transições em chicote (whip pan) alternando direção
    TIN, TOUT = 0.16, 0.12
    dirs = [(0, -1), (-1, 0), (0, 1), (1, 0)]
    if k > 0 and t - SCENES[k][1] < TIN:
        p = (t - SCENES[k][1]) / TIN
        dx, dy = dirs[k % 4]
        off = (1 - eo(p)) * 700
        img = img.transform((W, H), Image.AFFINE, (1, 0, -dx * off, 0, 1, -dy * off), fillcolor=BG)
        img = motion_blur(img, dx * 260 * (1 - p), dy * 260 * (1 - p))
    elif k + 1 < len(SCENES) and SCENES[k][2] - t < TOUT:
        p = 1 - (SCENES[k][2] - t) / TOUT
        dx, dy = dirs[(k + 1) % 4]
        off = eio(p) ** 2 * 700
        img = img.transform((W, H), Image.AFFINE, (1, 0, dx * off, 0, 1, dy * off), fillcolor=BG)
        img = motion_blur(img, dx * 260 * p, dy * 260 * p)
    top_badge(img)
    # vinheta suave
    return np.asarray(img, np.uint8) * VIG


_yy, _xx = np.mgrid[0:H, 0:W]
_r = np.sqrt(((_xx - W / 2) / (W * 0.75)) ** 2 + ((_yy - H / 2) / (H * 0.75)) ** 2)
VIG = (1 - 0.10 * np.clip(_r, 0, 1) ** 2)[..., None].astype(np.float32)


def frame_bytes(fi):
    return np.clip(frame(fi), 0, 255).astype(np.uint8).tobytes()


def main():
    args = sys.argv[1:]
    if '--frames' in args:
        out = os.path.join(HERE, 'preview')
        os.makedirs(out, exist_ok=True)
        for s in args[args.index('--frames') + 1].split(','):
            fi = int(float(s) * FPS)
            Image.fromarray(np.clip(frame(fi), 0, 255).astype(np.uint8)).save(f'{out}/t{float(s):05.2f}.png')
        return
    outp = args[0] if args else os.path.join(HERE, 'video_mudo.mp4')
    N = int(TOTAL * FPS)
    ff = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}',
                           '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'medium', '-crf', '18',
                           '-pix_fmt', 'yuv420p', outp], stdin=subprocess.PIPE)
    with Pool(os.cpu_count()) as pool:
        for k, b in enumerate(pool.imap(frame_bytes, range(N), chunksize=4)):
            ff.stdin.write(b)
            if k % 150 == 0:
                print(f'{k}/{N}', flush=True)
    ff.stdin.close()
    ff.wait()


if __name__ == '__main__':
    main()
