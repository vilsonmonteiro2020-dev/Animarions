import json, math, os, sys, re, random, functools, subprocess
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from chars import make, hexc

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.environ.get('FONTES', os.path.join(HERE, '..', 'fnt', 'package', 'files'))
PARTE = os.environ.get('PARTE', '')  # '' = parte 2; '3' = parte 3 (render3.py)
W, H, FPS = 1080, 1920, 30


def font(weight, size):
    return ImageFont.truetype(os.path.join(FONTS, f'poppins-latin-{weight}-normal.woff'), size)


F_CAP = font(900, 118)
F_MSG = font(700, 52)
F_NAME = font(800, 50)
F_BIG = font(900, 190)
F_SMALL = font(800, 64)

# ---------------------------------------------------------------- timeline
LINES = json.load(open(os.path.join(HERE, f'lines{PARTE}.json')))
WORDS = json.load(open(os.path.join(HERE, f'audio{PARTE}', 'words.json')))
PREGAP = {0: 0.15, 1: 0.35, 2: 0.35, 3: 0.4, 4: 0.55, 5: 0.4, 6: 0.35, 7: 0.75, 8: 0.6, 9: 0.75, 10: 0.4, 11: 0.4, 12: 0.5}
TAIL = 1.8
KEY = {0: 'internet', 1: 'outra', 2: 'vou', 3: 'vibrou', 4: 'porta', 5: 'contra', 6: 'ela', 7: 'congelei', 8: 'vó',
       9: 'conversar', 10: 'apresentou', 11: 'casei', 12: 'três'}

if PARTE:
    PREGAP = {i: l['gap'] for i, l in enumerate(LINES)}
    KEY = {i: l['key'] for i, l in enumerate(LINES)}

starts, ends = [], []
t = 0.0
for i, ws in enumerate(WORDS):
    t += PREGAP[i]
    starts.append(t)
    ends.append(t + ws[-1]['s'] + ws[-1]['d'])
    t = ends[-1]
TOTAL = ends[-1] + TAIL
SCENE_T = [0.0] + [starts[i] - min(0.12, PREGAP[i]) for i in range(1, len(starts))] + [TOTAL]


def clean(w):
    return re.sub(r"[^\wÀ-ÿ]", '', w).lower()


def wt(i, word, nth=0):
    k = 0
    for w in WORDS[i]:
        if clean(w['w']) == word:
            if k == nth:
                return starts[i] + w['s']
            k += 1
    raise KeyError((i, word))


CAPS = []  # (t0, t1, text, red)
for i, ws in enumerate(WORDS):
    for j, w in enumerate(ws):
        t0 = starts[i] + w['s']
        t1 = starts[i] + ws[j + 1]['s'] if j + 1 < len(ws) else ends[i] + 0.25
        CAPS.append((t0, t1, clean(w['w']), clean(w['w']) == KEY[i]))
KEYTIMES = [c[0] for c in CAPS if c[3]]


# ---------------------------------------------------------------- helpers
def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def lerp(a, b, x):
    return a + (b - a) * x


@functools.lru_cache(maxsize=64)
def scaled(sprite_key, s):
    spr = make(*sprite_key[0], **dict(sprite_key[1]))
    return spr.resize((max(1, int(520 * s)), max(1, int(800 * s))), Image.LANCZOS)


def put(canvas, kind, s, x, y, anchor='bottom', **kw):
    """Place sprite. anchor bottom: (x,y)=feet; anchor head: (x,y)=face center."""
    args = (kind, kw.pop('eyes', 'dot'), kw.pop('mouth', 'o'))
    key = (args, tuple(sorted(kw.items())))
    s = round(s, 3)
    spr = scaled(key, s)
    if anchor == 'bottom':
        px, py = x - 260 * s, y - 790 * s
    else:
        px, py = x - 260 * s, y - 235 * s
    canvas.alpha_composite(spr, (int(px), int(py))) if canvas.mode == 'RGBA' else canvas.paste(spr, (int(px), int(py)), spr)


def camera(img, z, cx=W / 2, cy=H / 2, dx=0, dy=0):
    if abs(z - 1) < 1e-4 and dx == 0 and dy == 0:
        return img
    z = max(z, 1.0)
    a = 1 / z
    cx = min(max(cx + dx, W / 2 * a), W - W / 2 * a) - dx
    cy = min(max(cy + dy, H / 2 * a), H - H / 2 * a) - dy
    return img.transform((W, H), Image.AFFINE, (a, 0, cx + dx - W / 2 * a, 0, a, cy + dy - H / 2 * a), Image.BILINEAR)


def punch(T):
    z = 0
    for k in KEYTIMES:
        if 0 <= T - k < 0.6:
            z += 0.07 * math.exp(-(T - k) / 0.12)
    return z


def vgrad(size, top, bottom):
    g = Image.new('RGB', (1, 256))
    for y in range(256):
        g.putpixel((0, y), tuple(int(lerp(top[c], bottom[c], y / 255)) for c in range(3)))
    return g.resize(size, Image.BILINEAR)


