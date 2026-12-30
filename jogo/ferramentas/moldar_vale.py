"""Desenha o Vale de Santa Aurora, o mundo do jogo: mata, fazendas, estradas e a cidadezinha. Lugar inventado.

    python3 ferramentas/moldar_vale.py SAIDA [--so-mapa]

Grava SAIDA/moldes.json e moldes.bin (malhas, colisão, o que há em cada quadra), as fotos
mundo/cidade/vale/{cobertura,alturas}.png e interface/icones/vale.jpg, o mapa da tela.
Depois rode ferramentas/assar_vale.gd. Precisa de shapely, mapbox_earcut, numpy, scipy e pillow.
Mesma entrada, mesmo vale.
"""
import json, math, random, sys
from collections import defaultdict
from pathlib import Path
import mapbox_earcut as earcut
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
from shapely.affinity import rotate, translate
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from shapely.prepared import prep
from shapely.strtree import STRtree

FORA = Path(sys.argv[1]); FORA.mkdir(parents=True, exist_ok=True)
LADO, COLUNAS, LINHAS, VISTA = 64, 28, 24, 256
X0, Z0 = -896, -768
X1, Z1 = X0 + LADO * COLUNAS, Z0 + LADO * LINHAS
LARGO, FUNDO = X1 - X0, Z1 - Z0
DEGRAU, PISO, PASSO = 0.06, 0.1, 4        # calçada, piso dos prédios e malha do relevo (m)
MUNDO = box(X0, Z0, X1, Z1)
R = random.Random(1987); N = np.random.default_rng(1987)
RUA, CALCADA = 8.0, 2.6

# O que cada construção ocupa, com a frente em +Z: x0, z0, x1, z1.
FORMA = {'acampamento': (-3, -3.4, 3, 0.6), 'barracas': (-3.8, -2.3, 3.8, 0.3), 'hospital': (-38.3, -20.9, 11.2, 1.5), 'moinho': (-1.4, -1.4, 3.1, 1.4),
         'posto': (-8, -10, 8, 9)}
for nome, larga, funda in (('bar', 6.4, 10), ('barbearia', 4.6, 10), ('cabana', 7, 6), ('caixa_dagua', 4.6, 4.6), ('capela', 8.8, 12), ('casa_a', 10, 9),
                           ('casa_b', 12, 8), ('celeiro', 16, 11), ('clinica', 8.8, 11), ('delegacia', 24, 14), ('eletronicos', 8.8, 11), ('escola', 42, 18),
                           ('farmacia', 12, 14), ('ferragem', 8.8, 11), ('galinheiro', 6, 4), ('galpao', 11, 7), ('hotel', 12.4, 12), ('lanchonete', 12, 14),
                           ('lavanderia', 6.4, 10), ('livraria', 6.4, 10), ('mercado', 30, 22), ('mercearia', 12, 14), ('moradia', 14, 14), ('oficina', 20, 13),
                           ('roupas', 12, 14), ('silo', 6, 6), ('sobrado', 9, 9), ('tabacaria', 4.6, 10)):
    FORMA[nome] = (-larga / 2, -funda / 2, larga / 2, funda / 2)
MEIA = math.pi / 2


def partes(g):
    return [p for p in getattr(g, 'geoms', [g]) if p.geom_type == 'Polygon' and p.area > 0.02]


