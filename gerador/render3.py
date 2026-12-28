"""Parte 3 do casamento. Usa cenários, personagens e legendas de render.py."""
import os
os.environ['PARTE'] = '3'
import json, math, sys, subprocess, functools
import render as R
from render import *


def prog(T, i):
    return (T - SCENE_T[i]) / (SCENE_T[i + 1] - SCENE_T[i])


@functools.lru_cache(maxsize=None)
def bg_vo(dark=True):
    img = vgrad((W, H), hexc('4a3358'), hexc('6d4a63'))
    d = ImageDraw.Draw(img)
    for x in range(0, W, 120):
        d.rectangle((x, 0, x + 56, 1250), fill=hexc('563c63'))
    for x, y, c in ((110, 330, 'f4a3bf'), (360, 260, '9fd3f0'), (610, 340, 'f6d06b')):  # retratos
        d.rectangle((x, y, x + 190, y + 230), fill=hexc('8a5a32'))
        d.rectangle((x + 16, y + 16, x + 174, y + 214), fill=hexc(c))
        d.ellipse((x + 60, y + 60, x + 130, y + 130), fill=hexc('f3d9c0'))
        d.pieslice((x + 35, y + 135, x + 155, y + 290), 180, 360, fill=hexc('7a5aa8'))
    d.rectangle((0, 1500, W, H), fill=hexc('3a2836'))
    d.rounded_rectangle((40, 760, 740, 1500), 90, fill=hexc('6b4028'))
    d.rounded_rectangle((75, 800, 705, 1500), 70, fill=hexc('8a5636'))
    d.rounded_rectangle((130, 1000, 650, 1300), 80, fill=hexc('f5eef2'))
    # mesinha com abajur e o celular desligado
    d.rectangle((800, 1290, 1060, 1720), fill=hexc('7a4a2c'))
    d.rectangle((785, 1260, 1075, 1300), fill=hexc('9a6440'))
    d.ellipse((895, 1430, 965, 1500), fill=hexc('e2c26a'))
    d.rectangle((965, 1090, 985, 1260), fill=hexc('e2c26a'))
    d.polygon([(925, 960), (1025, 960), (1070, 1100), (880, 1100)], fill=hexc('f8d58a'))
    return glow(img, 975, 1060, 330, (255, 214, 140), 0.5)


