"""Desenha a Costa da Bruma, o mundo do jogo: mar, praias, uma cidade no litoral, vilas, fazendas, uma base militar,
pinheirais e um castelo em ruínas. Lugar inventado.

    python3 ferramentas/moldar_vale.py SAIDA [--so-mapa]

Grava SAIDA/moldes.json e moldes.bin (malhas, colisão, o que há em cada quadra), as fotos
mundo/cidade/vale/{cobertura,alturas}.png e interface/icones/vale.jpg, o mapa da tela.
Depois rode ferramentas/assar_vale.gd. Precisa de shapely, mapbox_earcut, numpy, scipy e pillow.
Mesma entrada, mesmo mundo.
"""
import json, math, random, sys
from collections import defaultdict
from pathlib import Path
import mapbox_earcut as earcut
import numpy as np
import shapely
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve
from shapely.affinity import rotate, translate
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from shapely.prepared import prep
from shapely.strtree import STRtree

FORA = Path(sys.argv[1]); FORA.mkdir(parents=True, exist_ok=True)
LADO, COLUNAS, LINHAS, VISTA = 64, 36, 28, 256
X0, Z0 = -1152, -1216
X1, Z1 = X0 + LADO * COLUNAS, Z0 + LADO * LINHAS
LARGO, FUNDO = X1 - X0, Z1 - Z0
DEGRAU, PISO, PASSO = 0.06, 0.1, 4        # calçada, piso dos prédios e malha do relevo (m)
MAR, FUNDURA = -2.2, 1.0                  # nível da água, e até onde se anda dentro dela (m)
MUNDO = box(X0, Z0, X1, Z1)
R = random.Random(1987); N = np.random.default_rng(1987)
RUA, CALCADA = 8.0, 2.6

# O que cada construção ocupa, com a frente em +Z: x0, z0, x1, z1.
FORMA = {'acampamento': (-3, -3.4, 3, 0.6), 'barracas': (-3.8, -2.3, 3.8, 0.3), 'hospital': (-38.3, -20.9, 11.2, 1.5), 'moinho': (-1.4, -1.4, 3.1, 1.4),
         'posto': (-8, -10, 8, 9), 'torre_vigia': (-1.8, -1.8, 1.8, 6.2), 'vagao': (-5.8, -1.6, 5.8, 1.6), 'vagao_tanque': (-5.6, -1.4, 5.6, 1.4), 'estacao': (-13, -6.8, 13, 8.4)}
for nome, larga, funda in (('bar', 6.4, 10), ('barbearia', 4.6, 10), ('cabana', 7, 6), ('caixa_dagua', 4.6, 4.6), ('capela', 8.8, 12), ('casa_a', 10, 9),
                           ('casa_b', 12, 8), ('celeiro', 16, 11), ('clinica', 8.8, 11), ('delegacia', 24, 14), ('eletronicos', 8.8, 11), ('escola', 42, 18),
                           ('farmacia', 12, 14), ('ferragem', 8.8, 11), ('galinheiro', 6, 4), ('galpao', 11, 7), ('hotel', 12.4, 12), ('lanchonete', 12, 14),
                           ('lavanderia', 6.4, 10), ('livraria', 6.4, 10), ('mercado', 30, 22), ('mercearia', 12, 14), ('moradia', 14, 14), ('oficina', 20, 13),
                           ('roupas', 12, 14), ('quartel', 22, 9), ('hangar', 24, 20.4), ('torre_controle', 8.6, 8.6), ('barraca_militar', 6, 9), ('castelo', 38, 34), ('farol', 8, 8), ('trapiche', 9, 40), ('silo', 6, 6), ('sobrado', 9, 9), ('tabacaria', 4.6, 10)):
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
ASFALTO = {'Avenida do Porto': [(-200, 0), (200, 0)], 'Rua dos Pescadores': [(-200, -80), (200, -80)], 'Rua da Alfândega': [(-200, 80), (200, 80)],
           'Avenida Beira-Mar': [(-200, 160), (200, 160)], 'Rua do Estaleiro': [(-200, -80), (-200, 160)], 'Rua da Matriz': [(-100, -80), (-100, 160)],
           'Avenida Central': [(0, -80), (0, 160)], 'Rua das Âncoras': [(100, -80), (100, 160)], 'Rua do Cais': [(200, -80), (200, 160)]}
ASFALTO = {n: LineString(p) for n, p in ASFALTO.items()}
RODOVIAS = {'Rodovia do Litoral': [(-1152, 120), (-1000, 140), (-850, 122), (-700, 122), (-580, 122), (-440, 80), (-330, 14), (-270, 0), (-200, 0)],
            'Rodovia do Leste': [(200, 0), (290, 0), (400, 34), (520, 30), (610, 10), (640, 10), (850, 10), (880, 10), (940, -40), (985, -120), (1060, -200), (1152, -240)],
            'Estrada da Serra': [(0, -80), (0, -150), (0, -235), (-30, -330), (20, -470), (-40, -610), (-80, -690), (-80, -740), (-80, -910), (-80, -960), (-20, -1060), (30, -1140), (40, -1216)],
            'Estrada do Oeste': [(-640, 122), (-640, 60), (-640, -50), (-640, -300), (-640, -345), (-590, -430), (-470, -520), (-330, -600), (-200, -660), (-80, -690)],
            'Estrada da Base': [(-80, -830), (60, -830), (140, -836), (260, -800), (340, -800), (385, -800)],
            'Rua do Quartel': [(385, -800), (890, -800)], 'Acesso da Pista': [(640, -800), (640, -895)]}
RODOVIAS = {n: macio(p) for n, p in RODOVIAS.items()}


def na(via, x, z):
    """O ponto daquela via mais perto de (x, z): é dali que sai um caminho."""
    p = via.interpolate(via.project(Point(x, z))); return p.x, p.y


SERRA_, OESTE, LESTE, COSTA = (RODOVIAS[n] for n in ('Estrada da Serra', 'Estrada do Oeste', 'Rodovia do Leste', 'Rodovia do Litoral'))
TERRA = {'Trilha do Pinheiral': [(-860, -836), (-820, -790), (-740, -760), (-690, -700), (-634, -632)],
         'Estrada da Araucária': [na(OESTE, -528, -478), (-575, -520), (-600, -580)],
         'Estrada de São Jorge': [na(SERRA_, -6, -380), (-120, -350), (-220, -360), (-292, -360)],
         'Caminho das Cabras': [(-366, -360), (-480, -330), na(OESTE, -640, -318)],
         'Estrada do Mirante': [na(OESTE, -640, -310), (-760, -330), (-840, -380), (-902, -380)],
         'Estrada da Ventania': [na(LESTE, 430, 34), (440, -60), (440, -160), (430, -272)],
         'Estrada do Moinho': [na(LESTE, 962, -72), (930, -200), (870, -330), (860, -442)],
         'Trilha do Quartel': [(860, -518), (820, -620), (700, -680), (640, -724), (640, -800)],
         'Estrada da Maresia': [na(COSTA, -900, 126), (-900, 100), (-900, 68)],
         'Estrada do Farol': [(-640, 122), (-652, 220), (-625, 320), (-640, 410)],
         'Subida do Castelo': [na(SERRA_, 10, -500), (100, -500), (170, -462), (240, -484), (250, -538)],
         'Caminho da Ventania': [(250, -530), (330, -450), (430, -348)],
         'Trilha da Névoa': [(-80, -884), (-260, -900), (-420, -870), (-640, -910), (-780, -890), (-852, -858)]}