def glow(img, cx, cy, r, color, alpha):
    lay = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(lay)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(255 * alpha))
    lay = lay.filter(ImageFilter.GaussianBlur(r / 2.5))
    col = Image.new('RGB', (W, H), color)
    return Image.composite(col, img, lay)


@functools.lru_cache(maxsize=4)
def vignette_mask(strength):
    m = Image.new('L', (W // 4, H // 4), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((-W // 8, -H // 10, W // 4 + W // 8, H // 4 + H // 10), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(60)).resize((W, H))
    return m.point(lambda v: int(255 - (255 - v) * strength))


def vignette(img, strength):
    black = Image.new('RGB', (W, H), (0, 0, 0))
    return Image.composite(img, black, vignette_mask(round(strength, 2)))


def heart(d, cx, cy, r, fill):
    d.ellipse((cx - r, cy - r * 0.9, cx, cy + r * 0.1), fill=fill)
    d.ellipse((cx, cy - r * 0.9, cx + r, cy + r * 0.1), fill=fill)
    d.polygon([(cx - r * 0.97, cy - 0.2 * r), (cx + r * 0.97, cy - 0.2 * r), (cx, cy + r)], fill=fill)


def paw(d, cx, cy, r, fill):
    d.ellipse((cx - r, cy - r * 0.6, cx + r, cy + r * 0.9), fill=fill)
    for ox, oy in ((-1.05, -1.1), (-0.38, -1.55), (0.38, -1.55), (1.05, -1.1)):
        d.ellipse((cx + ox * r - r * 0.36, cy + oy * r - r * 0.4, cx + ox * r + r * 0.36, cy + oy * r + r * 0.4), fill=fill)


# ---------------------------------------------------------------- backgrounds
@functools.lru_cache(maxsize=None)
def bg_church(door_open_q=0):
    img = Image.new('RGB', (W, H), hexc('cfc2ae'))
    d = ImageDraw.Draw(img)
    d.polygon([(0, 0), (W, 0), (780, 700), (300, 700)], fill=hexc('e6dccb'))
    for y in (230, 420, 560):
        xl, xr = 300 * y / 700, W - 300 * y / 700
        d.polygon([(xl, y), (xr, y), (xr - 6, y + 16), (xl + 6, y + 16)], fill=hexc('f4b3c6'))
    d.polygon([(0, 0), (300, 700), (300, 1090), (0, 1600)], fill=hexc('bfb19d'))
    d.polygon([(W, 0), (780, 700), (780, 1090), (W, 1600)], fill=hexc('b5a792'))
    d.rectangle((300, 700, 780, 1090), fill=hexc('8f8172'))
    # stained glass windows
    cols = ['e94f6f', 'f6c445', '4fb0e9', '7ad36b', 'b06be0']
    for side in (0, 1):
        for x0, x1 in ((60, 120), (190, 240)):
            def X(x):
                return x if side == 0 else W - x
            yt0, yb0 = 700 * x0 / 300 + 180, 1090 + (1600 - 1090) * (1 - x0 / 300) - 350
            yt1, yb1 = 700 * x1 / 300 + 140, 1090 + (1600 - 1090) * (1 - x1 / 300) - 300
            n = 5
            for k in range(n):
                fa, fb = k / n, (k + 1) / n
                xa, xb = lerp(x0, x1, fa), lerp(x0, x1, fb)
                d.polygon([(X(xa), lerp(yt0, yt1, fa)), (X(xb), lerp(yt0, yt1, fb)), (X(xb), lerp(yb0, yb1, fb)),
                           (X(xa), lerp(yb0, yb1, fa))], fill=hexc(cols[(k + side + int(x0 / 60)) % 5]))
    # garland
    for side in (0, 1):
        for k in range(14):
            x = 15 + k * 20
            y = 700 * x / 300 + 60 + 18 * math.sin(k * 0.9)
            xx = x if side == 0 else W - x
            r = 16 - k * 0.6
            d.ellipse((xx - r, y - r, xx + r, y + r), fill=hexc('f39ab6' if k % 2 else 'f8c2d3'))
    # lamps
    for y, r in ((300, 26), (520, 16)):
        d.ellipse((540 - r, y - r, 540 + r, y + r), fill=(255, 250, 235))
    # floor + aisle
    d.polygon([(300, 1090), (780, 1090), (W, 1600), (W, H), (0, H), (0, 1600)], fill=hexc('9d9891'))
    d.polygon([(500, 1090), (580, 1090), (760, H), (320, H)], fill=hexc('f2a9c4'))
    d.polygon([(500, 1090), (512, 1090), (342, H), (320, H)], fill=hexc('e791b0'))
    # door
    d.rectangle((455, 815, 625, 1090), fill=hexc('5a3d2b'))
    d.rectangle((472, 832, 608, 1090), fill=hexc('2b211b'))
    for x in (520, 560):
        d.rectangle((x - 1, 832, x + 1, 1090), fill=hexc('1d1612'))
    img = glow(img, 540, 300, 120, (255, 245, 220), 0.5)
    return img


def church_door(img, a):
    """a in 0..1 door opening."""
    if a <= 0:
        return img
    img = img.copy()
    d = ImageDraw.Draw(img)
    w = 68 * a
    d.rectangle((540 - w, 832, 540 + w, 1090), fill=(255, 246, 222))
    d.polygon([(540 - w, 1090), (540 + w, 1090), (540 + w * 2.6, 1500), (540 - w * 2.6, 1500)], fill=(250, 214, 220))
    return glow(img, 540, 980, 260, (255, 240, 210), 0.55 * a)


PEW_D = [0.10, 0.22, 0.36, 0.52, 0.70, 0.90]
GUESTS = [('#3a7bd5', '#3b2a20', 'l'), ('#e05a47', '#222222', 's'), ('#5fb36b', '#d9a441', 'l'), ('#8e5bd6', '#5a3a22', 's'),
          ('#f0b23a', '#2d2d2d', 's'), ('#4cc3c9', '#7a3b1e', 'l'), ('#e87fb1', '#1f1f1f', 'l'), ('#6b7a8f', '#a0522d', 's')]


def pews(img, guest_eyes='dot', guest_mouth='smile', bounce=0.0, T=0.0, skip_near=0):
    img = img.convert('RGBA')
    d = ImageDraw.Draw(img)
    gi = 0
    for k, dd in enumerate(PEW_D[:len(PEW_D) - skip_near]):
        y = 1090 + 830 * dd ** 1.15
        h = 30 + 190 * dd
        xa = 500 - (y - 1090) / 830 * 180 - 25
        xfl = max(0, 300 - (y - 1090) / 510 * 300) - 40
        s = 0.16 + 0.75 * dd
        for side in (0, 1):
            x0, x1 = (xfl, xa) if side == 0 else (W - xa, W - xfl)
            n = max(2, int((x1 - x0) / (190 * s + 40)))
            for g in range(n):
                gx = lerp(x0, x1, (g + 0.5) / n)
                sh, hr, st = GUESTS[gi % len(GUESTS)]
                gi += 1
                by = y - h * 0.25 - abs(math.sin(T * 9 + gi)) * 30 * s * bounce
                put(img, f'guest:{sh}:{hr}:{st}', s, gx, by + 230 * s, eyes=guest_eyes,
                    mouth=None if guest_eyes == 'back' else guest_mouth)
            d.rectangle((x0, y - h, x1, y), fill=hexc('5b3a26'))
            d.rectangle((x0, y - h, x1, y - h * 0.82), fill=hexc('7a5236'))
    return img.convert('RGB')


@functools.lru_cache(maxsize=None)
def bg_altar():
    img = vgrad((W, H), hexc('efe3d3'), hexc('d9c7b2'))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((300, 260, 780, 1100), 240, fill=hexc('bfe3f5'))
    for k, c in enumerate(['f4a3bf', 'f6d06b', '9fd3f0', 'b9e39b', 'd3a6f0', 'f4a3bf']):
        d.rectangle((300 + k * 80, 560, 300 + k * 80 + 80, 1100), fill=hexc(c))
    d.rounded_rectangle((300, 260, 780, 1100), 240, outline=hexc('a98b6c'), width=22)
    d.rectangle((300, 540, 780, 560), fill=hexc('a98b6c'))
    d.rectangle((525, 300, 555, 520), fill=hexc('8a5a32'))
    d.rectangle((470, 360, 610, 390), fill=hexc('8a5a32'))
    for x in (0, W - 230):
        d.rectangle((x, 0, x + 230, H), fill=hexc('f2a9c4'))
        for k in range(6):
            d.rectangle((x + 20 + k * 36, 0, x + 34 + k * 36, H), fill=hexc('e892b3'))
    img = glow(img, 540, 700, 330, (255, 250, 235), 0.45)
    return img


def altar_table(img):
    d = ImageDraw.Draw(img)
    d.rectangle((150, 1380, 930, H), fill=hexc('fbfaf7'))
    d.rectangle((150, 1380, 930, 1430), fill=hexc('e2c26a'))
    d.rectangle((150, 1430, 930, 1445), fill=hexc('c9a54a'))
    for x in (240, 840):
        d.rectangle((x - 18, 1230, x + 18, 1380), fill=(250, 245, 230))
        d.ellipse((x - 14, 1190, x + 14, 1236), fill=(255, 200, 90))
    for cx in (360, 720):
        for k in range(7):
            a = k / 7 * 6.28
            d.ellipse((cx + 50 * math.cos(a) - 34, 1330 + 30 * math.sin(a) - 34, cx + 50 * math.cos(a) + 34, 1330 + 30 * math.sin(a) + 34),
                      fill=hexc('f7b6cb' if k % 2 else 'fde0e9'))
    return img


@functools.lru_cache(maxsize=None)
def bg_dining():
    img = vgrad((W, H), hexc('b9541f'), hexc('f0b064'))
    d = ImageDraw.Draw(img)
    for x in range(0, W, 54):
        d.rectangle((x, 380, x + 50, 1500), fill=hexc('eaa862' if (x // 54) % 2 else 'e19a55'))
    d.rectangle((0, 360, W, 390), fill=hexc('a9551f'))
    d.rectangle((640, 640, 1000, 1500), fill=hexc('8e4c22'))
    d.rectangle((660, 660, 980, 1500), fill=hexc('c77738'))
    for y in range(680, 1500, 40):
        d.rectangle((660, y, 980, y + 4), fill=hexc('b56a30'))
    d.rectangle((60, 620, 400, 940), fill=hexc('7a3f1a'))
    d.rectangle((78, 638, 382, 922), fill=hexc('9fd36a'))
    for cx, cy, r in ((140, 760, 70), (250, 720, 80), (340, 790, 60), (190, 860, 60)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=hexc('3f8f3a'))
    d.ellipse((800, 760, 900, 860), fill=(250, 245, 235), outline=hexc('5a3a22'), width=8)
    d.line([(850, 810), (850, 775)], fill=(40, 30, 30), width=6)
    d.line([(850, 810), (875, 822)], fill=(40, 30, 30), width=6)
    d.line([(540, 0), (540, 520)], fill=(60, 40, 30), width=4)
    d.ellipse((515, 510, 565, 560), fill=(255, 236, 170))
    img = glow(img, 540, 540, 260, (255, 220, 150), 0.6)
    img = glow(img, 540, 200, 380, (255, 200, 110), 0.5)
    return img


def dining_table(img):
    d = ImageDraw.Draw(img)
    d.rectangle((0, 1420, W, H), fill=(252, 240, 238))
    for x in range(0, W, 60):
        d.rectangle((x, 1420, x + 8, H), fill=(240, 170, 180))
    for y in range(1420, H, 60):
        d.rectangle((0, y, W, y + 8), fill=(240, 170, 180))
    d.ellipse((90, 1440, 440, 1600), fill=hexc('d98a3a'))
    d.ellipse((120, 1450, 410, 1540), fill=hexc('eaa35a'))
    d.ellipse((720, 1400, 980, 1520), fill=hexc('c9b089'))
    d.ellipse((745, 1405, 955, 1470), fill=hexc('7cc04a'))
    return img


@functools.lru_cache(maxsize=None)
def bg_room():
    img = vgrad((W, H), hexc('141a33'), hexc('2c365e'))
    d = ImageDraw.Draw(img)
    d.rectangle((600, 300, 1000, 820), fill=hexc('0b1026'))
    rnd = random.Random(3)
    for _ in range(26):
        x, y = rnd.randint(610, 990), rnd.randint(310, 810)
        d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(255, 255, 230))
    d.ellipse((800, 380, 920, 500), fill=(255, 246, 200))
    d.ellipse((835, 370, 945, 480), fill=hexc('0b1026'))
    d.rectangle((600, 300, 1000, 320), fill=hexc('3d2a1e'))
    d.rectangle((790, 300, 810, 820), fill=hexc('3d2a1e'))
    d.rectangle((600, 555, 1000, 570), fill=hexc('3d2a1e'))
    d.rectangle((570, 280, 640, 900), fill=hexc('5a3f8c'))
    d.rectangle((960, 280, 1030, 900), fill=hexc('5a3f8c'))
    d.rectangle((90, 380, 380, 760), fill=hexc('e05a77'))
    heart(d, 235, 560, 80, hexc('ffd1dc'))
    d.rectangle((40, 900, 1040, 1250), fill=hexc('5a3a26'))
    d.rectangle((60, 920, 1020, 1240), fill=hexc('6e4730'))
    return img


def room_front(img):
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((-40, 1440, W + 40, H + 60), 60, fill=hexc('3f63b8'))
    for x in range(0, W, 120):
        d.rectangle((x, 1440, x + 50, H), fill=hexc('3a5aa8'))
    d.rounded_rectangle((-40, 1440, W + 40, 1500), 40, fill=hexc('5a7fd0'))
    return img


# ---------------------------------------------------------------- chat
def wrap(text, f, maxw):
    words, lines, cur = text.split(), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if f.getlength(t) <= maxw:
            cur = t
        else:
            lines.append(cur)
            cur = w
    lines.append(cur)
    return lines


@functools.lru_cache(maxsize=None)
def bubble_img(text, side):
    lines = wrap(text, F_MSG, 600)
    lh = 66
    tw = max(F_MSG.getlength(l) for l in lines)
    bw, bh = int(tw + 76), int(len(lines) * lh + 56)
    im = Image.new('RGBA', (bw, bh), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fill, tc = (hexc('a8d8d3'), hexc('22403d')) if side == 'r' else (hexc('f48ca0'), (255, 255, 255))
    d.rounded_rectangle((0, 0, bw - 1, bh - 1), 34, fill=fill)
    for k, l in enumerate(lines):
        d.text((38, 22 + k * lh), l, font=F_MSG, fill=tc)
    return im


def cat_avatar(d, cx, cy, r):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=hexc('fbe7c6'), outline=hexc('e9b98a'), width=4)
    k = r * 0.55
    d.polygon([(cx - k * 1.1, cy - k * 0.1), (cx - k * 0.8, cy - k * 1.1), (cx - k * 0.15, cy - k * 0.55)], fill=hexc('8a3b2a'))
    d.polygon([(cx + k * 1.1, cy - k * 0.1), (cx + k * 0.8, cy - k * 1.1), (cx + k * 0.15, cy - k * 0.55)], fill=hexc('8a3b2a'))
    d.ellipse((cx - k, cy - k * 0.7, cx + k, cy + k * 0.8), fill=hexc('8a3b2a'))
    d.ellipse((cx - k * 0.5, cy - k * 0.2, cx - k * 0.2, cy + k * 0.15), fill=(255, 255, 255))
    d.ellipse((cx + k * 0.2, cy - k * 0.2, cx + k * 0.5, cy + k * 0.15), fill=(255, 255, 255))


@functools.lru_cache(maxsize=None)
def chat_base(name):
    img = vgrad((W, H), hexc('f7c9d4'), hexc('f2a7b9'))
    d = ImageDraw.Draw(img)
    rnd = random.Random(7)
    for _ in range(14):
        heart(d, rnd.randint(0, W), rnd.randint(0, H), rnd.randint(20, 50), hexc('f9dbe3'))
    d.rounded_rectangle((70, 230, 1010, 1600), 40, fill=hexc('b77b45'))
    d.rounded_rectangle((90, 250, 990, 1580), 30, fill=hexc('fdf3d2'))
    d.rounded_rectangle((90, 250, 990, 420), 30, fill=hexc('f58aa0'))
    d.rectangle((90, 380, 990, 420), fill=hexc('f58aa0'))
    cat_avatar(d, 190, 335, 55)
    d.text((270, 300), name, font=F_NAME, fill=(255, 255, 255))
    for k in range(3):
        d.ellipse((870 + k * 32, 326, 888 + k * 32, 344), fill=(255, 255, 255))
    d.rounded_rectangle((140, 1240, 940, 1520), 34, fill=hexc('fff9e6'), outline=hexc('f58aa0'), width=8)
    for x, y in ((210, 1450), (290, 1420), (370, 1460), (450, 1425), (530, 1455), (610, 1420), (690, 1450)):
        paw(d, x, y, 16, hexc('f6a3b4'))
    heart(d, 860, 1400, 34, hexc('f04060'))
    d.rectangle((842, 1440, 878, 1476), fill=hexc('b77b45'))
    return img


def chat(T, msgs, name='Gatinha', typing=None):
    """msgs: list of (appear_time, side, text)."""
    img = chat_base(name).copy()
    d = ImageDraw.Draw(img)
    y = 470
    for at, side, text in msgs:
        if T < at:
            continue
        b = bubble_img(text, side)
        k = ease((T - at) / 0.18)
        sc = 0.6 + 0.4 * k + 0.06 * math.sin(min(1, (T - at) / 0.3) * math.pi)
        bb = b.resize((max(1, int(b.width * sc)), max(1, int(b.height * sc))))
        if side == 'r':
            x = 940 - bb.width
        else:
            cat_avatar(d, 175, y + 50, 40)
            x = 235
        img.paste(bb, (int(x), int(y)), bb)
        y += b.height + 40
    if typing and typing[0] <= T < typing[1]:
        cat_avatar(d, 175, y + 50, 40)
        d.rounded_rectangle((235, y, 420, y + 100), 34, fill=hexc('f48ca0'))
        for k in range(3):
            yy = y + 50 - 12 * max(0, math.sin(T * 10 - k * 0.9))
            d.ellipse((275 + k * 45 - 12, yy - 12, 275 + k * 45 + 12, yy + 12), fill=(255, 255, 255))
    return img


# ---------------------------------------------------------------- captions & fx
@functools.lru_cache(maxsize=None)
def cap_img(text, red):
    f = F_CAP
    bb = f.getbbox(text, stroke_width=14)
    im = Image.new('RGBA', (bb[2] - bb[0] + 40, bb[3] - bb[1] + 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.text((20 - bb[0], 20 - bb[1]), text, font=f, fill=(255, 48, 48) if red else (255, 255, 255),
           stroke_width=14, stroke_fill=(0, 0, 0))
    return im


def captions(img, T, y=1300):
    for t0, t1, text, red in CAPS:
        if t0 <= T < t1:
            c = cap_img(text, red)
            k = ease((T - t0) / 0.1)
            sc = 0.78 + 0.22 * k
            c2 = c.resize((max(1, int(c.width * sc)), max(1, int(c.height * sc))))
            img.paste(c2, (int(W / 2 - c2.width / 2), int(y - c2.height / 2)), c2)
            break
    return img


def flash(img, T, t0, dur=0.35):
    if 0 <= T - t0 < dur:
        a = 1 - (T - t0) / dur
        img = Image.blend(img, Image.new('RGB', (W, H), (255, 255, 255)), a * 0.9)
    return img


def hearts_up(img, T, t0, n=10, seed=1, color=(240, 64, 96)):
    d = ImageDraw.Draw(img)
    rnd = random.Random(seed)
    for k in range(n):
        x0, sp, r, ph = rnd.choice((rnd.uniform(30, 120), rnd.uniform(960, 1050))), rnd.uniform(220, 420), rnd.uniform(22, 48), rnd.uniform(0, 1.5)
        tt = T - t0 - ph
        if tt < 0:
            continue
        y = 1700 - sp * tt
        if y < -60:
            continue
        heart(d, x0 + 30 * math.sin(tt * 3 + k), y, r, color)
    return img


def confetti(img, T, t0):
    d = ImageDraw.Draw(img)
    rnd = random.Random(5)
    cols = [hexc(c) for c in ('f04060', 'f6c445', '4fb0e9', '7ad36b', 'b06be0', 'ffffff')]
    for k in range(120):
        x, sp, ph, c = rnd.uniform(0, W), rnd.uniform(300, 600), rnd.uniform(0, 1.2), rnd.choice(cols)
        tt = T - t0 - ph
        if tt < 0:
            continue
        y = -40 + sp * tt
        xx = x + 40 * math.sin(tt * 4 + k)
        a = tt * 6 + k
        w, h = 18 * abs(math.cos(a)) + 4, 26
        d.rectangle((xx - w / 2, y - h / 2, xx + w / 2, y + h / 2), fill=c)
    return img


def buzz_lines(img, T, t0, cx, cy, dur=0.9):
    if not (0 <= T - t0 < dur):
        return img
    d = ImageDraw.Draw(img)
    on = int((T - t0) * 12) % 2 == 0
    if on:
        for s in (-1, 1):
            for k in range(3):
                x = cx + s * (90 + k * 28)
                d.line([(x, cy - 50 + k * 8), (x, cy + 50 - k * 8)], fill=(255, 255, 255), width=10)
        f = F_SMALL
        d.text((cx + 120, cy - 170), 'bzz', font=f, fill=(255, 255, 255), stroke_width=8, stroke_fill=(0, 0, 0))
    return img


def talk(T, t0, t1):
    return 'open' if t0 <= T < t1 and int(T * 9) % 2 == 0 else 'smile'


# ---------------------------------------------------------------- scenes
def s_intro(T):
    i = 0
    msgs = [(starts[i] + 0.2, 'l', 'bom dia, amor'),
            (wt(i, 'dois') - 0.2, 'r', '2 anos hoje!'),
            (wt(i, 'nunca') - 0.1, 'l', 'um dia a gente se vê pessoalmente')]
    img = chat(T, msgs)
    img = hearts_up(img, T, 0.6, n=8, seed=2, color=hexc('f06a88'))
    return camera(img, 1.0 + 0.04 * (T - SCENE_T[0]) / 6 + punch(T))


def s_convite(T):
    i = 1
    img = bg_dining().copy().convert('RGBA')
    mouth = 'o'
    eyes = 'dot'
    put(img, 'guest:#e87fb1:#c9c9c9:l', 1.0, 170, 1520, eyes='happy', mouth='smile')
    put(img, 'groom', 1.35, 560, 1890, eyes=eyes, mouth=mouth, item='card')
    img = dining_table(img.convert('RGB'))
    tc = wt(i, 'convite')
    if T > tc:
        img = glow(img, 620, 1100, 200, (255, 236, 140), 0.5 * min(1, (T - tc) / 0.2))
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.08 + 0.08 * p + punch(T), 560, 1000)


def s_resposta(T):
    i = 2
    msgs = [(SCENE_T[i] + 0.1, 'l', 'bom dia, amor'),
            (SCENE_T[i] + 0.1, 'r', 'preciso te contar... vou casar'),
            (wt(i, 'já'), 'l', 'Já sei do seu casamento. Eu vou.')]
    img = chat(T, msgs, typing=(SCENE_T[i] + 0.3, wt(i, 'já')))
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.02 + 0.06 * p + punch(T), 540, 800)


def church_couple(T, groom_face=('dot', 'o'), bride_face=('happy', 'smile'), shake=0.0, door=0.0, guests='dot'):
    img = church_door(bg_church(), door)
    img = pews(img, guest_eyes=guests, T=T, skip_near=2)
    img = img.convert('RGBA')
    put(img, 'bride', 1.3, 790, 2010, eyes=bride_face[0], mouth=bride_face[1])
    put(img, 'groom', 1.3, 300 + shake, 2010, eyes=groom_face[0], mouth=groom_face[1])
    return img.convert('RGB')


def s_sabado(T):
    i = 3
    tv = wt(i, 'vibrou')
    shake = 10 * math.sin(T * 80) if 0 <= T - tv < 0.9 else 0
    gf = ('wide', 'o') if T > tv else ('dot', 'smile')
    img = church_couple(T, groom_face=gf, shake=shake)
    img = buzz_lines(img, T, tv, 300, 1500)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.0 + 0.06 * p + punch(T), 540, 1150)


def s_cheguei(T):
    i = 4
    msgs = [(SCENE_T[i], 'l', 'Já sei do seu casamento. Eu vou.'),
            (wt(i, 'cheguei'), 'l', 'Cheguei. Tô na porta.')]
    img = chat(T, msgs, typing=(SCENE_T[i] + 0.05, wt(i, 'cheguei')))
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.04 + 0.08 * p + punch(T), 540, 900)


def s_padre(T):
    i = 5
    img = bg_altar().copy().convert('RGBA')
    put(img, 'priest', 1.45, 540, 1820, eyes='dot', mouth=talk(T, wt(i, 'alguém'), ends[i]), item='book')
    img = altar_table(img.convert('RGB'))
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.05 + 0.1 * p + punch(T), 540, 900)


def s_porta(T):
    i = 6
    ta = wt(i, 'abriu')
    te = wt(i, 'ela')
    door = ease((T - ta) / 0.8)
    turned = T > ta + 0.2
    img = church_door(bg_church(), door)
    img = pews(img, guest_eyes='back' if turned else 'dot', T=T)
    if T > te - 0.2:
        img = img.convert('RGBA')
        a = ease((T - te + 0.2) / 0.4)
        put(img, 'hood', 0.30, 540, 1092 - 0 * a)
        img = img.convert('RGB')
    img = vignette(img, 0.25 + 0.35 * door)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    z = 1.0 + 0.9 * ease(p * 1.1)
    return camera(img, z + punch(T), 540, 960 + 40 * p)


def s_silencio(T):
    i = 7
    tt = wt(i, 'tirou')
    tc = wt(i, 'congelei')
    if T < tt:
        p = (T - SCENE_T[i]) / (tt - SCENE_T[i])
        img = church_door(bg_church(), 1.0)
        img = pews(img, guest_eyes='back', T=T)
        img = img.convert('RGBA')
        q = ease(p)
        y = lerp(1100, 1560, q) - abs(math.sin(T * 7)) * 10
        put(img, 'hood', lerp(0.33, 1.0, q), 540, y)
        img = vignette(img.convert('RGB'), 0.55)
        return camera(img, 1.15 + 0.1 * p, 540, lerp(1000, 1200, q))
    if T < tc:
        img = bg_church().filter(ImageFilter.GaussianBlur(14)).convert('RGBA')
        p = (T - tt) / (tc - tt)
        put(img, 'hood', 2.6, 540, 900, anchor='head')
        img = vignette(img.convert('RGB'), 0.6)
        return camera(img, 1.0 + 0.12 * p, 540, 900)
    img = bg_altar().filter(ImageFilter.GaussianBlur(14)).convert('RGBA')
    put(img, 'groom', 2.5, 540 + 6 * math.sin(T * 60), 860, anchor='head', eyes='wide', mouth='big_o', shock=True, sweat=True)
    img = vignette(img.convert('RGB'), 0.5)
    img = flash(img, T, tc, 0.2)
    return camera(img, 1.05 + punch(T) * 1.5, 540, 900)


def s_vo(T):
    i = 8
    t0 = SCENE_T[i]
    img = bg_church().filter(ImageFilter.GaussianBlur(14)).convert('RGBA')
    put(img, 'hood_revealed', 2.4, 540, 880, anchor='head', eyes='happy', mouth='smile')
    img = img.convert('RGB')
    img = flash(img, T, wt(i, 'vó') - 0.05, 0.45)
    p = (T - t0) / (SCENE_T[i + 1] - t0)
    return camera(img, 1.0 + 0.05 * p + punch(T) * 2, 540, 880)


def s_explica(T):
    i = 9
    tv, tq = wt(i, 'você'), wt(i, 'eu', 1)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    if tv <= T < tq:
        img = bg_room().copy().convert('RGBA')
        put(img, 'groom', 1.3, 540, 1900, eyes='dot', mouth='flat', item='phone')
        img = room_front(img.convert('RGB'))
        img = glow(img, 640, 1110, 160, (120, 210, 255), 0.45)
        img = Image.blend(img, Image.new('RGB', (W, H), (60, 80, 140)), 0.25)
        img = vignette(img, 0.7)
        return camera(img, 1.1 + 0.05 * (T - tv), 560, 1050)
    img = bg_church().filter(ImageFilter.GaussianBlur(14)).convert('RGBA')
    put(img, 'hood_revealed', 2.2, 540, 900, anchor='head', eyes='dot', mouth=talk(T, starts[i], ends[i]))
    img = img.convert('RGB')
    return camera(img, 1.0 + 0.06 * p + punch(T), 540, 900)


def s_noiva(T):
    i = 10
    ts = wt(i, 'segurou')
    img = bg_altar().filter(ImageFilter.GaussianBlur(10)).convert('RGBA')
    put(img, 'groom', 1.6, 330, 2150, eyes='dot', mouth='o')
    put(img, 'bride', 1.6, 760, 2150, eyes='happy', mouth=talk(T, wt(i, 'eu'), ends[i]))
    img = img.convert('RGB')
    if T > ts:
        d = ImageDraw.Draw(img)
        k = ease((T - ts) / 0.25)
        heart(d, 545, 1330 - 40 * k, 70 * k + 1, (240, 64, 96))
    img = hearts_up(img, T, ts, n=8, seed=4)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.0 + 0.06 * p + punch(T), 540, 1000)


