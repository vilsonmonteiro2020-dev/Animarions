"""Como surgiram os carros — tipografia cinética (mesmo estilo de gerador/cinetico). Saída 1080x1920.

uso: python3 render.py [saida.mp4] [--frames 10,50,...]  (com --frames salva PNGs de teste)
"""
import math, os, random, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, os.path.join(HERE, '..', 'cinetico'))
from timeline import SCENES, CUTS, TOTAL, starts, ends, wt, WORDS
from kit import *

HERE = os.path.dirname(os.path.abspath(__file__))

WHITE = (255, 255, 255)


# ------------------------------------------------------------------ desenhos
def wheel(d, x, y, r, a, col=INK, w=6, spokes=8):
    d.ellipse([x - r, y - r, x + r, y + r], outline=col, width=w)
    for k in range(spokes):
        an = a + k * math.pi / spokes * 2
        d.line([(x, y), (x + r * 0.92 * math.cos(an), y + r * 0.92 * math.sin(an))], fill=col, width=max(2, w // 2))
    d.ellipse([x - r * 0.14, y - r * 0.14, x + r * 0.14, y + r * 0.14], fill=col)


def fardier(d, cx, gy, s, a, col=INK, acc=RED):
    """trator a vapor de Cugnot (vista lateral, virado para a direita)"""
    S = lambda x, y: (cx + x * s, gy + y * s)
    d.line([S(-215, -135), S(150, -135)], fill=col, width=int(10 * s))
    d.line([S(-215, -165), S(-215, -105)], fill=col, width=int(8 * s))
    d.line([S(140, -135), S(160, -62)], fill=col, width=int(8 * s))
    d.line([S(-130, -72), S(-130, -135)], fill=col, width=int(6 * s))
    # banco
    d.rectangle([S(-175, -200), S(-95, -150)], outline=col, width=int(6 * s))
    d.line([S(-175, -200), S(-180, -250)], fill=col, width=int(6 * s))
    # caldeira
    bx, by = S(205, -215)
    r = 78 * s
    d.ellipse([bx - r, by - r, bx + r, by + r], outline=acc, width=int(8 * s), fill=(253, 233, 232))
    d.rectangle([S(150, -150), S(190, -130)], fill=col)
    d.rectangle([S(190, -330), S(218, -290)], fill=col)
    for k in range(3):
        yy = by - r * 0.4 + k * r * 0.4
        d.line([(bx - r * 0.6, yy), (bx + r * 0.6, yy)], fill=acc, width=int(4 * s))
    wheel(d, *S(-130, -72), 72 * s, a, col, int(7 * s))
    wheel(d, *S(160, -62), 62 * s, a * 1.16, col, int(7 * s))
    return S(204, -335)  # chaminé


def motorwagen(d, cx, gy, s, a, col=INK, acc=RED):
    """Benz Patent-Motorwagen (vista lateral)"""
    S = lambda x, y: (cx + x * s, gy + y * s)
    tub = [S(-170, -135), S(70, -135), S(50, -195), S(-160, -195)]
    d.polygon(tub, fill=WHITE)
    d.line(tub + [tub[0]], fill=col, width=int(7 * s), joint='curve')
    d.line([S(-150, -195), S(-160, -275)], fill=col, width=int(7 * s))
    d.line([S(-160, -275), S(-60, -275)], fill=col, width=int(7 * s))
    d.line([S(50, -195), S(105, -290)], fill=col, width=int(6 * s))
    d.line([S(85, -300), S(130, -280)], fill=col, width=int(8 * s))
    d.line([S(70, -135), S(185, -55)], fill=col, width=int(7 * s))
    ex, ey = S(-150, -120)
    d.ellipse([ex - 45 * s, ey - 14 * s, ex + 45 * s, ey + 14 * s], outline=acc, width=int(6 * s))
    wheel(d, *S(-105, -92), 92 * s, a, col, int(6 * s), 12)
    wheel(d, *S(185, -55), 55 * s, a * 1.7, col, int(6 * s), 10)


def model_t(d, cx, gy, s, a, col=INK, acc=RED):
    S = lambda x, y: (cx + x * s, gy + y * s)
    d.rectangle([S(-180, -150), S(30, -75)], outline=col, width=int(7 * s), fill=WHITE)
    d.rectangle([S(30, -135), S(170, -75)], outline=col, width=int(7 * s), fill=WHITE)
    d.rectangle([S(160, -150), S(190, -75)], fill=acc)
    d.line([S(-185, -245), S(20, -245)], fill=col, width=int(9 * s))
    d.line([S(-170, -245), S(-170, -150)], fill=col, width=int(6 * s))
    d.line([S(15, -245), S(30, -150)], fill=col, width=int(6 * s))
    d.arc([S(-195, -125), S(-55, 15)], 180, 360, fill=col, width=int(6 * s))
    d.arc([S(65, -115), S(195, 15)], 180, 360, fill=col, width=int(6 * s))
    wheel(d, *S(-125, -55), 55 * s, a, col, int(6 * s), 10)
    wheel(d, *S(130, -55), 55 * s, a, col, int(6 * s), 10)


def tiny_car(d, cx, cy, s, col=INK):
    d.rounded_rectangle([cx - 60 * s, cy - 22 * s, cx + 60 * s, cy + 14 * s], radius=10 * s, fill=col)
    d.rounded_rectangle([cx - 32 * s, cy - 48 * s, cx + 28 * s, cy - 18 * s], radius=10 * s, fill=col)
    for x in (-34, 34):
        d.ellipse([cx + (x - 17) * s, cy - 3 * s, cx + (x + 17) * s, cy + 31 * s], fill=col,
                  outline=BG, width=max(1, int(5 * s)))


def bolt(d, cx, cy, s, col=RED):
    pts = [(10, -60), (-26, 6), (-2, 6), (-12, 60), (28, -10), (4, -10), (16, -60)]
    d.polygon([(cx + x * s, cy + y * s) for x, y in pts], fill=col)


def wall(d, x0, y0, x1, y1, crack=0.0, ix=None, iy=None):
    d.rectangle([x0, y0, x1, y1], fill=(250, 236, 234))
    bh, bw = 50, 120
    row = 0
    y = y1
    while y > y0:
        d.line([(x0, y), (x1, y)], fill=RED, width=4)
        off = (row % 2) * bw / 2
        x = x0 + off
        while x < x1:
            d.line([(x, y), (x, max(y0, y - bh))], fill=RED, width=4)
            x += bw
        y -= bh
        row += 1
    d.rectangle([x0, y0, x1, y1], outline=RED, width=6)
    if crack > 0 and ix is not None:
        rnd = random.Random(5)
        for k in range(7):
            a = rnd.uniform(-1.3, 1.3) + (math.pi if k % 2 else 0) * 0
            L = 70 + 180 * eo(crack) * rnd.uniform(0.6, 1)
            pts = [(ix, iy)]
            for j in range(1, 5):
                u = j / 4
                pts.append((ix + L * u * math.cos(a) + rnd.uniform(-14, 14),
                            iy + L * u * math.sin(a) * 1.4 + rnd.uniform(-14, 14)))
            d.line(pts, fill=INK, width=5)


def debris(d, ix, iy, t, t0):
    u = t - t0
    if u <= 0 or u > 1.2:
        return
    rnd = random.Random(9)
    for k in range(12):
        vx, vy = rnd.uniform(-520, -80), rnd.uniform(-650, -150)
        x, y = ix + vx * u, iy + vy * u + 1500 * u * u
        sz = rnd.uniform(14, 30)
        rot = u * rnd.uniform(-8, 8)
        pts = [(x + sz * math.cos(rot + q * math.pi / 2 + 0.6), y + sz * 0.6 * math.sin(rot + q * math.pi / 2 + 0.6))
               for q in range(4)]
        d.polygon(pts, fill=RED if k % 3 else INK)


def puffs(c, x, y, t, t0, n=6):
    """fumaça de vapor subindo da chaminé"""
    if t < t0:
        return
    lay = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for k in range(n):
        u = ((t - t0) * 0.9 + k / n) % 1
        r = 18 + 70 * u
        ld.ellipse([x - r - 40 * u, y - 260 * u - r, x + r - 40 * u, y - 260 * u + r],
                   outline=GRAY + (int(200 * (1 - u)),), width=5)
    c.paste(lay, (0, 0), lay)


def stick(d, cx, gy, s, t, col=INK):
    ph = math.sin(t * 9)
    hip = (cx, gy - 110 * s)
    d.ellipse([cx - 22 * s, gy - 230 * s, cx + 22 * s, gy - 186 * s], outline=col, width=int(7 * s))
    d.line([(cx, gy - 186 * s), hip], fill=col, width=int(7 * s))
    for sg in (1, -1):
        d.line([hip, (cx + sg * ph * 45 * s, gy)], fill=col, width=int(7 * s))
        d.line([(cx, gy - 165 * s), (cx - sg * ph * 40 * s, gy - 110 * s)], fill=col, width=int(6 * s))


def partial(pts, p):
    if p <= 0:
        return [pts[0]]
    total = sum(math.dist(pts[k], pts[k + 1]) for k in range(len(pts) - 1))
    lim, acc, out = total * cl(p), 0, [pts[0]]
    for k in range(len(pts) - 1):
        L = math.dist(pts[k], pts[k + 1])
        if acc + L >= lim:
            u = (lim - acc) / L
            out.append((lerp(pts[k][0], pts[k + 1][0], u), lerp(pts[k][1], pts[k + 1][1], u)))
            return out
        out.append(pts[k + 1])
        acc += L
    return out


def year_roll(c, a, b, x, y, size, t, t0, dur, col=INK):
    p = eo(prog(t, t0, dur))
    if t < t0:
        return
    T(c, ((str(int(round(lerp(a, b, p)))), col),), x, y, size, t, t0, mode='pop')


# ------------------------------------------------------------------ cenas
def sc_hook(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 0
    T(c, (('diz a lenda…', GRAY),), W / 2, 380, 32, t, wt(i, 'diz'), kind='m', w=0, mode='up')
    T(c, (('O PRIMEIRO CARRO', INK),), W / 2, 480, 84, t, wt(i, 'primeiro'), mode='pop', maxw=980)
    T(c, (('DA HISTÓRIA', INK),), W / 2, 585, 84, t, wt(i, 'história'), mode='pop')
    gy = 1260
    d.line([(0, gy), (W, gy)], fill=INK, width=5)
    tm = wt(i, 'muro')
    hit = t >= tm
    wall(d, 790, 860, 1010, gy, crack=prog(t, tm, 0.25), ix=800, iy=1060)
    ta = starts[0]
    x = lerp(-380, 520, cl((t - ta) / (tm - ta)) ** 1.6) if not hit else 520 - 30 * eo(prog(t, tm, 0.3))
    ang = (x + 380) / 72
    chim = fardier(d, x, gy, 1.0, ang)
    puffs(c, chim[0], chim[1], t, ta)
    debris(d, 790, 1060, t, tm)
    if hit:
        burst(c, 790, 1060, t, tm, alpha=0.35, speed=4)
    T(c, (('BATEU NUM', RED),), W / 2, 1440, 110, t, wt(i, 'bateu'), mode='pop', maxw=980)
    T(c, (('MURO.', RED),), W / 2, 1570, 150, t, tm, mode='smash')


def sc_cugnot(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 1
    T(c, (('1769', INK),), W / 2, 470, 230, t, wt(i, 'em1769'), mode='smash')
    pf = eob(prog(t, wt(i, 'frança'), 0.3))
    if pf > 0:
        d.rounded_rectangle([W / 2 - 150 * pf, 640 - 38 * pf, W / 2 + 150 * pf, 640 + 38 * pf], radius=38, fill=RED)
        T(c, (('FRANÇA', WHITE),), W / 2, 640, 40, t, wt(i, 'frança') + 0.1, mode='cut')
    gy = 1180
    tt_ = wt(i, 'trator') - 0.2
    if t > tt_:
        d.line([(0, gy), (W, gy)], fill=LIGHT, width=4)
        x = lerp(-300, 600, eo(prog(t, tt_, 1.2))) + max(0, t - tt_ - 1.2) * 14
        ang = (x + 300) / 72
        tc = wt(i, 'canhão') - 0.1
        if t > tc:
            pc = eob(prog(t, tc, 0.3))
            bx = x - 300
            d.line([(x - 215, gy - 135), (bx + 40, gy - 70)], fill=INK, width=6)
            d.polygon([(bx - 150 * pc, gy - 115), (bx + 40, gy - 92), (bx + 40, gy - 60), (bx - 150 * pc, gy - 80)],
                      fill=INK)
            wheel(d, bx, gy - 45, 45, ang, INK, 6)
        chim = fardier(d, x, gy, 1.0, ang)
        puffs(c, chim[0], chim[1], t, tt_)
    T(c, (('TRATOR ', INK), ('A VAPOR', RED)), W / 2, 1300, 72, t, wt(i, 'trator'), mode='pop', maxw=980)
    T(c, (('Nicolas Cugnot', GRAY),), W / 2, 1385, 34, t, wt(i, 'nicolas'), kind='m', w=0, mode='up')
    T(c, (('feito pra puxar ', INK), ('canhão', RED)), W / 2, 1470, 52, t, wt(i, 'puxar'), kind='p', w=800, mode='up')


def sc_lento(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 2
    cx, cy, r = W / 2, 820, 330
    pg = eo(prog(t, t0, 0.5))
    if pg > 0:
        d.arc([cx - r, cy - r, cx + r, cy + r], 150, 150 + 240 * pg, fill=INK, width=12)
        d.arc([cx - r, cy - r, cx + r, cy + r], 150 + 200 * pg, 150 + 240 * pg, fill=RED, width=12)
        for k in range(7):
            if k / 6 > pg:
                break
            an = math.radians(150 + k * 40)
            d.line([(cx + (r - 40) * math.cos(an), cy + (r - 40) * math.sin(an)),
                    (cx + (r - 10) * math.cos(an), cy + (r - 10) * math.sin(an))], fill=INK, width=6)
            T(c, ((str(k * 20), GRAY),), cx + (r - 85) * math.cos(an), cy + (r - 85) * math.sin(an), 28, 1, 0,
              kind='m', w=0, mode='cut')
    # agulha: sobe com esperança e cai pra 4 km/h
    pv = prog(t, wt(i, 'andava'), 1.2)
    v = 4 + 30 * math.sin(math.pi * cl(pv * 1.4)) * (1 - pv) if pv < 1 else 4 + 0.6 * math.sin(t * 13)
    an = math.radians(150 + v / 120 * 240)
    d.line([(cx, cy), (cx + (r - 60) * math.cos(an), cy + (r - 60) * math.sin(an))], fill=RED, width=10)
    d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=INK)
    T(c, (('4', RED),), W / 2 - 110, 1080, 190, t, wt(i, 'quatro'), mode='smash')
    T(c, (('KM/H', INK),), W / 2 + 120, 1100, 80, t, wt(i, 'quilômetros'), mode='pop')
    gy = 1520
    tj = wt(i, 'do')
    if t > tj:
        d.line([(120, gy), (960, gy)], fill=LIGHT, width=4)
        stick(d, 300 + (t - tj) * 70, gy, 1.0, t)
        T(c, (('= você ', INK), ('a pé', RED)), 680, 1420, 64, t, wt(i, 'você'), w=900, mode='pop')


def sc_benz(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 3
    T(c, (('+100 ANOS DEPOIS', RED),), W / 2, 400, 74, t, wt(i, 'mais'), mode='pop', maxw=980)
    year_roll(c, 1769, 1886, W / 2, 570, 210, t, wt(i, 'em1886') - 0.25, 0.6)
    T(c, (('o alemão', GRAY),), W / 2, 730, 36, t, wt(i, 'alemão'), kind='m', w=0, mode='up')
    T(c, (('KARL BENZ', INK),), W / 2, 820, 110, t, wt(i, 'karl'), mode='smash', maxw=980)
    tp = wt(i, 'patenteou') - 0.05
    pp = eo(prog(t, tp, 0.4))
    if pp > 0:
        y0 = 960 + (1 - pp) * 120
        x0, x1 = 210, 870
        d.rectangle([x0 + 14, y0 + 14, x1 + 14, y0 + 560], fill=LIGHT)
        d.rectangle([x0, y0, x1, y0 + 546], fill=WHITE, outline=INK, width=5)
        T(c, (('PATENTE', INK),), W / 2, y0 + 80, 64, t, tp, mode='cut')
        T(c, (('DRP Nº 37435 · 1886', RED),), W / 2, y0 + 150, 30, t, tp, kind='m', w=0, mode='cut')
        for k in range(6):
            L = [0.85, 0.7, 0.8, 0.6, 0.75, 0.4][k] * eo(prog(t, tp + 0.15 + k * 0.06, 0.3))
            d.line([(x0 + 60, y0 + 230 + k * 42), (x0 + 60 + (x1 - x0 - 120) * L, y0 + 230 + k * 42)], fill=LIGHT,
                   width=10)
        tiny_car(d, x1 - 130, y0 + 470, 0.8, INK)
    stamp(c, 'GASOLINA', W / 2 - 60, 1430, t, wt(i, 'gasolina') - 0.05, size=62, rot=-9)


def sc_specs(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 4
    gy = 900
    d.line([(0, gy), (W, gy)], fill=LIGHT, width=4)
    x = W / 2 - 20 + (t - t0) * 30
    motorwagen(d, x, gy, 1.45, (t - t0) * 2.2)
    T(c, (('3', RED),), 250, 1110, 200, t, wt(i, 'três'), mode='smash')
    T(c, (('RODAS', INK),), 340, 1120, 80, t, wt(i, 'rodas'), anchor='l', mode='slide')
    # vista de cima: 3 rodas em triângulo
    pr = prog(t, wt(i, 'rodas'), 0.4)
    if pr > 0:
        cx, cy = 870, 1110
        for k, (dx, dy) in enumerate([(-60, -55), (-60, 55), (70, 0)]):
            q = eob(cl(pr * 3 - k))
            if q > 0:
                d.rounded_rectangle([cx + dx - 26 * q, cy + dy - 12 * q, cx + dx + 26 * q, cy + dy + 12 * q],
                                    radius=6, fill=INK)
        if pr > 0.6:
            d.line([(cx - 60, cy - 43), (cx - 60, cy + 43)], fill=INK, width=4)
            d.line([(cx - 60, cy), (cx + 44, cy)], fill=INK, width=4)
    T(c, (('MENOS DE', INK),), W / 2, 1320, 70, t, wt(i, 'menos'), mode='pop')
    T(c, (('1 CAVALO', RED),), W / 2, 1450, 120, t, wt(i, 'cavalo'), mode='smash', maxw=980)
    T(c, (('de potência', GRAY),), W / 2, 1555, 36, t, wt(i, 'potência'), kind='m', w=0, mode='up')


def sc_ninguem(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 5
    T(c, (('E NINGUÉM', INK),), W / 2, 760, 120, t, wt(i, 'e'), mode='pop', maxw=980)
    T(c, (('QUERIA.', RED),), W / 2, 920, 170, t, wt(i, 'queria'), mode='smash', maxw=980)
    pv = prog(t, wt(i, 'ninguém'), 0.5)
    if pv > 0:
        T(c, (('VENDAS', GRAY),), 170, 1130, 30, t, 0, kind='m', w=0, anchor='l', mode='cut')
        d.line([(170, 1400), (170, 1170)], fill=INK, width=4)
        d.line([(170, 1400), (lerp(170, 910, eo(pv)), 1400)], fill=INK, width=4)
        d.line([(170, 1390), (lerp(170, 900, eo(pv)), 1390)], fill=RED, width=8)
        T(c, (('0', RED),), 950, 1380, 60, t, wt(i, 'queria'), mode='pop')


def sc_bertha(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 5
    T(c, (('até que a esposa dele,', GRAY),), W / 2, 470, 40, t, wt(i, 'até'), kind='m', w=0, mode='up', maxw=980)
    burst(c, W / 2, 640, t, wt(i, 'bertha'), alpha=0.3)
    T(c, (('BERTHA', RED),), W / 2, 640, 190, t, wt(i, 'bertha'), mode='smash', maxw=1000)
    T(c, (('BENZ', INK),), W / 2, 790, 90, t, wt(i, 'bertha') + 0.15, mode='pop')
    gy = 1190
    tp = wt(i, 'pegou') - 0.1
    if t > tp:
        d.line([(0, gy), (W, gy)], fill=LIGHT, width=4)
        x = 540 + max(0, t - tp - 0.4) ** 1.8 * 700
        motorwagen(d, x, gy, 0.95, (x - 540) / 80 + t)
    stamp(c, 'SEM AVISAR', W / 2, 1340, t, wt(i, 'sem') - 0.05, size=58, rot=-7)
    T(c, (('1888', INK),), W / 2, 1520, 120, t, wt(i, 'em1888'), mode='pop')


ROUTE = [(330, 560), (380, 700), (340, 820), (430, 930), (470, 1060), (560, 1140), (600, 1250), (700, 1330),
         (760, 1440)]


def sc_viagem(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 6
    T(c, (('A PRIMEIRA', INK),), W / 2, 330, 60, t, t0 + 0.05, mode='pop')
    T(c, (('VIAGEM DE CARRO', RED),), W / 2, 410, 60, t, t0 + 0.15, mode='pop', maxw=980)
    for k in range(len(ROUTE) - 1):
        a, b = ROUTE[k], ROUTE[k + 1]
        n = int(math.dist(a, b) / 22)
        for j in range(0, n, 2):
            d.line([(lerp(a[0], b[0], j / n), lerp(a[1], b[1], j / n)),
                    (lerp(a[0], b[0], (j + 1) / n), lerp(a[1], b[1], (j + 1) / n))], fill=LIGHT, width=5)
    td = wt(i, 'dirigiu')
    p = eio(prog(t, td, wt(i, 'quilômetros', end=True) - td + 0.6))
    pts = partial(ROUTE, p)
    if len(pts) > 1:
        d.line(pts, fill=RED, width=9, joint='curve')
    for (x, y), lab, side in ((ROUTE[0], 'Mannheim', 'r'), (ROUTE[-1], 'Pforzheim', 'l')):
        d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=INK)
        T(c, ((lab, INK),), x + (34 if side == 'r' else -34), y, 36, 1, 0, kind='p', w=800, anchor='l' if side == 'r'
          else 'r', mode='cut')
    hx, hy = pts[-1]
    d.ellipse([hx - 20, hy - 20, hx + 20, hy + 20], fill=RED, outline=WHITE, width=5)
    km = int(round(lerp(0, 100, p)))
    T(c, ((('+' if p >= 1 else '') + f'{km}', RED),), 720, 760, 150, t, td, mode='pop')
    T(c, (('KM', INK),), 720, 880, 60, t, td, mode='pop')
    T(c, (('com os ', INK), ('filhos', RED)), 720, 960, 40, t, wt(i, 'filhos'), kind='p', w=800, mode='up')
    tf = wt(i, 'farmácia') - 0.1
    pf = eob(prog(t, wt(i, 'comprou'), 0.35))
    if pf > 0:
        fx, fy = ROUTE[2]
        s = 34 * pf
        d.rectangle([fx - s, fy - s / 3, fx + s, fy + s / 3], fill=RED)
        d.rectangle([fx - s / 3, fy - s, fx + s / 3, fy + s], fill=RED)
        T(c, (('Wiesloch', GRAY),), fx - 50, fy, 30, t, wt(i, 'comprou'), kind='m', w=0, anchor='r', mode='cut')
    T(c, (('combustível na', INK),), W / 2, 1530, 46, t, wt(i, 'combustível'), kind='p', w=800, mode='up')
    T(c, (('FARMÁCIA.', RED),), W / 2, 1620, 90, t, tf, mode='smash')


def sc_twist(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 7
    tp = wt(i, 'plot')
    burst(c, W / 2, 520, t, tp, alpha=0.35)
    T(c, (('PLOT', INK),), W / 2, 450, 150, t, tp, mode='smash')
    T(c, (('TWIST', RED),), W / 2, 600, 150, t, wt(i, 'twist'), mode='smash')
    T(c, (('por volta de ', GRAY), ('1900', RED), (' · EUA', GRAY)), W / 2, 760, 40, t, wt(i, 'volta'), kind='m', w=0,
      mode='up')
    te = wt(i, 'elétrico')
    for k, key in enumerate(('um', 'cada', 'três')):
        tk = wt(i, key, 1 if key == 'um' and False else 0)
        q = eob(prog(t, tk, 0.3))
        if q > 0:
            cx = 230 + k * 310
            red = (k == 0 and t > te)
            tiny_car(d, cx, 1010, 1.7 * q, RED if red else INK)
            if red:
                bolt(d, cx, 870, eob(prog(t, te, 0.3)) * 1.1)
    T(c, (('1 EM CADA 3', INK),), W / 2, 1230, 100, t, wt(i, 'três'), mode='pop', maxw=980)
    T(c, (('ERA ELÉTRICO', RED),), W / 2, 1380, 100, t, te, mode='smash', maxw=980)


def sc_ford(c, t, t0, t1):
    i = 8
    T(c, (('mas aí veio', GRAY),), W / 2, 720, 50, t, wt(i, 'mas'), kind='m', w=0, mode='up')
    burst(c, W / 2, 900, t, wt(i, 'henry'), alpha=0.3)
    T(c, (('HENRY', INK),), W / 2, 870, 180, t, wt(i, 'henry'), mode='smash')
    T(c, (('FORD', RED),), W / 2, 1060, 210, t, wt(i, 'ford'), mode='smash')


def sc_linha(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 8
    T(c, (('1913', INK),), W / 2, 400, 150, t, wt(i, 'em1913'), mode='pop')
    T(c, (('LINHA DE MONTAGEM', RED),), W / 2, 545, 70, t, wt(i, 'linha'), mode='pop', maxw=980)
    y = 960
    pl = eo(prog(t, wt(i, 'linha'), 0.4))
    if pl > 0:
        d.line([(0, y), (W * pl, y)], fill=INK, width=6)
        d.line([(0, y + 60), (W * pl, y + 60)], fill=INK, width=6)
        off = (t * 140) % 90
        for k in range(14):
            x = k * 90 + off - 90
            if x < W * pl:
                wheel(d, x, y + 30, 22, t * 6, INK, 4, 4)
        tm = wt(i, 'modelo') - 0.4
        for k in range(4):
            x = ((t - t0) * 140 + k * 400) % 1600 - 300
            q = eob(prog(t, tm + k * 0.1, 0.3))
            if q > 0:
                model_t(d, x, y - 4, 0.75 * q, (t - t0) * 0, INK)
        T(c, (('MODELO T', INK),), W / 2, 680, 54, t, wt(i, 'modelo'), mode='up')
    T(c, (('pronto em', GRAY),), 290, 1150, 34, t, wt(i, 'pronto'), kind='m', w=0, mode='up')
    T(c, (('1h30', RED),), 290, 1270, 150, t, wt(i, 'hora'), mode='smash')
    T(c, (('antes', GRAY),), 790, 1150, 34, t, wt(i, 'não'), kind='m', w=0, mode='up')
    T(c, (('12h', INK),), 790, 1270, 150, t, wt(i, 'doze') - 0.1, mode='pop')
    pk = prog(t, wt(i, 'doze', end=True), 0.35)
    wavy(d, [(650, 1270), (940, 1250)], pk, amp=10)


def sc_preco(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 9
    T(c, (('O PREÇO', INK),), 90, 420, 100, t, wt(i, 'preço'), anchor='l', mode='slide')
    x0, y0, x1, y1 = 140, 540, 960, 1080
    pa = eo(prog(t, t0, 0.3))
    d.line([(x0, y0), (x0, y0 + (y1 - y0) * pa)], fill=INK, width=5)
    d.line([(x0, y1), (x0 + (x1 - x0) * pa, y1)], fill=INK, width=5)
    T(c, (('$', GRAY),), x0 - 40, y0 + 20, 40, 1, 0, kind='m', w=0, mode='cut')
    T(c, (('tempo', GRAY),), x1, y1 + 40, 28, 1, 0, kind='m', w=0, anchor='r', mode='cut')
    td = wt(i, 'despencou') - 0.2
    pts = [(x0 + 20, y0 + 40), (x0 + 200, y0 + 60), (x0 + 300, y0 + 220), (x0 + 450, y0 + 330),
           (x0 + 600, y0 + 440), (x1 - 20, y1 - 40)]
    pp = partial(pts, prog(t, td, 0.7))
    if len(pp) > 1:
        d.line(pp, fill=RED, width=10, joint='curve')
        arrow(d, pp[-2][0], pp[-2][1], pp[-1][0], pp[-1][1], 1, RED, 10) if len(pp) > 2 else None
    T(c, (('DESPENCOU', RED),), W / 2, 1230, 130, t, wt(i, 'despencou'), mode='smash', maxw=980)
    T(c, (('deixou de ser', GRAY),), W / 2, 1380, 40, t, wt(i, 'deixou'), kind='m', w=0, mode='up')
    T(c, (('COISA DE RICO', INK),), W / 2, 1470, 84, t, wt(i, 'coisa'), mode='pop', maxw=980)
    pk = prog(t, wt(i, 'rico', end=True) - 0.05, 0.3)
    if pk > 0:
        d.line([(110, 1480), (lerp(110, 970, eo(pk)), 1460)], fill=RED, width=14)


def sc_bilhao(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 10
    T(c, (('HOJE', INK),), W / 2, 380, 90, t, wt(i, 'hoje'), mode='pop')
    tb0, tb1 = wt(i, 'mais'), wt(i, 'bilhão', end=True)
    p = eo(prog(t, tb0, tb1 - tb0))
    if t > tb0:
        n = int(lerp(0, 1_000_000_000, p))
        T(c, ((('+' if p >= 1 else '') + f'{n:,}'.replace(',', '.'), RED),), W / 2, 540, 110, t, tb0, mode='cut',
          maxw=1000)
    T(c, (('DE CARROS', INK),), W / 2, 670, 70, t, wt(i, 'bilhão'), mode='pop')
    tr = wt(i, 'um')
    for r in range(6):
        for k in range(6):
            idx = r * 6 + k
            q = eob(prog(t, tr + idx * 0.03, 0.25))
            if q > 0:
                cx = 150 + k * 156 + ((t - tr) * 60 * (1 if r % 2 else -1)) % 156 - 78
                tiny_car(d, cx, 850 + r * 110, 0.85 * q, RED if (idx * 7) % 11 == 0 else INK)
    T(c, (('RODANDO POR AÍ', RED),), W / 2, 1560, 80, t, wt(i, 'rodando'), mode='pop', maxw=980)


def sc_muro(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 10
    T(c, (('E TUDO COMEÇOU', INK),), W / 2, 420, 84, t, wt(i, 'tudo'), mode='pop', maxw=980)
    T(c, (('com um ', GRAY), ('trator a vapor', INK)), W / 2, 530, 48, t, wt(i, 'trator'), kind='p', w=800, mode='up')
    gy = 1180
    d.line([(0, gy), (W, gy)], fill=INK, width=5)
    tm = wt(i, 'muro')
    hit = t >= tm
    wall(d, 790, 780, 1010, gy, crack=prog(t, tm, 0.25), ix=800, iy=980)
    ta = t0
    x = lerp(-380, 520, cl((t - ta) / (tm - ta)) ** 1.6) if not hit else 520 - 30 * eo(prog(t, tm, 0.3))
    chim = fardier(d, x, gy, 1.0, (x + 380) / 72)
    puffs(c, chim[0], chim[1], t, ta)
    debris(d, 790, 980, t, tm)
    T(c, (('BATENDO NUM', RED),), W / 2, 1370, 100, t, wt(i, 'batendo'), mode='pop', maxw=980)
    T(c, (('MURO.', RED),), W / 2, 1500, 150, t, tm, mode='smash')


def sc_cta(c, t, t0, t1):
    d = ImageDraw.Draw(c)
    i = 11
    lay = runs_layer((('CARRO', (240, 214, 212)),), 'u', 900, 360)
    blit(c, lay, W / 2 - (t - t0) * 120 + 260, 1000, alpha=0.9)
    T(c, (('Comenta', INK),), W / 2, 640, 110, t, wt(i, 'comenta'), mode='pop')
    tg = wt(i, 'carro')
    burst(c, W / 2, 820, t, tg, alpha=0.4)
    T(c, (('“CARRO”', RED),), W / 2, 820, 170, t, tg, mode='smash', maxw=1000)
    T(c, (('que eu faço', INK),), W / 2, 1000, 50, t, wt(i, 'que'), kind='p', w=800, mode='up')
    T(c, (('a parte 2.', RED),), W / 2, 1100, 100, t, wt(i, 'parte'), w=900, mode='pop')
    te = ends[i]
    pb = eo(prog(t, te, 0.4))
    if pb > 0:
        y = 1330 + (1 - pb) * 60
        rrect(d, [170, y - 55, W - 170, y + 55], r=55, outline=INK, w=4, fill=WHITE)
        d.ellipse([200, y - 26, 252, y + 26], fill=RED)
        txt = typed('CARRO', t, te + 0.2, te + 0.8)
        T(c, ((txt + ('|' if int(t * 4) % 2 == 0 else ''), INK),), 280, y, 40, t, 0, w=800, anchor='l', mode='cut')
        ph = prog(t, te + 0.95, 0.35)
        hs = 1 + 0.5 * math.sin(ph * math.pi) if ph < 1 else 1 + 0.06 * math.sin(t * 8)
        hx, hy, r = W - 240, y, 20 * hs
        d.ellipse([hx - r, hy - r * 0.8, hx, hy + r * 0.2], fill=RED)
        d.ellipse([hx, hy - r * 0.8, hx + r, hy + r * 0.2], fill=RED)
        d.polygon([(hx - r * 0.97, hy - r * 0.15), (hx + r * 0.97, hy - r * 0.15), (hx, hy + r * 1.0)], fill=RED)


SC = {n: globals()['sc_' + n] for n, _, _ in SCENES}

# ------------------------------------------------------------------ régua de anos no topo
ERAS = [('1769', ('hook', 'cugnot', 'lento')), ('1886', ('benz', 'specs', 'ninguem')), ('1888', ('bertha', 'viagem')),
        ('1900', ('twist',)), ('1913', ('ford', 'linha', 'preco')), ('HOJE', ('bilhao', 'muro', 'cta'))]
EX = [150 + k * 156 for k in range(len(ERAS))]


def era_of(name):
    return next(k for k, (_, ns) in enumerate(ERAS) if name in ns)


def header(canvas, t, k):
    d = ImageDraw.Draw(canvas)
    d.ellipse([140, 118, 160, 138], fill=RED)
    T(canvas, (('COMO SURGIRAM OS CARROS', INK),), 175, 128, 26, 1, 0, kind='m', w=0, anchor='l', mode='cut')
    T(canvas, (('EP.1', RED),), 940, 128, 26, 1, 0, kind='m', w=0, anchor='r', mode='cut')
    y = 200
    d.line([(EX[0], y), (EX[-1], y)], fill=LIGHT, width=4)
    e = era_of(SCENES[k][0])
    prev = era_of(SCENES[k - 1][0]) if k else e
    p = eo(prog(t, SCENES[k][1], 0.5))
    mx = lerp(EX[prev], EX[e], p)
    d.line([(EX[0], y), (mx, y)], fill=RED, width=4)
    for j, (lab, _) in enumerate(ERAS):
        on = j <= e
        d.ellipse([EX[j] - 7, y - 7, EX[j] + 7, y + 7], fill=RED if on else LIGHT)
        T(canvas, ((lab, INK if j == e else GRAY),), EX[j], y + 34, 22, 1, 0, kind='m', w=0, mode='cut')
    d.ellipse([mx - 14, y - 14, mx + 14, y + 14], fill=RED, outline=WHITE, width=4)


# ------------------------------------------------------------------ câmera
SHAKES = [wt(0, 'muro'), wt(1, 'em1769'), wt(3, 'karl'), wt(5, 'queria'), wt(5, 'bertha'), wt(7, 'plot'),
          wt(8, 'henry'), wt(9, 'despencou'), wt(10, 'muro'), wt(11, 'carro')]


def scene_at(t):
    for k, s in enumerate(SCENES):
        if s[1] <= t < s[2]:
            return k
    return len(SCENES) - 1


def render_scene(k, t):
    name, t0, t1 = SCENES[k]
    u = t - t0
    c = grid_bg(cam_x=u * 10, cam_y=-u * 18)
    SC[name](c, t, t0, t1)
    z = 1.0 + 0.035 * eio(u / max(0.5, t1 - t0))
    rot = 0.6 * math.sin(t * 0.7 + k)
    dx = dy = 0
    for ts in SHAKES:
        if 0 <= t - ts < 0.4:
            sh = 1 - (t - ts) / 0.4
            rnd = random.Random(int(t * 60))
            dx, dy = rnd.uniform(-1, 1) * 22 * sh, rnd.uniform(-1, 1) * 22 * sh
    c = c.rotate(rot, resample=Image.BICUBIC, center=(W / 2, H / 2), translate=(dx, dy), fillcolor=BG)
    cw, ch = W / z, H / z
    return c.resize((W, H), Image.BICUBIC, box=(W / 2 - cw / 2, H / 2 - ch / 2, W / 2 + cw / 2, H / 2 + ch / 2))


def frame(fi):
    t = fi / FPS
    k = scene_at(t)
    img = render_scene(k, t)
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
    header(img, t, k)
    return np.asarray(img, np.uint8) * VIG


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
            if k % 300 == 0:
                print(f'{k}/{N}', flush=True)
    ff.stdin.close()
    ff.wait()


if __name__ == '__main__':
    main()