TERRA = {n: macio(p) for n, p in TERRA.items()}
# O que se chama estrada é asfaltado, mais estreito que rodovia; trilha, caminho e subida são de terra.
VICINAIS = {n: l for n, l in TERRA.items() if n.startswith('Estrada')}
ESTREITA = 6.0
PISTA = LineString([(400, -895), (880, -895)])
VIAS = {**ASFALTO, **RODOVIAS, **TERRA, 'Pista de Pouso': PISTA}
TRILHOS = {'Ferrovia': macio([(-1152, -60), (-980, -70), (-860, -130), (-750, -180), (-700, -180), (-540, -180), (-420, -180), (-200, -190), (-40, -190), (40, -190), (200, -190), (420, -150), (640, -130), (800, -170), (900, -260), (1010, -380), (1152, -420)]),
           'Desvio': macio([(-705, -180), (-690, -178), (-672, -172), (-650, -172), (-575, -172), (-558, -178), (-543, -180)], 2)}

pista = PISTA.buffer(11, cap_style='flat')
rua = unary_union([l.buffer(RUA / 2, cap_style='flat' if n in RODOVIAS else 'square') for n, l in {**ASFALTO, **RODOVIAS}.items()] + [l.buffer(ESTREITA / 2) for l in VICINAIS.values()] + [pista]).intersection(MUNDO)
ruas_da_cidade = unary_union([l.buffer(RUA / 2, cap_style='square') for l in ASFALTO.values()])
calcada = unary_union([l.buffer(RUA / 2 + CALCADA, cap_style='square', join_style='mitre') for l in ASFALTO.values()]).difference(rua.buffer(0.001))
terra = unary_union([l.buffer(2.3) for n, l in TERRA.items() if n not in VICINAIS]).difference(rua)
lastro = unary_union([l.buffer(1.9, cap_style='flat') for l in TRILHOS.values()]).difference(rua).difference(terra.buffer(-0.6)).intersection(MUNDO)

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


# A costa: ao sul, com uma ponta de pedra a oeste e uma enseada a leste.
TERRA_FIRME = Polygon(list(macio([(-1300, 230), (-1152, 250), (-1020, 300), (-900, 260), (-820, 275), (-740, 350), (-700, 450), (-660, 490), (-615, 480), (-575, 410), (-550, 320), (-480, 250), (-380, 228), (-300, 226),
                                  (-222, 211), (-60, 211), (0, 211), (222, 211), (300, 235), (420, 250), (520, 200), (600, 130), (700, 96), (745, 100), (800, 118), (900, 112), (985, 50), (1045, -70), (1152, -130), (1300, -170)], 3).coords)
                      + [(1300, -1400), (-1300, -1400)])
VILAS = {'redes': box(620, -36, 862, 50), 'serra': box(-140, -908, 62, -744), 'estacao': box(-702, -302, -556, -62), 'base': box(372, -930, 908, -722)}
ALTOS = {'castelo': (250, -560, 27, 95), 'farol': (-645, 440, 9, 75)}       # morros: centro, altura e largura
cidade = box(-222, -112, 222, 181)
pontos_xz = np.stack([gx.ravel(), gz.ravel()], 1)


def longe_de(g):
    """Distância de cada ponto da malha até a forma g."""
    return shapely.distance(shapely.points(pontos_xz), g).reshape(gx.shape)


firme = shapely.contains_xy(TERRA_FIRME, gx.ravel(), gz.ravel()).reshape(gx.shape)
praia = longe_de(TERRA_FIRME.boundary) * np.where(firme, 1, -1)              # metros da beira da água; negativo no mar
solta = liso(10, 60, longe_de(unary_union([cidade, box(700, 60, 790, 130)])))
praia += (ondas((60, 23), (22, 6), 8) - 14) * solta * (1 - liso(40, 160, np.abs(praia)))
serra_ = ondas((430, 190), (36, 13), 5); serra_ = np.maximum(serra_ - np.percentile(serra_, 14), 0)
miudo_ = np.maximum(ondas((95, 38), (5, 1.1), 6) - 1.6, 0.1)
dentro_ = liso(20, 420, praia)
bruto = serra_ * dentro_ + miudo_ * (0.25 + 0.75 * dentro_)
borda = np.minimum(np.minimum(gx - X0, X1 - gx), gz - Z0)
bruto += 9 * (1 - liso(0, 110, borda)) * liso(60, 200, praia)
for x_, z_, alto_, largo_ in ALTOS.values():
    bruto += alto_ * np.exp(-((gx - x_) ** 2 + (gz - z_) ** 2) / largo_ ** 2)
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


def tem_lugar(nome, x, z, giro):
    g = pegada(nome, x, z, giro); return rua.intersection(g).area < 0.1 and not any(g.intersection(p[5]).area > 0.3 for p in construidos)


def erguer(nome, x, z, giro=0.0, nivel=0.0):
    g = pegada(nome, x, z, giro)
    for n, _, _, _, _, outro in construidos:
        assert g.intersection(outro).area < 0.3, (nome, 'em cima de', n, x, z)
    assert rua.intersection(g).area < 0.1, (nome, 'na rua', x, z)
    construidos.append((nome, x, z, giro, nivel, g))


def fila(nomes, onde, de, vao, lado, recuo=0.0, nivel=0.0):
    """Construções em fila ao longo de uma rua. lado: para onde a frente olha ('s', 'n', 'l', 'o')."""
    u = de
    for item in nomes:
        if not isinstance(item, str):
            u += item; continue
        a, b, c, d = FORMA[item]; larga, funda = c - a, d - b; frente = RUA / 2 + CALCADA + recuo + 0.05
        giro = {'s': 0.0, 'n': math.pi, 'l': MEIA, 'o': -MEIA}[lado]
        # Centro da peça, descontando o que ela tem torto em relação à própria origem.
        meio_x, meio_z = (a + c) / 2, (b + d) / 2; dx, dz = girar(meio_x, meio_z, giro)
        # Se bater numa esquina ou noutra casa, anda um pouco; se nem assim couber, fica de fora.
        for _ in range(30):
            m = u + larga / 2
            x, z = (m - dx, onde + (-1 if lado == 's' else 1) * (frente + funda / 2) - dz) if lado in 'sn' else (onde + (-1 if lado == 'l' else 1) * (frente + funda / 2) - dx, m - dz)
            if tem_lugar(item, x, z, giro):
                erguer(item, x, z, giro, nivel); break
            u += 1
        else:
            print('sem lugar:', item, 'na fila de', onde, de, lado); return
        u += larga + vao


def assentar(linha, meia, rampa, macia, presos, livres):
    """Corta o relevo para a via passar sem solavancos. presos: áreas que já têm nível. livres: vias já assentadas."""
    global relevo
    linha = linha.intersection(MUNDO.buffer(4)); n = max(int(linha.length / 4), 2); s_ = np.linspace(0, linha.length, n + 1)
    p = shapely.line_interpolate_point(linha, s_); x_, z_ = shapely.get_x(p), shapely.get_y(p)
    alvo = np.array([cota(a, b) for a, b in zip(x_, z_)]); peso = np.ones(n + 1)
    peso[shapely.distance(p, presos) < 1] = 1e5
    if livres is not None:
        peso[shapely.distance(p, livres) < 5] = 1e5
    d2 = sparse.diags([1.0, -2.0, 1.0], [0, 1, 2], shape=(n - 1, n + 1)); perfil = spsolve(sparse.csc_matrix(sparse.diags(peso) + macia * d2.T @ d2), peso * alvo)
    longe = longe_de(linha); perto = longe < meia + rampa; q = shapely.points(pontos_xz[perto.ravel()])
    nivel = np.interp(shapely.line_locate_point(linha, q), s_, perfil); f = 1 - liso(meia, meia + rampa, longe[perto])
    f *= liso(0, 6, shapely.distance(q, presos))
    if livres is not None:
        f *= liso(4, 13, shapely.distance(q, livres))
    relevo[perto] = relevo[perto] * (1 - f) + nivel * f


