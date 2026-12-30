"""Desenha os painéis, letreiros e grafites da cidade. Nada aqui é marca de verdade.

    python3 ferramentas/gerar_anuncios.py      (precisa de pillow e numpy)

anuncios.png: 12 painéis de 512x512 em cima (4 por linha) e 32 letreiros de 512x64 embaixo.
grafite.png: 4 pichações com transparência.
"""
import math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SAIDA = Path(__file__).parent.parent / 'mundo' / 'cidade' / 'materiais'
R = random.Random(7); N = np.random.default_rng(7)
F = "/usr/share/fonts/truetype/"
SERIFA, GROSSA, FINA = F + 'dejavu/DejaVuSerif-Bold.ttf', F + 'freefont/FreeSansBold.ttf', F + 'freefont/FreeSans.ttf'


def letra(lapis, texto, x, y, larga, alta, fonte, cor, **k):
    """Maior tamanho que cabe na caixa, centrado."""
    t = 400
    while t > 6:
        f = ImageFont.truetype(fonte, t); c = lapis.textbbox((0, 0), texto, font=f)
        if c[2] - c[0] <= larga and c[3] - c[1] <= alta:
            break
        t = int(t * 0.94)
    lapis.text((x - (c[2] + c[0]) / 2, y - (c[3] + c[1]) / 2), texto, font=f, fill=cor, **k)


def degrade(a, b, t=(512, 512), giro=0):
    y, x = np.mgrid[0:t[1], 0:t[0]]
    m = (y * math.cos(giro) + x * math.sin(giro)); m = (m - m.min()) / np.ptp(m)
    return Image.fromarray((np.array(a)[None, None] * (1 - m[..., None]) + np.array(b)[None, None] * m[..., None]).astype(np.uint8))