def cama(img, T):
    img = img.convert('RGBA')
    b = 8 * math.sin(T * 2.2)
    put(img, 'grandma', 1.25, 390, 1170, anchor='head', eyes='sleep', mouth='o' if math.sin(T * 2.2) > 0 else 'flat')
    img = img.convert('RGB')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((20, 1300 - b, 760, H + 80), 70, fill=hexc('e57ba4'))
    for x in range(70, 700, 105):
        for y in range(1420, H, 120):
            heart(d, x + (y // 120 % 2) * 40, y - b, 24, hexc('f3a3c1'))
    d.rounded_rectangle((20, 1300 - b, 760, 1380 - b), 40, fill=hexc('fbdfe9'))
    for k in range(3):
        q = (T * 0.5 + k / 3) % 1
        d.text((560 + 90 * q + 18 * math.sin(q * 9), 1010 - 330 * q), 'z', font=font(900, int(50 + 70 * q)),
               fill=(255, 255, 255), stroke_width=6, stroke_fill=(70, 45, 85))
    return img


def celular_mesa(img):
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((800, 1205, 890, 1262), 10, fill=(205, 205, 212))
    d.rounded_rectangle((806, 1211, 884, 1256), 6, fill=(14, 14, 18))
    return img


def quarto(T, luz=False, **kw):
    """Quarto do casal; sem luz fica azulado como no fim da parte 2."""
    img = bg_room().copy()
    if luz:
        img = Image.blend(img, Image.new('RGB', (W, H), (255, 214, 160)), 0.42)
        img = glow(img, 540, 180, 420, (255, 240, 200), 0.6)
    return img


def balao(img, T, t0, text, y=290):
    if T < t0:
        return img
    b = bubble_img(text, 'l')
    k = ease((T - t0) / 0.2)
    bb = b.resize((max(1, int(b.width * k)), max(1, int(b.height * k))))
    cat_avatar(ImageDraw.Draw(img), 150, y + 50, 55 * k + 1)
    img.paste(bb, (220, y), bb)
    return img


def s0(T):
    tv = wt(0, 'vibrou')
    on = T > tv
    img = quarto(T).convert('RGBA')
    put(img, 'groom', 1.3, 540 + (8 * math.sin(T * 80) if 0 <= T - tv < 0.9 else 0), 1900,
        eyes='wide' if on else 'sleep', mouth='o' if on else 'flat', **({'item': 'phone'} if on else {}))
    img = room_front(img.convert('RGB'))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((110, 800, 420, 900), 18, fill=(20, 20, 26))
    d.text((165, 808), '03:00', font=font(800, 66), fill=(255, 80, 70))
    if on:
        img = glow(img, 640, 1110, 170, (120, 210, 255), 0.5)
    img = buzz_lines(img, T, tv, 640, 1100)
    return camera(vignette(img, 0.55), 1.03 + 0.1 * prog(T, 0) + punch(T), 540, 1000)


def s1(T):
    img = chat(T, [(SCENE_T[1], 'r', 'casei!!'), (wt(1, 'oi'), 'l', 'oi, sumido... saudade')],
               typing=(SCENE_T[1], wt(1, 'oi')))
    return camera(img, 1.02 + 0.06 * prog(T, 1) + punch(T), 540, 800)


def s2(T):
    img = chat(T, [(SCENE_T[2], 'l', 'oi, sumido... saudade'), (wt(2, 'vó'), 'r', 'vó, vai dormir kkkk')])
    return camera(img, 1.04 + 0.05 * prog(T, 2) + punch(T), 540, 800)


def s3(T):
    tq = wt(3, 'que')
    if T > ends[3] - 0.12:  # reação antes de sair do quarto
        img = quarto(T).filter(ImageFilter.GaussianBlur(12)).convert('RGBA')
        put(img, 'groom', 2.4, 540, 880, anchor='head', eyes='wide', mouth='wavy', sweat=True)
        return camera(vignette(img.convert('RGB'), 0.6), 1.05, 540, 900)
    img = chat(T, [(SCENE_T[3], 'l', 'oi, sumido... saudade'), (SCENE_T[3], 'r', 'vó, vai dormir kkkk'), (tq, 'l', 'que vó?')],
               typing=(SCENE_T[3], tq))
    return camera(vignette(img, 0.45 * ease((T - tq) / 0.3)), 1.05 + 0.14 * prog(T, 3) + punch(T), 540, 850)


def s4(T):
    ta = wt(4, 'ela')
    if T < ta:  # corredor: anda até a porta
        q = ease((T - SCENE_T[4]) / (ta - SCENE_T[4]))
        img = vgrad((W, H), hexc('1a1e38'), hexc('2b3050'))
        d = ImageDraw.Draw(img)
        d.polygon([(0, H), (W, H), (760, 1250), (320, 1250)], fill=hexc('4a3040'))
        d.polygon([(300, H), (780, H), (610, 1250), (470, 1250)], fill=hexc('8c4560'))
        d.polygon([(0, 0), (320, 500), (320, 1250), (0, H)], fill=hexc('232846'))
        d.polygon([(W, 0), (760, 500), (760, 1250), (W, H)], fill=hexc('1e2340'))
        d.rectangle((410, 680, 670, 1250), fill=hexc('5a3a26'))
        d.rectangle((432, 702, 648, 1250), fill=hexc('8a5636'))
        d.ellipse((615, 970, 639, 994), fill=hexc('e2c26a'))
        d.rounded_rectangle((455, 760, 625, 850), 14, fill=hexc('fbdfe9'))
        d.text((540, 805), 'VÓ', font=font(800, 54), fill=hexc('b0337a'), anchor='mm')
        img = glow(img, 540, 1245, 190, (255, 205, 130), 0.55).convert('RGBA')
        s = lerp(1.35, 0.62, q)
        put(img, 'groom', s, 540 + 12 * math.sin(T * 9), lerp(1960, 1440, q) - abs(math.sin(T * 9)) * 16, eyes='wide',
            mouth='wavy', item='phone', sweat=True)
        return camera(vignette(img.convert('RGB'), 0.65), 1.03, 540, 1000)
    img = celular_mesa(cama(bg_vo(), T))
    return camera(vignette(img, 0.45), 1.08 + 0.1 * (T - ta) / 1.6 + punch(T), 460, 1080)


def s5(T):
    img = celular_mesa(cama(bg_vo(), T))
    q = ease((T - SCENE_T[5]) / 1.1)
    img = camera(vignette(img, 0.4), lerp(1.1, 2.9, q) + punch(T), lerp(500, 850, q), lerp(1080, 1300, q))
    return img


def s6(T):
    to = wt(6, 'olha')
    img = chat(T, [(SCENE_T[6], 'l', 'que vó?'), (to, 'l', 'olha pra trás')], typing=(SCENE_T[6], to))
    img = Image.blend(img, Image.new('RGB', (W, H), (40, 10, 40)), 0.3)
    return camera(vignette(img, 0.7), 1.05 + 0.18 * prog(T, 6) + punch(T), 540, 760)


def s7(T):
    tv = wt(7, 'vi')
    if T < tv:
        img = quarto(T).filter(ImageFilter.GaussianBlur(6))
        img = Image.blend(img, Image.new('RGB', (W, H), (4, 5, 14)), 0.55).convert('RGBA')
        q = ease((T - SCENE_T[7]) / (tv - SCENE_T[7]))
        d = ImageDraw.Draw(img)
        if q > 0.45:  # os olhos aparecem atrás dele
            for x in (828, 894):
                d.ellipse((x - 15, 800, x + 15, 824), fill=(255, 236, 150))
        put(img, 'groom', 2.0, 400 + 5 * math.sin(T * 50), 1010, anchor='head', eyes='wide', mouth='wavy', sweat=True)
        return camera(vignette(img.convert('RGB'), 0.8), 1.0 + 0.16 * q, 560, 950)
    p = (T - tv) / (SCENE_T[8] - tv)
    img = Image.blend(quarto(T).filter(ImageFilter.GaussianBlur(5)), Image.new('RGB', (W, H), (4, 5, 14)), 0.4).convert('RGBA')
    put(img, 'hood', 1.5, 540, 1000, anchor='head')
    return camera(vignette(img.convert('RGB'), 0.6), 1.0 + 0.4 * p + punch(T), 540, 960)


def s8(T):
    tl, te = wt(8, 'luz'), wt(8, 'era')
    if T < tl:
        return s7(SCENE_T[8] - 0.01)
    img = quarto(T, True).filter(ImageFilter.GaussianBlur(6)).convert('RGBA')
    put(img, 'wife', 1.7, 540, 1010 - 22 * abs(math.sin(T * 6)) * (T > te), anchor='head', eyes='happy' if T > te else 'dot',
        mouth='laugh' if T > te else 'smile', item='phone')
    img = flash(img.convert('RGB'), T, tl, 0.45)
    return camera(img, 1.02 + 0.05 * prog(T, 8) + punch(T) * 1.6, 540, 980)


def s9(T):
    ta = wt(9, 'agora')
    if T < ta:
        ts = SCENE_T[9]
        img = quarto(T, True).filter(ImageFilter.GaussianBlur(8)).convert('RGBA')
        put(img, 'wife', 1.9, 540, 960, anchor='head', eyes='dot', mouth=talk(T, starts[9], ta), item='phone')
        return camera(img.convert('RGB'), 1.0 + 0.05 * (T - ts) / (ta - ts) + punch(T), 540, 950)
    img = quarto(T, True).filter(ImageFilter.GaussianBlur(8)).convert('RGBA')
    put(img, 'groom', 1.5, 320, 2080, eyes='dot', mouth='smile')
    put(img, 'wife', 1.5, 770, 2080, eyes='happy', mouth=talk(T, ta, ends[9]))
    img = hearts_up(img.convert('RGB'), T, ta, n=12, seed=4)
    heart(ImageDraw.Draw(img), 545, 1000, 70 * ease((T - ta) / 0.25) + 5 * math.sin(T * 8) + 1, (240, 64, 96))
    return camera(img, 1.0 + 0.05 * (T - ta) / 2 + punch(T), 540, 1050)


def s10(T):
    tg, tv = wt(10, 'gritou'), wt(10, 'vão')
    if T < tg:
        img = quarto(T, True).convert('RGBA')
        put(img, 'groom', 1.4, 300, 1990 - 24 * abs(math.sin(T * 9)), eyes='happy', mouth='laugh')
        put(img, 'wife', 1.4, 780, 1990 - 24 * abs(math.sin(T * 9 + 1)), eyes='happy', mouth='laugh')
        return camera(img.convert('RGB'), 1.03 + punch(T), 540, 1080)
    sh = 12 * math.sin(T * 70) if T > tv else 0
    img = bg_vo().filter(ImageFilter.GaussianBlur(5))
    if T > tv:
        d = ImageDraw.Draw(img)
        for k in range(14):
            a = k / 14 * math.tau + 0.2
            r0, r1 = 560 + 30 * math.sin(T * 30 + k), 900
            d.line([(540 + r0 * math.cos(a), 900 + r0 * math.sin(a)), (540 + r1 * math.cos(a), 900 + r1 * math.sin(a))],
                   fill=(255, 236, 160), width=14)
    img = img.convert('RGBA')
    put(img, 'grandma', 1.9, 540 + sh, 960, anchor='head', eyes='wide' if T > tv else 'dot',
        mouth='big_o' if T > tv and int(T * 9) % 2 == 0 else 'flat')
    img = img.convert('RGB')
    return camera(img, 1.0 + 0.1 * ease((T - tv) / 0.15), 540, 950)


def s11(T):
    tv, te = wt(11, 'vibrou'), wt(11, 'e')
    if T < te:
        sh = 9 * math.sin(T * 80) if 0 <= T - tv < 0.9 else 0
        img = quarto(T, True).convert('RGBA')
        put(img, 'wife', 1.3, 830, 1960, eyes='happy' if T < tv else 'dot', mouth='smile' if T < tv else 'o')
        put(img, 'groom', 1.4, 370 + sh, 1990, eyes='happy' if T < tv else 'wide', mouth='smile' if T < tv else 'o', item='phone')
        img = buzz_lines(img.convert('RGB'), T, tv, 460, 1590)
        return camera(img, 1.02 + punch(T), 500, 1100)
    p = (T - te) / (SCENE_T[12] - te)
    img = Image.blend(quarto(T, True), Image.new('RGB', (W, H), (20, 16, 50)), 0.15 + 0.4 * p)
    img = img.filter(ImageFilter.GaussianBlur(8)).convert('RGBA')
    put(img, 'wife', 1.75, 540, 900, anchor='head', eyes='wide', mouth='o', item='hands')
    return camera(vignette(img.convert('RGB'), 0.6 * p), 1.0 + 0.1 * p + punch(T), 540, 930)


def s12(T):
    ts = wt(12, 'segue')
    p = prog(T, 12)
    img = quarto(T)
    d = ImageDraw.Draw(img)
    blink = (T * 0.7) % 1 > 0.1
    # alguém do lado de fora da janela
    d.polygon([(700, 640), (712, 560), (752, 612)], fill=(3, 4, 10))
    d.polygon([(780, 612), (786, 560), (786, 640)], fill=(3, 4, 10))
    d.rounded_rectangle((690, 600, 788, 820), 36, fill=(3, 4, 10))
    if blink:
        for x in (720, 760):
            d.ellipse((x - 9, 668, x + 9, 682), fill=(255, 236, 150))
    img = img.convert('RGBA')
    put(img, 'wife', 1.15, 870, 1900, eyes='wide', mouth='wavy')
    put(img, 'groom', 1.2, 380, 1900, eyes='wide', mouth='wavy', item='phone', sweat=True)
    img = room_front(img.convert('RGB'))
    img = glow(img, 470, 1190, 150, (120, 210, 255), 0.45)
    img = balao(img, T, starts[12] + 0.1, 'que casal fofo...', 120)
    img = camera(vignette(img, 0.6), 1.0 + 0.08 * p + punch(T), 640, 860)
    if T > ts:
        k = ease((T - ts) / 0.3)
        img = Image.blend(img, Image.new('RGB', (W, H), (0, 0, 0)), 0.5 * k)
        d = ImageDraw.Draw(img)
        d.text((W / 2, 1000), 'PARTE 4', font=font(900, int(190 * (0.6 + 0.4 * k))), fill=(255, 214, 60), stroke_width=14,
               stroke_fill=(0, 0, 0), anchor='mm')
        d.text((W / 2, 1150), 'segue pra não perder', font=F_SMALL, fill=(255, 255, 255), stroke_width=8,
               stroke_fill=(0, 0, 0), anchor='mm')
    return img


R.SCENES[:] = [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, s10, s11, s12]


def timeline():
    return {'starts': starts, 'total': TOTAL, 'scene_t': SCENE_T, 'buzz': [wt(0, 'vibrou'), wt(11, 'vibrou')],
            'msg': [wt(1, 'oi'), wt(2, 'vó'), wt(3, 'que'), wt(6, 'olha'), starts[12] + 0.1],
            'quevo': wt(3, 'que'), 'passos': [SCENE_T[4], wt(4, 'ela')], 'vulto': wt(7, 'vi'), 'luz': wt(8, 'luz'),
            'grito': wt(10, 'vão'), 'vazias': wt(11, 'e'), 'fim': wt(12, 'segue')}


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'timeline':
        json.dump(timeline(), open(os.path.join(HERE, 'timeline3.json'), 'w'), indent=1)
        print('total', TOTAL, [round(x, 1) for x in SCENE_T])
    elif mode == 'still':
        for ts in sys.argv[3:]:
            R.frame(float(ts)).resize((360, 640)).save(os.path.join(sys.argv[2], f's{float(ts):06.2f}.png'))
    elif mode == 'chunk':
        k, n, out = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
        nf = int(math.ceil(TOTAL * FPS))
        p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS),
                              '-i', '-', '-c:v', 'libx264', '-preset', 'medium', '-crf', '19', '-pix_fmt', 'yuv420p', out],
                             stdin=subprocess.PIPE)
        for f in range(nf * k // n, nf * (k + 1) // n):
            p.stdin.write(R.frame(f / FPS).tobytes())
        p.stdin.close()
        sys.exit(p.wait())