B = RUA / 2 + CALCADA + 0.4
# Hospital e delegacia na entrada de quem vem da mata; comércio na avenida; casas em volta.
fila(['hospital'], 0, -200 + B + 14, 0, 's', 4.5)
fila(['sobrado', 'casa_b', 'casa_a', 'sobrado', 'casa_a'], -80, -200 + B + 2, 7.5, 'n', 4)
fila(['lavanderia', 'eletronicos', 'lanchonete', 'livraria', 'hotel', 'barbearia', 'roupas'], 0, -100 + B, 2.6, 's')
fila(['delegacia', 9, 'clinica', 6, 'moradia'], -80, -100 + B + 4, 6, 'n', 3)
fila(['mercado', 5, 'oficina', 'tabacaria'], 0, 100 + B + 12, 4, 's', 11)
fila(['moradia', 5, 'casa_b', 'casa_a', 'sobrado'], -80, 100 + B, 7, 'n', 4)
fila(['posto', 9, 'ferragem', 7, 'mercearia', 'bar'], 0, 0 + B + 8, 6, 's', 6)
fila(['casa_b', 'sobrado', 'casa_a', 'casa_b', 'casa_a'], -80, 0 + B + 2, 7, 'n', 4)
fila(['escola'], 0, -200 + B + 18, 0, 'n', 9)
fila(['casa_b', 'casa_a', 'sobrado', 'casa_b', 'casa_a'], 80, -200 + B + 2, 7, 's', 4)
fila(['capela'], 80, -54.4, 0, 's', 6)          # a igreja fecha a praça
fila(['farmacia', 'mercearia', 'bar', 'tabacaria', 'ferragem', 'livraria', 'lanchonete'], 0, 100 + B, 2.4, 'n')
fila(['moradia', 6, 'sobrado', 'casa_a', 'moradia'], 80, 100 + B + 2, 9, 's', 4)
fila(['casa_a', 'sobrado', 'casa_b', 'casa_a', 'casa_b'], 0, 0 + B + 2, 7, 'n', 5)
fila(['sobrado', 'casa_b', 'casa_a', 'casa_b', 'sobrado'], 80, 0 + B + 2, 7.5, 's', 4)
# De frente para o mar, bares e o hotel.
for c, casas, frente in ((-200, ['casa_b', 'casa_a', 'sobrado', 'casa_b', 'casa_a'], ['bar', 'casa_a', 'lanchonete', 'casa_b', 'mercearia', 'sobrado']),
                         (-100, ['sobrado', 'casa_a', 'casa_b', 'sobrado', 'casa_a'], ['hotel', 'bar', 'lanchonete', 'sobrado', 'casa_b']),
                         (0, ['casa_a', 'moradia', 'casa_b', 'sobrado'], ['lanchonete', 'moradia', 'bar', 'casa_a', 'mercearia']),
                         (100, ['casa_b', 'sobrado', 'casa_a', 'casa_a', 'sobrado'], ['casa_a', 'sobrado', 'ferragem', 'casa_b', 'casa_a'])):
    fila(casas, 80, c + B + 2, 7.5, 'n', 4)
    fila(frente, 160, c + B + 3, 6.5, 's', 4)
PRACA = box(-100 + B + 6, 0 + B, 0 - B, 49)

# Fazendas: centro, para que lado fica a entrada (quartos de volta) e o que se planta em volta.
FAZENDAS = {'araucaria': ((-600, -620), 0, 'mtp', 'Fazenda Araucária'), 'sao_jorge': ((-330, -360), 1, 'tmf', 'Fazenda São Jorge'),
            'ventania': ((430, -310), 0, 'pmt', 'Rancho Ventania'), 'mirante': ((-940, -380), 1, 'fmp', 'Fazenda do Mirante'),
            'moinho': ((860, -480), 0, 'tpm', 'Sítio do Moinho'), 'maresia': ((-900, 30), 0, 'lpm', 'Sítio Maresia')}
PLANTIO = {'m': 'milho', 't': 'trigo', 'p': 'pasto', 'f': 'feno', 'l': 'pomar'}
PATIO = [('celeiro', 23, -8, -1), ('silo', 21, 8, 0), ('galpao', 1, -25, 0), ('galinheiro', -21, 15, 1), ('moinho', 15, 19, 0)]
campos = []          # tipo, forma
patios = {}
niveis = {}
no_lugar = {}
aplainar(cidade.buffer(4), 90, 0.0)
for chave, forma in VILAS.items():
    niveis[chave] = aplainar(forma, 75, min(max(cota(forma.centroid.x, forma.centroid.y), 1.0), {'redes': 1.4, 'estacao': 9.0}.get(chave, 30)))
niveis['castelo'] = aplainar(box(228, -580, 272, -536), 26); niveis['farol'] = aplainar(box(-652, 418, -628, 444), 16)
for chave, ((fx, fz), quarto, planta, nome) in FAZENDAS.items():
    giro = quarto * MEIA
    sitio = Polygon([(fx + a, fz + b) for a, b in (girar(u, v, giro) for u, v in ((-31, -31), (31, -31), (31, 29), (-31, 29)))])
    patios[chave] = sitio; niveis[chave] = aplainar(sitio.buffer(6), 34)
presos = unary_union([cidade.buffer(4), box(228, -580, 272, -536), box(-652, 418, -628, 444)] + list(VILAS.values()) + [p.buffer(6) for p in patios.values()])
prontas = None
for nome, linha in {**RODOVIAS, **TRILHOS, **TERRA}.items():
    if nome not in ('Rua do Quartel', 'Acesso da Pista'):
        assentar(linha, *((6, 42, 2500) if nome in RODOVIAS else (4, 34, 30000) if nome in TRILHOS else (4.6, 22, 160) if nome in VICINAIS else (3.4, 18, 120)), presos, prontas)
    prontas = linha if prontas is None else unary_union([prontas, linha])
# Por último, a praia: a terra desce até a água e continua por baixo dela.
largo_da_praia = 26 - 15 * np.exp(-((gx + 645) ** 2 + (gz - 450) ** 2) / 130 ** 2)
areia_ = np.where(praia > 0, MAR + praia * 0.075, np.maximum(MAR + praia * 0.068, -9.0))
f_ = liso(3, largo_da_praia, praia); relevo = areia_ * (1 - f_) + relevo * f_
via_livre = unary_union([rua.buffer(7), terra.buffer(3.5), cidade.buffer(6), lastro.buffer(5), MUNDO.difference(TERRA_FIRME.buffer(-45))] + [v.buffer(4) for v in VILAS.values()] + [p.buffer(3) for p in patios.values()])
for chave, ((fx, fz), quarto, planta, nome) in FAZENDAS.items():
    giro = quarto * MEIA; nivel = niveis[chave]
    for peca, u, v, q in PATIO + [(R.choice(['casa_a', 'casa_b', 'sobrado']) if chave != 'ventania' else 'casa_b', -20, -6, 1)] + ([('caixa_dagua', -19, -24, 0)] if chave in ('araucaria', 'moinho', 'maresia') else []):
        a, b = girar(u, v, giro); erguer(peca, fx + a, fz + b, (giro + q * MEIA) % (2 * math.pi), nivel)
    for tipo, (a, b, c, d) in zip(planta, ((-104, -42, -38, 30), (38, -42, 104, 30), (-44, -104, 44, -38))):
        q = Polygon([(fx + p[0], fz + p[1]) for p in (girar(u, v, giro) for u, v in ((a, b), (c, b), (c, d), (a, d)))])
        for p in partes(q.difference(via_livre).intersection(MUNDO.buffer(-40))):
            if p.area > 500:
                campos.append((PLANTIO[tipo], p, chave))
