"""Blocky 2D characters drawn with PIL. Base canvas 520x800 units, bottom-center at (260,790)."""
from PIL import Image, ImageDraw, ImageFilter
import math, functools

SS = 2  # supersample factor for sprites
BW, BH = 520, 800


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3])


def hexc(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


class Pen:
    def __init__(self):
        self.img = Image.new('RGBA', (BW * SS, BH * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def s(self, box):
        return [v * SS for v in box]

    def rect(self, box, fill, r=14, shade_k=0.86, outline=None):
        fill = hexc(fill) if isinstance(fill, str) else fill
        x0, y0, x1, y1 = box
        r = min(r, (x1 - x0) / 2 - 1, (y1 - y0) / 2 - 1)
        if shade_k:
            self.d.rounded_rectangle(self.s(box), r * SS, fill=shade(fill, shade_k))
            w = (x1 - x0) * 0.2
            self.d.rounded_rectangle(self.s((x0, y0, x1 - w, y1)), r * SS, fill=fill)
        else:
            self.d.rounded_rectangle(self.s(box), r * SS, fill=fill, outline=outline)

    def ell(self, box, fill, outline=None, width=0):
        fill = hexc(fill) if isinstance(fill, str) else fill
        self.d.ellipse(self.s(box), fill=fill, outline=outline, width=width * SS)

    def poly(self, pts, fill):
        fill = hexc(fill) if isinstance(fill, str) else fill
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill)

    def arc(self, box, a0, a1, fill, width):
        self.d.arc(self.s(box), a0, a1, fill=fill, width=width * SS)

    def line(self, pts, fill, width):
        self.d.line([(x * SS, y * SS) for x, y in pts], fill=fill, width=width * SS, joint='curve')

    def pie(self, box, a0, a1, fill):
        self.d.pieslice(self.s(box), a0, a1, fill=fill)


DARK = (40, 24, 24)


def face(p, eyes='dot', mouth='o', blush=False, freckles=False, sweat=False, shock=False, glasses=False,
         eye_col=DARK):
    if eyes == 'dot':
        p.ell((218, 210, 236, 242), eye_col)
        p.ell((284, 210, 302, 242), eye_col)
        p.ell((222, 214, 229, 222), (255, 255, 255))
        p.ell((288, 214, 295, 222), (255, 255, 255))
    elif eyes == 'happy':
        p.arc((208, 214, 244, 248), 200, 340, eye_col, 6)
        p.arc((276, 214, 312, 248), 200, 340, eye_col, 6)
    elif eyes == 'sleep':
        p.arc((208, 200, 244, 234), 20, 160, eye_col, 6)
        p.arc((276, 200, 312, 234), 20, 160, eye_col, 6)
    elif eyes == 'wide':
        for x in (225, 295):
            p.ell((x - 24, 198, x + 24, 252), (255, 255, 255), outline=DARK, width=4)
            p.ell((x - 7, 218, x + 7, 236), DARK)
    elif eyes == 'glow':
        p.ell((212, 214, 240, 236), (255, 236, 150))
        p.ell((280, 214, 308, 236), (255, 236, 150))
    elif eyes == 'wink':
        p.ell((218, 210, 236, 242), eye_col)
        p.arc((276, 214, 312, 248), 200, 340, eye_col, 6)
    if glasses:
        for x in (227, 293):
            p.ell((x - 30, 198, x + 30, 254), None, outline=(30, 30, 30), width=5)
        p.line([(257, 222), (263, 222)], (30, 30, 30), 5)
    if mouth == 'o':
        p.ell((250, 264, 270, 290), (70, 30, 30))
    elif mouth == 'big_o':
        p.ell((242, 258, 278, 312), (70, 30, 30))
        p.ell((250, 292, 270, 308), (220, 110, 120))
    elif mouth == 'smile':
        p.arc((236, 248, 284, 284), 20, 160, DARK, 6)
    elif mouth == 'open':
        p.pie((238, 252, 282, 296), 0, 180, (70, 30, 30))
        p.ell((250, 280, 270, 294), (220, 110, 120))
    elif mouth == 'laugh':
        p.pie((224, 240, 296, 316), 0, 180, (70, 30, 30))
        p.ell((244, 286, 276, 312), (220, 110, 120))
    elif mouth == 'flat':
        p.line([(244, 276), (276, 276)], DARK, 6)
    elif mouth == 'wavy':
        p.line([(236, 280), (246, 272), (256, 280), (266, 272), (276, 280), (284, 274)], DARK, 5)
    if blush:
        p.ell((192, 258, 222, 276), (246, 160, 170))
        p.ell((298, 258, 328, 276), (246, 160, 170))
    if freckles:
        for x, y in ((205, 250), (214, 258), (200, 262), (306, 250), (315, 258), (320, 248)):
            p.ell((x - 3, y - 3, x + 3, y + 3), (200, 110, 70))
    if sweat:
        p.poly([(350, 160), (338, 196), (362, 196)], (140, 200, 255))
        p.ell((337, 184, 363, 210), (140, 200, 255))
    if shock:
        for x in (225, 260, 295):
            p.line([(x, 140), (x, 175)], (90, 120, 230), 6)


def body_blocky(p, skin, shirt, pants, shoes=None, arms_skin=False, legs=True):
    if legs:
        p.rect((152, 560, 256, 790), pants)
        p.rect((264, 560, 368, 790), pants)
        if shoes:
            p.rect((148, 760, 258, 792), shoes, r=8, shade_k=0)
            p.rect((262, 760, 372, 792), shoes, r=8, shade_k=0)
    p.rect((66, 336, 144, 548), shirt)
    p.rect((376, 336, 454, 548), shirt)
    p.rect((70, 520, 142, 568), skin, r=12, shade_k=0.9)
    p.rect((378, 520, 450, 568), skin, r=12, shade_k=0.9)
    p.rect((144, 330, 376, 566), shirt, r=10)


def head(p, skin):
    p.rect((160, 140, 360, 330), skin, r=34, shade_k=0.93)


def held_item(p, item):
    if item == 'phone':
        p.rect((350, 420, 470, 560), (230, 228, 222), r=16, shade_k=0)
        p.rect((276, 400, 356, 470), (40, 40, 48), r=10, shade_k=0)
        p.rect((282, 406, 350, 462), (120, 210, 255), r=6, shade_k=0)
    elif item == 'card':
        p.rect((250, 380, 400, 560), (243, 200, 70), r=8, shade_k=0.9)
        p.ell((285, 420, 325, 460), None, outline=(200, 80, 40), width=4)
        p.ell((310, 420, 350, 460), None, outline=(200, 80, 40), width=4)
        hp = [(325, 520), (300, 495), (308, 482), (325, 492), (342, 482), (350, 495)]
        p.poly(hp, (220, 40, 50))
        p.rect((350, 470, 440, 560), (243, 240, 232), r=14, shade_k=0)
    elif item == 'book':
        p.rect((200, 440, 320, 520), (110, 60, 30), r=6, shade_k=0)
        p.rect((206, 446, 314, 470), (230, 220, 190), r=4, shade_k=0)


@functools.lru_cache(maxsize=None)
def make(kind, eyes='dot', mouth='o', item=None, **kw):
    kw = dict(kw)
    p = Pen()
    if kind == 'groom':
        skin = (243, 241, 236)
        body_blocky(p, skin, (246, 244, 238), (240, 238, 232), shoes=(60, 60, 60))
        p.poly([(240, 332), (280, 332), (272, 350), (248, 350)], (200, 20, 40))
        p.poly([(250, 348), (270, 348), (274, 500), (260, 520), (246, 500)], (200, 20, 40))
        head(p, skin)
        face(p, eyes, mouth, **kw)
        g = (47, 143, 58)
        p.ell((142, 50, 378, 200), g)
        p.rect((148, 130, 372, 182), shade(g, 0.85), r=24, shade_k=0)
        p.rect((134, 160, 188, 300), g, r=24)
        p.rect((332, 160, 386, 300), g, r=24)
        p.ell((170, 66, 260, 110), shade(g, 1.15))
    elif kind == 'bride':
        skin = (248, 222, 205)
        hair = (176, 64, 44)
        # veil behind
        veil = Image.new('RGBA', p.img.size, (0, 0, 0, 0))
        vd = ImageDraw.Draw(veil)
        vd.polygon([(c * SS) for c in (150, 150, 370, 150, 470, 720, 50, 720)], fill=(255, 255, 255, 120))
        p.img.alpha_composite(veil)
        for cx, cy, r in ((150, 210, 52), (370, 210, 52), (140, 290, 46), (380, 290, 46), (150, 360, 40), (370, 360, 40)):
            p.ell((cx - r, cy - r, cx + r, cy + r), hair)
        p.rect((66, 336, 144, 548), (252, 252, 252))
        p.rect((376, 336, 454, 548), (252, 252, 252))
        p.rect((70, 520, 142, 568), skin, r=12, shade_k=0.9)
        p.rect((378, 520, 450, 568), skin, r=12, shade_k=0.9)
        p.poly([(150, 480), (370, 480), (440, 792), (80, 792)], (250, 250, 250))
        p.poly([(330, 480), (370, 480), (440, 792), (380, 792)], (225, 225, 230))
        p.rect((144, 330, 376, 500), (252, 252, 252), r=10)
        p.rect((144, 470, 376, 500), (242, 150, 184), r=6, shade_k=0)
        head(p, skin)
        face(p, eyes, mouth, blush=True, freckles=True, **kw)
        for cx, cy, r in ((190, 140, 44), (240, 124, 44), (290, 124, 44), (335, 142, 42)):
            p.ell((cx - r, cy - r, cx + r, cy + r), hair)
        for i, x in enumerate(range(186, 340, 22)):
            p.ell((x - 9, 88 + abs(i - 3) * 6 - 9, x + 9, 88 + abs(i - 3) * 6 + 9), (255, 255, 255), outline=(210, 210, 220), width=2)
    elif kind == 'wife':  # noiva de pijama, com tiara de gatinho
        skin, hair, pj = (248, 222, 205), (176, 64, 44), (158, 128, 214)
        for cx, cy, r in ((150, 210, 52), (370, 210, 52), (140, 290, 46), (380, 290, 46), (150, 360, 40), (370, 360, 40)):
            p.ell((cx - r, cy - r, cx + r, cy + r), hair)
        body_blocky(p, skin, pj, shade(pj, 0.9), shoes=(250, 190, 205))
        if item == 'hands':  # apaga os braços baixos e levanta as mãos vazias
            p.d.rectangle(p.s((60, 415, 143, 575)), fill=(0, 0, 0, 0))
            p.d.rectangle(p.s((377, 415, 460, 575)), fill=(0, 0, 0, 0))
            for x in (36, 406):
                p.rect((x, 250, x + 78, 415), pj)
                p.rect((x + 4, 200, x + 74, 262), skin, r=12, shade_k=0.9)
        for x, y in ((180, 380), (240, 440), (310, 390), (340, 500), (190, 520)):
            p.ell((x - 9, y - 9, x + 9, y + 9), (255, 236, 160))
        head(p, skin)
        face(p, eyes, mouth, blush=True, freckles=True, **kw)
        for cx, cy, r in ((190, 140, 44), (240, 124, 44), (290, 124, 44), (335, 142, 42)):
            p.ell((cx - r, cy - r, cx + r, cy + r), hair)
        for s in (-1, 1):
            p.poly([(260 + s * 98, 118), (260 + s * 80, 20), (260 + s * 22, 88)], (30, 28, 36))
            p.poly([(260 + s * 82, 100), (260 + s * 72, 48), (260 + s * 40, 86)], (230, 140, 160))
        if item == 'phone':
            held_item(p, item)
            p.rect((350, 420, 470, 560), pj, r=16)
            p.rect((340, 425, 400, 480), skin, r=12, shade_k=0.9)
        item = None
    elif kind == 'grandma' or kind == 'hood_revealed':
        skin = (240, 199, 162)
        if kind == 'grandma':
            p.rect((160, 700, 256, 790), skin)
            p.rect((264, 700, 360, 790), skin)
            p.rect((156, 766, 258, 792), (90, 60, 50), r=8, shade_k=0)
            p.rect((262, 766, 364, 792), (90, 60, 50), r=8, shade_k=0)
            dress = (231, 160, 196)
            body_blocky(p, skin, dress, dress, legs=False)
            p.rect((144, 520, 376, 712), dress, r=10)
            for x in range(170, 370, 40):
                for y in range(360, 700, 46):
                    p.ell((x - 6 + (y // 46 % 2) * 18, y - 6, x + 6 + (y // 46 % 2) * 18, y + 6), (255, 240, 250))
            p.poly([(144, 340), (190, 330), (376, 540), (376, 590)], (139, 90, 60))
        else:
            cloak(p)
            p.ell((120, 290, 400, 380), (34, 31, 40))  # hood fallen on shoulders
        head(p, skin)
        hair = (205, 205, 210)
        p.ell((200, 40, 320, 150), hair)
        p.rect((150, 120, 370, 190), hair, r=40, shade_k=0.92)
        p.rect((146, 150, 196, 270), hair, r=24, shade_k=0)
        p.rect((324, 150, 374, 270), hair, r=24, shade_k=0)
        face(p, eyes, mouth, glasses=True, blush=True, **kw)
    elif kind == 'hood':
        cloak(p)
        dark = (30, 28, 36)
        # cat ears
        p.poly([(165, 150), (190, 50), (250, 125)], dark)
        p.poly([(355, 150), (330, 50), (270, 125)], dark)
        p.poly([(185, 132), (196, 80), (230, 122)], (230, 140, 160))
        p.poly([(335, 132), (324, 80), (290, 122)], (230, 140, 160))
        p.rect((140, 110, 380, 360), dark, r=70, shade_k=0.9)
        p.rect((176, 160, 344, 330), (14, 13, 18), r=40, shade_k=0)
        face(p, 'glow', None)
    elif kind == 'priest':
        skin = (233, 185, 143)
        body_blocky(p, skin, (34, 34, 40), (34, 34, 40), shoes=(20, 20, 20))
        p.rect((230, 330, 290, 356), (255, 255, 255), r=4, shade_k=0)
        p.rect((180, 356, 210, 566), (120, 60, 140), r=4, shade_k=0)
        p.rect((310, 356, 340, 566), (120, 60, 140), r=4, shade_k=0)
        head(p, skin)
        p.rect((150, 190, 190, 270), (180, 180, 185), r=20, shade_k=0)
        p.rect((330, 190, 370, 270), (180, 180, 185), r=20, shade_k=0)
        face(p, eyes, mouth, **kw)
    elif kind.startswith('guest'):
        _, shirt, hair, style = kind.split(':')
        shirt, hair = hexc(shirt), hexc(hair)
        skin = (243, 241, 236) if style in ('s', 'b') else (236, 200, 170)
        body_blocky(p, skin, shirt, (70, 70, 90), shoes=(40, 40, 40))
        head(p, skin)
        if eyes == 'back':
            p.rect((156, 120, 364, 334), hair, r=40, shade_k=0.9)
        else:
            face(p, eyes, mouth, **kw)
            p.rect((154, 116, 366, 180), hair, r=30, shade_k=0.9)
            if style == 'l':
                p.rect((146, 140, 192, 320), hair, r=20, shade_k=0)
                p.rect((328, 140, 374, 320), hair, r=20, shade_k=0)
    if item:
        held_item(p, item)
    return p.img.filter(ImageFilter.SMOOTH)


def cloak(p):
    c = (34, 31, 40)
    p.poly([(140, 330), (380, 330), (440, 792), (80, 792)], c)
    p.poly([(330, 330), (380, 330), (440, 792), (390, 792)], shade(c, 0.75))
    p.rect((70, 520, 142, 568), (240, 199, 162), r=12, shade_k=0.9)
    p.rect((378, 520, 450, 568), (240, 199, 162), r=12, shade_k=0.9)