def ruido(t, escala):
    p = Image.fromarray((N.random((max(2, t[1] // escala), max(2, t[0] // escala))) * 255).astype(np.uint8))
    return np.asarray(p.resize(t, Image.BICUBIC), dtype=float) / 255


def gastar(im, forte=1.0):
    t = im.size
    a = np.asarray(im.convert('RGB'), dtype=float)
    sujo = ruido(t, 90) * 0.5 + ruido(t, 24) * 0.3 + ruido(t, 5) * 0.2
    risco = np.repeat(ruido((t[0], 8), 6)[:1], t[1], 0)
    a *= (1 - forte * np.clip(sujo - 0.32, 0, 1) * 1.1)[..., None] * (1 - forte * 0.35 * np.clip(risco - 0.45, 0, 1) * 2)[..., None]
    rasgo = (ruido(t, 60) * 0.65 + ruido(t, 14) * 0.35) > 0.74
    a[rasgo] = a[rasgo] * 0.15 + np.array([88, 84, 76]) * 0.8
    return Image.fromarray(np.clip(a * 0.82 + 8, 0, 255).astype(np.uint8))


def cidade(lapis, cor, base=430, alto=200):
    x = 0
    while x < 512:
        l, h = R.randint(18, 60), R.randint(40, alto)
        lapis.rectangle((x, base - h, x + l, 512), fill=cor); x += l + R.randint(-4, 6)


def painel(i):
    if i == 0:
        im = degrade((60, 8, 14), (12, 3, 8)); d = ImageDraw.Draw(im)
        for x in range(0, 512, 34):
            d.polygon([(x, 0), (x + 17, 0), (x + 13, 512), (x + 3, 512)], fill=(96, 14, 20))
        d.ellipse((116, 150, 396, 430), fill=(240, 214, 140)); d.rectangle((0, 330, 512, 512), fill=(22, 6, 10))
        letra(d, 'THE LAST', 256, 72, 420, 70, SERIFA, (248, 226, 170)); letra(d, 'CURTAIN', 256, 150, 450, 80, SERIFA, (248, 226, 170))
        d.ellipse((236, 226, 276, 270), fill=(20, 5, 8)); d.polygon([(256, 262), (204, 420), (308, 420)], fill=(20, 5, 8))
        letra(d, 'A NEW MUSICAL  ·  8 SHOWS A WEEK', 256, 456, 440, 26, FINA, (230, 200, 160))
    elif i == 1:
        im = degrade((200, 24, 30), (120, 6, 14), giro=0.5); d = ImageDraw.Draw(im)
        for k in range(70):
            r = R.randint(3, 16); x, y = R.randint(0, 512), R.randint(0, 512); d.ellipse((x - r, y - r, x + r, y + r), outline=(240, 120, 110), width=2)
        d.rounded_rectangle((322, 90, 446, 440), 36, fill=(60, 14, 10)); d.rounded_rectangle((350, 40, 418, 130), 20, fill=(60, 14, 10)); d.rectangle((322, 220, 446, 320), fill=(245, 240, 230))
        letra(d, 'ZUNO', 384, 268, 110, 46, GROSSA, (190, 20, 26)); letra(d, 'ZUNO', 160, 190, 270, 110, GROSSA, (255, 250, 240))
        letra(d, 'COLA', 160, 300, 270, 90, GROSSA, (255, 250, 240)); letra(d, 'drink it cold.', 160, 390, 240, 34, SERIFA, (255, 214, 190))
    elif i == 2:
        im = degrade((8, 14, 40), (70, 40, 80)); d = ImageDraw.Draw(im); cidade(d, (6, 8, 20))
        d.ellipse((350, 50, 440, 140), fill=(230, 226, 200))
        letra(d, 'NIGHT', 200, 110, 330, 110, GROSSA, (240, 240, 250)); letra(d, 'SHIFT', 200, 220, 330, 110, GROSSA, (240, 80, 60))
        letra(d, 'TONIGHT 9/8c', 256, 470, 400, 40, GROSSA, (250, 220, 120))
    elif i == 3:
        im = Image.new('RGB', (512, 512), (236, 190, 20)); d = ImageDraw.Draw(im)
        for k in range(-1, 12):
            for y in (0, 462):
                d.polygon([(k * 50, y), (k * 50 + 25, y), (k * 50 + 50, y + 50), (k * 50 + 25, y + 50)], fill=(18, 18, 18))
        letra(d, 'EMERGENCY', 256, 110, 450, 70, GROSSA, (18, 18, 18)); letra(d, 'STAY INDOORS', 256, 210, 450, 70, GROSSA, (170, 16, 10))
        letra(d, 'DO NOT APPROACH', 256, 300, 440, 44, GROSSA, (18, 18, 18)); letra(d, 'THE INFECTED', 256, 356, 440, 44, GROSSA, (18, 18, 18))
        letra(d, 'SHELTER: 42 ST & 8 AV', 256, 420, 420, 32, GROSSA, (18, 18, 18))
    elif i == 4:
        im = degrade((226, 200, 170), (160, 110, 90)); d = ImageDraw.Draw(im)
        d.polygon([(210, 200), (302, 200), (330, 430), (182, 430)], fill=(246, 226, 180)); d.rectangle((228, 150, 284, 200), fill=(60, 44, 36))
        letra(d, 'Lumière', 256, 80, 400, 84, SERIFA, (70, 40, 34)); letra(d, 'eau de nuit', 256, 470, 260, 34, SERIFA, (70, 40, 34))
    elif i == 5:
        im = degrade((90, 170, 220), (220, 240, 246)); d = ImageDraw.Draw(im); cidade(d, (40, 70, 100), 420, 250)
        d.rounded_rectangle((60, 350, 452, 470), 18, fill=(200, 30, 30)); d.rectangle((60, 330, 452, 356), fill=(240, 240, 240))
        for x in range(80, 440, 46):
            d.rectangle((x, 372, x + 34, 408), fill=(30, 50, 66))
        for x in (130, 380):
            d.ellipse((x - 30, 440, x + 30, 500), fill=(16, 16, 16))
        letra(d, 'SEE THE CITY', 256, 80, 440, 74, GROSSA, (16, 40, 76)); letra(d, 'uptown · downtown · all around', 256, 150, 420, 30, FINA, (16, 40, 76))
    elif i == 6:
        im = degrade((16, 46, 44), (6, 16, 20)); d = ImageDraw.Draw(im)
        d.rectangle((26, 26, 486, 486), outline=(214, 180, 104), width=6)
        letra(d, 'HOTEL', 256, 130, 260, 56, SERIFA, (214, 180, 104)); letra(d, 'PALOMA', 256, 236, 400, 100, SERIFA, (236, 206, 130))
        letra(d, '412 ROOMS · ROOFTOP BAR', 256, 350, 380, 30, FINA, (214, 200, 160)); letra(d, 'VACANCY', 256, 426, 220, 44, GROSSA, (230, 70, 50))
    elif i == 7:
        im = degrade((250, 220, 0), (250, 120, 0), giro=0.8); d = ImageDraw.Draw(im)
        d.polygon([(300, 20), (150, 290), (246, 290), (190, 492), (400, 200), (288, 200)], fill=(20, 20, 24))
        letra(d, 'ZAPP!', 256, 256, 460, 150, GROSSA, (255, 255, 255), stroke_width=8, stroke_fill=(20, 20, 24))
    elif i == 8:
        im = degrade((20, 20, 26), (60, 20, 16)); d = ImageDraw.Draw(im)
        for k in range(200):
            x, y = R.randint(0, 512), R.randint(200, 512); r = R.randint(1, 4); d.ellipse((x, y, x + r, y + r), fill=(250, R.randint(90, 180), 40))
        d.polygon([(0, 512), (120, 250), (190, 330), (270, 190), (380, 360), (440, 300), (512, 512)], fill=(10, 8, 10))
        letra(d, 'RED', 256, 80, 440, 80, SERIFA, (236, 226, 210)); letra(d, 'SUMMIT', 256, 160, 330, 70, SERIFA, (236, 226, 210))
        letra(d, 'ONLY IN THEATERS', 256, 470, 340, 32, GROSSA, (240, 150, 70))
    elif i == 9:
        im = degrade((230, 230, 226), (190, 196, 200)); d = ImageDraw.Draw(im)
        for k, c in enumerate([(200, 40, 40), (30, 90, 160), (30, 130, 80), (230, 160, 30)]):
            d.rounded_rectangle((56 + k * 104, 200, 142 + k * 104, 370), 14, fill=c); d.rectangle((66 + k * 104, 214, 132 + k * 104, 330), fill=(20, 24, 30))
        letra(d, 'FOUR COLORS. ONE PHONE.', 256, 100, 440, 60, GROSSA, (30, 30, 34)); letra(d, 'nova.', 256, 440, 200, 80, GROSSA, (30, 30, 34))
    elif i == 10:
        a = np.zeros((512, 512, 3)); cores = [(190, 190, 190), (190, 190, 20), (20, 190, 190), (20, 190, 20), (190, 20, 190), (190, 20, 20), (20, 20, 190)]
        for k, c in enumerate(cores):
            a[:, k * 512 // 7:(k + 1) * 512 // 7] = c
        for k in range(60):
            y = R.randint(0, 500); a[y:y + R.randint(1, 12)] = np.roll(a[y], R.randint(20, 400), 0) * R.random()
        im = Image.fromarray(a.astype(np.uint8)); d = ImageDraw.Draw(im); d.rectangle((90, 200, 422, 312), fill=(10, 10, 14)); letra(d, 'NO SIGNAL', 256, 256, 290, 60, GROSSA, (230, 230, 230))
    else:
        im = Image.new('RGB', (512, 512), (14, 15, 18)); d = ImageDraw.Draw(im)
        for x in range(0, 512, 64):
            d.line((x, 0, x, 512), fill=(30, 31, 35), width=2); d.line((0, x, 512, x), fill=(30, 31, 35), width=2)
        for k in range(9):
            x, y = R.randint(0, 7) * 64, R.randint(0, 7) * 64; d.rectangle((x, y, x + 64, y + 64), fill=R.choice([(4, 4, 5), (34, 40, 52), (26, 22, 22)]))
        for k in range(14):
            g = R.random() * 6.28; p = [(330, 170)]
            for s in range(6):
                p.append((p[-1][0] + math.cos(g) * 40, p[-1][1] + math.sin(g) * 40)); g += R.uniform(-0.4, 0.4)
            d.line(p, fill=(90, 94, 100), width=1)
    return im.convert('RGB')


NOMES = ['DELI', 'PIZZA', 'LAUNDROMAT', 'SHOE REPAIR', 'JEWELRY', 'SOUVENIRS & GIFTS', 'PARKING', 'COFFEE SHOP', 'BAGELS', 'NAILS & SPA', 'BOOKS', 'THEATRE', 'TICKETS',
         'ELECTRONICS', 'HOTEL', 'BARBER SHOP', 'FLOWERS', 'LIQUORS', 'HARDWARE', 'CHECKS CASHED', 'DRY CLEANERS', 'STEAKHOUSE', 'NOODLES', 'KARAOKE', 'LOCKSMITH',
         'OPTICIAN', 'PAWN SHOP', 'TAILOR', 'FRESH FRUIT', 'COMEDY CLUB', 'JAZZ BAR', 'FOR RENT']
FUNDOS = [((150, 22, 20), (250, 240, 220)), ((18, 70, 44), (246, 236, 200)), ((20, 44, 96), (240, 240, 240)), ((230, 190, 40), (30, 20, 16)), ((30, 28, 28), (236, 200, 110)),
          ((226, 222, 210), (150, 20, 20)), ((226, 222, 210), (24, 40, 90)), ((96, 30, 60), (250, 230, 230)), ((200, 90, 20), (255, 250, 236))]
folha = Image.new('RGB', (2048, 2048))
for i in range(12):
    folha.paste(gastar(painel(i), 0.9), (i % 4 * 512, i // 4 * 512))
for i, nome in enumerate(NOMES):
    fundo, tinta = FUNDOS[(i * 5 + i // 4) % len(FUNDOS)]
    im = Image.new('RGB', (512, 64), fundo); d = ImageDraw.Draw(im)
    d.rectangle((3, 3, 508, 60), outline=tinta, width=2); letra(d, nome, 256, 32, 440, 36, [GROSSA, SERIFA][i % 3 == 0], tinta)
    folha.paste(gastar(im, 0.8), (i % 4 * 512, 1536 + i // 4 * 64))
folha.save(SAIDA / 'anuncios.png', optimize=True)

# Pichações: traços grossos e curvos, com contorno.
arte = Image.new('RGBA', (1024, 256), (0, 0, 0, 0))
for i, (texto, cor, borda) in enumerate([('RYZE', (210, 60, 130), (20, 14, 30)), ('NO HOPE', (230, 230, 226), None), ('KAOZ', (60, 170, 200), (12, 20, 40)), ('THEY R HERE', (180, 14, 12), None)]):
    im = Image.new('RGBA', (512, 512), (0, 0, 0, 0)); d = ImageDraw.Draw(im); x = 40
    passo = 430 / len(texto)
    for c in texto:
        f = ImageFont.truetype(F + ('freefont/FreeSansBoldOblique.ttf' if borda else 'freefont/FreeSansOblique.ttf'), int(min(260, passo * (1.9 if borda else 1.7))))
        t = Image.new('RGBA', (400, 400), (0, 0, 0, 0)); ImageDraw.Draw(t).text((200, 200), c, font=f, fill=cor, anchor='mm', stroke_width=13 if borda else 3, stroke_fill=borda or cor)
        t = t.rotate(R.uniform(-16, 16), resample=Image.BICUBIC); im.alpha_composite(t, (int(max(0, x + passo / 2 - 200)), int(56 + R.uniform(-26, 26)))) if x + passo / 2 >= 200 else im.alpha_composite(t.crop((int(200 - x - passo / 2), 0, 400, 400)), (0, int(56 + R.uniform(-26, 26))))
        x += passo
    d = ImageDraw.Draw(im)
    for k in range(7):
        x, y = R.randint(60, 440), R.randint(280, 330); d.line((x, y, x, y + R.randint(30, 130)), fill=(borda or cor) + (200,), width=4)
    arte.alpha_composite(im.filter(ImageFilter.GaussianBlur(1.2)).resize((256, 256), Image.LANCZOS), (i * 256, 0))
arte.save(SAIDA / 'grafite.png', optimize=True)

# O táxi amarelo é o sedã com a lataria repintada.
CARROS = Path(__file__).parent.parent / 'veiculos' / 'modelos'
a = np.asarray(Image.open(CARROS / 'seda.png').convert('RGB'), dtype=float) / 255
claro = a.max(-1); cinza = a.mean(-1)
verde = np.clip((a[..., 1] - a[..., 0]) / np.maximum(claro, 0.02) * 9 - 0.35, 0, 1) * np.clip((claro - 0.13) * 9, 0, 1)
tinta = np.clip(cinza[..., None] * 2.1, 0, 1) * np.array([0.98, 0.66, 0.05])
a = a * (1 - verde[..., None]) + tinta * verde[..., None]
Image.fromarray((a * 255).astype(np.uint8)).save(CARROS / 'taxi.png', optimize=True)
(CARROS / 'taxi.tres').write_text((CARROS / 'seda.tres').read_text().replace('modelos/seda.png', 'modelos/taxi.png'))