# Mais roças à beira da estrada, para o campo parecer trabalhado.
for tipo, cx, cz, l, f in (('m', -350, 92, 80, 60), ('t', -400, -40, 90, 80), ('p', 330, 92, 90, 74), ('t', 560, 90, 70, 66), ('m', 330, -70, 90, 80), ('f', -130, -270, 90, 70), ('t', 120, -300, 110, 90), ('p', 170, -110, 90, 60),
                           ('m', -760, 60, 90, 80), ('p', -480, -260, 100, 70), ('f', -760, -240, 90, 60), ('t', 620, -60, 100, 70), ('m', 760, -300, 90, 90), ('p', 240, -250, 80, 70), ('p', -160, -560, 100, 80), ('t', -260, -500, 90, 80), ('m', 1010, -300, 80, 60),
                           ('p', -40, -140, 60, 40), ('f', 780, -90, 90, 60), ('t', -1050, 40, 90, 90), ('p', 610, -420, 110, 90)):
    for p in partes(box(cx - l / 2, cz - f / 2, cx + l / 2, cz + f / 2).difference(unary_union([via_livre] + [c[1].buffer(8) for c in campos]))):
        if p.area > 900:
            campos.append((PLANTIO[tipo], p, ''))

# As vilas: casas dos dois lados da estrada.
n_ = niveis['serra']
fila(['casa_a', 'sobrado', 'mercearia', 'casa_b', 'bar', 'moradia', 'casa_a', 'sobrado'], -80, -902, 7, 'l', 1, n_)
fila(['casa_b', 'sobrado', 'casa_a'], -80, -902, 6, 'o', 1, n_); fila(['capela', 'casa_a', 'casa_b', 'sobrado'], -80, -812, 7, 'o', 1, n_)
fila(['oficina', 'casa_a', 'casa_b', 'casa_a'], -830, -50, 7, 's', 1, n_); fila(['posto', 9, 'casa_b', 'mercearia', 'casa_a'], -830, -50, 7, 'n', 1, n_)
n_ = niveis['redes']
fila(['casa_b', 'sobrado', 'bar', 'casa_a', 'mercearia', 'casa_b', 'capela', 'casa_a', 'sobrado', 'casa_b'], 10, 634, 9, 's', 1, n_)
fila(['cabana', 'casa_a', 'cabana', 'casa_b', 'lanchonete', 14, 'casa_a', 'cabana', 'sobrado', 'casa_b', 'cabana'], 10, 634, 8, 'n', 1, n_)
n_ = niveis['estacao']
fila(['casa_a', 'moradia', 'casa_b', 'sobrado'], -640, -296, 7, 'l', 1, n_); fila(['oficina', 'bar', 'casa_b', 'casa_a'], -640, -156, 7, 'l', 1, n_)
fila(['sobrado', 'casa_a', 'mercearia', 'casa_b'], -640, -290, 7, 'o', 1, n_); fila(['ferragem', 'casa_a', 'sobrado', 'casa_b'], -640, -156, 8, 'o', 1, n_)
erguer('estacao', -600, -190.4, 0.0, n_)
for nome, x, z in (('vagao', -618, -172), ('vagao_tanque', -604, -172), ('vagao', -590, -172), ('vagao', -670, -180), ('vagao_tanque', -554, -180)):
    erguer(nome, x, z, 0.0, n_ + 0.2)
for s_, nome in ((1500, 'vagao'), (1514, 'vagao_tanque'), (1528, 'vagao'), (2050, 'vagao'), (560, 'vagao')):
    l = TRILHOS['Ferrovia']; p, q = l.interpolate(s_), l.interpolate(s_ + 1)
    erguer(nome, p.x, p.y, -math.atan2(q.y - p.y, q.x - p.x), cota(p.x, p.y) + 0.2)
# A base: hangares virados para a pista, torre, alojamentos e barracas.
n_ = niveis['base']
for x in (440, 484, 760, 804):
    erguer('hangar', x, -860, math.pi, n_)
erguer('torre_controle', 600, -850, 0.0, n_)
for x in (430, 468, 506, 544):
    erguer('quartel', x + 6, -780, math.pi, n_)
for x in (430, 468, 506):
    erguer('quartel', x + 6, -752, 0.0, n_)
for x in range(690, 870, 20):
    erguer('barraca_militar', x, -778 if x % 40 else -776, math.pi, n_)
for x in range(700, 860, 24):
    erguer('barraca_militar', x, -750, math.pi, n_)
erguer('galpao', 670, -860, math.pi, n_); erguer('caixa_dagua', 566, -858, 0.0, n_); erguer('galpao', 590, -774, math.pi, n_)
for x, z, g in ((386, -914, MEIA), (894, -914, -MEIA), (386, -740, MEIA), (894, -740, -MEIA), (386, -816, MEIA), (654, -738, 0.0)):
    erguer('torre_vigia', x, z, g, n_)
erguer('castelo', 250, -560, 0.0, niveis['castelo']); erguer('farol', -640, 430, 0.0, niveis['farol'])
for x, z in ((-60, 194), (745, 80)):
    erguer('trapiche', x, z + 20, 0.0, cota(x, z) + 0.05)

# Na mata: o acampamento onde tudo começa, cabanas e barracas.
NASCE = (-860, -850)
MATO = [('acampamento', *NASCE, 0.0), ('cabana', -420, -846, math.pi), ('cabana', -1040, -620, MEIA), ('cabana', 560, -560, 0.0), ('cabana', -930, -1080, 0.0), ('cabana', 120, -1010, -MEIA), ('cabana', -1040, -190, MEIA), ('cabana', 400, -1070, 0.0),
        ('cabana', -520, 250, math.pi), ('barracas', -700, -1000, 0.0), ('barracas', -1070, -880, MEIA), ('barracas', -300, -780, 0.0), ('barracas', 700, -590, MEIA), ('barracas', 1040, -640, -MEIA), ('barracas', 330, 190, math.pi),
        ('barracas', 960, -1060, 0.0), ('barracas', 150, -650, math.pi), ('barracas', -1000, 210, 0.0), ('cabana', 1060, -860, -MEIA)]
clareiras = []
for nome, x, z, giro in MATO:
    c = pegada(nome, x, z, giro, 4.5); clareiras.append(c)
    erguer(nome, x, z, giro, aplainar(c, 16))
pisado = unary_union([terra, unary_union([p.buffer(-3) for p in patios.values()])] + [c.buffer(-1) for c in clareiras[:1]] + [box(690, 40, 800, 74), box(-690, -204, -560, -160), box(560, -880, 680, -806)]
                     + [LineString([(p[1], p[2]), (p[1] + girar(0, 9, p[3])[0], p[2] + girar(0, 9, p[3])[1])]).buffer(1.2) for p in construidos if p[0].startswith(('casa', 'sobr', 'capela', 'mora'))])
construido = unary_union([p[5] for p in construidos]); construido_p = prep(construido)
alto_da_rua = relevo.copy()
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


MATAS = {'pinheiral': [(-1160, -1220), (-150, -1220), (-160, -760), (-330, -690), (-480, -740), (-690, -740), (-760, -560), (-860, -500), (-1160, -540)],
         'gralhas': [(70, -1220), (1160, -1220), (1160, -560), (980, -590), (930, -700), (640, -690), (350, -690), (330, -960), (100, -920)],
         'nevoa': [(50, -770), (330, -740), (400, -640), (380, -450), (250, -400), (90, -430), (50, -560)],
         'restinga': [(-1160, 170), (-700, 160), (-560, 175), (-430, 130), (-300, 60), (-250, 200), (-400, 260), (-600, 520), (-760, 420), (-1160, 330)]}