def s_riso(T):
    i = 11
    img = church_door(bg_church(), 1.0)
    img = pews(img, guest_eyes='happy', guest_mouth='laugh', bounce=1.0, T=T, skip_near=1)
    img = img.convert('RGBA')
    put(img, 'hood_revealed', 0.95, 540, 1600 - abs(math.sin(T * 8)) * 15, eyes='happy', mouth='laugh')
    put(img, 'bride', 1.15, 820, 1990, eyes='happy', mouth='laugh')
    put(img, 'groom', 1.15, 260, 1990 - abs(math.sin(T * 8 + 1)) * 12, eyes='happy', mouth='laugh')
    img = img.convert('RGB')
    img = confetti(img, T, SCENE_T[i])
    tc = wt(i, 'casei')
    if T > tc:
        img = hearts_up(img, T, tc, n=14, seed=9)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    return camera(img, 1.0 + 0.05 * p + punch(T), 540, 1150)


def s_final(T):
    i = 12
    tv = wt(i, 'vibra')
    tm = wt(i, 'medo')
    ts = wt(i, 'segue')
    shake = 8 * math.sin(T * 80) if 0 <= T - tv < 0.9 else 0
    img = bg_room().copy().convert('RGBA')
    scared = T > tv
    put(img, 'groom', 1.3, 540 + shake, 1900, eyes='wide' if scared else 'dot',
        mouth='wavy' if scared else 'smile', item='phone', sweat=scared)
    img = room_front(img.convert('RGB'))
    img = glow(img, 640, 1110, 170, (120, 210, 255), 0.5)
    img = buzz_lines(img, T, tv, 640, 1100)
    if T > tm:
        b = bubble_img('oi, sumido... saudade', 'l')
        k = ease((T - tm) / 0.2)
        bb = b.resize((max(1, int(b.width * k)), max(1, int(b.height * k))))
        d = ImageDraw.Draw(img)
        cat_avatar(d, 170, 330, 55 * k + 1)
        img.paste(bb, (240, 290), bb)
    p = (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])
    img = camera(img, 1.05 + 0.08 * p + punch(T), 540, 1000)
    if T > ts:
        k = ease((T - ts) / 0.3)
        img = Image.blend(img, Image.new('RGB', (W, H), (0, 0, 0)), 0.55 * k)
        d = ImageDraw.Draw(img)
        t1 = 'PARTE 3'
        sc = 0.6 + 0.4 * k
        f = font(900, int(190 * sc))
        tw = f.getlength(t1)
        d.text((W / 2 - tw / 2, 700), t1, font=f, fill=(255, 214, 60), stroke_width=14, stroke_fill=(0, 0, 0))
        t2 = 'segue pra não perder'
        tw2 = F_SMALL.getlength(t2)
        d.text((W / 2 - tw2 / 2, 960), t2, font=F_SMALL, fill=(255, 255, 255), stroke_width=8, stroke_fill=(0, 0, 0))
    return img


