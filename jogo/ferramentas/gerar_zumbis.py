#!/usr/bin/env python3
"""Monta os zumbis (corpos do MakeHuman, CC0, emagrecidos, com feridas, sangue e roupa rasgada) e a gente viva.

Dados: os mesmos de gerar_personagem.py, mais o meshoptimizer (MIT) para reduzir as malhas:
    npm pack meshoptimizer@0.22.0 && tar xzf meshoptimizer-0.22.0.tgz
Uso, na pasta do jogo (precisa de numpy, Pillow e node):
    python3 ferramentas/gerar_zumbis.py CAMINHO/assets CAMINHO/meshoptimizer/package [nome]

O esqueleto e a gravação do .glb vêm de gerar_personagem.py, para a mesma animação servir aos dois.
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

AQUI = Path(__file__).resolve().parent
PASTA = AQUI.parent / "zumbis" / "modelos"
PASTA_VIVOS = AQUI.parent / "humanos" / "modelos"
MESHOPT = sys.argv[2]
FONTE = (AQUI / "gerar_personagem.py").read_text()
CORPO = FONTE[:FONTE.index("# --- Rosto:")]
MEMBROS = FONTE[FONTE.index("# --- Roupa: encurta"):FONTE.index("BRACO, PERNA = ")]
GLB = FONTE[FONTE.index("# --- GLB ---"):FONTE.index("# --- Textura da pele ---")]

LADO = 2048  # a textura usa só a metade de cima: 2048 x 1024
# Nome -> x, y, largura e altura na textura.
QUADROS = {"cabeca": (0, 0, 768, 1024), "pescoco": (768, 0, 256, 256), "roupa": (1024, 0, 768, 1024), "sapato": (1792, 0, 256, 256),
           "olhos": (1792, 256, 256, 256), "dentes": (1792, 512, 256, 256),
           "pe_L": (1792, 0, 128, 256), "pe_R": (1920, 0, 128, 256), "braco_L": (768, 256, 256, 384), "braco_R": (768, 640, 256, 384)}
ALVOS = {"cabeca": 3000, "pescoco": 500, "pe_L": 350, "pe_R": 350, "braco_L": 750, "braco_R": 750, "roupa": 3000, "sapato": 500, "dentes": 500, "olhos": 150, "cabelo": 1500}

MAGRO = {f"cheek/{l}-cheek-volume-decr": 1.0 for l in "lr"} | {f"cheek/{l}-cheek-bones-incr": .7 for l in "lr"} | {
    f"eyes/{l}-eye-bag-incr": .8 for l in "lr"} | {"head/head-fat-decr": .8, "head/head-age-incr": .6}
ZUMBIS = {
    # O zumbi da imagem enviada pelo dono do projeto (referencias/zumbi.png), projetada no modelo.
    "faminto": dict(sexo="male", idade={"young": .3, "old": .7}, musculo={"averagemuscle": .8, "minmuscle": .2}, peso={"minweight": .5, "averageweight": .5},
                    roupa="outfit_male_casualsuit01", cabelo="hair_short02", fios=.40, sapato=None, pele="skin_old_caucasian_male_bare",
                    tecido=(.62, .56, .48), morto=(.56, .50, .455), semente=11, pano=None, foto="zumbi.png",
                    extra={"nose/nose-scale-depth-decr": 1.0, "nose/nose-volume-decr": 1.0, "nose/nose-scale-vert-decr": .4}),
    "operario": dict(sexo="male", idade={"young": .5, "old": .5}, musculo={"averagemuscle": 1.0}, peso={"averageweight": .55, "maxweight": .45},
                     roupa="outfit_male_worksuit01", cabelo=None, fios=0, sapato="shoes_shoes03", pele="skin_middleage_african_male_bare",
                     tecido=(.62, .58, .54), cinza=.72, morto=(.36, .345, .31), semente=23, pano=None),
    "mulher": dict(sexo="female", idade={"young": .7, "old": .3}, musculo={"minmuscle": .6, "averagemuscle": .4}, peso={"minweight": .75, "averageweight": .25},
                   roupa="outfit_female_casualsuit01", cabelo="hair_long01", fios=.48, sapato="shoes_shoes02", pele="skin_middleage_caucasian_female_bare",
                   tecido=(.62, .60, .60), morto=(.53, .51, .46), semente=37, pano=(.34, .20, .19)),
    "colete": dict(sexo="male", idade={"young": .8, "old": .2}, musculo={"averagemuscle": 1.0}, peso={"minweight": .5, "averageweight": .5},
                   roupa="outfit_male_casualsuit05", cabelo="hair_short04", fios=.38, sapato="shoes_shoes04", pele="skin_young_asian_male_bare",
                   tecido=(.70, .64, .54), morto=(.52, .50, .37), semente=51, pano=None),
    "corredora": dict(sexo="female", idade={"young": 1.0}, musculo={"averagemuscle": 1.0}, peso={"minweight": .7, "averageweight": .3},
                      roupa="outfit_female_sportsuit01", cabelo="hair_ponytail01", fios=.40, sapato="shoes_shoes05", pele="skin_young_african_female_bare",
                      tecido=(.66, .62, .60), morto=(.40, .37, .33), semente=67, pano=None),
    # Capacete e colete vão por cima, presos aos ossos (zumbis/armadura.gd).
    "guarda": dict(sexo="male", idade={"young": .5, "old": .5}, musculo={"maxmuscle": .5, "averagemuscle": .5}, peso={"averageweight": 1.0},
                   roupa="outfit_male_worksuit01", cabelo=None, fios=0, sapato="shoes_shoes03", pele="skin_middleage_caucasian_male_bare",
                   tecido=(.30, .33, .42), cinza=1.0, morto=(.50, .49, .42), semente=83, pano=None),
    "gritadora": dict(sexo="female", idade={"young": .3, "old": .7}, musculo={"minmuscle": 1.0}, peso={"minweight": 1.0},
                      roupa="outfit_female_elegantsuit01", cabelo="hair_long01", fios=.62, sapato=None, pele="skin_old_caucasian_female_bare",
                      tecido=(.70, .70, .66), morto=(.60, .60, .55), semente=95, pano=None),
}


# Gente viva: a pele e a roupa ficam como são, só com o cansaço e a sujeira de quem anda na estrada.
# "pele_tom" clareia ou escurece; "pano" repinta a blusa (e apaga o desenho dela); "fio" é a cor do cabelo.
_JOVEM, _MEIO, _VELHO = {"young": 1.0}, {"young": .5, "old": .5}, {"young": .15, "old": .85}
_MEDIO = {"averagemuscle": 1.0}
VIVOS = {
    "celia": dict(sexo="female", idade=_VELHO, musculo=_MEDIO, peso={"averageweight": .6, "maxweight": .4}, roupa="outfit_female_casualsuit01",
                  cabelo="hair_rehmanpolanski_hair_bun_brown", fio=(.62, .60, .57), sapato="shoes_shoes02", pele="skin_old_african_female", pele_tom=(1.25, 1.55, 1.7),
                  tecido=(.62, .58, .52), pano=(.55, .38, .16), olho="eyes_darkbrown.png", semente=7),
    "rui": dict(sexo="male", idade=_MEIO, musculo={"maxmuscle": .5, "averagemuscle": .5}, peso={"averageweight": .8, "maxweight": .2}, roupa="outfit_male_casualsuit05",
                cabelo=None, fio=None, sapato="shoes_shoes04", pele="skin_middleage_african_male", pele_tom=(1.1, 1.1, 1.1), tecido=(.72, .70, .62), pano=None, olho="eyes_darkbrown.png", semente=13),
    "taina": dict(sexo="female", idade=_JOVEM, musculo=_MEDIO, peso={"averageweight": .6, "minweight": .4}, roupa="outfit_female_casualsuit01", cabelo="hair_braid01",
                  fio=(.55, .45, .38), sapato="shoes_shoes05", pele="skin_young_asian_female", pele_tom=(.86, .76, .68), tecido=(.75, .73, .66), pano=(.20, .30, .19), calca=(.40, .34, .25), olho="eyes_brown.png", semente=19),
    "davi": dict(sexo="male", idade={"young": .9, "old": .1}, musculo=_MEDIO, peso={"minweight": .4, "averageweight": .6}, roupa="outfit_male_casualsuit04", cabelo="hair_short04",
                 fio=(.45, .38, .32), sapato="shoes_shoes05", pele="skin_young_asian_male", pele_tom=(.86, .76, .68), tecido=(.72, .68, .60), pano=(.46, .17, .10), olho="eyes_brown.png", semente=29),
    "andarilho": dict(sexo="male", idade=_VELHO, musculo=_MEDIO, peso={"averageweight": 1.0}, roupa="outfit_male_casualsuit03", cabelo="hair_short02", fio=(1.0, .98, .94),
                      sapato="shoes_shoes04", pele="skin_old_caucasian_male", pele_tom=(.86, .78, .72), tecido=(.58, .56, .50), pano=None, cinza=.5, olho="eyes_lightblue.png", semente=41),
    "corvo": dict(sexo="male", idade=_MEIO, musculo={"maxmuscle": 1.0}, peso={"averageweight": .6, "maxweight": .4}, roupa="outfit_male_worksuit01", cabelo=None, fio=None,
                  sapato="shoes_shoes03", pele="skin_middleage_caucasian_male", pele_tom=(.90, .82, .77), tecido=(.34, .34, .32), pano=None, cinza=.9, olho="eyes_grey.png", semente=47),
    "gralha": dict(sexo="male", idade={"young": .8, "old": .2}, musculo={"maxmuscle": .3, "averagemuscle": .7}, peso={"averageweight": .7, "minweight": .3}, roupa="outfit_male_casualsuit01",
                   cabelo="hair_short01", fio=(.8, .72, .6), sapato="shoes_shoes04", pele="skin_young_caucasian_male2", pele_tom=(.86, .80, .74), tecido=(.55, .50, .44), pano=None, cinza=.55, olho="eyes_brownlight.png", semente=59),
    "corva": dict(sexo="female", idade=_MEIO, musculo={"averagemuscle": .7, "maxmuscle": .3}, peso={"averageweight": .7, "minweight": .3}, roupa="outfit_female_casualsuit01", cabelo="hair_ponytail01",
                  fio=(.75, .45, .30), sapato="shoes_shoes05", pele="skin_middleage_caucasian_female", pele_tom=(.92, .84, .79), tecido=(.62, .60, .56), pano=(.13, .12, .12), calca=(.17, .17, .18), olho="eyes_green.png", semente=71),
    "lia": dict(sexo="female", idade={"young": .7, "old": .3}, musculo=_MEDIO, peso={"averageweight": .8, "maxweight": .2}, roupa="outfit_female_casualsuit01", cabelo="hair_ponytail01",
                fio=(.42, .36, .32), sapato="shoes_shoes02", pele="skin_young_african_female", pele_tom=(1.15, 1.15, 1.15), tecido=(.60, .60, .62), pano=(.20, .33, .48), olho="eyes_darkbrown.png", semente=83),
}


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ruido3(p, tamanho, semente):
    """Ruído suave no espaço, de 0 a 1: a mancha não quebra nas costuras da textura."""
    g = np.random.default_rng(semente).random((32, 32, 32))
    q = p / tamanho
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0
    for k in range(8):
        d = np.array([k & 1, k >> 1 & 1, k >> 2])
        w = np.prod(np.where(d == 1, f, 1 - f), -1)
        c = (i + d) % 32
        r = r + w * g[c[..., 0], c[..., 1], c[..., 2]]
    return r


def turbulencia(p, tamanho, semente):
    return .55 * ruido3(p, tamanho, semente) + .3 * ruido3(p, tamanho / 2.3, semente + 1) + .15 * ruido3(p, tamanho / 5.1, semente + 2)


# --- Projeção da imagem de referência ---
# Vértice do rosto do MakeHuman e o mesmo ponto na imagem.
ROSTO = np.array([(1317, 412, 144), (8009, 444, 159), (12, 401, 140), (6796, 456, 163), (4867, 421, 148), (11485, 434, 155),
                  (297, 423, 161), (311, 421, 170), (287, 416, 166), (7056, 428, 171), (513, 411, 187), (407, 401, 184), (7167, 425, 197),
                  (204, 409, 134), (6979, 449, 150), (735, 385, 175), (7455, 450, 197), (5754, 388, 134), (12351, 464, 166), (780, 409, 209),
                  (5192, 440, 110), (239, 411, 113), (7010, 465, 127)])
# Trecho do membro (0 e 1 e 2 são as juntas), borda esquerda e borda direita na imagem.
BRACO_D = [(0, 292, 262, 322, 290), (.5, 268, 345, 312, 365), (.7, 262, 365, 306, 378), (1, 248, 415, 284, 440), (1.5, 233, 470, 261, 485),
           (2, 222, 521, 249, 525), (2.4, 219, 555, 258, 565), (2.75, 228, 588, 244, 600)]
BRACO_E = [(0, 495, 290, 520, 262), (.5, 503, 365, 546, 345), (.7, 507, 378, 550, 365), (1, 531, 440, 566, 415), (1.5, 550, 485, 580, 470),
           (2, 562, 525, 589, 521), (2.4, 551, 565, 590, 555), (2.75, 561, 600, 582, 588)]
PERNA_D = [(0, 313, 565, 408, 565), (.25, 313, 602, 400, 602), (.55, 310, 650, 383, 650), (1, 304, 725, 366, 725), (1.4, 298, 805, 360, 805),
           (1.75, 288, 875, 354, 875), (1.95, 292, 920, 344, 920)]
PERNA_E = [(0, 413, 565, 511, 565), (.25, 422, 602, 513, 602), (.55, 442, 650, 516, 650), (1, 465, 725, 526, 725), (1.4, 482, 805, 538, 805),
           (1.75, 492, 875, 546, 875), (1.95, 502, 920, 550, 920)]


def projetar(G, J, arquivo, P, N, qual, final, membro):
    """Pinta por cima a imagem de referência. Costas recebem a imagem espelhada; o que falta fica como estava."""
    im = np.asarray(Image.open(AQUI / "referencias" / arquivo).convert("RGBA"), float) / 255
    # A borda do recorte é clara: fica de fora.
    dentro = np.asarray(Image.fromarray(((im[..., 3] > .95) * 255).astype("u1")).filter(ImageFilter.MinFilter(5))) > 0
    img = G.sangrar(im[..., :3], dentro, 40)
    # Rosto: deformação suave que leva cada ponto do modelo ao ponto da imagem.
    m2, alvo = G.pos[ROSTO[:, 0]][:, :2], ROSTO[:, 1:].astype(float)
    k = lambda d: np.where(d > 1e-9, d * d * np.log(np.maximum(d, 1e-9)), 0)
    n = len(m2)
    L = np.zeros((n + 3, n + 3))
    L[:n, :n] = k(np.linalg.norm(m2[:, None] - m2[None], axis=2)) + np.eye(n) * 4e-3
    L[:n, n:] = np.c_[np.ones(n), m2]
    L[n:, :n] = L[:n, n:].T
    c = np.linalg.solve(L, np.r_[alvo, np.zeros((3, 2))])
    q = P[..., :2]
    xy = c[n] + q[..., :1] * c[n + 1] + q[..., 1:] * c[n + 2]
    for i in range(n):
        xy = xy + k(np.linalg.norm(q - m2[i], axis=-1))[..., None] * c[i]
    x, y = P[..., 0], P[..., 1]
    queixo, testa = G.pos[780][1], G.pos[5192][1]
    usa = suave(.05, .45, N[..., 2]) * suave(.86, .62, abs(x)) * suave(queixo - .25, queixo + .05, y) * suave(testa + .32, testa + .02, y) * (qual == "cabeca")
    # Tronco e pescoço: a altura do modelo segue as juntas do ombro e do quadril.
    ombro, bacia = J["braco_L"][1], J["coxa_L"][1]
    iy = 262 + (ombro - y) / (ombro - bacia) * (565 - 262)
    alturas = np.arange(bacia - 2, ombro + 1.2, .3)
    tronco = G.roupa["p"][G.gv_ == 0]
    larg = [np.quantile(abs(tronco[abs(tronco[:, 1] - a) < .35][:, 0]), .98) if (abs(tronco[:, 1] - a) < .35).any() else 1.4 for a in alturas]
    s = np.clip(x / np.interp(y, alturas, larg), -1, 1)
    iy = np.maximum(iy, 238 + 48 * abs(s))
    e, d = np.interp(iy, [230, 262, 320, 400, 480, 540, 600], [345, 314, 320, 320, 322, 314, 313]), np.interp(iy, [230, 262, 320, 400, 480, 540, 600], [465, 506, 498, 500, 503, 510, 513])
    ix = (e + d) / 2 + (d - e) / 2 * s * .95
    # Nas costas não há camiseta: usa só os panos da camisa aberta.
    dobra = abs((s * 2.5 + 100) % 2 - 1)
    tras = N[..., 2] < .02
    ix = np.where(tras & (iy < 545), np.where(x > 0, 460 + 34 * dobra, 326 + 34 * dobra), ix)
    no_pescoco = qual == "pescoco"
    ix = np.where(no_pescoco, 408 + np.clip(x, -.9, .9) * 38, ix)
    iy = np.where(no_pescoco, np.clip(iy, 214, 300), iy)
    grupo = G.grupo_img
    usa = np.where(qual == "roupa", 1.0, usa)
    usa = np.where(no_pescoco, suave(-.1, .35, N[..., 2]) * suave(queixo + .05, queixo - .25, y) * (y > 5), usa)
    # Braços e pernas: a volta do membro vira a largura na imagem, e atrás ela volta espelhada.
    for nomes, tabelas, quais in ((("braco", "antebraco", "mao"), (BRACO_E, BRACO_D), np.char.startswith(qual, "braco") | (qual == "roupa") & (grupo == 1)),
                                  (("coxa", "canela", "pe"), (PERNA_E, PERNA_D), (qual == "roupa") & (grupo == 2))):
        t, ang, _ = membro(P, nomes)
        v = ang / (np.pi / 2)
        v = np.where(abs(v) > 1, np.sign(v) * (2 - abs(v)), v) * .82
        w = (v + 1) / 2
        for tab, lado in zip(tabelas, (x > 0, x <= 0)):
            tab = np.array(tab, float)
            ex, ey, dx, dy = (np.interp(t, tab[:, 0], tab[:, i]) for i in range(1, 5))
            onde = quais & lado
            mistura = suave(bacia + .9, bacia + .1, y) if nomes[0] == "coxa" else 1.0
            ix = np.where(onde, ix * (1 - mistura) + (ex + (dx - ex) * w) * mistura, ix)
            iy = np.where(onde, iy * (1 - mistura) + (ey + (dy - ey) * w) * mistura, iy)
        usa = np.where(quais & (qual != "roupa"), .92, usa)
    xy = np.where(((qual == "cabeca"))[..., None], xy, np.stack([ix, iy], -1))
    tinta = np.clip(G.amostra(img, xy[..., 0], xy[..., 1]), 0, 1)
    # A imagem já vem com luz própria: tira um pouco do contraste para a luz do jogo mandar.
    tinta = tinta ** .92 * .74
    return final * (1 - usa[..., None]) + tinta * usa[..., None], usa


def reduzir(m, alvo):
    if len(m["t"]) <= alvo:
        return m
    with tempfile.TemporaryDirectory() as d:
        e, s = Path(d) / "e", Path(d) / "s"
        t = m["t"].astype("<u4")
        e.write_bytes(np.array([len(m["p"]), t.size], "<u4").tobytes() + m["p"].astype("<f4").tobytes()
                      + np.c_[m["n"], m["uv"]].astype("<f4").tobytes() + t.tobytes())
        subprocess.run(["node", str(AQUI / "reduzir_malha.mjs"), MESHOPT, e, s, str(alvo)], check=True)
        t = np.frombuffer(s.read_bytes(), "<u4").reshape(-1, 3).astype(int)
    usados, novo = np.unique(t, return_inverse=True)
    return {k: (novo.reshape(-1, 3) if k == "t" else v[usados]) for k, v in m.items()}


def repintar(z, cor, qual, pano, P, J):
    """Troca a cor da blusa, apaga o desenho dela e, se pedido, tinge a calça."""
    if z["pano"] is None:
        return
    X, Y = np.meshgrid((np.arange(LADO) - 1024) / 768, np.arange(1024) / 1024)
    blusa = (qual == "roupa") & ((Y < .42) | (X > .72) & (Y > .5)) & (P[..., 1] > J["quadril"][1] - .45)
    luz = cor.mean(-1)
    lisa = np.asarray(Image.fromarray((np.clip(luz, 0, 1) * 255).astype("u1")).filter(ImageFilter.MedianFilter(31)), float) / 255
    pano[blusa] = (np.array(z["pano"]) * (.75 + .25 * np.minimum(luz, lisa * 1.15) / .37)[..., None])[blusa]
    if "calca" in z:
        calca = (qual == "roupa") & ~blusa
        pano[calca] = (np.array(z["calca"]) * (.45 + .55 * luz / .38)[..., None])[calca]


def pintar_vivo(G, J, z, P, cor, qual, cheio, grosso, fino):
    """Pele, roupa, olhos e dentes de quem está vivo: cansado, queimado de sol e sujo de estrada."""
    s = z["semente"]
    na_pele = np.isin(qual, ("cabeca", "pescoco", "braco_L", "braco_R", "pe_L", "pe_R"))
    pele = cor * np.array(z["pele_tom"]) * (.90 + .20 * grosso)[..., None]
    # O sol do jogo é forte: sem isto a pele estoura no branco ou no laranja.
    pele = (pele * .76 + pele.mean(-1, keepdims=True) * .24) * .84
    fuligem = suave(.50, .72, turbulencia(P, .55, s + 7)) * .42
    for l in ("L", "R"):
        fuligem = np.maximum(fuligem, suave(1.6, .2, np.linalg.norm(P - J[f"mao_{l}"], axis=-1)) * suave(.35, .65, fino) * .55)
    pele = pele * (1 - fuligem[..., None] * np.array([.55, .60, .62]))
    pano = cor.copy()
    repintar(z, cor, qual, pano, P, J)
    cinzento = z.get("cinza", .25)
    pano = (pano * (1 - cinzento) + pano.mean(-1, keepdims=True) * cinzento) * np.array(z["tecido"]) * 1.15
    sujo = turbulencia(P, 1.7, s + 51)
    pe = suave(3.2, -.5, P[..., 1] - J["pe_L"][1])
    terra = np.clip(suave(.52, .78, sujo) * .38 + pe * suave(.3, .7, sujo + .2 * pe) * .8, 0, .8)[..., None]
    barro = np.array([.16, .12, .08]) * (.6 + .8 * fino)[..., None]
    pano = pano * (1 - terra) + barro * terra
    final = np.where(na_pele[..., None], pele, cor)
    final[qual == "roupa"] = pano[qual == "roupa"]
    couro = qual == "sapato"
    final[couro] = (cor * .5 * (1 - terra) + barro * terra)[couro]
    dente = qual == "dentes"
    final[dente] = (cor * np.array([.82, .76, .66]))[dente]
    return final, fino * .06 + grosso * .04, cor.mean(-1) * .8 + fino * .2


def montar(nome, z):
    print(nome)
    vivo = z.get("vivo", False)
    PASTA = PASTA_VIVOS if vivo else globals()["PASTA"]
    s = z["semente"]
    codigo = CORPO.replace("-male-", f"-{z['sexo']}-").replace("/male-", f"/{z['sexo']}-")
    # As medidas entram no lugar das do protagonista, que são as do começo do arquivo.
    troca = dict(RACAS={"caucasian": 1.0}, IDADES=z["idade"], MUSCULO=z["musculo"], PESO=z["peso"])
    for k, v in troca.items():
        codigo = re.sub(rf"^{k} = .*$", lambda _: f"{k} = {v!r}", codigo, flags=re.M)
    codigo = re.sub(r"^ROUPA, CABELO.*\n.*$", lambda _: f"ROUPA, CABELO, CILIO, OLHO, SAPATO = {z['roupa']!r}, {z['cabelo'] or 'hair_short04'!r}, "
                    f"'eyelashes_eyelashes01', 'eyes_low-poly', {z['sapato'] or 'shoes_shoes01'!r}", codigo, flags=re.M)
    antes = "corpo = np.where(base["
    assert antes in codigo
    codigo = codigo.replace(antes, "for _n, _p in EXTRA.items():\n    aplicar(_n, _p)\n" + antes, 1)
    g = {"__file__": str(AQUI / "gerar_personagem.py"), "EXTRA": ({} if vivo else MAGRO) | z.get("extra", {}), "__name__": "corpo"}
    exec(compile(codigo, "corpo", "exec"), g)
    G = type("G", (), g)
    J = {n: G.juntas[i] for i, n in enumerate(G.NOMES)}
    dentes = G.acessorio("teeth_teeth_base")

    # A pele que a roupa e o sapato cobrem não entra no jogo.
    coberto = np.zeros(len(G.pos), bool)
    for a in (G.roupa, G.bota) if z["sapato"] else (G.roupa,):
        coberto[np.asarray(a["apaga"]).astype(int)] = True
    membros = dict(g)
    exec(compile(MEMBROS, "membros", "exec"), membros)
    membro, grupo = membros["membro"], membros["grupo"]
    foto = z.get("foto")
    fora = np.zeros(len(G.roupa["p"]), bool)
    if foto:
        # Manga rasgada acima do cotovelo e barra desfiada: corta a roupa e devolve a pele que ela cobria.
        gp, tb, tp = grupo(G.pesos), membro(G.pos, ("braco", "antebraco", "mao"))[0], membro(G.pos, ("coxa", "canela", "pe"))[0]
        coberto &= ~((gp == 1) & (tb > .52) | (gp == 2) & (tp > 1.8))
        gv = grupo(G.roupa["w"])
        rasga = ruido3(G.roupa["p"], .22, 5) - .5
        fora = (gv == 1) & (membro(G.roupa["p"], ("braco", "antebraco", "mao"))[0] + rasga * .22 > .72)
        fora |= (gv == 2) & (membro(G.roupa["p"], ("coxa", "canela", "pe"))[0] + rasga * .12 > 1.93)
        G.gv_ = gv
    ficam = G.so_corpo & ~coberto[G.todas].any(1)
    centro = G.pos[G.todas].mean(1)
    maos = np.isin(G.pesos[G.todas].sum(1).argmax(1), [i for i, n in enumerate(G.NOMES) if n[:-2] in ("braco", "antebraco", "mao", "ombro") or n.startswith("dedo") and n[4].isdigit()])
    em_cima = ~maos & (centro[:, 1] > J["peito"][1] - 1)
    resto = ficam & ~maos & ~em_cima
    print("  faces de pele fora do lugar:", int(resto.sum()))
    # Engorda a roupa só o bastante para a pele não furar o pano.
    G.roupa["p"] = G.roupa["p"] + G.roupa["n"] * (.07 if foto else .03)
    # A cabeça fica à direita na textura do MakeHuman; pescoço e dentro da boca, à esquerda.
    a_direita = G.pele["uv"][G.fu].mean(1)[:, 0] > .6
    pecas = {"cabeca": G.separar(G.pele, ficam & em_cima & a_direita), "pescoco": G.separar(G.pele, ficam & em_cima & ~a_direita),
             "braco_L": G.separar(G.pele, ficam & maos & (centro[:, 0] > 0)), "braco_R": G.separar(G.pele, ficam & maos & (centro[:, 0] < 0)),
             "roupa": G.separar(G.roupa, ~fora[G.roupa["f"]].any(1)),
             "dentes": G.separar(dentes, slice(None)), "olhos": G.separar(G.olho, slice(None))}
    if z["sapato"]:
        pecas["sapato"] = G.separar(G.bota, slice(None))
    else:
        pecas["pe_L"], pecas["pe_R"] = (G.separar(G.pele, resto & l) for l in (centro[:, 0] > 0, centro[:, 0] < 0))
    material = lambda a: G.ler(f"proxies/{a}.pack")[0]["material"]["diffuse"]
    fotos = {"roupa": material(z["roupa"]), "dentes": material("teeth_teeth_base"), "olhos": z.get("olho", "eyes_ice.png")}
    if z["sapato"]:
        fotos["sapato"] = material(z["sapato"])

    # --- Textura única ---
    cor, relevo = np.zeros((LADO, LADO, 3)), np.full((LADO, LADO), .5)
    qual = np.full((LADO, LADO), "", dtype="U10")
    for k, m in pecas.items():
        x, y, w, h = QUADROS[k]
        img = Image.open(G.DADOS / "textures" / fotos.get(k, z["pele"] + ".jpg")).convert("RGB")
        a, b = (m["uv"].min(0) - .004, m["uv"].max(0) + .004) if k not in ("roupa", "dentes") else (np.zeros(2), np.ones(2))
        a, b = np.clip(a, 0, 1), np.clip(b, 0, 1)
        corte = img.crop(tuple(int(v) for v in np.r_[a, b] * np.r_[img.size, img.size])).resize((w, h), Image.LANCZOS)
        cor[y:y + h, x:x + w] = np.asarray(corte, float) / 255
        qual[y:y + h, x:x + w] = k
        m["uv"] = ((m["uv"] - a) / (b - a) * (w, h) + (x, y)) / LADO
    tudo = G.juntar(*pecas.values())
    P, N, F, partes = G.assar(tudo, LADO, np.stack([(grupo(tudo["w"]) == i).astype(float) for i in range(3)], 1))
    G.grupo_img = partes[:1024].argmax(2)
    P, N, F, cor, qual = P[:1024], N[:1024], F[:1024], cor[:1024], qual[:1024]
    cheio = F >= 0
    na_pele = np.isin(qual, ("pe_L", "pe_R", "cabeca", "pescoco", "braco_L", "braco_R"))
    boca = G.pos[513] + np.array([0, .05, 0])
    olhos = (J["olho_L"], J["olho_R"])
    dist = lambda c, e=(1, 1, 1): np.linalg.norm((P - c) * e, axis=-1)
    grosso, fino = turbulencia(P, 1.1, s), turbulencia(P, .28, s + 5)

    if vivo:
        final, altura, altura_pano = pintar_vivo(G, J, z, P, cor, qual, cheio, grosso, fino)
        na_roupa = qual == "roupa"
    else:
        # Pele morta: sem sangue por dentro, esverdeada, com veias e manchas roxas.
        cinza = cor.mean(-1, keepdims=True)
        cinza = cinza / np.median(cinza[(qual == "cabeca") & cheio])
        pele = (cinza ** 1.5 * .75 + cor / np.median(cor[(qual == "cabeca") & cheio], 0) * .25) * np.array(z["morto"])
        pele *= (.62 + .62 * grosso)[..., None] * (.8 + .4 * fino)[..., None]
        roxo = suave(.55, .72, turbulencia(P, .8, s + 11))[..., None] * .55
        pele = pele * (1 - roxo) + pele * np.array([.80, .58, .68]) * roxo
        veia = suave(.035, .0, abs(ruido3(P + .35 * fino[..., None], .42, s + 17) - .5)) * suave(.4, .6, turbulencia(P, 1.4, s + 19))
        pele *= 1 - veia[..., None] * np.array([.30, .26, .19])
        fundo = np.minimum(dist(olhos[0], (1, 1.05, .6)), dist(olhos[1], (1, 1.05, .6)))
        pele *= 1 - (.72 * suave(.62, .20, fundo))[..., None] * np.array([.85, 1, .95])
        # Bochecha funda.
        for l in (-1, 1):
            pele *= 1 - (.4 * suave(.5, .1, dist(np.array([.52 * l, boca[1] + .28, boca[2] - .42]))))[..., None]
        altura = fino * .25 + grosso * .15 - veia * .06

        # Feridas: carne escura com borda seca. As principais têm lugar certo; as outras são sorteadas.
        sorte = np.random.default_rng(s)
        lado = 1 if s % 2 else -1
        lugares = [(np.array([.50 * lado, boca[1] + .22, boca[2] - .32]), .42), (J["pescoco"] + (.42 * -lado, .15, .25), .48),
                   (J["antebraco_L"] * .5 + J["mao_L"] * .5 + (0, 0, .2), .42), (J["antebraco_R"] * .25 + J["mao_R"] * .75, .34),
                   (np.array([-.42 * lado, olhos[0][1] + .62, olhos[0][2] - .1]), .36), (J["mao_L"], .3)]
        ferida = np.zeros(cheio.shape)
        for c, r in lugares:
            d = dist(c) / r + (fino - .5) * 1.5 + (grosso - .5) * .8
            ferida = np.maximum(ferida, suave(1.0, .72, d))
        ferida = np.maximum(ferida, suave(.70, .74, turbulencia(P, .6, s + 29)) * .8)
        borda = suave(.02, .25, ferida) * suave(.75, .35, ferida)
        fibra = ruido3(P * (1, .35, 1), .07, s + 31)
        carne = np.array([.17, .034, .026]) * (.35 + 1.1 * fibra)[..., None]
        pele = pele * (1 - ferida[..., None]) + carne * ferida[..., None]
        pele *= 1 - .55 * borda[..., None]
        altura = altura - .55 * ferida + .25 * borda + ferida * fibra * .35

        # Sangue seco: boca, queixo, peito e mãos, escorrendo para baixo.
        escorre = ruido3(P * (1, .16, 1), .13, s + 41)
        # Dentro da boca é escuro.
        d_boca = dist(boca, (.75, 1.15, .7))
        sangue = suave(.52, .22, d_boca + (fino - .5) * .42)
        abaixo = suave(.03, -.15, P[..., 1] - boca[1]) * suave(.75, .15, abs(P[..., 0]) + (escorre - .5) * .7) * suave(-.1, .35, N[..., 2])
        queda = suave(4.6, .2, boca[1] - P[..., 1])
        sangue = np.maximum(sangue, abaixo * queda * suave(.36, .62, escorre * .7 + grosso * .3 + .16 * queda))
        for l in ("L", "R"):
            sangue = np.maximum(sangue, suave(2.0, .3, dist(J[f"mao_{l}"])) * suave(.46, .6, fino * .5 + grosso * .5) * .9)
        seco = np.array([.125, .022, .015]) * (.6 + .8 * fino)[..., None]

        # Roupa: desbotada, suja de terra na barra, com rasgos e manchas.
        pano = cor.copy()
        repintar(z, cor, qual, pano)
        cinzento = z.get("cinza", .45)
        pano = (pano * (1 - cinzento) + pano.mean(-1, keepdims=True) * cinzento) * np.array(z["tecido"]) * 1.05
        sujo = turbulencia(P, 1.7, s + 51)
        pe = suave(3.2, -.5, P[..., 1] - J["pe_L"][1])
        terra = np.clip(suave(.42, .68, sujo) * .65 + pe * suave(.25, .6, sujo + .2 * pe), 0, .92)[..., None]
        pano = pano * (1 - terra) + np.array([.13, .095, .062]) * (.6 + .8 * fino)[..., None] * terra
        rasgo = suave(.055, .02, abs(ruido3(P * (1, .55, 1), .75, s + 61) - .5)) * suave(.58, .66, turbulencia(P, 1.5, s + 63))
        pano = pano * (1 - rasgo[..., None]) + np.array([.055, .03, .025]) * rasgo[..., None]
        respingo = suave(.62, .68, turbulencia(P, 1.0, s + 71)) * .85
        sangue_pano = np.maximum(sangue, respingo)[..., None]
        altura_pano = cor.mean(-1) * .8 + fino * .2 - rasgo * .8

        final = np.where(na_pele[..., None], pele * (1 - sangue[..., None] * .93) + seco * sangue[..., None] * .93, cor)
        na_roupa = qual == "roupa"
        final[na_roupa] = (pano * (1 - sangue_pano * .9) + seco * sangue_pano * .9)[na_roupa]
        couro = qual == "sapato"
        final[couro] = (cor.mean(-1, keepdims=True) * .28 * (1 - terra) + np.array([.12, .088, .06]) * (.6 + .8 * fino)[..., None] * terra)[couro]
        # Olho leitoso: a íris quase some, o branco amarela e avermelha.
        olho = qual == "olhos"
        leite = cor.mean(-1, keepdims=True) * .35 + .42
        final[olho] = (leite * np.array([.98, .94, .80]) - .13 * suave(.55, .75, turbulencia(P, .1, s + 81))[..., None] * np.array([.1, 1, 1]))[olho]
        dente = qual == "dentes"
        gengiva = (cor[..., 0] - cor[..., 1]) > .18
        final[dente] = (cor * np.where(gengiva[..., None], [.42, .30, .28], [.62, .52, .34]) * (.45 + .6 * fino)[..., None])[dente]

    if foto:
        final, usou = projetar(G, J, foto, P, N, qual, final, membro)
        luz = final.mean(-1)
        altura_pano, altura = altura_pano * (1 - usou) + luz * 1.6 * usou, altura * (1 - usou) + luz * usou
    final = G.sangrar(np.clip(final, 0, 1), cheio, 8)
    PASTA.mkdir(parents=True, exist_ok=True)
    Image.fromarray((final * 255).astype("u1")).save(PASTA / f"{nome}.png", optimize=True)
    h = np.where(na_roupa, altura_pano, np.where(na_pele, altura + cor.mean(-1) * .6, cor.mean(-1) * .5))
    n = G.normal_do_relevo(np.clip(G.sangrar(h[..., None].repeat(3, 2), cheio, 8)[..., 0] * .5 + .4, 0, 1), 6.0, 9)
    Image.fromarray((np.clip(n, 0, 1) * 255).astype("u1")).resize((1024, 512), Image.LANCZOS).save(PASTA / f"{nome}_normal.png", optimize=True)

    # --- Malha ---
    for k, m in pecas.items():
        m["uv"] = m["uv"] * (1, LADO / 1024)
        pecas[k] = reduzir(m, ALVOS[k])
    malhas = {"corpo": G.juntar(*pecas.values())}
    if z["cabelo"]:
        c = G.cabelo
        c["p"] = c["p"] + c["n"] * .02
        malhas["cabelo"] = reduzir(G.separar(c, slice(None)), ALVOS["cabelo"])
        fio = Image.open(G.DADOS / "textures" / (z["cabelo"] + ".png")).convert("RGBA").resize((512, 512), Image.LANCZOS)
        a = np.asarray(fio, float) / 255
        yy, xx = np.mgrid[0:512, 0:512]
        # Falhas no cabelo: mechas inteiras somem.
        falha = G.ruido(xx / 21, yy / 60, s) * .6 + G.ruido(xx / 6, yy / 40, s + 1) * .4
        a[..., :3] = a[..., :3].mean(-1, keepdims=True) * np.array([1.0, .90, .76]) * .8 + .025
        if vivo:
            luz = a[..., :3].mean(-1, keepdims=True)
            a[..., :3] = (luz / max(np.percentile(luz[a[..., 3] > .5], 90), .05)) ** .8 * np.array(z["fio"]) * .55 + .02
        else:
            a[..., 3] *= suave(z["fios"] + .1, z["fios"] - .06, falha)
        Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(PASTA / f"{nome}_cabelo.png", optimize=True)
    d = dict(g)
    d.update(malhas=malhas, SAIDA=PASTA, topo=G.pos[G.corpo, 1].max())
    exec(compile(GLB.replace('"personagem.glb"', f'"{nome}.glb"').replace("gerar_personagem.py", "gerar_zumbis.py"), "glb", "exec"), d)


for nome, z in (ZUMBIS | {n: v | {"vivo": True} for n, v in VIVOS.items()}).items():
    if len(sys.argv) < 4 or sys.argv[3] == nome:
        montar(nome, z)