MATAS = {n: Polygon(p).intersection(MUNDO).intersection(TERRA_FIRME) for n, p in MATAS.items()}
mata = unary_union(list(MATAS.values()) + [MUNDO.difference(MUNDO.buffer(-34, join_style='mitre')).intersection(TERRA_FIRME)] + [Point(x, z).buffer(r).intersection(TERRA_FIRME) for x, z, r in (
    (-250, -200, 46), (250, 170, 42), (560, -240, 60), (700, -380, 60), (-460, -120, 55), (-1060, -300, 80), (-820, -230, 50), (-180, -440, 50), (300, -380, 40), (1060, -520, 60), (120, -210, 26), (-560, 20, 40), (870, -120, 45), (-1080, 60, 40), (520, 150, 40))])
m = np.array(pintar(mata)) > 0
d = np.where(m, ndimage.distance_transform_edt(m), -ndimage.distance_transform_edt(~m)).astype('f4')
ruido = lambda passo, semente: np.asarray(Image.fromarray(np.random.default_rng(semente).random((FUNDO // passo + 2, LARGO // passo + 2), 'f4')).resize((LARGO, FUNDO), Image.BICUBIC)) - 0.5
d += ruido(46, 3) * 44 + ruido(15, 4) * 12
livre_de_arvore = unary_union([lastro.buffer(3.2), *VILAS.values(), box(228, -580, 272, -536), box(-654, 410, -624, 446), rua.buffer(5.5), terra.buffer(1.7), cidade] + [p for p in patios.values()] + [c[1].buffer(2) for c in campos] + clareiras + [construido.buffer(3)])
alto1 = ndimage.map_coordinates(relevo, np.mgrid[0:FUNDO, 0:LARGO] / PASSO, order=1).astype('f4')          # o relevo, metro a metro
areia = alto1 < -0.45
sem_arvore = (np.array(pintar(livre_de_arvore)) > 0) | (alto1 < -0.2)
folhas = np.clip(d / 9 + 0.35, 0, 1) * (np.array(pintar(unary_union([cidade, *VILAS.values()]))) == 0) * ~areia
for c in campos:
    folhas[np.array(pintar(c[1])) > 0] = 0
barro = np.array(pintar(pisado)).astype('f4') / 255
barro = np.maximum(barro, np.array(pintar(unary_union([box(-190, -70, -15, -40), box(15, 28, 190, 46), box(12, -30, 190, -8), box(380, -872, 890, -730)]).difference(construido))) / 255 * 0.55)
barro = ndimage.gaussian_filter(barro, 0.9)
arado = np.array(pintar(unary_union([c[1] for c in campos if c[0] in ('milho', 'trigo')]))).astype('f4') / 255
arado = np.maximum(arado, np.array(pintar(unary_union([c[1] for c in campos if c[0] == 'feno']))) / 255 * 0.45); arado = ndimage.gaussian_filter(arado, 0.8)
trilhos = [LineString([(-86, 9), (-13, 46)]).buffer(1.3), LineString([(-13, 9), (-86, 46)]).buffer(1.3), Point(-50, 27).buffer(7)]
alamedas = unary_union(trilhos).intersection(PRACA)
largos = unary_union([box(106.7, -17.6, 190, -6.65), box(6.7, -13, 90, -6.65), box(424, -884, 830, -870)]).difference(rua).difference(construido).difference(calcada)       # pátios do mercado e do posto
pelado = np.array(pintar(unary_union([rua.buffer(0.6), calcada.buffer(0.6), largos.buffer(0.3), alamedas.buffer(0.3), construido.buffer(0.2), lastro.buffer(0.4)]))).astype('f4') / 255
Path('mundo/cidade/vale').mkdir(exist_ok=True)
cobertura = np.stack([barro, ndimage.gaussian_filter(folhas, 1.0), arado, (1 - ndimage.gaussian_filter(pelado, 0.4)) * ~areia], -1)

# 0 fora, 1 asfalto, 2 calçada, 3 mato, 4 dentro de construção, 5 terra batida, 6 areia, 7 água
pisos = Image.new('L', (LARGO, FUNDO), 3)
pintar(pisado, 5, pisos); pintar(calcada, 2, pisos); pintar(rua, 1, pisos); pintar(construido, 4, pisos)
pisos = np.array(pisos); pisos[(alto1 < -0.5) & (pisos == 3)] = 6; pisos[alto1 < MAR - 0.12] = 7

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
MIOLO = MUNDO.buffer(-24, join_style='mitre').intersection(TERRA_FIRME.buffer(-8))


def chao_em(x, z):
    p = Point(x, z)
    return cota(x, z, alto_da_rua) if rua_p.contains(p) else DEGRAU if calcada_p.contains(p) else cota(x, z)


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
for x in (130, 138, 152, 160):
    carro(R.choice(CARROS), x, -13.5, R.choice([0, math.pi]))
for modelo, x, z, g in (('ambulancia', -150, -10.5, 1.4), ('viatura', -76, -70, 0.4), ('viatura', 3, 40, 2.6), ('moto_policia', -62, -71, 1.0), ('picape_velha', 174, -13, 0.2)):
    carro(modelo, x, z, g)
# Quintais: árvore, moita e tralha entre as casas.
quintal = cidade.buffer(-14).difference(unary_union([rua, calcada, construido.buffer(2.6), PRACA.buffer(2), box(108, -40, 190, -5)])); quintal_p = prep(quintal)
for _ in range(2600):
    x, z = R.uniform(-215, 215), R.uniform(-110, 178)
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
    if n not in ('Rodovia do Litoral', 'Rodovia do Leste', 'Estrada da Serra'):
        continue
    fim = l.interpolate(28 if n == 'Rodovia do Litoral' else l.length - 28); q = l.interpolate(l.project(fim) + 1); g = math.atan2(q.x - fim.x, q.y - fim.y)
    for u in (-3, -1, 1, 3):
        enfeite('barreira', fim.x + math.cos(g) * u, fim.y - math.sin(g) * u, g, 0.9, True)


def placa(x, z, g, em_cima, embaixo):
    if enfeite('placa_rua', x, z, g, 0.5, True):
        quadras[casa_de(x, z)]['placas'].append([round(x, 2), round(z, 2), round(g, 3), round(cota(x, z), 3), em_cima, embaixo])


for x, z, g, a, b in ((-93, -742, 0.0, 'Vila da Serra', 'Estrada da Serra'), (606, 22, MEIA, 'Vila das Redes', 'Rodovia do Leste'), (-630, -56, 0.0, 'Estação Velha', 'Estrada do Oeste'), (-650, -306, 0.0, 'Estação Velha', 'Estrada do Oeste'),
                      (-250, 12, -MEIA, 'Porto Bruma', 'Rodovia do Litoral'), (256, 12, MEIA, 'Porto Bruma', 'Rodovia do Leste'), (366, -788, -MEIA, 'Área Militar', 'Estrada da Base'), (-630, 134, 0.0, 'Ponta do Farol', 'Rodovia do Litoral')):
    placa(x, z, g, a, b)
# Placa na entrada de cada estrada de fazenda.
for n, l in TERRA.items():
    p, q = Point(l.coords[0]), l.interpolate(9)
    if n.startswith('Estrada'):
        g = math.atan2(q.x - p.x, q.y - p.y); x, z = p.x + math.sin(g) * 7.5 + math.cos(g) * 4, p.y + math.cos(g) * 7.5 - math.sin(g) * 4
        fim = l.coords[-1]; placa(x, z, g, 'Farol' if 'Farol' in n else min(FAZENDAS.values(), key=lambda f: math.dist(f[0], fim))[3], n)
# Passagens de nível.
for n, l in {**RODOVIAS, **TERRA}.items():
    for t in TRILHOS.values():
        x_ = l.intersection(t)
        for p in getattr(x_, 'geoms', [x_]):
            if p.geom_type == 'Point':
                for s in (-7, 7):
                    q, q2 = l.interpolate(l.project(p) + s), l.interpolate(l.project(p) + s * 1.3); g = math.atan2(q2.x - q.x, q2.y - q.y)
                    enfeite('sinal_trem', q.x + math.cos(g) * 5.4, q.y - math.sin(g) * 5.4, g, 0.5, True)
# A base: alambrado com dois portões, trincheiras, tambores e um avião que não chegou a parar.
for a, b in (((380, -920), (900, -920)), ((900, -920), (900, -730)), ((900, -730), (380, -730)), ((380, -730), (380, -920))):
    l = math.dist(a, b); vezes = int(l // 3); dx, dz = (b[0] - a[0]) / l, (b[1] - a[1]) / l
    for v in range(vezes):
        x, z = a[0] + dx * (v + 0.5) * l / vezes, a[1] + dz * (v + 0.5) * l / vezes
        if min(math.dist((x, z), (380, -800)), math.dist((x, z), (640, -730))) > 5.6 and R.random() > 0.02:
            enfeite('cerca_militar', x, z, math.atan2(-dz, dx), 0.05, True)
for x, z, g in ((388, -793, MEIA), (388, -807, MEIA), (633, -737, 0.0), (647, -737, 0.0), (590, -838, 0.3), (612, -838, -0.2), (660, -820, MEIA), (424, -806, 0.0), (820, -806, 0.0), (700, -884.5, 0.1), (560, -884.5, -0.1)):
    enfeite('sacos_areia', x, z, g, 1.4)
for x, z in ((420, -852), (463, -848), (782, -850), (680, -850), (576, -770), (828, -846), (740, -846)):
    enfeite('tambores', x, z, R.random() * 6, 1.0)
enfeite('aviao', 520, -897, 1.9, 2.6, True); enfeite('aviao', 722, -864, 0.4, 2.6)
for x, z, g in ((660, -806, 0.4), (672, -794, 1.9), (452, -806, 1.6), (850, -792, 1.4)):
    carro(R.choice(['picape_velha', 'carro_enferrujado']), x, z, g)
for _ in range(26):
    enfeite('caixote_militar', R.uniform(400, 880), R.uniform(-850, -740), R.random() * 6, 0.8)
# Na frente do mar, a avenida tem árvores e bancos virados para a água.
for k, x in enumerate(range(-186, 192, 13)):
    if abs(x + 60) < 6:
        continue
    if k % 2:
        enfeite('banco', x, 175.5, 0.0, 0.9)
    elif cabe(x, 173, 2.4):
        quadras[casa_de(x, 173)]['arvores'].append([x, round(R.uniform(0.6, 0.85), 2), 173 + R.uniform(-1, 1)])
# Barcos: uns boiam junto ao trapiche, outros ficaram na areia.
for x, z, g, na_areia in ((-54, 226, 0.1, 0), (-67, 216, 3.0, 0), (752, 104, 0.2, 0), (738, 110, 3.3, 0), (731, 100, 2.9, 0), (770, 118, 1.2, 0), (90, 236, 0.7, 0), (-160, 230, 2.0, 0), (700, 84, 0.5, 1), (712, 87, -0.3, 1), (724, 88, 0.2, 1), (786, 96, 0.4, 1), (40, 200, 0.4, 1), (-120, 199, -0.5, 1), (-700, 300, 1.2, 1)):
    y = cota(x, z) - 0.12 if na_areia else max(MAR - 0.5, cota(x, z) - 0.2)
    cabe(x, z, 2.6); quadras[casa_de(x, z)]['enfeites']['barco'].append([x, round(y, 3), z, g])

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
beira = TERRA_FIRME.boundary.buffer(46)
zonas = {'centro': cidade, **terrenos, **{k: v.buffer(14) for k, v in VILAS.items()}, 'castelo': box(212, -596, 288, -520), 'farol': box(-700, 384, -590, 490), 'mar': MUNDO.difference(TERRA_FIRME.buffer(16)),
         'praia': beira.intersection(TERRA_FIRME).intersection(MUNDO).difference(cidade)}
fixas = unary_union([v for k, v in zonas.items()])
zonas.update({k: g.difference(fixas.buffer(12)) for k, g in MATAS.items()})
DENSO = {'centro': 4.4, 'base': 4.6, 'serra': 2.6, 'redes': 2.4, 'estacao': 2.4, 'castelo': 2.2, 'pinheiral': 0.5, 'gralhas': 0.7, 'nevoa': 0.6, 'restinga': 0.5, 'campo': 0.55, 'praia': 0.4, 'farol': 0.9, 'mar': 0.0}
for (cx, cz), q in quadras.items():
    x, z = X0 + (cx + 0.5) * LADO, Z0 + (cz + 0.5) * LADO; quadro = box(x - 32, z - 32, x + 32, z + 32)
    melhor = max(zonas, key=lambda k: zonas[k].intersection(quadro).area)
    if zonas[melhor].intersection(quadro).area > 900:
        q['zona'] = melhor
    conta_ = DENSO.get(q['zona'], 1.7) + 2.5 * any(p[0] in ('hospital', 'delegacia', 'celeiro', 'hangar', 'quartel') for p in q['predios'])
    faltam = int(conta_) + (R.random() < conta_ % 1)
    for _ in range(faltam * 6):
        if not faltam:
            break
        a, b = X0 + (cx + R.random()) * LADO, Z0 + (cz + R.random()) * LADO
        # Quem acaba de acordar tem um tempo para respirar.
        if MIOLO.contains(Point(a, b)) and math.dist((a, b), NASCE) > 46 and cota(a, b) > MAR + 0.3 and not construido_p.intersects(Point(a, b).buffer(0.9)) and cabe_so(a, b, 0.5):
            q['zumbis'].append([round(a, 2), round(chao_em(a, b), 3), round(b, 2)]); faltam -= 1
ESPECIAIS = {'hospital': 'l', 'posto': 'g', 'delegacia': 'p', 'mercado': 'm', 'oficina': 'o', 'escola': 's', 'capela': 'i', 'acampamento': 'a', 'cabana': 'c', 'quartel': 'q', 'hangar': 'h', 'torre_controle': 't', 'estacao': 'e', 'castelo': 'k', 'farol': 'f', 'trapiche': 'd'}
# Cada grupo de 16 m tem uma árvore só. O tipo vai junto do tamanho (tamanho + 10 × tipo): 0 a 2 são folhosas; 3 e 4, pinheiros.
sorte_ = np.random.default_rng(5).random((LINHAS * 4, COLUNAS * 4)); manchas_ = ndimage.zoom(np.random.default_rng(6).random((LINHAS // 2 + 1, COLUNAS // 2 + 1)), 8, order=1)
pinhais = [(prep(MATAS['pinheiral']), 0.96), (prep(MATAS['gralhas']), 0.9), (prep(MATAS['nevoa']), 0.62), (prep(MATAS['restinga']), 0.12), (prep(cidade), 0.0)]


def tipo_da_arvore(x, z):
    i, j = int((x - X0) // 16), int((z - Z0) // 16); p = Point(X0 + i * 16 + 8, Z0 + j * 16 + 8)
    chance = next((c for m_, c in pinhais if m_.contains(p)), 0.75 if p.y < -420 else 0.35)
    chance = chance if chance in (0.0, 0.96) else chance + (manchas_[j, i] - 0.5) * 0.7
    return (3 + (i * 7 + j * 3) % 2) if sorte_[j, i] < chance else (i + j * 2) % 3


# Pomar e quintal não têm pinheiro.
pomares = prep(unary_union([c[1].buffer(1) for c in campos if c[0] == 'pomar'] + [v.buffer(4) for v in VILAS.values()] + [cidade]))
for q in quadras.values():
    por_grupo = {}
    for a in q['arvores']:
        g = (int((a[0] - X0) // 16), int((a[2] - Z0) // 16)); t = tipo_da_arvore(a[0], a[2])
        por_grupo[g] = min(por_grupo.get(g, t), t % 3 if pomares.contains(Point(a[0], a[2])) else t)
    for a in q['arvores']:
        a[1] = round(a[1] + 10 * por_grupo[(int((a[0] - X0) // 16), int((a[2] - Z0) // 16))], 2)
lugares = [[ESPECIAIS[p[0]], p[1], p[2]] for q in quadras.values() for p in q['predios'] if p[0] in ESPECIAIS]
# Quartéis e hangares lado a lado: uma marca basta no mapa.
lugares = [l for i, l in enumerate(lugares) if l[0] not in 'qh' or not any(m_[0] == l[0] and math.dist(m_[1:], l[1:]) < 90 for m_ in lugares[:i])]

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
PONTAS = {k: [(n, q) for n, l in TERRA.items() for q in (0, -1) if math.dist(l.coords[q], f[0]) < 62] for k, f in FAZENDAS.items()}
assert all(PONTAS.values()), PONTAS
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

    def cobrir(self, tinta, g, sobe_, passo=PASSO, x0=0, z0=0, lado=LADO, h=None):
        """Estende g sobre os mesmos triângulos do relevo: a estrada sobe e desce o morro com ele."""
        h = alto_da_rua if h is None else h; k = lado // passo; f = passo // PASSO; a_, b_ = (x0 - X0) // PASSO, (z0 - Z0) // PASSO; alt = h[b_:b_ + k * f + 1:f, a_:a_ + k * f + 1:f]
        if g.is_empty:
            return
        i0, i1 = max(int((g.bounds[0] - x0) // passo), 0), min(int((g.bounds[2] - x0) // passo) + 2, k + 1); j0, j1 = max(int((g.bounds[1] - z0) // passo), 0), min(int((g.bounds[3] - z0) // passo) + 2, k + 1)
        if np.ptp(alt[j0:j1, i0:i1]) < 0.004:
            self.chao(tinta, g, float(alt[j0, i0]) + sobe_); return
        j, i = np.mgrid[j0:min(j1, k), i0:min(i1, k)]; i, j = i.ravel(), j.ravel(); x, z = x0 + i * passo, z0 + j * passo
        h0, h1, h2, h3 = alt[j, i], alt[j, i + 1], alt[j + 1, i], alt[j + 1, i + 1]; m = self[tinta]; shapely.prepare(g)
        for cantos, base_, gx_, gz_ in ((((0, 0), (1, 0), (0, 1)), h0, h1 - h0, h2 - h0), (((1, 0), (1, 1), (0, 1)), h1 + h2 - h3, h3 - h2, h3 - h1)):
            t = shapely.polygons(np.stack([np.stack([x + u * passo, z + v * passo], -1) for u, v in cantos], 1).astype(float)); quais = np.nonzero(shapely.intersects(g, t))[0]
            for q, corte in zip(quais, shapely.intersection(g, t[quais])):
                n = np.array([-gx_[q], passo, -gz_[q]], float); n = tuple(n / np.linalg.norm(n))
                for p in partes(corte):
                    antes = len(m.p); self.chao(tinta, p, 0.0)
                    for w in range(antes, len(m.p)):
                        px, _, pz = m.p[w]; m.p[w] = (px, float(base_[q] + gx_[q] * (px - x[q]) / passo + gz_[q] * (pz - z[q]) / passo) + sobe_, pz); m.n[w] = n

    def caixa(self, tinta, a, b, meia, sobe_, alto, uv=1.0):
        """Barra deitada de a até b: topo e os dois lados."""
        d_ = np.array([b[0] - a[0], b[2] - a[2]]); l = np.linalg.norm(d_); u = d_ / l; w = (-u[1] * meia, u[0] * meia); m = self[tinta]
        for p0, p1, n in (((-1, 1), (1, 1), (0, 1, 0)), ((1, 1), (1, 0), (w[0] / meia, 0, w[1] / meia)), ((-1, 0), (-1, 1), (-w[0] / meia, 0, -w[1] / meia))):
            base = len(m.p)
            for quem, (s, t) in ((a, p0), (b, p0), (b, p1), (a, p1)):
                m.p.append((quem[0] + w[0] * s, quem[1] + sobe_ + alto * t, quem[2] + w[1] * s)); m.n.append(n)
            m.uv += [(0, 0), (l * uv, 0), (l * uv, 0.25), (0, 0.25)]; m.i += [base + k for k in (0, 1, 2, 0, 2, 3)]

    def agua(self, x0, z0, lado, passo=32, tem=None):
        """O mar é uma folha lisa, só onde há fundo abaixo dela."""
        for x in range(x0, x0 + lado, passo):
            for z in range(z0, z0 + lado, passo):
                a, b = (x - X0) // PASSO, (z - Z0) // PASSO
                if tem or relevo[b:b + passo // PASSO + 1, a:a + passo // PASSO + 1].min() < MAR + 0.25:
                    m = self['mar']; base = len(m.p); m.p += [(x, MAR, z), (x + passo, MAR, z), (x, MAR, z + passo), (x + passo, MAR, z + passo)]; m.n += [(0, 1, 0)] * 4; m.uv += [(0, 0)] * 4
                    m.i += [base + k for k in (0, 1, 2, 1, 3, 2)]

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
for l in VICINAIS.values():
    faixas += [LineString([l.interpolate(s), l.interpolate(s + 3.0)]).buffer(0.06, cap_style='flat') for s in np.arange(8, l.length - 8, 9.0)]
for x in COLS:
    for z in (0, 80):
        for u in np.arange(-3.4, 3.5, 1.05):
            for s in (-1, 1):
                if abs(x) < 200 or s * x < 0:
                    faixas.append(box(x + s * 6.2 - 1.3, z + u - 0.24, x + s * 6.2 + 1.3, z + u + 0.24))
                faixas.append(box(x + u - 0.24, z + s * 6.2 - 1.3, x + u + 0.24, z + s * 6.2 + 1.3))
faixas += [box(x, -895.25, x + 14, -894.75) for x in range(440, 850, 28)] + [box(x, z, x + 16, z + 0.9) for x in (406, 858) for z in np.arange(-904, -886.5, 1.75) if abs(z + 895) > 1] + [box(402, z, 878, z + 0.3) for z in (-905.4, -884.9)]
faixas = unary_union(faixas).intersection(rua).difference(construido)
faixa_fio = rua.buffer(0.2).difference(rua).intersection(calcada); calcada_lisa = calcada.difference(faixa_fio)
fio_da_calcada = rua.boundary.intersection(calcada.buffer(0.01))

# Onde a encosta despenca na praia, a conta de metro em metro deixa passar uma ou outra árvore molhada.
for q in quadras.values():
    q['arvores'] = [v for v in q['arvores'] if cota(v[0], v[2]) > -0.6]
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
    for tinta, forma, y in (('asfalto', rua, 0.0), ('calcada', calcada_lisa, DEGRAU), ('concreto', faixa_fio, DEGRAU + 0.005), ('concreto', largos, 0.02), ('pedra', alamedas, 0.03), ('faixa', faixas, 0.022), ('brita', lastro, 0.05)):
        p = recorta(forma, quadro); g.cobrir(tinta, p, y, x0=ox, z0=oz)
        if tinta not in ('faixa', 'brita'):
            duro_.cobrir('x', p, y, x0=ox, z0=oz)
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
    # No mar, uma parede sem corpo onde deixa de dar pé.
    t = solo[0].reshape(-1, 3, 3); fundo_ = MAR - FUNDURA; paredes = []
    for tri in t[(t[:, :, 1].min(1) < fundo_) & (t[:, :, 1].max(1) > fundo_)]:
        c = [tri[a] + (tri[b] - tri[a]) * (fundo_ - tri[a][1]) / (tri[b][1] - tri[a][1]) for a, b in ((0, 1), (1, 2), (2, 0)) if (tri[a][1] < fundo_) != (tri[b][1] < fundo_)]
        p, q_ = c; sobe_ = np.array((0, 2.0, 0)); p, q_ = p - (0, 0.5, 0), q_ - (0, 0.5, 0)
        for f in ((p, q_, q_ + sobe_), (p, q_ + sobe_, p + sobe_)):
            paredes += [*f, *f[::-1]]
    solo += [np.array(paredes)] if paredes else []
    solo = np.concatenate(solo) - (ox, 0, oz)
    indice['duros'][chave] = [guardar(solo)]
    # Para os caminhos: o mesmo chão, com uma faixa a mais em volta.
    n_ = Grupo(); n_.terreno(ox - PASSO, oz - PASSO, LADO + 2 * PASSO, PASSO, 'x', lambda x, z: cota(min(max(x, X0), X1), min(max(z, Z0), Z1)))
    v = Grupo(); largo_ = quadro.buffer(2, join_style='mitre')
    # Só na cidade há degrau de calçada; no resto o relevo já serve de caminho.
    for forma, y in ((ruas_da_cidade, 0.0), (calcada, DEGRAU)):
        v.chao('x', recorta(forma, largo_), y)
    t = [np.array(k['x'].p)[k['x'].i] for k in (n_, v) if k['x'].i]
    t[0] = t[0].reshape(-1, 3, 3); t[0] = t[0][t[0][:, :, 1].mean(1) > MAR - 0.8].reshape(-1, 3)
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
# Trilhos e dormentes.
for nome, l in TRILHOS.items():
    l = l.intersection(MUNDO); n_ = int(l.length / 2)
    perto_da_rua = lambda p: rua.distance(p) < 2.4 or terra.distance(p) < 0.4
    for lado in (-0.74, 0.74):
        fio = l.offset_curve(lado); c = [fio.interpolate(k / n_, normalized=True) for k in range(n_ + 1)]
        c = [(p.x, cota(p.x, p.y, alto_da_rua) + (-0.09 if perto_da_rua(p) else 0.09), p.y) for p in c]
        for a, b in zip(c, c[1:]):
            por_quadra[casa_de((a[0] + b[0]) / 2, (a[2] + b[2]) / 2)].caixa('metal_escuro', a, b, 0.045, 0.0, 0.12)
    for s in np.arange(0.4, l.length - 0.4, 0.72):
        p, q = l.interpolate(s), l.interpolate(s + 0.1)
        if perto_da_rua(p):
            continue
        u = ((q.x - p.x) / 0.1 * 1.25, (q.y - p.y) / 0.1 * 1.25); y = cota(p.x, p.y)
        por_quadra[casa_de(p.x, p.y)].caixa('madeira', (p.x + u[1], y, p.y - u[0]), (p.x - u[1], y, p.y + u[0]), 0.12, -0.02, 0.13, 0.5)
for casa, g in por_quadra.items():
    indice['detalhes']['%d_%d' % casa] = gravar(g, X0 + casa[0] * LADO, Z0 + casa[1] * LADO)

rua_longe = unary_union([rua, calcada, lastro])
# O mundo visto de longe, em pedaços de 256 m: relevo grosso, asfalto e uma lista de árvores e lavouras.
for vx in range(COLUNAS * LADO // VISTA):
    for vz in range(LINHAS * LADO // VISTA):
        ox, oz = X0 + vx * VISTA, Z0 + vz * VISTA; quadro = box(ox, oz, ox + VISTA, oz + VISTA); g = Grupo()
        g.terreno(ox, oz, VISTA, 16, 'terra_longe'); g.cobrir('asfalto_longe', recorta(rua_longe, quadro), 0.06, 16, ox, oz, VISTA)
        g.agua(ox, oz, VISTA)
        dentro_ = [q for (cx, cz), q in quadras.items() if ox <= X0 + cx * LADO < ox + VISTA and oz <= Z0 + cz * LADO < oz + VISTA]
        listas = {'arvores': [(x, cota(x, z), z, t) for q in dentro_ for x, t, z in q['arvores']]}
        for tipo in ('milho', 'trigo'):
            # Uma touceira larga no lugar de cada quatro.
            listas[tipo] = [(x, cota(x, z), z, t) for q in dentro_ for k, (x, t, z) in enumerate(q['lavouras'].get(tipo, [])) if k % 4 == 0]
        indice['vistas']['%d_%d' % (vx, vz)] = {'malha': gravar(g), **{k: guardar(np.array(v).reshape(-1, 4)) for k, v in listas.items()}}
# Fora do mapa, as serras que fecham o vale.
serra = np.random.default_rng(31).random((40, 40))


def em_terra(x, z):
    """Quantos metros terra adentro; negativo no mar. Além do mapa, a costa segue reto."""
    p = Point(min(max(x, -1290), 1290), max(z, -1380)); return costa_.distance(p) * (1 if TERRA_FIRME.contains(p) else -1)


costa_ = LineString(TERRA_FIRME.exterior.coords[:-3])


def altura_da_serra(x, z):
    fora_ = max(X0 - x, x - X1, Z0 - z, z - Z1, 0)
    dentro_x, dentro_z = min(max(x, X0), X1), min(max(z, Z0), Z1); aqui = em_terra(x, z)
    if not fora_:
        return cota(dentro_x, dentro_z) - 2.0
    if aqui < 0:
        return min(cota(dentro_x, dentro_z), -4.0) - 1.0
    crista = ndimage.map_coordinates(serra, [[(z + 2600) / 170], [(x + 2600) / 170]], order=1)[0]
    return cota(dentro_x, dentro_z) - 0.4 + (1 - math.exp(-fora_ / 330)) * (60 + 130 * crista) * min(aqui / 260, 1)


g = Grupo()
for vx in range(-4, COLUNAS * LADO // VISTA + 4):
    for vz in range(-4, LINHAS * LADO // VISTA + 4):
        if not (0 <= vx < COLUNAS * LADO // VISTA and 0 <= vz < LINHAS * LADO // VISTA):
            ox, oz = X0 + vx * VISTA, Z0 + vz * VISTA
            if any(em_terra(ox + a, oz + b) > 0 for a in (0, 128, 256) for b in (0, 128, 256)):
                g.terreno(ox, oz, VISTA, 64, 'serra', altura_da_serra)
            if any(em_terra(ox + a, oz + b) < 0 for a in (0, 128, 256) for b in (0, 128, 256)):
                g.agua(ox, oz, VISTA, 128, True)
indice['vistas']['serra'] = {'malha': gravar(g)}

indice['pisos'] = guardar(np.array(pisos), 'u1'); indice['alturas'] = guardar(relevo)
indice.update(quadras={'%d_%d' % k: v for k, v in quadras.items()}, lugares=lugares, nos=[[round(x, 2), round(z, 2)] for x, z in nos], arestas=sorted(arestas),
              ruas=[[n, [[round(x, 1), round(z, 1)] for x, z in l.simplify(0.3).coords]] for n, l in VIAS.items()], nasce=[*NASCE, round(cota(*NASCE), 3)])
(FORA / 'moldes.bin').write_bytes(dados); (FORA / 'moldes.json').write_text(json.dumps(indice, separators=(',', ':')))
soma = lambda k: sum(len(q[k]) for q in quadras.values())
print(dict(conta)); print(len(dados) // 2**20, 'MB;', len(nos), 'nós;', len(arestas), 'trechos;', len(construidos), 'construções;', *(f'{soma(k)} {k};' for k in ('arvores', 'moitas', 'pedras', 'veiculos', 'zumbis')),
      sum(len(v) for q in quadras.values() for v in q['lavouras'].values()), 'pés de lavoura;', {n: sum(len(q['enfeites'].get(n, [])) for q in quadras.values()) for n in sorted({n for q in quadras.values() for n in q['enfeites']})})
