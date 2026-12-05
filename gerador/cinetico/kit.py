"""Peças reutilizáveis da tipografia cinética (fontes, easing, texto animado, formas, 3D, câmera)."""

import functools, math, os, random, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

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


def motion_blur(img, dx, dy, n=7):
    a = np.asarray(img).astype(np.float32)
    acc = np.zeros_like(a)
    for k in range(n):
        f = (k / (n - 1) - 0.5)
        acc += np.roll(np.roll(a, int(dx * f), axis=1), int(dy * f), axis=0)
    return Image.fromarray((acc / n).astype(np.uint8))


_yy, _xx = np.mgrid[0:H, 0:W]
_r = np.sqrt(((_xx - W / 2) / (W * 0.75)) ** 2 + ((_yy - H / 2) / (H * 0.75)) ** 2)
VIG = (1 - 0.10 * np.clip(_r, 0, 1) ** 2)[..., None].astype(np.float32)