SCENES = [s_intro, s_convite, s_resposta, s_sabado, s_cheguei, s_padre, s_porta, s_silencio, s_vo, s_explica, s_noiva,
          s_riso, s_final]


def frame(T):
    k = 0
    while k + 1 < len(SCENES) and T >= SCENE_T[k + 1]:
        k += 1
    img = SCENES[k](T)
    if img.mode != 'RGB':
        img = img.convert('RGB')
    else:
        img = img.copy()
    return captions(img, T)


def timeline():
    return {'starts': starts, 'ends': ends, 'total': TOTAL, 'scene_t': SCENE_T, 'keytimes': KEYTIMES,
            'events': {'buzz1': wt(3, 'vibrou'), 'buzz2': wt(12, 'vibra'), 'door': wt(6, 'abriu'),
                       'congelei': wt(7, 'congelei'), 'vo': wt(8, 'vó'), 'riso': starts[11], 'parte3': wt(12, 'segue'),
                       'msg': [wt(2, 'já'), wt(4, 'cheguei'), wt(12, 'medo')]}}


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'timeline':
        json.dump(timeline(), open(os.path.join(HERE, 'timeline.json'), 'w'), indent=1)
        print('total', TOTAL)
    elif mode == 'still':
        for ts in sys.argv[3:]:
            frame(float(ts)).save(os.path.join(sys.argv[2], f'still_{float(ts):06.2f}.jpg'), quality=88)
    elif mode == 'chunk':
        k, n, out = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
        nf = int(math.ceil(TOTAL * FPS))
        a, b = nf * k // n, nf * (k + 1) // n
        p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}',
                              '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'medium', '-crf', '19',
                              '-pix_fmt', 'yuv420p', out], stdin=subprocess.PIPE)
        for f in range(a, b):
            p.stdin.write(frame(f / FPS).tobytes())
        p.stdin.close()
        p.wait()
