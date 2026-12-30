"""Pinta as folhas das roças e do capim: mundo/cidade/vale/{milho,trigo,capim}.png. Precisa de numpy, scipy e pillow."""
import math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

SAIDA = Path('mundo/cidade/vale')


def folha(d, x, y, giro, comprido, largo, cai, cor, passos=14):
    """Folha comprida que sobe, dobra e cai: uma metade clara, a outra escura, com nervura."""
    meio, lados = [], []
    for k in range(passos + 1):
        t = k / passos; meio.append((x, y)); lados.append(largo * (0.35 + 1.3 * t) * (1 - t) ** 0.75 * 1.5)
        x += math.sin(giro) * comprido / passos; y -= math.cos(giro) * comprido / passos; giro += cai / passos * (0.4 + 1.6 * t) * (1 if giro >= 0 else -1)
    for lado, claro in ((1, 1.12), (-1, 0.8)):
        borda = []
        for k, (p, l) in enumerate(zip(meio, lados)):
            a, b = meio[max(k - 1, 0)], meio[min(k + 1, passos)]; c = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
            borda.append((p[0] - (b[1] - a[1]) / c * l * lado, p[1] + (b[0] - a[0]) / c * l * lado))
        for k in range(passos):
            tom = claro * (0.72 + 0.5 * k / passos)
            d.polygon([meio[k], meio[k + 1], borda[k + 1], borda[k]], fill=tuple(int(min(v * tom, 255)) for v in cor) + (255,))


def gravar(nome, imagem, tamanho):
    a = np.asarray(imagem.resize(tamanho, Image.LANCZOS)).astype('f4'); alfa = a[..., 3]
    # A cor continua para fora do recorte: sem isso, a beirada fica preta ao longe.
    _, (i, j) = ndimage.distance_transform_edt(alfa < 128, return_indices=True); a[..., :3] = a[i, j, :3]
    Image.fromarray(np.clip(a, 0, 255).astype('u1'), 'RGBA').save(SAIDA / nome)


R = random.Random(4)
VERDES = [(96, 108, 44), (118, 118, 52), (138, 124, 62), (84, 98, 40), (156, 136, 76)]
f = Image.new('RGBA', (2048, 2048)); d = ImageDraw.Draw(f)
for fila in range(2):
    for k in range(6):
        x = (k + R.uniform(0.25, 0.75)) * 2048 / 6; alto = R.uniform(1600, 1900); claro = 0.62 if fila == 0 else 1.0; torto = R.uniform(-60, 60)
        cor = tuple(int(v * claro) for v in R.choice(VERDES)); no = lambda t: (x + torto * t * t, 2048 - alto * t)
        for t in range(20):
            a, b = no(t / 20), no((t + 1) / 20); l = 13 * (1 - t / 26); d.polygon([(a[0] - l, a[1]), (a[0] + l, a[1]), (b[0] + l, b[1]), (b[0] - l, b[1])], fill=tuple(int(v * (0.8 + 0.25 * (t % 2))) for v in cor) + (255,))
        for t in range(9):
            p = no(0.1 + t * 0.095); s = 1 if (t + k) % 2 else -1
            folha(d, p[0], p[1], s * R.uniform(0.35, 0.8), R.uniform(420, 640) * (1 - abs(t - 4) * 0.06), R.uniform(17, 25), R.uniform(1.5, 2.6), tuple(int(v * claro * R.uniform(0.85, 1.15)) for v in R.choice(VERDES)))
        p = no(R.uniform(0.42, 0.55)); s = R.choice([-1, 1]); folha(d, p[0] + s * 14, p[1] + 20, s * 0.22, 250, 30, 0.2, tuple(int(v * claro) for v in (176, 156, 92)))
        p = no(0.97)
        for _ in range(9):
            folha(d, p[0], p[1] + 20, R.uniform(-0.6, 0.6), R.uniform(130, 230), 4, 0.5, tuple(int(v * claro) for v in (186, 160, 96)))
gravar('milho.png', f, (1024, 1024))

f = Image.new('RGBA', (2048, 1024)); d = ImageDraw.Draw(f)
for k in range(230):
    x, alto, torto = R.uniform(10, 2038), R.uniform(600, 940), R.uniform(-70, 70); claro = 0.6 + 0.5 * k / 230; cor = tuple(int(v * claro) for v in R.choice([(196, 162, 84), (182, 148, 74), (208, 178, 104), (160, 138, 70)]))
    d.line([(x, 1024), (x + torto * 0.3, 1024 - alto * 0.55), (x + torto, 1024 - alto)], fill=cor + (255,), width=7, joint='curve')
    for g in range(9):
        y = 1024 - alto - 8 + g * 15; s = 1 if g % 2 else -1; d.ellipse((x + torto + s * 6 - 10, y - 13, x + torto + s * 6 + 10, y + 13), fill=tuple(int(v * R.uniform(0.9, 1.18)) for v in cor) + (255,))
        d.line([(x + torto, y), (x + torto + s * 24 + torto * 0.2, y - 60)], fill=cor + (255,), width=3)
    if k % 3 == 0:
        folha(d, x, 1024 - alto * R.uniform(0.2, 0.5), R.choice([-1, 1]) * 0.5, 210, 9, 1.6, cor)
gravar('trigo.png', f, (1024, 512))

f = Image.new('RGBA', (1024, 1024)); d = ImageDraw.Draw(f)
for k in range(64):
    x = 512 + R.gauss(0, 120); claro = 0.55 + 0.55 * k / 64
    folha(d, x, 1024, (x - 512) / 330 + R.uniform(-0.25, 0.25), R.uniform(420, 980), R.uniform(8, 13), R.uniform(0.3, 1.3), tuple(int(v * claro) for v in R.choice([(104, 116, 52), (124, 124, 62), (90, 108, 46), (150, 138, 82)])))
gravar('capim.png', f, (256, 256))