def casa_de(x, z):
    return min(max(int((x - X0) // LADO), 0), COLUNAS - 1), min(max(int((z - Z0) // LADO), 0), LINHAS - 1)


def girar(x, z, giro):
    """Do desenho de uma peça para o mundo: a frente +Z vira para onde o giro manda."""
    c, s = math.cos(giro), math.sin(giro)
    return x * c + z * s, -x * s + z * c


def macio(pontos, vezes=3):
    """Quinas da estrada viram curvas."""
    for _ in range(vezes):
        novo = [pontos[0]]
        for a, b in zip(pontos, pontos[1:]):
            novo += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
        pontos = novo + [pontos[-1]]
    return LineString(pontos)


# ------------------------------------------------------------------ ruas e estradas

COLS, LINS = (-200, -100, 0, 100, 200), (-80, 0, 80, 160)
ASFALTO = {'Avenida Santa Aurora': [(-200, 0), (200, 0)], 'Rua das Acácias': [(-200, -80), (200, -80)], 'Rua do Comércio': [(-200, 80), (200, 80)],
           'Rua dos Ipês': [(-200, 160), (200, 160)], 'Rua São João': [(-200, -80), (-200, 160)], 'Rua do Coreto': [(-100, -80), (-100, 160)],
           'Avenida Central': [(0, -80), (0, 160)], 'Rua Primavera': [(100, -80), (100, 160)], 'Rua da Estação': [(200, -80), (200, 160)]}
ASFALTO = {n: LineString(p) for n, p in ASFALTO.items()}
RODOVIAS = {'Rodovia do Vale': [(-896, 130), (-700, 70), (-560, 78), (-400, 14), (-290, 0), (-200, 0)],
            'Rodovia da Serra': [(200, 0), (300, 0), (430, -40), (620, -105), (760, -118), (896, -170)],
            'Estrada do Norte': [(0, -80), (0, -150), (40, -290), (128, -440), (150, -600), (190, -768)],
            'Estrada do Sul': [(0, 160), (0, 230), (-34, 340), (-92, 470), (-96, 620), (-130, 768)]}
RODOVIAS = {n: macio(p) for n, p in RODOVIAS.items()}
TERRA = {'Trilha das Corujas': [(-655, -553), (-618, -520), (-590, -440), (-600, -350), (-545, -270), (-470, -205)],
         'Estrada da Boa Vista': [(-440, -150), (-440, -80), (-428, 21)],
         'Estrada de Santa Rita': [(-600, 77), (-592, 170), (-560, 270)],
         'Estrada dos Três Irmãos': [(72, -347), (180, -352), (262, -350)],
         'Estrada do Corvo': [(640, -108), (652, -220), (650, -372)],
         'Estrada do Rancho': [(500, -63), (520, 40), (560, 128)],
         'Estrada da Granja': [(-60, 400), (60, 440), (182, 470)],
         'Estrada das Laranjeiras': [(-97, 600), (-220, 612), (-332, 590)],
         'Caminho da Roça': [(-560, 392), (-545, 480), (-490, 560), (-468, 590)],
         'Caminho do Gavião': [(330, -412), (380, -500), (500, -540), (620, -500), (650, -498)],
         'Caminho do Meio': [(560, 252), (520, 360), (400, 430), (318, 470)]}
TERRA = {n: macio(p) for n, p in TERRA.items()}
VIAS = {**ASFALTO, **RODOVIAS, **TERRA}

rua = unary_union([l.buffer(RUA / 2, cap_style='flat' if n in RODOVIAS else 'square') for n, l in {**ASFALTO, **RODOVIAS}.items()]).intersection(MUNDO)
ruas_da_cidade = unary_union([l.buffer(RUA / 2, cap_style='square') for l in ASFALTO.values()])
calcada = unary_union([l.buffer(RUA / 2 + CALCADA, cap_style='square', join_style='mitre') for l in ASFALTO.values()]).difference(rua.buffer(0.001))
terra = unary_union([l.buffer(2.3) for l in TERRA.values()]).difference(rua)

# ------------------------------------------------------------------ relevo

gx, gz = np.meshgrid(np.arange(X0, X1 + 1, PASSO), np.arange(Z0, Z1 + 1, PASSO))


def ondas(passos, forcas, semente):
    s = np.random.default_rng(semente); soma = np.zeros(gx.shape)
    for passo, forca in zip(passos, forcas):
        g = s.random((int(FUNDO / passo) + 6, int(LARGO / passo) + 6))
        soma += ndimage.map_coordinates(g, [(gz - Z0) / passo + 2, (gx - X0) / passo + 2], order=3) * forca
    return soma


def liso(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


bruto = ondas((210, 95, 38), (17, 5, 1.1), 5); bruto -= np.percentile(bruto, 12)
borda = np.minimum(np.minimum(gx - X0, X1 - gx), np.minimum(gz - Z0, Z1 - gz))
bruto = np.maximum(bruto, 0) + 9 * (1 - liso(0, 110, borda))
pontos_xz = np.stack([gx.ravel(), gz.ravel()], 1)


def longe_de(g):
    """Distância de cada ponto da malha até a forma g."""
    import shapely
    return shapely.distance(shapely.points(pontos_xz), g).reshape(gx.shape)


SITIOS = []          # terrenos aplainados: forma, altura (None = a do lugar) e até onde a rampa vai
relevo = bruto.copy()


def cota(x, z, de=None):
    a = relevo if de is None else de
    i, j = min(max((x - X0) / PASSO, 0), a.shape[1] - 1.001), min(max((z - Z0) / PASSO, 0), a.shape[0] - 1.001)
    x_, z_ = int(i), int(j); u, v = i - x_, j - z_
    # Os mesmos dois triângulos da malha: a diagonal vai do canto (1,0) ao (0,1).
    if u + v <= 1:
        return float(a[z_, x_] + (a[z_, x_ + 1] - a[z_, x_]) * u + (a[z_ + 1, x_] - a[z_, x_]) * v)
    return float(a[z_ + 1, x_ + 1] + (a[z_ + 1, x_] - a[z_ + 1, x_ + 1]) * (1 - u) + (a[z_, x_ + 1] - a[z_ + 1, x_ + 1]) * (1 - v))


def aplainar(forma, rampa, nivel=None):
    global relevo
    nivel = cota(forma.centroid.x, forma.centroid.y) if nivel is None else nivel
    d = longe_de(forma); p = 1 - liso(0, rampa, d)
    relevo = relevo * (1 - p) + nivel * p
    return nivel


# ------------------------------------------------------------------ quadras e construções

quadras = {(x, z): {'zona': 'campo', 'predios': [], 'enfeites': defaultdict(list), 'veiculos': [], 'arvores': [], 'moitas': [], 'pedras': [], 'lavouras': defaultdict(list),
                    'zumbis': [], 'placas': []} for x in range(COLUNAS) for z in range(LINHAS)}
construidos = []     # nome, x, z, giro, altura, forma no chão


def pegada(nome, x, z, giro, folga=0.0):
    a, b, c, d = FORMA[nome]
    return Polygon([(x + p[0], z + p[1]) for p in (girar(u, v, giro) for u, v in ((a - folga, b - folga), (c + folga, b - folga), (c + folga, d + folga), (a - folga, d + folga)))])


def erguer(nome, x, z, giro=0.0, nivel=0.0):
    g = pegada(nome, x, z, giro)
    for n, _, _, _, _, outro in construidos:
        assert g.intersection(outro).area < 0.3, (nome, 'em cima de', n, x, z)
    assert rua.intersection(g).area < 0.1, (nome, 'na rua', x, z)
    construidos.append((nome, x, z, giro, nivel, g))


def fila(nomes, onde, de, vao, lado, recuo=0.0):
    """Construções em fila ao longo de uma rua. lado: para onde a frente olha ('s', 'n', 'l', 'o')."""
    u = de
    for item in nomes:
        if not isinstance(item, str):
            u += item; continue
        a, b, c, d = FORMA[item]; larga, funda = c - a, d - b; frente = RUA / 2 + CALCADA + recuo + 0.05
        giro = {'s': 0.0, 'n': math.pi, 'l': MEIA, 'o': -MEIA}[lado]
        # Centro da peça, descontando o que ela tem torto em relação à própria origem.
        meio_x, meio_z = (a + c) / 2, (b + d) / 2; dx, dz = girar(meio_x, meio_z, giro); m = u + larga / 2
        if lado in 'sn':
            erguer(item, m - dx, onde + (-1 if lado == 's' else 1) * (frente + funda / 2) - dz, giro)
        else:
            erguer(item, onde + (-1 if lado == 'l' else 1) * (frente + funda / 2) - dx, m - dz, giro)
        u += larga + vao


B = RUA / 2 + CALCADA + 0.4
# Hospital e delegacia na entrada de quem vem da mata; comércio na avenida; casas em volta.
fila(['hospital'], 0, -200 + B + 14, 0, 's', 4.5)
fila(['casa_a', 'sobrado', 'casa_b', 'casa_a', 'sobrado'], -80, -200 + B + 2, 7.5, 'n', 4)
fila(['hotel', 'lanchonete', 'barbearia', 'roupas', 'eletronicos', 'lavanderia', 'livraria'], 0, -100 + B, 2.6, 's')
fila(['delegacia', 9, 'clinica', 6, 'moradia'], -80, -100 + B + 4, 6, 'n', 3)
fila(['mercado', 5, 'oficina', 'tabacaria'], 0, 0 + B + 12, 4, 's', 11)
fila(['moradia', 5, 'casa_b', 'casa_a', 'sobrado'], -80, 0 + B, 7, 'n', 4)
fila(['posto', 9, 'ferragem', 7, 'mercearia', 'bar'], 0, 100 + B + 8, 6, 's', 6)
fila(['casa_b', 'sobrado', 'casa_a', 'casa_b', 'casa_a'], -80, 100 + B + 2, 7, 'n', 4)
fila(['escola'], 0, -200 + B + 18, 0, 'n', 9)
fila(['casa_a', 'casa_b', 'sobrado', 'casa_a', 'casa_b'], 80, -200 + B + 2, 7, 's', 4)
fila(['capela'], 80, -54.4, 0, 's', 6)          # a igreja fecha a praça
fila(['farmacia', 'mercearia', 'bar', 'tabacaria', 'ferragem', 'livraria', 'lanchonete'], 0, 0 + B, 2.4, 'n')
fila(['moradia', 6, 'sobrado', 'casa_a', 'moradia'], 80, 0 + B + 2, 9, 's', 4)
fila(['casa_a', 'sobrado', 'casa_b', 'casa_a', 'casa_b'], 0, 100 + B + 2, 7, 'n', 5)
fila(['sobrado', 'casa_b', 'casa_a', 'casa_b', 'sobrado'], 80, 100 + B + 2, 7.5, 's', 4)
for c, casas in ((-200, ['casa_b', 'casa_a', 'sobrado', 'casa_b', 'casa_a']), (-100, ['sobrado', 'casa_a', 'casa_b', 'sobrado', 'casa_a']),
                 (0, ['casa_a', 'moradia', 'casa_b', 'sobrado']), (100, ['casa_b', 'sobrado', 'casa_a', 'casa_a', 'sobrado'])):
    fila(casas, 80, c + B + 2, 7.5, 'n', 4)
    fila(casas[::-1], 160, c + B + 3, 7.5, 's', 5)
cidade = box(-222, -112, 222, 184)
PRACA = box(-100 + B + 6, 0 + B, 0 - B, 49)

# Fazendas: centro, para que lado fica a entrada (quartos de volta) e o que se planta em volta.
FAZENDAS = {'boa_vista': ((-440, -205), 0, 'mtp', 'Fazenda Boa Vista'), 'santa_rita': ((-560, 335), 2, 'tmf', 'Fazenda Santa Rita'),
            'tres_irmaos': ((318, -350), 3, 'mpt', 'Fazenda Três Irmãos'), 'corvo': ((650, -435), 0, 'fmp', 'Sítio do Corvo'),
            'rancho': ((560, 190), 2, 'pfp', 'Rancho Velho'), 'granja': ((245, 470), 3, 'tpm', 'Granja São Bento'),
            'laranjeiras': ((-400, 590), 1, 'llm', 'Sítio das Laranjeiras')}
PLANTIO = {'m': 'milho', 't': 'trigo', 'p': 'pasto', 'f': 'feno', 'l': 'pomar'}
PATIO = [('celeiro', 23, -8, -1), ('silo', 21, 8, 0), ('galpao', 1, -25, 0), ('galinheiro', -21, 15, 1), ('moinho', 15, 19, 0)]
campos = []          # tipo, forma
patios = {}
niveis = {}
no_lugar = {}
aplainar(cidade.buffer(4), 90, 0.0)
aplainar(rua.buffer(5), 60, 0.0)
for chave, ((fx, fz), quarto, planta, nome) in FAZENDAS.items():
    giro = quarto * MEIA
    sitio = Polygon([(fx + a, fz + b) for a, b in (girar(u, v, giro) for u, v in ((-31, -31), (31, -31), (31, 29), (-31, 29)))])
    patios[chave] = sitio; niveis[chave] = aplainar(sitio.buffer(6), 34)
aplainar(rua.buffer(5), 45, 0.0); aplainar(cidade.buffer(4), 60, 0.0)
via_livre = unary_union([rua.buffer(7), terra.buffer(3.5), cidade.buffer(6)] + [p.buffer(3) for p in patios.values()])
for chave, ((fx, fz), quarto, planta, nome) in FAZENDAS.items():
    giro = quarto * MEIA; nivel = niveis[chave]
    for peca, u, v, q in PATIO + [(R.choice(['casa_a', 'casa_b', 'sobrado']) if chave != 'rancho' else 'casa_b', -20, -6, 1)] + ([('caixa_dagua', -19, -24, 0)] if chave in ('granja', 'boa_vista', 'corvo') else []):
        a, b = girar(u, v, giro); erguer(peca, fx + a, fz + b, (giro + q * MEIA) % (2 * math.pi), nivel)
    for tipo, (a, b, c, d) in zip(planta, ((-104, -42, -38, 30), (38, -42, 104, 30), (-44, -104, 44, -38))):
        q = Polygon([(fx + p[0], fz + p[1]) for p in (girar(u, v, giro) for u, v in ((a, b), (c, b), (c, d), (a, d)))])
        for p in partes(q.difference(via_livre).intersection(MUNDO.buffer(-40))):
            if p.area > 500:
                campos.append((PLANTIO[tipo], p, chave))
# Mais roças à beira da estrada, para o vale parecer trabalhado.
for tipo, cx, cz, l, f in (('m', -330, 62, 80, 60), ('t', -330, -62, 70, 70), ('p', 300, 62, 90, 74), ('t', 420, 40, 60, 66), ('m', 330, -92, 90, 66), ('f', -130, -190, 100, 80), ('t', 110, -170, 100, 80),
                           ('m', 110, 270, 110, 80), ('p', -150, 260, 120, 80), ('f', -240, 420, 110, 90), ('t', 420, 560, 80, 70), ('p', -230, -330, 90, 90), ('m', -700, 160, 90, 80), ('t', 760, 20, 90, 100)):
    for p in partes(box(cx - l / 2, cz - f / 2, cx + l / 2, cz + f / 2).difference(unary_union([via_livre] + [c[1].buffer(8) for c in campos]))):
        if p.area > 900:
            campos.append((PLANTIO[tipo], p, ''))

# Na mata: o acampamento onde tudo começa, cabanas e barracas.
NASCE = (-655, -566)
MATO = [('acampamento', *NASCE, 0.0), ('cabana', -760, -420, MEIA), ('barracas', -505, -640, 0.0), ('cabana', -330, -560, -MEIA), ('barracas', -790, -650, MEIA), ('cabana', 480, -640, 0.0),
        ('barracas', 760, -620, MEIA), ('cabana', -780, 600, 0.0), ('barracas', 400, 660, math.pi), ('cabana', 800, 330, -MEIA), ('barracas', -420, -330, 0.0)]
clareiras = []
for nome, x, z, giro in MATO:
    c = pegada(nome, x, z, giro, 4.5); clareiras.append(c)
    erguer(nome, x, z, giro, aplainar(c, 16))
pisado = unary_union([terra, unary_union([p.buffer(-3) for p in patios.values()])] + [c.buffer(-1) for c in clareiras[:1]]
                     + [LineString([(p[1], p[2]), (p[1] + girar(0, 9, p[3])[0], p[2] + girar(0, 9, p[3])[1])]).buffer(1.2) for p in construidos if p[0].startswith(('casa', 'sobr', 'capela', 'mora'))])
construido = unary_union([p[5] for p in construidos]); construido_p = prep(construido)
# Rente ao asfalto e à calçada, a terra fica um palmo abaixo.
relevo = relevo - 0.05 * (longe_de(unary_union([rua, calcada])) < 4.6)

# ------------------------------------------------------------------ mata e cobertura do chão (1 m)

def pintar(g, valor=255, imagem=None, escala=1.0):
    imagem = imagem or Image.new('L', (int(LARGO * escala), int(FUNDO * escala)), 0); lapis = ImageDraw.Draw(imagem)
    t = lambda c: [((x - X0) * escala, (z - Z0) * escala) for x, z in c]
    for p in partes(g.intersection(MUNDO)):
        if p.interiors:
            m = Image.new('L', imagem.size, 0); d = ImageDraw.Draw(m); d.polygon(t(p.exterior.coords), fill=255)
            for i in p.interiors:
                d.polygon(t(i.coords), fill=0)
            imagem.paste(valor, mask=m)
        else:
            lapis.polygon(t(p.exterior.coords), fill=valor)
    return imagem


MATAS = {'corujas': [(-900, -780), (-180, -780), (-210, -560), (-300, -420), (-330, -300), (-540, -120), (-700, -60), (-900, 20)],
         'gaviao': [(280, -780), (900, -780), (900, -300), (780, -330), (740, -560), (560, -600), (420, -560), (300, -640)],
         'capao': [(120, 580), (330, 570), (520, 620), (900, 480), (900, 780), (60, 780)],
         'ipes': [(-900, 430), (-690, 470), (-600, 640), (-500, 700), (-300, 690), (-200, 780), (-900, 780)]}
MATAS = {n: Polygon(p).intersection(MUNDO) for n, p in MATAS.items()}
mata = unary_union(list(MATAS.values()) + [MUNDO.difference(MUNDO.buffer(-34, join_style='mitre')), Point(-250, -200).buffer(46), Point(250, 210).buffer(52), Point(700, 60).buffer(50),
                                           Point(400, 300).buffer(55), Point(-330, 300).buffer(50), Point(180, -560).buffer(60), Point(-160, 560).buffer(26)])
m = np.array(pintar(mata)) > 0
d = np.where(m, ndimage.distance_transform_edt(m), -ndimage.distance_transform_edt(~m)).astype('f4')
ruido = lambda passo, semente: np.asarray(Image.fromarray(np.random.default_rng(semente).random((FUNDO // passo + 2, LARGO // passo + 2), 'f4')).resize((LARGO, FUNDO), Image.BICUBIC)) - 0.5
d += ruido(46, 3) * 44 + ruido(15, 4) * 12
livre_de_arvore = unary_union([rua.buffer(5.5), terra.buffer(1.7), cidade] + [p for p in patios.values()] + [c[1].buffer(2) for c in campos] + clareiras + [construido.buffer(3)])
sem_arvore = np.array(pintar(livre_de_arvore)) > 0
folhas = np.clip(d / 9 + 0.35, 0, 1) * (np.array(pintar(cidade)) == 0)
for c in campos:
    folhas[np.array(pintar(c[1])) > 0] = 0
barro = np.array(pintar(pisado)).astype('f4') / 255
barro = np.maximum(barro, np.array(pintar(unary_union([box(-190, -70, -15, -40), box(15, 28, 190, 46), box(12, -30, 190, -8)]).difference(construido))) / 255 * 0.55)
barro = ndimage.gaussian_filter(barro, 0.9)
arado = np.array(pintar(unary_union([c[1] for c in campos if c[0] in ('milho', 'trigo')]))).astype('f4') / 255
arado = np.maximum(arado, np.array(pintar(unary_union([c[1] for c in campos if c[0] == 'feno']))) / 255 * 0.45); arado = ndimage.gaussian_filter(arado, 0.8)
trilhos = [LineString([(-86, 9), (-13, 46)]).buffer(1.3), LineString([(-13, 9), (-86, 46)]).buffer(1.3), Point(-50, 27).buffer(7)]
alamedas = unary_union(trilhos).intersection(PRACA)
largos = unary_union([box(6.7, -17.6, 90, -6.65), box(106.7, -13, 190, -6.65)]).difference(construido).difference(calcada)       # pátios do mercado e do posto
pelado = np.array(pintar(unary_union([rua.buffer(0.6), calcada.buffer(0.6), largos.buffer(0.3), alamedas.buffer(0.3), construido.buffer(0.2)]))).astype('f4') / 255
Path('mundo/cidade/vale').mkdir(exist_ok=True)
cobertura = np.stack([barro, ndimage.gaussian_filter(folhas, 1.0), arado, 1 - ndimage.gaussian_filter(pelado, 0.4)], -1)

# 0 fora, 1 asfalto, 2 calçada, 3 mato, 4 dentro de construção, 5 terra batida
pisos = Image.new('L', (LARGO, FUNDO), 3)
pintar(pisado, 5, pisos); pintar(calcada, 2, pisos); pintar(rua, 1, pisos); pintar(construido, 4, pisos)

# ------------------------------------------------------------------ objetos

ocupados = defaultdict(list)


def cabe_so(x, z, raio):
    cx, cz = int(x // 8), int(z // 8)
    return not any(math.dist((x, z), (a, b)) < raio + r for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b, r in ocupados.get((cx + i, cz + j), ()))


def cabe(x, z, raio):
    if not cabe_so(x, z, raio):
        return False
    ocupados[(int(x // 8), int(z // 8))].append((x, z, raio)); return True


rua_p, calcada_p = prep(rua), prep(calcada)
MIOLO = MUNDO.buffer(-24, join_style='mitre')


def chao_em(x, z):
    p = Point(x, z)
    return 0.0 if rua_p.contains(p) else DEGRAU if calcada_p.contains(p) else cota(x, z)


for nome, x, z, giro, nivel, _ in construidos:
    quadras[casa_de(x, z)]['predios'].append([nome, round(x, 3), round(z, 3), round(giro, 5), round(nivel, 3)])
    a, b, c, d_ = FORMA[nome]                      # nada na frente das portas
    for t in np.arange(a + 1, c, 2.4):
        for longe in (1.2, 3.4):
            u, v = girar(t, d_ + longe, giro); ocupados[(int((x + u) // 8), int((z + v) // 8))].append((x + u, z + v, 1.4))


def enfeite(nome, x, z, giro=0.0, raio=0.7, forcar=False, y=None):
    if not MIOLO.contains(Point(x, z)) or construido_p.intersects(Point(x, z).buffer(min(raio, 0.35))) or not (cabe(x, z, raio) or forcar):
        return False
    quadras[casa_de(x, z)]['enfeites'][nome].append([round(x, 2), round(chao_em(x, z) if y is None else y, 3), round(z, 2), round(giro, 3)]); return True


CARROS = ['carro_enferrujado', 'carro_popular', 'seda', 'carro_enferrujado', 'picape_velha', 'picape_velha', 'moto_popular']


def carro(modelo, x, z, giro):
    if construido_p.intersects(Point(x, z).buffer(2.4)) or not all(cabe_so(x + math.sin(giro) * t, z + math.cos(giro) * t, 1.35) for t in (-1.6, 0, 1.6)):
        return False
    for t in (-1.6, 0, 1.6):
        cabe(x + math.sin(giro) * t, z + math.cos(giro) * t, 1.35)
    alarme = R.random() < 0.3 and modelo != 'carro_enferrujado' and not modelo.startswith('moto')
    quadras[casa_de(x, z)]['veiculos'].append([modelo, round(x, 2), round(chao_em(x, z), 3), round(z, 2), round(giro, 3), alarme, 3 if alarme and R.random() < 0.3 else 0]); return True


# A cidadezinha: esquinas, postes, bancos na praça, carros largados.
for x in COLS:
    for z in LINS:
        enfeite('placa_rua', x + 5.1, z + 5.1, 0.0, 0.5)
        t = [n for n, l in ASFALTO.items() if l.distance(Point(x, z)) < 0.1]; t.sort(key=lambda n: ASFALTO[n].coords[0][0] == ASFALTO[n].coords[1][0])
        quadras[casa_de(x + 5.1, z + 5.1)]['placas'].append([x + 5.1, z + 5.1, 0.0, DEGRAU, t[0], t[1]])
enfeite('semaforo', 5.0, 6.0, 0.0, 0.4); enfeite('semaforo', -5.0, -6.0, math.pi, 0.4)
for n, l in ASFALTO.items():
    (ax, az), (bx, bz) = l.coords; comprido = l.length; d_ = ((bx - ax) / comprido, (bz - az) / comprido)
    for k, s in enumerate(np.arange(12, comprido - 6, 9.0)):
        lado = 1 if k % 2 else -1; x, z = ax + d_[0] * s - d_[1] * lado * 5.0, az + d_[1] * s + d_[0] * lado * 5.0
        if not calcada_p.contains(Point(x, z).buffer(0.3)):
            continue
        giro = math.atan2(d_[1] * lado, -d_[0] * lado); sem = R.random()
        if k % 4 < 2 and k % 2 == (k // 4) % 2:
            enfeite('poste_rua', x, z, giro, 0.6)
        elif sem < 0.2 and 'Avenida' not in n and cabe(x, z, 1.2):
            quadras[casa_de(x, z)]['arvores'].append([x, 0.6, z])
        elif sem < 0.42:
            enfeite(R.choice(['sacos_lixo', 'papelao', 'cesto', 'lixeira', 'banco', 'hidrante']), x, z, giro, 0.9)
    for _ in range(int(comprido / 34)):
        s, lado = R.uniform(14, comprido - 14), R.choice([-1, 1]); solto = R.random() < 0.3; u = R.uniform(-2, 2) if solto else lado * 2.8
        carro(R.choice(CARROS), ax + d_[0] * s - d_[1] * u, az + d_[1] * s + d_[0] * u, math.atan2(*d_) + R.gauss(0, 0.3 if solto else 0.03) + (math.pi if lado > 0 else 0))
for k in range(8):
    a = k * math.pi / 4 + 0.39; enfeite('banco', -50 + math.sin(a) * 8.4, 27 + math.cos(a) * 8.4, a + math.pi, 0.9)
for _ in range(60):
    x, z = R.uniform(-88, -8), R.uniform(9, 48)
    if not alamedas.buffer(1.5).contains(Point(x, z)) and cabe(x, z, 3.4):
        quadras[casa_de(x, z)]['arvores'].append([round(x, 2), round(R.uniform(0.7, 1.05), 2), round(z, 2)])
for x in (30, 38, 52, 60):
    carro(R.choice(CARROS), x, -13.5, R.choice([0, math.pi]))
for modelo, x, z, g in (('ambulancia', -150, -10.5, 1.4), ('viatura', -76, -70, 0.4), ('viatura', 3, 40, 2.6), ('moto_policia', -62, -71, 1.0), ('picape_velha', 74, -13, 0.2)):
    carro(modelo, x, z, g)
# Quintais: árvore, moita e tralha entre as casas.
quintal = cidade.buffer(-14).difference(unary_union([rua, calcada, construido.buffer(2.6), PRACA.buffer(2), box(8, -40, 90, -5)])); quintal_p = prep(quintal)
for _ in range(2600):
    x, z = R.uniform(-215, 215), R.uniform(-110, 182)
    if not quintal_p.contains(Point(x, z)):
        continue
    sem = R.random()
    if sem < 0.16 and cabe(x, z, 3.2):
        quadras[casa_de(x, z)]['arvores'].append([round(x, 2), round(R.uniform(0.55, 0.95), 2), round(z, 2)])
    elif sem < 0.5:
        quadras[casa_de(x, z)]['moitas'].append([round(x, 2), round(R.uniform(0.9, 1.7), 2), round(z, 2)])
    elif sem < 0.6:
        enfeite(R.choice(['botijao', 'pneu', 'papelao', 'cadeira_plastica', 'caixa_correio', 'sacos_lixo', 'toras']), x, z, R.random() * 6, 1.4)

# Postes de madeira com fios acompanham as rodovias.
fios = []
for n, l in RODOVIAS.items():
    lado = l.offset_curve(7.6); antes = None
    for s in np.arange(16, lado.length - 4, 38.0):
        p, q = lado.interpolate(s), lado.interpolate(s + 1); giro = math.atan2(q.x - p.x, q.y - p.y)
        if cidade.contains(p) or terra.buffer(1).contains(p) or not MIOLO.contains(p):
            antes = None; continue
        if enfeite('poste_madeira', p.x, p.y, giro, 0.6):
            aqui = [(p.x + girar(u, 0, giro)[0], cota(p.x, p.y) + 7.9, p.y + girar(u, 0, giro)[1]) for u in (-0.85, 0, 0.85)]
            fios += list(zip(antes, aqui)) if antes else []; antes = aqui
    for _ in range(int(l.length / 95)):
        s = R.uniform(30, l.length - 30); p, q = l.interpolate(s), l.interpolate(s + 1); u = R.choice([-1, 1]) * R.uniform(1.2, 5.4); g = math.atan2(q.x - p.x, q.y - p.y)
        if MIOLO.contains(p) and not cidade.contains(p):
            carro(R.choice(CARROS), p.x + math.cos(g) * u, p.y - math.sin(g) * u, g + R.gauss(0, 0.4) + (math.pi if u > 0 else 0))
    fim = l.interpolate(28 if n in ('Rodovia do Vale',) else l.length - 28); q = l.interpolate(l.project(fim) + 1); g = math.atan2(q.x - fim.x, q.y - fim.y)
    for u in (-3, -1, 1, 3):
        enfeite('barreira', fim.x + math.cos(g) * u, fim.y - math.sin(g) * u, g, 0.9, True)
# Placa na entrada de cada caminho de terra.
for n, l in TERRA.items():
    p, q = Point(l.coords[0]), l.interpolate(9)
    if n.startswith('Estrada'):
        g = math.atan2(q.x - p.x, q.y - p.y); x, z = p.x + math.sin(g) * 7.5 + math.cos(g) * 4, p.y + math.cos(g) * 7.5 - math.sin(g) * 4
        if enfeite('placa_rua', x, z, g, 0.5, True):
            fim = l.coords[-1]; dono = min(FAZENDAS.values(), key=lambda f: math.dist(f[0], fim))[3]
            quadras[casa_de(x, z)]['placas'].append([round(x, 2), round(z, 2), round(g, 3), round(cota(x, z), 3), dono, n])

# Fazendas: tralha do pátio e cercas.
for chave, ((fx, fz), quarto, planta, nome) in FAZENDAS.items():
    giro = quarto * MEIA; no = lambda u, v: (fx + girar(u, v, giro)[0], fz + girar(u, v, giro)[1])
    enfeite('trator', *no(6, -14), giro + R.uniform(-0.6, 0.6), 1.9); enfeite('cocho', *no(-8, 17), giro, 1.2); enfeite('caixa_correio', *no(-4, 31), giro, 0.4)
    carro('picape_velha', *no(-9, 5), giro + R.uniform(-0.4, 0.4))
    for u, v in ((12, 3), (11, -4), (-12, -20), (-16, -21), (26, 16)):
        enfeite('feno', *no(u, v), giro + R.uniform(-0.4, 0.4), 1.1)
    enfeite('toras', *no(12, -26), giro + MEIA, 2.4); enfeite('caixote_militar', *no(-10, 24), giro, 0.6)
    for u, v in ((-14, 25), (28, 25), (-28, -14)):
        x, z = no(u, v)
        if cabe(x, z, 3):
            quadras[casa_de(x, z)]['arvores'].append([round(x, 2), round(R.uniform(0.9, 1.25), 2), round(z, 2)])
for tipo, forma, chave in campos:
    borda_ = orient(forma.buffer(1.4, join_style='mitre')).exterior; k = 0
    a, b, c, e = forma.bounds; cx, cz = forma.centroid.x, forma.centroid.y
    pontas = list(borda_.coords)
    for p, q in zip(pontas, pontas[1:]):
        l = math.dist(p, q); vezes = int(l // 3)
        if not vezes:
            continue
        estica = (l - vezes * 3) / 2; dx, dz = (q[0] - p[0]) / l, (q[1] - p[1]) / l; giro = math.atan2(-dz, dx); porteira = R.randrange(vezes)
        for v in range(vezes):
            k += 1; s = estica + 1.5 + v * 3
            # Uma porteira aberta em cada lado, e uns vãos caídos.
            if v == porteira or R.random() < 0.07:
                continue
            enfeite('cerca', p[0] + dx * s, p[1] + dz * s, giro, 0.05, True)
    dentro = prep(forma.buffer(-0.6))
    if tipo in ('milho', 'trigo'):
        passo = 1.05 if tipo == 'milho' else 1.0; falha = ruido(9, 77)
        for j, z in enumerate(np.arange(b + 0.9, e, passo)):
            for x in np.arange(a + 0.8, c, 1.9):
                x += R.uniform(-0.25, 0.25)
                if dentro.contains(Point(x, z)) and falha[int(z - Z0), int(x - X0)] < 0.27 and R.random() < 0.97:
                    quadras[casa_de(x, z)]['lavouras'][tipo].append([round(x, 2), round(R.uniform(0.8, 1.12), 2), round(z, 2)])
        for _ in range(2 if tipo == 'milho' else 1):
            x, z = R.uniform(a + 6, c - 6), R.uniform(b + 6, e - 6)
            if dentro.contains(Point(x, z)):
                enfeite('espantalho', x, z, R.random() * 6, 0.5)
    elif tipo == 'pomar':
        for x in np.arange(a + 5, c - 2, 6.5):
            for z in np.arange(b + 5, e - 2, 6.5):
                if dentro.contains(Point(x, z)) and R.random() < 0.9 and cabe(x, z, 2):
                    quadras[casa_de(x, z)]['arvores'].append([round(x + R.uniform(-.3, .3), 2), round(R.uniform(0.5, 0.66), 2), round(z + R.uniform(-.3, .3), 2)])
    else:
        for _ in range(int(forma.area / (170 if tipo == 'feno' else 700))):
            x, z = R.uniform(a + 3, c - 3), R.uniform(b + 3, e - 3)
            if dentro.contains(Point(x, z)):
                enfeite('feno', x, z, R.gauss(0.3, 0.3) if tipo == 'feno' else R.random() * 6, 2.0)
        if tipo == 'pasto':
            enfeite('cocho', cx, cz, R.random() * 3, 1.3)

# A mata: árvores em rodízio pela malha, moitas e pedras.
FOLGA = 7.6
for j in range(int(FUNDO / FOLGA)):
    for i in range(int(LARGO / FOLGA)):
        x, z = X0 + (i + R.uniform(0.12, 0.88)) * FOLGA, Z0 + (j + R.uniform(0.12, 0.88)) * FOLGA
        px, pz = min(int(x - X0), LARGO - 1), min(int(z - Z0), FUNDO - 1); f = d[pz, px]
        if sem_arvore[pz, px] or R.random() > (0.93 if f > 4 else 0.45 if f > -6 else 0.03 if f > -60 else 0.012) or not cabe(x, z, 1.4):
            continue
        quadras[casa_de(x, z)]['arvores'].append([round(x, 2), round(R.uniform(1.0, 1.65) if f > 4 else R.uniform(0.75, 1.3), 2), round(z, 2)])
for _ in range(26000):
    x, z = R.uniform(X0, X1 - 1), R.uniform(Z0, Z1 - 1); f = d[int(z - Z0), int(x - X0)]
    if sem_arvore[int(z - Z0), int(x - X0)] or R.random() > (0.55 if f > -8 else 0.1) or not cabe_so(x, z, 0.5):
        continue
    if R.random() < 0.09 and cabe(x, z, 1.0):
        quadras[casa_de(x, z)]['pedras'].append([round(x, 2), round(R.uniform(0.35, 1.0), 2), round(z, 2)])
    else:
        quadras[casa_de(x, z)]['moitas'].append([round(x, 2), round(R.uniform(1.0, 2.2), 2), round(z, 2)])
for _ in range(60):
    x, z = R.uniform(X0 + 40, X1 - 40), R.uniform(Z0 + 40, Z1 - 40)
    if d[int(z - Z0), int(x - X0)] > 10 and not sem_arvore[int(z - Z0), int(x - X0)]:
        enfeite('toras', x, z, R.random() * 6, 2.4)

# Zonas: quem dá nome ao lugar e diz quantos mortos há.
terrenos = {k: unary_union([patios[k].buffer(3)] + [c[1] for c in campos if c[2] == k]) for k in FAZENDAS}
terrenos = {k: unary_union([g, g.convex_hull]).buffer(5, join_style='mitre') for k, g in terrenos.items()}
zonas = {'centro': cidade, **terrenos, **{k: g.difference(unary_union([t.buffer(14) for t in terrenos.values()])) for k, g in MATAS.items()}}
DENSO = {'centro': 4.4, 'corujas': 0.5, 'gaviao': 0.7, 'capao': 0.6, 'ipes': 0.6, 'campo': 0.55}
for (cx, cz), q in quadras.items():
    x, z = X0 + (cx + 0.5) * LADO, Z0 + (cz + 0.5) * LADO; quadro = box(x - 32, z - 32, x + 32, z + 32)
    melhor = max(zonas, key=lambda k: zonas[k].intersection(quadro).area)
    if zonas[melhor].intersection(quadro).area > 900:
        q['zona'] = melhor
    conta_ = DENSO.get(q['zona'], 1.7) + 2.5 * any(p[0] in ('hospital', 'delegacia', 'celeiro') for p in q['predios'])
    faltam = int(conta_) + (R.random() < conta_ % 1)
    for _ in range(faltam * 6):
        if not faltam:
            break
        a, b = X0 + (cx + R.random()) * LADO, Z0 + (cz + R.random()) * LADO
        # Quem acaba de acordar tem um tempo para respirar.
        if MIOLO.contains(Point(a, b)) and math.dist((a, b), NASCE) > 46 and not construido_p.intersects(Point(a, b).buffer(0.9)) and cabe_so(a, b, 0.5):
            q['zumbis'].append([round(a, 2), round(chao_em(a, b), 3), round(b, 2)]); faltam -= 1
ESPECIAIS = {'hospital': 'l', 'posto': 'g', 'delegacia': 'p', 'mercado': 'm', 'oficina': 'o', 'escola': 's', 'capela': 'i', 'acampamento': 'a', 'cabana': 'c'}
lugares = [[ESPECIAIS[p[0]], p[1], p[2]] for q in quadras.values() for p in q['predios'] if p[0] in ESPECIAIS]

# ------------------------------------------------------------------ cruzamentos e trechos

nos, arestas = [], set()


def no_de(p):
    for i, q in enumerate(nos):
        if math.dist(p, q) < 7:
            return i
    nos.append(p); return len(nos) - 1


em = {n: set() for n in VIAS}
for n, l in VIAS.items():
    for m_, k in VIAS.items():
        if n < m_ and l.distance(k) < 6:
            x = l.interpolate(l.project(k.interpolate(k.project(Point(min((l.coords[0], l.coords[-1]), key=lambda c: k.distance(Point(c)))))))) if not l.intersects(k) else l.intersection(k)
            x = x if x.geom_type == 'Point' else x.centroid
            i = no_de((x.x, x.y)); em[n].add(i); em[m_].add(i)
PONTAS = {'boa_vista': [('Trilha das Corujas', -1), ('Estrada da Boa Vista', 0)], 'santa_rita': [('Estrada de Santa Rita', -1), ('Caminho da Roça', 0)], 'tres_irmaos': [('Estrada dos Três Irmãos', -1), ('Caminho do Gavião', 0)],
          'corvo': [('Estrada do Corvo', -1), ('Caminho do Gavião', -1)], 'rancho': [('Estrada do Rancho', -1), ('Caminho do Meio', 0)], 'granja': [('Estrada da Granja', -1), ('Caminho do Meio', -1)],
          'laranjeiras': [('Estrada das Laranjeiras', -1), ('Caminho da Roça', -1)]}
for n, l in VIAS.items():
    for s in list(np.arange(0, l.length, 42.0)) + [l.length]:
        p = l.interpolate(s)
        if MIOLO.contains(p):
            em[n].add(no_de((p.x, p.y)))
    ordem = sorted(em[n], key=lambda i: l.project(Point(nos[i])))
    arestas |= {(a, b) for a, b in zip(ordem, ordem[1:]) if a != b}
for k, pontas in PONTAS.items():       # atravessando o pátio da fazenda
    fx, fz = FAZENDAS[k][0]; meio = no_de((fx, fz + 1))
    for n, qual in pontas:
        arestas.add((no_de(VIAS[n].coords[qual]), meio))
lig = defaultdict(set)
for a, b in arestas:
    lig[a].add(b); lig[b].add(a)
visto, fila_ = {0}, [0]
while fila_:
    for b in lig[fila_.pop()] - visto:
        visto.add(b); fila_.append(b)
assert len(visto) == len(nos), ('estradas soltas', [nos[i] for i in range(len(nos)) if i not in visto])

exec(open(Path(__file__).parent / 'moldar_vale_mapa.py').read())
if '--so-mapa' in sys.argv:
    sys.exit()
Image.fromarray((np.clip(cobertura, 0, 1) * 255).astype('u1'), 'RGBA').save('mundo/cidade/vale/cobertura.png')

# ------------------------------------------------------------------ malhas

class Malha:
    def __init__(self):
        self.p, self.n, self.uv, self.i = [], [], [], []


class Grupo(defaultdict):
    def __init__(self):
        super().__init__(Malha)

    def chao(self, tinta, g, y):
        m = self[tinta]
        for p in partes(g):
            p = orient(p); pts, fim = [], []
            for r in [p.exterior] + list(p.interiors):
                pts += list(r.coords)[:-1]; fim.append(len(pts))
            i = [int(k) for k in earcut.triangulate_float64(np.array(pts), np.array(fim, dtype=np.uint32))]
            base = len(m.p); m.p += [(x, y, z) for x, z in pts]; m.n += [(0, 1, 0)] * len(pts); m.uv += pts
            for a, b, c in zip(i[::3], i[1::3], i[2::3]):
                (ax, az), (bx, bz), (cx, cz) = pts[a], pts[b], pts[c]
                # No Godot a frente é no sentido do relógio.
                m.i += [base + k for k in ((a, b, c) if (bx - ax) * (cz - az) - (bz - az) * (cx - ax) > 0 else (a, c, b))]

    def tira(self, tinta, a, b, normal):
        m = self[tinta]; base = len(m.p); m.p += [a[0], a[1], b[1], b[0]]; m.n += [normal] * 4; m.uv += [(0, 0), (0, 0.1), (1, 0.1), (1, 0)]
        m.i += [base + k for k in (0, 1, 2, 0, 2, 3)]

    def terreno(self, x0, z0, lado, passo, tinta='terra', fora=None):
        m = self[tinta]; k = lado // passo + 1; base = len(m.p); f = fora or cota
        alt = [[f(x0 + i * passo, z0 + j * passo) for i in range(-1, k + 1)] for j in range(-1, k + 1)]
        for j in range(k):
            for i in range(k):
                m.p.append((x0 + i * passo, alt[j + 1][i + 1], z0 + j * passo)); m.uv.append((0, 0))
                n = np.array([alt[j + 1][i] - alt[j + 1][i + 2], 2 * passo, alt[j][i + 1] - alt[j + 2][i + 1]]); m.n.append(tuple(n / np.linalg.norm(n)))
        for j in range(k - 1):
            for i in range(k - 1):
                a = base + j * k + i; m.i += [a, a + 1, a + k, a + 1, a + k + 1, a + k]


_arvores = {}


def recorta(g, q):
    arvore = _arvores.setdefault(id(g), (g, STRtree(partes(g))))[1]
    return unary_union([arvore.geometries[i].intersection(q) for i in arvore.query(q)])


# Tinta no asfalto: faixa central tracejada, beirada e faixas de pedestre no cruzamento principal.
faixas = []
for n, l in {**ASFALTO, **RODOVIAS}.items():
    cheia = n in RODOVIAS
    for s in np.arange(9 if not cheia else 3, l.length - (9 if not cheia else 3), 9.0):
        faixas.append(LineString([l.interpolate(s), l.interpolate(s + 3.4)]).buffer(0.07, cap_style='flat'))
    if cheia:
        faixas += [l.offset_curve(o).buffer(0.06, cap_style='flat') for o in (-3.5, 3.5)]
for x in COLS:
    for z in (0, 80):
        for u in np.arange(-3.4, 3.5, 1.05):
            for s in (-1, 1):
                if abs(x) < 200 or s * x < 0:
                    faixas.append(box(x + s * 6.2 - 1.3, z + u - 0.24, x + s * 6.2 + 1.3, z + u + 0.24))
                faixas.append(box(x + u - 0.24, z + s * 6.2 - 1.3, x + u + 0.24, z + s * 6.2 + 1.3))
faixas = unary_union(faixas).intersection(rua).difference(construido)
faixa_fio = rua.buffer(0.2).difference(rua).intersection(calcada); calcada_lisa = calcada.difference(faixa_fio)
fio_da_calcada = rua.boundary.intersection(calcada.buffer(0.01))

dados = bytearray(); indice = {'vistas': {}, 'chaos': {}, 'detalhes': {}, 'duros': {}, 'navegar': {}}


def guardar(v, tipo='<f4'):
    onde = len(dados); dados.extend(np.asarray(v, dtype=tipo).tobytes()); return [onde, len(dados) - onde]


def gravar(grupo, ox=0, oz=0):
    lista = []
    for tinta, m in grupo.items():
        if m.i:
            lista.append({'m': tinta, 'p': guardar(np.array(m.p) - (ox, 0, oz)), 'n': guardar(m.n), 'uv': guardar(m.uv), 'i': guardar(m.i, '<i4')})
            conta[tinta] += len(m.i) // 3
    return lista


conta = defaultdict(int)
for casa, q in quadras.items():
    ox, oz = X0 + casa[0] * LADO, Z0 + casa[1] * LADO; quadro = box(ox, oz, ox + LADO, oz + LADO); g, chave = Grupo(), '%d_%d' % casa
    g.terreno(ox, oz, LADO, PASSO)
    solo = [m for m in (np.array(g['terra'].p)[g['terra'].i],)]
    duro_ = Grupo()
    for tinta, forma, y in (('asfalto', rua, 0.0), ('calcada', calcada_lisa, DEGRAU), ('concreto', faixa_fio, DEGRAU + 0.005), ('concreto', largos, 0.02), ('pedra', alamedas, 0.03), ('faixa', faixas, 0.012)):
        p = recorta(forma, quadro); g.chao(tinta, p, y)
        if tinta != 'faixa':
            duro_.chao('x', p, y)
    corte = fio_da_calcada.intersection(quadro)
    for linha in getattr(corte, 'geoms', [corte]):
        if linha.geom_type == 'LineString':
            for a, b in zip(linha.coords, linha.coords[1:]):
                l = math.dist(a, b)
                if l > 0.05:
                    n = ((b[1] - a[1]) / l, -(b[0] - a[0]) / l)
                    if not rua_p.contains(Point((a[0] + b[0]) / 2 + n[0] * 0.05, (a[1] + b[1]) / 2 + n[1] * 0.05)):
                        n = (-n[0], -n[1]); a, b = b, a
                    m = g['concreto']; base = len(m.p); m.p += [(a[0], -0.02, a[1]), (b[0], -0.02, b[1]), (b[0], DEGRAU + 0.005, b[1]), (a[0], DEGRAU + 0.005, a[1])]
                    m.n += [(n[0], 0, n[1])] * 4; m.uv += [(0, 0), (l, 0), (l, 0.1), (0, 0.1)]; m.i += [base + k for k in (0, 1, 2, 0, 2, 3)]
    indice['chaos'][chave] = gravar(g, ox, oz)
    solo += [np.array(duro_['x'].p)[duro_['x'].i]] if duro_['x'].i else []
    solo = np.concatenate(solo) - (ox, 0, oz)
    indice['duros'][chave] = [guardar(solo)]
    # Para os caminhos: o mesmo chão, com uma faixa a mais em volta.
    n_ = Grupo(); n_.terreno(ox - PASSO, oz - PASSO, LADO + 2 * PASSO, PASSO, 'x', lambda x, z: cota(min(max(x, X0), X1), min(max(z, Z0), Z1)))
    v = Grupo(); largo_ = quadro.buffer(2, join_style='mitre')
    for forma, y in ((rua, 0.0), (calcada, DEGRAU)):
        v.chao('x', recorta(forma, largo_), y)
    t = [np.array(k['x'].p)[k['x'].i] for k in (n_, v) if k['x'].i]
    indice['navegar'][chave] = guardar(np.concatenate(t) - (ox, 0, oz))
    q['enfeites'], q['lavouras'] = dict(q['enfeites']), dict(q['lavouras'])
# Fios da rede: tiras finas, com barriga.
por_quadra = defaultdict(Grupo)
for a, b in fios:
    g = por_quadra[casa_de((a[0] + b[0]) / 2, (a[2] + b[2]) / 2)]; vezes = 7
    c = [tuple(a[j] + (b[j] - a[j]) * k / vezes - (1.1 * math.sin(math.pi * k / vezes) if j == 1 else 0) for j in range(3)) for k in range(vezes + 1)]
    for p, q in zip(c, c[1:]):
        for s in (1, -1):
            de, ate = (p, q) if s > 0 else (q, p)
            g.tira('metal_escuro', (de, (de[0], de[1] + 0.022, de[2])), (ate, (ate[0], ate[1] + 0.022, ate[2])), (0, 1, 0))
for casa, g in por_quadra.items():
    indice['detalhes']['%d_%d' % casa] = gravar(g, X0 + casa[0] * LADO, Z0 + casa[1] * LADO)

# O vale visto de longe, em pedaços de 256 m: relevo grosso, asfalto e uma lista de árvores e lavouras.
for vx in range(COLUNAS * LADO // VISTA):
    for vz in range(LINHAS * LADO // VISTA):
        ox, oz = X0 + vx * VISTA, Z0 + vz * VISTA; quadro = box(ox, oz, ox + VISTA, oz + VISTA); g = Grupo()
        g.terreno(ox, oz, VISTA, 16, 'terra_longe'); g.chao('asfalto_longe', recorta(unary_union([rua, calcada]), quadro), -0.03)
        dentro_ = [q for (cx, cz), q in quadras.items() if ox <= X0 + cx * LADO < ox + VISTA and oz <= Z0 + cz * LADO < oz + VISTA]
        listas = {'arvores': [(x, cota(x, z), z, t) for q in dentro_ for x, t, z in q['arvores']]}
        for tipo in ('milho', 'trigo'):
            # Uma touceira larga no lugar de cada quatro.
            listas[tipo] = [(x, cota(x, z), z, t) for q in dentro_ for k, (x, t, z) in enumerate(q['lavouras'].get(tipo, [])) if k % 4 == 0]
        indice['vistas']['%d_%d' % (vx, vz)] = {'malha': gravar(g), **{k: guardar(np.array(v).reshape(-1, 4)) for k, v in listas.items()}}
# Fora do mapa, as serras que fecham o vale.
serra = np.random.default_rng(31).random((40, 40))


def altura_da_serra(x, z):
    fora_ = max(X0 - x, x - X1, Z0 - z, z - Z1, 0)
    dentro_x, dentro_z = min(max(x, X0), X1), min(max(z, Z0), Z1)
    crista = ndimage.map_coordinates(serra, [[(z + 2600) / 170], [(x + 2600) / 170]], order=1)[0]
    return cota(dentro_x, dentro_z) - 0.4 + (1 - math.exp(-fora_ / 330)) * (60 + 130 * crista) if fora_ else cota(dentro_x, dentro_z) - 2.0


g = Grupo()
for vx in range(-4, COLUNAS * LADO // VISTA + 4):
    for vz in range(-4, LINHAS * LADO // VISTA + 4):
        if not (0 <= vx < COLUNAS * LADO // VISTA and 0 <= vz < LINHAS * LADO // VISTA):
            g.terreno(X0 + vx * VISTA, Z0 + vz * VISTA, VISTA, 64, 'serra', altura_da_serra)
indice['vistas']['serra'] = {'malha': gravar(g)}

indice['pisos'] = guardar(np.array(pisos), 'u1'); indice['alturas'] = guardar(relevo)
indice.update(quadras={'%d_%d' % k: v for k, v in quadras.items()}, lugares=lugares, nos=[[round(x, 2), round(z, 2)] for x, z in nos], arestas=sorted(arestas),
              ruas=[[n, [[round(x, 1), round(z, 1)] for x, z in l.simplify(0.3).coords]] for n, l in VIAS.items()], nasce=[*NASCE, round(cota(*NASCE), 3)])
(FORA / 'moldes.bin').write_bytes(dados); (FORA / 'moldes.json').write_text(json.dumps(indice, separators=(',', ':')))
soma = lambda k: sum(len(q[k]) for q in quadras.values())
print(dict(conta)); print(len(dados) // 2**20, 'MB;', len(nos), 'nós;', len(arestas), 'trechos;', len(construidos), 'construções;', *(f'{soma(k)} {k};' for k in ('arvores', 'moitas', 'pedras', 'veiculos', 'zumbis')),
      sum(len(v) for q in quadras.values() for v in q['lavouras'].values()), 'pés de lavoura;', {n: sum(len(q['enfeites'].get(n, [])) for q in quadras.values()) for n in sorted({n for q in quadras.values() for n in q['enfeites']})})
