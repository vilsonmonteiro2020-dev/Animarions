"""Transforma ferramentas/dados/manhattan.json.gz nas formas do jogo.

    python3 ferramentas/moldar_manhattan.py SAIDA [desenho.png]

Grava SAIDA/moldes.json e moldes.bin (malhas, colisão, o que há em cada quadra) e
interface/icones/manhattan.png, o mapa da tela. Depois rode ferramentas/assar_manhattan.gd.
Precisa de shapely, mapbox_earcut, numpy e pillow. Mesma entrada, mesma cidade.
"""
import gzip, json, math, random, sys
from collections import defaultdict
from pathlib import Path
import mapbox_earcut as earcut
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from shapely import clip_by_rect, prepare, set_precision
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import linemerge, unary_union
from shapely.prepared import prep
from shapely.strtree import STRtree

AQUI = Path(__file__).parent
FORA = Path(sys.argv[1]); FORA.mkdir(parents=True, exist_ok=True)
D = json.loads(gzip.open(AQUI / 'dados' / 'manhattan.json.gz').read())
AREA = D['area']; X0, Z0, X1, Z1 = AREA
LADO, COLUNAS, LINHAS = 64, 20, 16
VISTA = 256
TERREO, DEGRAU, PISO = 4.4, 0.06, 0.1
MUNDO = box(*AREA); AMPLO = MUNDO.buffer(200, join_style='mitre')
MIOLO = MUNDO.buffer(-4, join_style='mitre')
R = random.Random(1945)
# Prédios que se visitam: largura, fundo, altura do vão, quantos e distância mínima entre iguais.
INTERIORES = {'escola': (42, 18, 3.3, 1, 200), 'mercado': (30, 22, 4.2, 5, 230), 'delegacia': (24, 14, 3.2, 2, 300),
              'oficina': (20, 13, 4.2, 4, 200), 'moradia': (14, 14, 2.9, 34, 60), 'farmacia': (12, 14, 3.3, 15, 120),
              'mercearia': (12, 14, 3.3, 24, 75), 'lanchonete': (12, 14, 3.3, 24, 70), 'roupas': (12, 14, 3.3, 18, 90)}
# Os térreos comuns (assar_terreos.gd): largura, fundo e pé-direito. Todo prédio com frente para a rua ganha um lugar para entrar.
TERREOS = {'barbearia': (4.6, 10, 3.1), 'tabacaria': (4.6, 10, 3.1), 'casa': (4.6, 10, 3.1), 'kitnet': (6.4, 10, 3.1), 'livraria': (6.4, 10, 3.1),
           'lavanderia': (6.4, 10, 3.1), 'bar': (6.4, 10, 3.1), 'eletronicos': (8.8, 11, 3.1), 'ferragem': (8.8, 11, 3.1), 'clinica': (8.8, 11, 3.1),
           'capela': (8.8, 12, 3.1), 'saguao': (12.4, 12, 3.1), 'escritorio': (12.4, 12, 3.1), 'hotel': (12.4, 12, 3.1), 'galeria': (12.4, 12, 3.1)}
# Onde cada lugar especial precisa ficar perto de algo que existe de verdade.
PERTO_DE = {'escola': (150, -35, 90), 'delegacia': (60, 230, 160)}
HOSPITAL = (-439, -402.6)      # o portão da recepção
POSTO = (-392, 392.5)
ESCADARIA = (-21, -129)


def poli(aneis_):
    return unary_union([Polygon(p[0], p[1:]).buffer(0) for p in aneis_])


def partes(g):
    return [p for p in getattr(g, 'geoms', [g]) if p.geom_type == 'Polygon' and p.area > 0.02]


def casa_de(x, z):
    return min(max(int((x - X0) // LADO), 0), COLUNAS - 1), min(max(int((z - Z0) // LADO), 0), LINHAS - 1)


# ------------------------------------------------------------------ malhas

class Malha:
    def __init__(self):
        self.p, self.n, self.t, self.uv, self.uv2, self.cor, self.i = [], [], [], [], [], [], []

    def pontos(self, p, n, t, uv, uv2, cor, i):
        base = len(self.p)
        self.p += p; self.uv += uv
        k = len(p)
        self.n += [n] * k; self.t += [t] * k; self.uv2 += [uv2] * k; self.cor += [cor] * k
        a, b, c = (p[j] for j in i[:3])
        u, w = [b[j] - a[j] for j in range(3)], [c[j] - a[j] for j in range(3)]
        # No Godot a frente é no sentido do relógio.
        if (u[1] * w[2] - u[2] * w[1]) * n[0] + (u[2] * w[0] - u[0] * w[2]) * n[1] + (u[0] * w[1] - u[1] * w[0]) * n[2] > 0:
            i = [j for f in range(0, len(i), 3) for j in (i[f], i[f + 2], i[f + 1])]
        self.i += [base + j for j in i]


class Grupo(defaultdict):
    def __init__(self):
        super().__init__(Malha)

    def parede(self, tinta, a, b, y0, y1, cor=(1, 1, 1, 1), uv2=(0, 0), u0=0.0, v0=None, cima=None, uvs=None):
        """Parede de a para b, com a rua à direita de quem anda. Para quem olha da rua, começa em b."""
        dx, dz = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dz)
        if l < 0.02 or y1 - y0 < 0.02:
            return
        n = (dz / l, 0.0, -dx / l)
        v0 = y0 if v0 is None else v0
        v1 = v0 + y1 - y0
        self[tinta].pontos([(b[0], y0, b[1]), (a[0], y0, a[1]), (a[0], y1, a[1]), (b[0], y1, b[1])], n, (-dx / l, 0, -dz / l, 1),
                           uvs or [(u0, -v0), (u0 + l, -v0), (u0 + l, -v1), (u0, -v1)], uv2, cor, [0, 1, 2, 0, 2, 3])

    def chao(self, tinta, g, y, cor=(1, 1, 1, 1), baixo=False, escala=1.0):
        for p in partes(g):
            p = orient(p)
            aneis_ = [p.exterior] + list(p.interiors)
            pts, fim = [], []
            for r in aneis_:
                pts += list(r.coords)[:-1]; fim.append(len(pts))
            i = earcut.triangulate_float64(np.array(pts), np.array(fim, dtype=np.uint32))
            if len(i):
                self[tinta].pontos([(x, y, z) for x, z in pts], (0, -1 if baixo else 1, 0), (1, 0, 0, 1),
                                   [(x * escala, z * escala) for x, z in pts], (0, 0), cor, [int(k) for k in i])

    def bloco(self, tinta, centro, tam, giro=0.0, cor=(1, 1, 1, 1), fundo=False):
        cx, y, cz = centro; c, s = math.cos(giro), math.sin(giro)
        pt = lambda x, z: (cx + x * c + z * s, cz - x * s + z * c)
        w, h, d = tam[0] / 2, tam[1], tam[2] / 2
        q = [pt(-w, -d), pt(w, -d), pt(w, d), pt(-w, d)]
        for k in range(4):
            self.parede(tinta, q[k], q[(k + 1) % 4], y, y + h, cor)
        self.chao(tinta, Polygon(q), y + h, cor)
        if fundo:
            self.chao(tinta, Polygon(q), y, cor, True)


vistas = defaultdict(Grupo)     # skyline, em pedaços de 256 m
chaos = defaultdict(Grupo)      # ruas e calçadas, por quadra
detalhes = defaultdict(Grupo)   # o que só se vê de perto, por quadra
duros = defaultdict(list)       # triângulos sólidos, por quadra
vista_de = lambda x, z: (min(max(int((x - X0) // VISTA), -1), 5), min(max(int((z - Z0) // VISTA), -1), 4))


def duro(a, b, y0, y1):
    """Parede sólida, cortada nas divisas das quadras."""
    l = math.dist(a, b)
    if l < 0.05:
        return
    passos = max(1, math.ceil(l / 16))
    for k in range(passos):
        p, q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in (k / passos, (k + 1) / passos)]
        casa = casa_de((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        cantos = [(p[0], y0, p[1]), (q[0], y0, q[1]), (q[0], y1, q[1]), (p[0], y1, p[1])]
        duros[casa] += [cantos[i] for i in (0, 2, 1, 0, 3, 2)]


# ------------------------------------------------------------------ chão

linhas = defaultdict(list)
for r in D['ruas']:
    if len(r['p']) > 1:
        linhas[r['n']].append(r)
rua = unary_union([LineString(r['p']).buffer(r['l'] / 2, cap_style='flat') for r in D['ruas'] if r['c'] != 'pedestrian' and len(r['p']) > 1])
rua = rua.buffer(4).buffer(-4).simplify(0.08)
predios = []
for b in D['predios']:
    g = poli(b['g'])
    if g.distance(Point(ESCADARIA)) < 1 and g.area < 900 and b['h'] < 30:
        continue
    if g.area < 30 and b['h'] < 6:
        continue
    predios.append((b, g))
baixos = [(b, g) for b, g in predios if min(v['y'] for v in b['v']) < TERREO]
solido = set_precision(unary_union([g for _, g in baixos]).buffer(0.35, join_style='mitre').buffer(-0.35, join_style='mitre').difference(rua.buffer(1.8)), 0.01).simplify(0.12)
solido = MultiPolygon([Polygon(p.exterior, [i for i in p.interiors if Polygon(i).area > 12]) for p in partes(solido) if p.area > 9])
# O hospital por dentro é uma cena à parte, de 44 por 20 m: o vão dele é reservado aqui, sem pátio no meio.
x, z = HOSPITAL
beira = max(p[1] for q in partes(solido) if q.buffer(1).contains(Point(x, z - 1)) for p in q.intersection(box(x - 16, z - 6, x + 16, z + 6)).exterior.coords)
LOTE_HOSPITAL = box(x - 37.7, beira - 20.9, x + 7.7, beira - 0.25)
patio_coberto = LOTE_HOSPITAL.difference(solido)
solido = unary_union([solido, LOTE_HOSPITAL])
livre = AMPLO.difference(solido).difference(rua)
pracas = unary_union([poli(a['p']) for a in D['areas'] if a['c'] in ('pedestrian', 'plaza')]
                     + [LineString(r['p']).buffer(12) for r in D['ruas'] if r['c'] == 'pedestrian' and r['n'] == 'Broadway'])
parque = unary_union([poli(a['p']) for a in D['areas'] if a['c'] in ('park', 'playground')])
verdes = unary_union([poli(a['p']) for a in D['areas'] if a['c'] in ('garden', 'grass')])
bryant = max((poli(a['p']) for a in D['areas'] if a['n'] == 'Bryant Park'), key=lambda g: g.area)
# O gramado do meio do Bryant Park não vem nos canteiros: é o que sobra entre os caminhos.
gramado = max(partes(bryant.difference(pracas).difference(verdes).difference(solido.buffer(4)).buffer(-1.5)), key=lambda g: g.area).buffer(1.5)
verdes = unary_union([verdes, gramado]).intersection(livre)
pracas = unary_union([pracas, parque]).intersection(livre).difference(verdes)
calcada = livre.intersection(rua.buffer(8.5)).difference(pracas).difference(verdes)
patio = livre.difference(calcada).difference(pracas).difference(verdes)
calcada_toda = prep(unary_union([calcada, pracas]))
livre_p, rua_p, solido_p, pracas_p = prep(livre), prep(rua), prep(solido), prep(pracas)
perto_da_rua = prep(rua.buffer(13).union(pracas))
meio_fio = rua.boundary
faixa_fio = rua.buffer(0.2).difference(rua).difference(solido)

# ------------------------------------------------------------------ cruzamentos

eixos = {}
for n, rs in linhas.items():
    if not n:
        continue
    chave = n.replace('East ', 'West ')
    eixos.setdefault(chave, []).extend(LineString(r['p']) for r in rs)
ruas = {}
for n, ls in eixos.items():
    junta = linemerge(ls) if len(ls) > 1 else ls[0]
    junta = max(getattr(junta, 'geoms', [junta]), key=lambda g: g.length)
    ruas[n] = junta.simplify(0.4)
passa = {n for n in ruas if ruas[n].intersection(MUNDO).length > 300}
avenidas = [n for n in ruas if n in passa and n.endswith('Avenue') and n[0].isdigit()] + ['Broadway']
travessas = sorted(n for n in ruas if n in passa and n.startswith('West ') and n.endswith('Street'))
larg = {n: linhas[n][0]['l'] for n in ruas if n in linhas}
nos, arestas, cruz = [], [], []
no_em = defaultdict(list)


def novo_no(p, *nomes):
    for i, q in enumerate(nos):
        if math.dist(q, p) < 6:
            break
    else:
        nos.append(p); i = len(nos) - 1
    for n in nomes:
        if i not in no_em[n]:
            no_em[n].append(i)
    return i


dentro = MUNDO.buffer(-14, join_style='mitre')
for a in avenidas:
    for t in travessas + (['7th Avenue'] if a == 'Broadway' else []):
        x = ruas[a].intersection(ruas[t])
        if x.is_empty:
            continue
        x = x.geoms[0] if hasattr(x, 'geoms') else x
        x = x if x.geom_type == 'Point' else x.centroid
        if dentro.contains(x):
            i = novo_no((round(x.x, 2), round(x.y, 2)), a, t)
            if t in travessas:
                cruz.append((x.x, x.y, a, t, i))
for n in avenidas + travessas:
    corte = ruas[n].intersection(dentro)
    corte = max(getattr(corte, 'geoms', [corte]), key=lambda g: g.length) if not corte.is_empty else None
    if corte is None:
        continue
    for p in (corte.coords[0], corte.coords[-1]):
        novo_no(p, n)
    ordem = sorted(no_em[n], key=lambda i: ruas[n].project(Point(nos[i])))
    for i, j in zip(ordem, ordem[1:]):
        if (i, j) not in arestas and (j, i) not in arestas and i != j:
            arestas.append((i, j))

# ------------------------------------------------------------------ interiores

solido_folga = prep(solido.buffer(0.4))
# Sem frestas entre prédios: numa loja que atravessa uma, aparecem as paredes dela lá dentro.
solido_justo = prep(solido.buffer(0.03))
altos = STRtree([poli(v['p']) for b, _ in baixos for v in b['v'] if v['y'] < TERREO])
altura_de = [v['h'] for b, _ in baixos for v in b['v'] if v['y'] < TERREO]
grandes = STRtree([g for _, g in baixos])
folgados = [prep(g.buffer(0.5)) for _, g in baixos]


def dono(x, z):
    for i in grandes.query(Point(x, z)):
        if folgados[i].contains(Point(x, z)):
            return baixos[i][0]
    return None


def altura_minima(g):
    return min([altura_de[i] for i in altos.query(g) if altos.geometries[i].intersection(g).area > 0.5] or [0])


paredes = []  # a, b, é de rua?
for p in partes(solido):
    p = orient(p)
    for vez, anel in enumerate([p.exterior] + list(p.interiors)):
        c = list(anel.coords)
        for a, b in zip(c, c[1:]):
            l = math.dist(a, b)
            if l < 0.02:
                continue
            n = ((b[1] - a[1]) / l, -(b[0] - a[0]) / l)
            fora = Point((a[0] + b[0]) / 2 + n[0] * 1.6, (a[1] + b[1]) / 2 + n[1] * 1.6)
            paredes.append((a, b, l, n, vez == 0 and perto_da_rua.contains(fora) and livre_p.contains(fora)))
escolhidos = []   # nome, x, z, giro, índice da parede, início, fim, altura
ocupado = defaultdict(list)


MUNDO_DE_DENTRO = prep(MUNDO.buffer(-34))


def tentar(nome, k, inicio, larga, fundo, alto, folga=2.5):
    a, b, l, n, _ = paredes[k]
    d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
    if any(inicio < f + folga and inicio + larga > i - folga for i, f in ocupado[k]):
        return False
    cantos = [(a[0] + d[0] * s - n[0] * r, a[1] + d[1] * s - n[1] * r) for s, r in
              ((inicio, 0), (inicio + larga, 0), (inicio + larga, fundo), (inicio, fundo))]
    lote = Polygon(cantos).buffer(0)
    if not solido_folga.contains(lote) or nome != 'hospital' and not solido_justo.contains(lote.buffer(-0.15)) or not MUNDO_DE_DENTRO.contains(lote) or altura_minima(lote.buffer(-0.5)) < alto + 1.2:
        return False
    dona = dono(*lote.centroid.coords[0])
    if folga > 1 and nome not in ('escola', 'hospital') and dona and dona['c'] in ('library', 'church', 'school', 'fire_station', 'post_office', 'hospital'):
        return False
    frente = LineString([(a[0] + d[0] * s + n[0] * 1.2, a[1] + d[1] * s + n[1] * 1.2) for s in (inicio, inicio + larga)])
    if not calcada_toda.contains(frente) or any(lote.buffer(-0.05).distance(o) < max(folga, 0.01) for o in lotes):
        return False
    meio = (inicio + larga / 2)
    centro = (a[0] + d[0] * meio - n[0] * fundo / 2, a[1] + d[1] * meio - n[1] * fundo / 2)
    # A frente do prédio é +Z.
    escolhidos.append([nome, centro[0], centro[1], math.atan2(n[0], n[1]), k, inicio, inicio + larga, alto])
    ocupado[k].append((inicio, inicio + larga)); lotes.append(lote)
    return True


lotes = []
retas = [k for k, (a, b, l, n, r) in enumerate(paredes) if r and l > 12.5 and min(abs(n[0]), abs(n[1])) < 0.03]
hospital = min((k for k in retas if paredes[k][2] > 24 and paredes[k][3][1] > 0.9), key=lambda k: LineString(paredes[k][:2]).distance(Point(HOSPITAL)))
assert tentar('hospital', hospital, abs(paredes[hospital][0][0] - HOSPITAL[0]) - 11, 22, 3, 3.6), 'o hospital não coube'
lotes[-1] = LOTE_HOSPITAL
for nome, (larga, fundo, alto, quantos, longe) in INTERIORES.items():
    opcoes = [(k, i) for k in retas for i in np.arange(0.4, paredes[k][2] - larga - 0.4, 6.5)]
    R.shuffle(opcoes)
    if nome in PERTO_DE:
        px, pz, _ = PERTO_DE[nome]
        opcoes.sort(key=lambda o: math.dist(paredes[o[0]][0], (px, pz)) // 25)
    elif nome in ('moradia', 'oficina'):
        opcoes.sort(key=lambda o: paredes[o[0]][0][0] > -285)
    feitos = []
    for k, i in opcoes:
        a = paredes[k][0]
        if any(math.dist(a, f) < longe for f in feitos):
            continue
        # Duas em cada três moradias no bairro residencial; o resto espalhado.
        if nome == 'moradia' and len(feitos) >= quantos * 0.6 and a[0] < -285:
            continue
        if tentar(nome, k, float(i), larga, fundo, alto):
            feitos.append(a)
            if len(feitos) == quantos:
                break
    print(f'{nome:11} {len(feitos)} de {quantos}')

# --- um térreo para cada prédio que ainda não tem por onde entrar
com_porta = {id(dono(*l_.centroid.coords[0])) for l_ in lotes}
frentes = defaultdict(list)     # prédio → parede, início, fim
for k, (a, b, l, n, r) in enumerate(paredes):
    if not r or l < 4.8 or min(abs(n[0]), abs(n[1])) > 0.03:
        continue
    d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
    antes, desde = None, 0.0
    for s in list(np.arange(0.05, l, 0.4)) + [l]:
        quem = dono(a[0] + d[0] * s - n[0], a[1] + d[1] * s - n[1]) if s < l else None
        if quem is not antes:
            if antes is not None and s - desde > 4.8:
                frentes[id(antes)].append((k, desde, s))
            antes, desde = quem, s
feitos, faltou = defaultdict(int), 0
for b, g in baixos:
    if id(b) not in frentes or not MUNDO_DE_DENTRO.intersects(g):
        continue
    for vez in range(1 + int(max(f - i for _, i, f in frentes[id(b)]) > 45)):
        if id(b) in com_porta and vez == 0:
            continue
        gosto = ['casa', 'kitnet', 'casa', 'kitnet'] if b['h'] < 32 and g.centroid.x < -250 and R.random() < 0.42 else []
        if b['c'] == 'church':
            gosto = ['capela'] * 3
        largos = ['saguao', 'escritorio', 'saguao', 'escritorio', 'hotel', 'galeria'] if b['h'] > 38 else ['hotel', 'galeria', 'escritorio', 'saguao']
        nomes = [n_ for n_ in TERREOS if n_ != 'capela' and TERREOS[n_][0] < 12]
        R.shuffle(nomes); R.shuffle(largos)
        # Primeiro o que combina com o prédio, depois os maiores, até um caber.
        nomes = gosto + (largos if R.random() < 0.7 else []) + sorted(nomes, key=lambda n_: -TERREOS[n_][0]) + largos
        achou = False
        for nome in nomes:
            larga, fundo, alto = TERREOS[nome]
            for k, i, f in sorted(frentes[id(b)], key=lambda t: t[1] - t[2]):
                sobra = f - i - larga
                if sobra < 0.1:
                    continue
                if any(tentar(nome, k, float(i + 0.05 + (sobra - 0.1) * t), larga, fundo, alto, 0.0) for t in (0.5, 0.2, 0.8, 0.0, 1.0)):
                    achou = True
                    break
            if achou:
                feitos[nome] += 1; com_porta.add(id(b))
                break
        faltou += not achou and vez == 0
print('térreos', dict(feitos), 'sem lugar', faltou)
INTERIORES.update(TERREOS)

# ------------------------------------------------------------------ fachadas

TIJOLOS = [(0.92, 0.72, 0.62), (0.80, 0.55, 0.46), (1.05, 0.95, 0.80), (0.70, 0.52, 0.45), (0.95, 0.86, 0.74), (0.62, 0.50, 0.46), (1.0, 0.80, 0.66)]
PEDRAS = [(0.98, 0.93, 0.83), (0.86, 0.83, 0.77), (0.74, 0.70, 0.64), (1.0, 0.96, 0.9), (0.82, 0.74, 0.64)]
VIDROS = [(0.30, 0.38, 0.44), (0.24, 0.30, 0.34), (0.36, 0.42, 0.42), (0.20, 0.24, 0.30), (0.40, 0.38, 0.33)]


SEM_LOJA = ('library', 'church', 'school', 'fire_station', 'post_office', 'hospital')


def estilo(b, g):
    """Material, cor e medidas das janelas, pelos dados quando existem e pela altura quando não."""
    if 'e' in b:
        return b['e']
    s = random.Random(round(g.centroid.x * 7 + g.centroid.y * 131))
    h, m = b['h'], 'stone' if b['c'] in SEM_LOJA else b['m']
    if m == 'glass' or (m is None and h > 95 and s.random() < 0.66) or (m is None and 40 < h <= 95 and s.random() < 0.3):
        tipo, cor, vao = 'vidro', s.choice(VIDROS), (1.55, 3.9)
    elif m == 'brick' or m is None and (h < 30 and s.random() < 0.8 or h < 60 and s.random() < 0.35):
        tipo, cor, vao = 'fachada_tijolo', s.choice(TIJOLOS), (s.choice([2.1, 2.4, 2.8]), 3.2)
    else:
        tipo, cor, vao = 'pedra_nobre', s.choice(PEDRAS), (s.choice([2.4, 2.9, 3.3]), 3.7)
    if b['t'] and b['t'] != '#000000' and tipo != 'vidro':
        c = [int(b['t'][i:i + 2], 16) / 255 for i in (1, 3, 5)]
        cor = tuple(min(1.1, v * 1.25) for v in c)
    f = s.uniform(0.86, 1.08)
    b['e'] = (tipo, tuple(round(v * f, 3) for v in cor) + (round(s.random(), 3),), vao)
    return b['e']


todos = STRtree([poli(v['p']) for b, _ in predios for v in b['v']])
topo_de = [(v['y'], v['h']) for b, _ in predios for v in b['v']]


def tapada(x, z, y0, y1):
    """Há outro volume encostado, cobrindo este pedaço inteiro?"""
    p = Point(x, z)
    return any(topo_de[i][0] <= y0 + 0.5 and topo_de[i][1] >= y1 - 0.3 and todos.geometries[i].contains(p) for i in todos.query(p))


sorte = random.Random(77)
for p in partes(patio_coberto):
    vistas[vista_de(p.centroid.x, p.centroid.y)].chao('ao_longe', p, TERREO, (0.24, 0.23, 0.22, 1))
for b, g in predios:
    tipo, cor, (vao, andar) = estilo(b, g)
    for v in b['v']:
        forma = poli(v['p'])
        y0, h = max(v['y'], TERREO if v['y'] < TERREO else 0), v['h']
        c = forma.centroid
        vista = vistas[vista_de(c.x, c.y)]
        if h <= TERREO + 0.6:
            vista.chao('ao_longe', forma, min(h, TERREO), (0.5, 0.5, 0.5, 1))
            continue
        util = h - y0
        piso_ = util / max(1, round(util / andar))
        for p in partes(forma):
            p = orient(p)
            for anel in [p.exterior] + list(p.interiors):
                pts = list(anel.coords)
                for a, q in zip(pts, pts[1:]):
                    l = math.dist(a, q)
                    if l < 0.15:
                        continue
                    n = ((q[1] - a[1]) / l, -(q[0] - a[0]) / l)
                    prova = [tapada(a[0] + (q[0] - a[0]) * t + n[0] * 0.6, a[1] + (q[1] - a[1]) * t + n[1] * 0.6, y0, h) for t in (0.08, 0.5, 0.92)]
                    if all(prova):
                        continue
                    # Parede curta ou de empena não tem janela.
                    fora = (a[0] + q[0]) / 2 + n[0] * 2.5, (a[1] + q[1]) / 2 + n[1] * 2.5
                    cega = l < 1.7 or (tipo != 'vidro' and h < 60 and not perto_da_rua.contains(Point(fora)) and sorte.random() < 0.45)
                    larga = l / max(1, round(l / vao)) if not cega else 0.0
                    vista.parede(tipo, a, q, y0, h, cor, (larga, piso_), 0.0, 0.0)
                    if tipo != 'vidro' and h < 75 and v['y'] < TERREO and l > 3 and MUNDO.buffer(60).contains(Point(a)) and perto_da_rua.contains(Point(fora)):
                        # Cornija: o remate saliente no alto, marca dos prédios antigos de Nova York.
                        s_ = (0.55 if tipo == 'fachada_tijolo' else 0.4)
                        d = ((q[0] - a[0]) / l, (q[1] - a[1]) / l)
                        o = [(a[0] + n[0] * s_, a[1] + n[1] * s_), (q[0] + n[0] * s_, q[1] + n[1] * s_)]
                        tom = tuple(v_ * 0.62 for v_ in cor[:3]) + (1,) if sorte.random() < 0.6 else (0.2, 0.26, 0.22, 1)
                        vista.parede('ao_longe', o[0], o[1], h - 0.75, h + 0.15, tom)
                        quina = Polygon([a, q, o[1], o[0]])
                        vista.chao('ao_longe', quina, h + 0.15, tom); vista.chao('ao_longe', quina, h - 0.75, tom, True)
                        vista.parede('ao_longe', a, o[0], h - 0.75, h + 0.15, tom); vista.parede('ao_longe', o[1], q, h - 0.75, h + 0.15, tom)
            tom = sorte.uniform(0.16, 0.34)
            vista.chao('ao_longe', p, h, (tom, tom * 0.97, tom * 0.93, 1))
            if v['y'] > TERREO:
                vista.chao('ao_longe', p, v['y'], (0.2, 0.2, 0.2, 1), True)
            else:
                # O andar de cima avança sobre a calçada: sem o forro, via-se o céu por baixo dele.
                for sobra in partes(p.difference(solido)):
                    if sobra.area > 0.2:
                        vista.chao('ao_longe', sobra, y0, (0.3, 0.29, 0.28, 1), True)
            # Casa de máquinas e caixa-d'água de madeira.
            if p.area > 110 and MUNDO.buffer(90).contains(c) and h == max(w['h'] for w in b['v']):
                m = p.buffer(-3.2)
                if not m.is_empty:
                    q = m.representative_point()
                    vista.bloco('ao_longe', (q.x, h, q.y), (4.2, 3.2, 3.2), 0, tuple(x * 0.7 for x in cor[:3]) + (1,))
                    if tipo != 'vidro' and 14 < h < 130 and sorte.random() < 0.75:
                        x, z = q.x + (3.6 if m.contains(Point(q.x + 3.6, q.y)) else -3.6), q.y
                        madeira = (0.30, 0.22, 0.16, 1)
                        for ex in (-1.1, 1.1):
                            for ez in (-1.1, 1.1):
                                vista.bloco('ao_longe', (x + ex, h, z + ez), (0.16, 3.2, 0.16), 0, (0.14, 0.14, 0.14, 1))
                        r = [(x + math.cos(k * math.tau / 10) * 1.75, z + math.sin(k * math.tau / 10) * 1.75) for k in range(10)]
                        for k in range(10):
                            i, j = r[k], r[(k + 1) % 10]
                            vista.parede('ao_longe', i, j, h + 3.2, h + 6.9, madeira)
                            meio = ((i[0] + j[0]) / 2 - x, (i[1] + j[1]) / 2 - z); t = math.hypot(*meio)
                            vista['ao_longe'].pontos([(i[0], h + 6.9, i[1]), (j[0], h + 6.9, j[1]), (x, h + 8.3, z)],
                                                    (meio[0] / t * 0.6, 0.8, meio[1] / t * 0.6), (1, 0, 0, 1), [(0, 0)] * 3, (0, 0), (0.17, 0.15, 0.13, 1), [0, 1, 2])
                        vista.chao('ao_longe', Polygon(r), h + 3.2, madeira, True)

# --- térreo: lojas fechadas, portas e a frente dos prédios que se visitam

VITRINE, ACO, PORTARIA, CEGA, TAPUME = range(5)
FERRO = (0.09, 0.09, 0.10, 1)
TOLDOS = [(0.30, 0.06, 0.05, 1), (0.05, 0.16, 0.10, 1), (0.06, 0.09, 0.20, 1), (0.28, 0.24, 0.17, 1), (0.10, 0.10, 0.10, 1)]


def letreiro(grupo, a, d, n, s, larga, y, alto, qual, sai=0.16):
    """Caixa rasa com um dos letreiros da folha."""
    i, j = [(a[0] + d[0] * t + n[0] * sai, a[1] + d[1] * t + n[1] * sai) for t in (s, s + larga)]
    u, w = (qual % 4) / 4, 0.75 + (qual // 4) / 32
    e = 0.002
    grupo.parede('anuncios', i, j, y, y + alto, uvs=[(u + e, w + 1 / 32 - e), (u + 0.25 - e, w + 1 / 32 - e), (u + 0.25 - e, w + e), (u + e, w + e)])
    x, z = [(a[0] + d[0] * t, a[1] + d[1] * t) for t in (s, s + larga)]
    grupo.parede('ao_longe', x, i, y, y + alto, FERRO); grupo.parede('ao_longe', j, z, y, y + alto, FERRO)
    grupo.chao('ao_longe', Polygon([x, z, j, i]), y, FERRO, True); grupo.chao('ao_longe', Polygon([x, z, j, i]), y + alto, FERRO)


def ferro(grupo, p, q, y0, y1, grosso=0.05):
    """Barra de ferro chata entre dois pontos do plano, visível dos dois lados."""
    for i, j in ((p, q), (q, p)):
        grupo.parede('ao_longe', i, j, y0, y1, FERRO)


for k, (a, b, l, n, de_rua) in enumerate(paredes):
    d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
    ponto = lambda s, r=0.0: (a[0] + d[0] * s + n[0] * r, a[1] + d[1] * s + n[1] * r)
    meio = ponto(l / 2)
    if not AMPLO.contains(Point(meio)):
        continue
    casa_dono = dono(*ponto(l / 2, -1.5)) or dono(*ponto(l / 2, -0.5)) or baixos[0][0]
    e = estilo(casa_dono, Point(meio))
    # Uma parede reta pode servir a vários prédios: vale o mais alto, senão sobra fresta embaixo dos andares dele.
    donos = [dono(*ponto(l * t, -1.0)) for t in (0.04, 0.25, 0.5, 0.75, 0.96)]
    alto = min(TERREO, max([casa_dono['h'], 2.6] + [o['h'] for o in donos if o]))
    vista = vistas[vista_de(*meio)]
    dentro_do_mapa = MUNDO.contains(Point(meio))
    furos = sorted((i, f, h, nome) for nome, _, _, _, kk, i, f, h in escolhidos if kk == k)
    s = 0.0
    trechos = []
    for i, f, h, nome in furos:
        trechos.append((s, i)); s = f
        vista.parede('pedra_nobre', ponto(i), ponto(f), h, TERREO, e[1], (0, 1), 0, h - TERREO)
        duro(ponto(i), ponto(f), h, 14.0)
    trechos.append((s, l))
    for i, f in trechos:
        if f - i < 0.02:
            continue
        if dentro_do_mapa:
            duro(ponto(i), ponto(f), 0.0, 14.0 if casa_dono['h'] > 8 else casa_dono['h'])
        if not de_rua or f - i < 2.2:
            vista.parede(e[0] if e[0] != 'vidro' else 'pedra_nobre', ponto(i), ponto(f), 0.0, alto, e[1], (0, 1), 0, -alto)
            continue
        vaos = max(1, round((f - i) / 5.2)); larga = (f - i) / vaos
        for v in range(vaos):
            s = i + v * larga
            sem = sorte.random()
            tipo = PORTARIA if larga > 3 and sem < 0.13 else ACO if sem < 0.52 else VITRINE if sem < 0.80 else TAPUME if sem < 0.88 else CEGA
            if casa_dono['c'] in SEM_LOJA:
                tipo = PORTARIA if v == vaos // 2 else CEGA
            # Onde há porta de verdade, não se pinta outra que não abre.
            if tipo == PORTARIA and dentro_do_mapa:
                tipo = CEGA if id(casa_dono) in com_porta else TAPUME
            if e[0] == 'vidro' and tipo in (ACO, TAPUME, CEGA):
                tipo = VITRINE
            seme = round(sorte.random(), 3)
            vista.parede('terreo', ponto(s), ponto(s + larga), 0.0, alto, e[1][:3] + (seme,), (tipo, larga), 0, 0)
            if not dentro_do_mapa or alto < TERREO:
                continue
            g = detalhes[casa_de(*ponto(s + larga / 2, 0.5))]
            if tipo in (VITRINE, ACO) and sorte.random() < 0.7:
                letreiro(g, a, d, n, s + 0.35, larga - 0.7, 3.25, 0.62, sorte.randrange(32))
                if sorte.random() < 0.45 and larga > 3:
                    cor = TOLDOS[int(seme * 5) % 5]
                    p0, p1, p2, p3 = ponto(s + 0.4, 0.1), ponto(s + larga - 0.4, 0.1), ponto(s + larga - 0.4, 1.35), ponto(s + 0.4, 1.35)
                    for lado in (1, -1):
                        g['ao_longe'].pontos([(p0[0], 3.2, p0[1]), (p1[0], 3.2, p1[1]), (p2[0], 2.55, p2[1]), (p3[0], 2.55, p3[1])],
                                         (n[0] * 0.46 * lado, 0.89 * lado, n[1] * 0.46 * lado), (d[0], 0, d[1], 1), [(0, 0)] * 4, (0, 0),
                                         cor if lado > 0 else tuple(c * 0.5 for c in cor[:3]) + (1,), [0, 1, 2, 0, 2, 3])
                    g.parede('ao_longe', p3, p2, 2.3, 2.56, cor)
            if tipo == PORTARIA:
                p, q = ponto(s + 0.5, 0.0), ponto(s + larga - 0.5, 0.0)
                pf, qf = ponto(s + 0.5, 1.5), ponto(s + larga - 0.5, 1.5)
                cor = TOLDOS[int(seme * 5) % 5]
                marquise = Polygon([p, q, qf, pf])
                g.chao('ao_longe', marquise, 3.05, (0.2, 0.2, 0.2, 1), True); g.chao('ao_longe', marquise, 3.35, cor)
                g.parede('ao_longe', pf, qf, 3.05, 3.35, cor); g.parede('ao_longe', p, pf, 3.05, 3.35, cor); g.parede('ao_longe', qf, q, 3.05, 3.35, cor)
        # Friso entre o térreo e o resto.
        if dentro_do_mapa and alto == TERREO:
            tom = tuple(c * 0.75 for c in e[1][:3]) + (1,)
            passo = 16
            for t in np.arange(i, f, passo):
                u = min(f, t + passo); g = detalhes[casa_de(*ponto((t + u) / 2, 0.5))]
                g.parede('ao_longe', ponto(t, 0.22), ponto(u, 0.22), 4.15, 4.45, tom)
                g.chao('ao_longe', Polygon([ponto(t), ponto(u), ponto(u, 0.22), ponto(t, 0.22)]), 4.45, tom)
                g.chao('ao_longe', Polygon([ponto(t), ponto(u), ponto(u, 0.22), ponto(t, 0.22)]), 4.15, tom, True)
        # Escada de incêndio.
        h = casa_dono['h']
        if dentro_do_mapa and e[0] == 'fachada_tijolo' and 11 < h < 30 and f - i > 5 and len(casa_dono['v']) == 1:
            fachada = min(f - i, 60)
            for u in np.arange(i + 4.2, i + fachada - 3.2, 15.0):
                g = detalhes[casa_de(*ponto(u, 0.5))]
                y, lado = TERREO + 0.35, 1
                while y < h - 2.6:
                    p, q, pf, qf = ponto(u - 2.4), ponto(u + 2.4), ponto(u - 2.4, 1.0), ponto(u + 2.4, 1.0)
                    laje = Polygon([p, q, qf, pf])
                    g.chao('ao_longe', laje, y, FERRO); g.chao('ao_longe', laje, y, FERRO, True)
                    g.parede('ao_longe', pf, qf, y - 0.1, y + 0.02, FERRO); 
                    for i_, j_ in ((p, pf), (pf, qf), (qf, q)):
                        ferro(g, i_, j_, y + 0.86, y + 0.92); ferro(g, i_, j_, y + 0.46, y + 0.49)
                    for t in np.arange(-2.4, 2.41, 0.6):
                        ferro(g, ponto(u + t - 0.015, 1.0), ponto(u + t + 0.015, 1.0), y, y + 0.9)
                    # Lance inclinado até o andar de cima.
                    if y + 3.2 < h - 2.6:
                        for r in (0.35, 0.85):
                            i_, j_ = ponto(u - 1.5 * lado, r), ponto(u + 1.3 * lado, r)
                            for normal in (1, -1):
                                g['ao_longe'].pontos([(i_[0], y, i_[1]), (j_[0], y + 3.2, j_[1]), (j_[0], y + 3.34, j_[1]), (i_[0], y + 0.14, i_[1])],
                                                 (n[0] * normal, 0, n[1] * normal), (d[0], 0, d[1], 1), [(0, 0)] * 4, (0, 0), FERRO, [0, 1, 2, 0, 2, 3])
                        for t in np.arange(0.06, 1, 0.09):
                            m = u - 1.5 * lado + 2.8 * lado * t
                            g.chao('ao_longe', Polygon([ponto(m - 0.1, 0.35), ponto(m + 0.1, 0.35), ponto(m + 0.1, 0.85), ponto(m - 0.1, 0.85)]), y + 3.2 * t, FERRO)
                            g.chao('ao_longe', Polygon([ponto(m - 0.1, 0.35), ponto(m + 0.1, 0.35), ponto(m + 0.1, 0.85), ponto(m - 0.1, 0.85)]), y + 3.2 * t, FERRO, True)
                    y += 3.2; lado = -lado

# --- os painéis da Times Square: anúncios inventados, nenhum de verdade
telas = 0
ultimos = []
regiao = prep(box(-120, -175, 125, 250))
torre = Point(22, 216)
for b, g in predios:
    if not regiao.intersects(g) or g.distance(Point(0, 40)) > 260:
        continue
    alvo = g.distance(torre) < 6 and b['h'] > 60
    for v in b['v']:
        for p in partes(poli(v['p'])):
            p = orient(p); c = list(p.exterior.coords)
            for a, q in zip(c, c[1:]):
                l = math.dist(a, q)
                if l < 6:
                    continue
                n = ((q[1] - a[1]) / l, -(q[0] - a[0]) / l)
                d = ((q[0] - a[0]) / l, (q[1] - a[1]) / l)
                m = ((a[0] + q[0]) / 2, (a[1] + q[1]) / 2)
                fora = Point(m[0] + n[0] * 7, m[1] + n[1] * 7)
                if not regiao.contains(fora) or not pracas_p.contains(fora) and not (rua_p.contains(fora) and abs(m[0]) < 32):
                    continue
                if tapada(m[0] + n[0] * 0.6, m[1] + n[1] * 0.6, v['y'], min(v['h'], 14)):
                    continue
                y, fim = max(v['y'], 5.2), min(v['h'] - 1, 92 if alvo else sorte.choice([18, 26, 34, 40]))
                while y + 5 < fim:
                    alto = min(fim - y, sorte.uniform(6, 13))
                    s = 0.6
                    while s + 5 < l:
                        larga = min(l - s - 0.6, alto * sorte.uniform(0.8, 1.7))
                        if larga < 4:
                            break
                        if sorte.random() < 0.86:
                            i, j = [(a[0] + d[0] * t + n[0] * 0.45, a[1] + d[1] * t + n[1] * 0.45) for t in (s, s + larga)]
                            qual = sorte.choice([k for k in range(12) if k not in ultimos]); ultimos = (ultimos + [qual])[-4:]; u, w = (qual % 4) / 4, (qual // 4) / 4
                            # Recorta a arte na proporção do painel, sem esticar.
                            fx, fy = min(1, larga / alto), min(1, alto / larga)
                            u0, u1 = u + 0.125 - fx * 0.124, u + 0.125 + fx * 0.124
                            w0, w1 = w + 0.125 - fy * 0.124, w + 0.125 + fy * 0.124
                            vi = vistas[vista_de(*m)]
                            vi.parede('anuncios_acesos' if sorte.random() < 0.22 else 'anuncios', i, j, y, y + alto, uvs=[(u0, w1), (u1, w1), (u1, w0), (u0, w0)])
                            x, z = [(a[0] + d[0] * t, a[1] + d[1] * t) for t in (s, s + larga)]
                            vi.parede('ao_longe', x, i, y, y + alto, FERRO); vi.parede('ao_longe', j, z, y, y + alto, FERRO)
                            vi.chao('ao_longe', Polygon([x, z, j, i]), y, FERRO, True); vi.chao('ao_longe', Polygon([x, z, j, i]), y + alto, FERRO)
                            telas += 1
                        s += larga + 0.5
                    y += alto + 0.5
print('painéis', telas)

# ------------------------------------------------------------------ chão de cada quadra

faixas = []
sinais = []   # x, z, giro, avenida, rua
for x, z, a, t, i in cruz:
    la, lt = larg[a], larg[t]
    da = ruas[a].project(Point(x, z)); p, q = ruas[a].interpolate(da - 3), ruas[a].interpolate(da + 3)
    ea = np.array([q.x - p.x, q.y - p.y]); ea /= np.hypot(*ea)
    if ea[1] < 0:
        ea = -ea
    et = np.array([1.0, 0.0]); c = np.array([x, z])
    fechada = pracas_p.contains(Point(x + ea[0] * 14, z + ea[1] * 14)) and pracas_p.contains(Point(x - ea[0] * 14, z - ea[1] * 14))
    for eixo, lado, meia, outra in ((ea, et, la / 2, lt / 2), (et, np.array([0.0, 1.0]), lt / 2, la / 2)):
        for sentido in (1, -1):
            base = c + eixo * sentido * (outra + 1.6)
            u = -meia + 0.5
            while u < meia - 0.3:
                o = base + lado * u
                cantos = [o, o + lado * 0.45, o + lado * 0.45 + eixo * sentido * 3, o + eixo * sentido * 3]
                faixas.append(Polygon([tuple(k) for k in cantos])); u += 1.05
            o = base + eixo * sentido * 4.1
            faixas.append(Polygon([tuple(o - lado * (meia - 0.4)), tuple(o + lado * (meia - 0.4)), tuple(o + lado * (meia - 0.4) + eixo * sentido * 0.4), tuple(o - lado * (meia - 0.4) + eixo * sentido * 0.4)]))
    # Semáforo no canto sudeste e placa no noroeste.
    for sx, sz in ((1, 1), (-1, -1)):
        for r in (0.9, 1.5, 2.2, 3.0):
            k = Point(x + sx * (la / 2 + r) + ea[0] * sz * lt / 2, z + sz * (lt / 2 + r))
            if calcada_toda.contains(k.buffer(0.3)):
                sinais.append((k.x, k.y, 0.0 if sx > 0 else math.pi, a, t)); break
for n in avenidas + ['West 42nd Street']:
    l_ = larg[n]; pistas = max(2, round(l_ / 3.3))
    for f in range(1, pistas):
        desvio = -l_ / 2 + f * l_ / pistas
        eixo = ruas[n].offset_curve(desvio)
        for s in np.arange(0, eixo.length, 9.0):
            p, q = eixo.interpolate(s), eixo.interpolate(s + 3)
            if min(math.dist((p.x, p.y), nos[i]) for i in no_em[n]) < 17:
                continue
            faixas.append(LineString([p, q]).buffer(0.07, cap_style='flat'))
faixas = unary_union(faixas).intersection(rua)
calcada, pracas = calcada.difference(faixa_fio), pracas.difference(faixa_fio)
# Laje de pedra só nos parques; as praças de Nova York são de cimento.
alamedas = pracas.intersection(parque.buffer(6)); largos = pracas.difference(alamedas)
_arvores = {}


def recorta(g, q):
    """g dentro do quadrado q, olhando só os pedaços que o tocam."""
    arvore = _arvores.setdefault(id(g), (g, STRtree(partes(g))))[1]
    return unary_union([arvore.geometries[i].intersection(q) for i in arvore.query(q)])



for cx in range(-3, COLUNAS + 3):
    for cz in range(-3, LINHAS + 3):
        quadro = box(X0 + cx * LADO, Z0 + cz * LADO, X0 + (cx + 1) * LADO, Z0 + (cz + 1) * LADO)
        if not AMPLO.intersects(quadro):
            continue
        no_mapa = 0 <= cx < COLUNAS and 0 <= cz < LINHAS
        # De longe, o chão da cidade inteira; de perto, o detalhado, um pouco mais alto.
        for g, desce in [(vistas[vista_de(quadro.centroid.x, quadro.centroid.y)], 0.09 if no_mapa else 0)] + ([(chaos[(cx, cz)], 0)] if no_mapa else []):
            g.chao('asfalto', recorta(rua, quadro), -desce)
            g.chao('calcada', recorta(calcada, quadro), DEGRAU - desce)
            g.chao('concreto', recorta(patio, quadro), DEGRAU - desce)
            g.chao('calcada', recorta(largos, quadro), DEGRAU - desce)
            g.chao('pedra', recorta(alamedas, quadro), DEGRAU - desce)
            g.chao('grama_rala', recorta(verdes, quadro), DEGRAU + 0.02 - desce)
        if not no_mapa:
            continue
        g = chaos[(cx, cz)]
        g.chao('faixa', recorta(faixas, quadro), 0.012)
        g.chao('concreto', recorta(faixa_fio, quadro), DEGRAU + 0.01)
        fio = clip_by_rect(meio_fio, *quadro.bounds)
        for linha in getattr(fio, 'geoms', [fio]):
            if linha.geom_type != 'LineString':
                continue
            c = list(linha.coords)
            for a, b in zip(c, c[1:]):
                l = math.dist(a, b)
                if l < 0.01:
                    continue
                m = ((a[0] + b[0]) / 2 + (b[1] - a[1]) / l * 0.1, (a[1] + b[1]) / 2 - (b[0] - a[0]) / l * 0.1)
                g.parede('concreto', *((a, b) if rua_p.contains(Point(m)) else (b, a)), 0.0, DEGRAU + 0.01)

# ------------------------------------------------------------------ o que há em cada quadra

quadras = {(x, z): {'zona': '', 'predios': [], 'enfeites': defaultdict(list), 'veiculos': [], 'arvores': [], 'moitas': [], 'zumbis': [], 'placas': [], 'muros': []}
           for x in range(COLUNAS) for z in range(LINHAS)}
R = random.Random(2026)
ocupados = defaultdict(list)   # em quadrados de 8 m


def ocupar(x, z, raio):
    ocupados[(int(x // 8), int(z // 8))].append((x, z, raio))


def cabe_so(x, z, raio):
    cx, cz = int(x // 8), int(z // 8)
    return not any(math.dist((x, z), (a, b)) < raio + r for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b, r in ocupados.get((cx + i, cz + j), ()))


def cabe(x, z, raio):
    if not cabe_so(x, z, raio):
        return False
    ocupar(x, z, raio); return True


# Nada na frente das portas.
for nome, x, z, giro, k, i, f, h in escolhidos:
    quadras[casa_de(x, z)]['predios'].append([nome, round(x, 3), round(z, 3), round(giro, 5)])
    n = paredes[k][3]; fundo = {'hospital': 3}.get(nome) or INTERIORES[nome][1]
    for t in np.arange(-(f - i) / 2 + 1, (f - i) / 2, 2.4):
        ocupar(x + n[0] * (fundo / 2 + 1.2) + n[1] * t, z + n[1] * (fundo / 2 + 1.2) - n[0] * t, 1.4)
quadras[casa_de(*POSTO)]['predios'].append(['posto', POSTO[0], POSTO[1], 0.0])
for dx in range(-8, 9, 4):
    for dz in range(-10, 13, 4):
        ocupar(POSTO[0] + dx, POSTO[1] + dz, 3)
quadras[casa_de(*ESCADARIA)]['predios'].append(['escadaria', ESCADARIA[0], ESCADARIA[1], 0.0])
for dz in range(-8, 9, 3):
    for dx in (-5, 0, 5):
        ocupar(ESCADARIA[0] + dx, ESCADARIA[1] + dz, 3)


def enfeite(nome, x, z, giro, raio=0.7, forcar=False):
    if not MIOLO.contains(Point(x, z)) or solido_p.contains(Point(x, z).buffer(min(raio, 0.35))) or not (cabe(x, z, raio) or forcar):
        return False
    quadras[casa_de(x, z)]['enfeites'][nome].append([round(x, 2), 0.0 if rua_p.contains(Point(x, z)) else DEGRAU, round(z, 2), round(giro, 3)])
    return True


for x, z, giro, a, t in sinais:
    if enfeite('semaforo', x, z, giro, 0.5):
        curto = t.replace('West ', 'W ').replace('nd Street', ' St').replace('th Street', ' St').replace('st Street', ' St').replace('rd Street', ' St')
        quadras[casa_de(x, z)]['placas'].append([round(x, 2), round(z, 2), round(giro, 3), a.replace('Avenue', 'Av'), curto])
metros = [p for p in D['pontos'] if p[0] == 'subway_station']
for x, z, giro, l in sorted(D['escadas'], key=lambda e: -e[3]):
    if l > 3.5 and any(math.dist((x, z), p[1:3]) < 60 for p in metros) and calcada_toda.contains(Point(x, z).buffer(1.6)):
        enfeite('metro', x, z, round(giro / (math.pi / 2)) * math.pi / 2, 2.6)
alvo = calcada.buffer(-1.1)
MODELOS = {'fire_hydrant': 'hidrante', 'bench': 'banco', 'post_box': 'correio', 'waste_basket': 'cesto', 'bus_stop': 'ponto_onibus'}
for c, x, z, _ in D['pontos']:
    if c in MODELOS and MUNDO.contains(Point(x, z)):
        # Encosta na calçada quem ficou no asfalto ou dentro de parede.
        p = Point(x, z)
        if not calcada_toda.contains(p.buffer(0.4)):
            q = alvo.boundary.interpolate(alvo.boundary.project(p)); x, z = q.x, q.y
        q = rua.boundary.interpolate(rua.boundary.project(Point(x, z)))
        giro = math.atan2(q.x - x, q.y - z)
        enfeite(MODELOS[c], x, z, round(giro / (math.pi / 2)) * math.pi / 2, 1.6 if c == 'bus_stop' else 0.6)
# Postes dos dois lados, alternados; árvores e lixo entre eles.
beira = rua.buffer(1.0).boundary
for linha in getattr(beira, 'geoms', [beira]):
    for k, s in enumerate(np.arange(4, linha.length, 7.0)):
        p = linha.interpolate(s)
        if not MUNDO.contains(p) or min(math.dist((p.x, p.y), c[:2]) for c in cruz) < 15 or not calcada_toda.contains(p.buffer(0.35)):
            continue
        q = rua.boundary.interpolate(rua.boundary.project(p)); giro = math.atan2(q.x - p.x, q.y - p.y)
        sem = R.random()
        if k % 5 == 0:
            enfeite('poste_rua', p.x, p.y, giro, 0.6)
        elif k % 5 in (2, 3) and sem < (0.5 if p.x < -285 else 0.22) and not pracas_p.contains(p):
            if cabe(p.x, p.y, 1.2):
                quadras[casa_de(p.x, p.y)]['arvores'].append([round(p.x, 2), round(R.uniform(0.5, 0.72), 2), round(p.y, 2)])
        elif sem < 0.42:
            enfeite(R.choice(['sacos_lixo', 'sacos_lixo', 'papelao', 'cesto', 'jornais', 'lixeira', 'hidrante']), p.x, p.y, giro + R.uniform(-0.2, 0.2), 0.9)
for c, x, z, _ in D['pontos']:
    if c == 'tree' and not rua_p.contains(Point(x, z)) and not solido_p.contains(Point(x, z).buffer(0.4)) and cabe(x, z, 1.3):
        quadras[casa_de(x, z)]['arvores'].append([round(x, 2), round(R.uniform(0.62, 0.9), 2), round(z, 2)])
for p in partes(verdes):
    miolo = prep(p.buffer(-0.5))
    for _ in range(min(120, int(p.area / 26))):
        x, z = R.uniform(p.bounds[0], p.bounds[2]), R.uniform(p.bounds[1], p.bounds[3])
        if miolo.contains(Point(x, z)) and MUNDO.contains(Point(x, z)) and not (gramado.contains(Point(x, z)) and R.random() < 0.8):
            quadras[casa_de(x, z)]['moitas'].append([round(x, 2), round(R.uniform(1.0, 1.9), 2), round(z, 2)])
for _ in range(9):
    enfeite('mesa_de_praca', R.uniform(290, 420), R.choice([275, 285, 388, 396]) + R.uniform(-3, 3), R.random() * 6, 1.2)
# Barreiras fecham as ruas no fim do mapa e a Times Square.
for n, linha in ruas.items():
    for p in (linha.intersection(MUNDO.buffer(-22, join_style='mitre')).boundary.geoms if n in avenidas + travessas and linha.intersects(MUNDO) else []):
        meia = larg[n] / 2; em_x = n in travessas
        for u in np.arange(-meia + 1, meia, 2.1):
            enfeite('barreira', p.x + (0 if em_x else u), p.y + (u if em_x else 0), math.pi / 2 if em_x else 0, 0.9, True)
for z in (-160, -60, 60, 150, 232):
    for u in range(4):
        x = R.uniform(-40, 40)
        if pracas_p.contains(Point(x, z)):
            enfeite('barreira', x, z + R.uniform(-3, 3), R.uniform(-0.4, 0.4), 1.2)
# O terreno da antiga rodoviária virou acampamento militar abandonado.
for _ in range(40):
    x, z = R.uniform(-535, -285), R.uniform(342, 402)
    if livre_p.contains(Point(x, z).buffer(2)):
        enfeite(R.choice(['caixote_militar', 'caixote_militar', 'barreira', 'pneu', 'botijao', 'papelao']), x, z, R.random() * 6, 1.5)

CARROS = ['carro_enferrujado', 'carro_popular', 'seda', 'carro_enferrujado', 'picape_velha', 'taxi', 'taxi', 'taxi']


def carro(modelo, x, z, giro, raio=2.6):
    if not MIOLO.contains(Point(x, z)) or solido_p.contains(Point(x, z).buffer(2.4)):
        return False
    if not all(cabe_so(x + math.sin(giro) * t, z + math.cos(giro) * t, 1.35) for t in (-1.6, 0, 1.6)):
        return False
    for t in (-1.6, 0, 1.6):
        ocupar(x + math.sin(giro) * t, z + math.cos(giro) * t, 1.35)
    alarme = R.random() < 0.3 and modelo not in ('carro_enferrujado',) and not modelo.startswith('moto')
    quadras[casa_de(x, z)]['veiculos'].append([modelo, round(x, 2), 0.0 if rua_p.contains(Point(x, z)) else DEGRAU, round(z, 2), round(giro, 3), alarme, 3 if alarme and R.random() < 0.3 else 0])
    return True


for i, j in arestas:
    a, b = nos[i], nos[j]; l = math.dist(a, b)
    if l < 30:
        continue
    d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l); avenida = abs(d[1]) > abs(d[0])
    n = next((k for k in no_em if i in no_em[k] and j in no_em[k]), None); meia = larg.get(n, 10.4) / 2
    for _ in range(max(1, round(l / (15 if avenida else 24)))):
        s = R.uniform(16, l - 16)
        solto = avenida or R.random() < 0.2
        lado = R.uniform(-meia + 1.6, meia - 1.6) if solto else R.choice([-1, 1]) * (meia - 1.25)
        torto = R.gauss(0, 0.35) if solto else R.gauss(0, 0.03)
        x, z = a[0] + d[0] * s - d[1] * lado, a[1] + d[1] * s + d[0] * lado
        if not rua_p.contains(Point(x, z)):
            continue
        modelo = R.choice(CARROS) if R.random() > 0.08 else 'moto_popular'
        carro(modelo, x, z, math.atan2(d[0], d[1]) + torto + (math.pi if R.random() < 0.3 else 0))
for x, z, m, g in ((-28, 40, 'ambulancia', 0.5), (18, -60, 'viatura', 2.4), (HOSPITAL[0] - 8, -392.5, 'ambulancia', 1.5), (-420, 372, 'viatura', 0.8), (300, 262, 'moto_policia', 1.0)):
    if True:
        carro(m, x, z, g)

# Zonas: a letra diz o nome do lugar e quantos mortos há.
especiais = {'hospital': 'l', 'posto': 'g', 'delegacia': 'p', 'mercado': 'm', 'oficina': 'o', 'escola': 's'}
times_sq = box(-60, -175, 75, 250)
for (cx, cz), q in quadras.items():
    x, z = X0 + (cx + 0.5) * LADO, Z0 + (cz + 0.5) * LADO
    q['zona'] = ('t' if times_sq.contains(Point(x, z)) else 'b' if bryant.contains(Point(x, z)) else 'h' if x < -285 else
                 'r' if x > 285 and z < -140 else 'd' if x < 285 and z < 262 else 'n')
lugares = [[especiais[p[0]], p[1], p[2]] for q in quadras.values() for p in q['predios'] if p[0] in especiais]
DENSO = {'t': 8.0, 'b': 5.0, 'h': 2.4, 'r': 3.2, 'd': 3.6, 'n': 3.0}
andavel = unary_union([rua, calcada, pracas, verdes]).intersection(MUNDO.buffer(-10)).buffer(-0.7)
andavel_p = prep(andavel)
for (cx, cz), q in quadras.items():
    conta = DENSO[q['zona']] + (4 if any(casa_de(x, z) == (cx, cz) for t, x, z in lugares if t in 'lp') else 0)
    faltam = int(conta) + (R.random() < conta % 1)
    for _ in range(faltam * 6):
        if not faltam:
            break
        x, z = X0 + (cx + R.random()) * LADO, Z0 + (cz + R.random()) * LADO
        if andavel_p.contains(Point(x, z)) and cabe_so(x, z, 0.5):
            q['zumbis'].append([round(x, 2), 0.0 if rua_p.contains(Point(x, z)) else DEGRAU, round(z, 2)]); faltam -= 1

# ------------------------------------------------------------------ mapa de pisos (1 m) e desenho do mapa

def pintar(imagem, g, valor, escala=1.0):
    lapis = ImageDraw.Draw(imagem)
    for p in partes(g.intersection(MUNDO)):
        t = lambda c: [((x - X0) * escala, (z - Z0) * escala) for x, z in c]
        if p.interiors:
            mascara = Image.new('L', imagem.size, 0); m = ImageDraw.Draw(mascara)
            m.polygon(t(p.exterior.coords), fill=255)
            for i in p.interiors:
                m.polygon(t(i.coords), fill=0)
            imagem.paste(valor, mask=mascara)
        else:
            lapis.polygon(t(p.exterior.coords), fill=valor)


# 0 parede, 1 rua, 2 calçada, 3 grama, 4 dentro de prédio
pisos = Image.new('L', (X1 - X0, Z1 - Z0), 0)
pintar(pisos, livre, 2); pintar(pisos, rua, 1); pintar(pisos, verdes, 3)
for l_ in lotes:
    pintar(pisos, l_, 4)
mapa = Image.new('RGB', (1280, 1024), (52, 50, 46))
pintar(mapa, livre, (66, 63, 57)); pintar(mapa, rua, (30, 31, 33)); pintar(mapa, pracas, (112, 96, 74)); pintar(mapa, verdes, (62, 84, 48))
CORES = {'fachada_tijolo': (134, 100, 80), 'pedra_nobre': (142, 129, 108), 'vidro': (92, 104, 112)}
for b, g in predios:
    pintar(mapa, g, CORES[estilo(b, g)[0]])
for l_, e in zip(lotes, escolhidos):
    pintar(mapa, l_, (206, 170, 98))
risco = ImageDraw.Draw(mapa)
fonte = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 11)
for n in travessas:
    c = ruas[n].intersection(MUNDO)
    if c.is_empty or c.length < 200:
        continue
    y = ruas[n].interpolate(ruas[n].project(Point(-420, c.centroid.y))).y
    for x in (-420, 130, 440):
        if not rua_p.contains(Point(x, ruas[n].interpolate(ruas[n].project(Point(x, y))).y)):
            continue
        risco.text((x - X0, y - Z0), n.replace('West ', 'W ').replace(' Street', ' St'), fill=(222, 216, 200), font=fonte, anchor='mm')
for n in avenidas:
    for z in (-430, -40, 370):
        p = min((ruas[n].interpolate(s) for s in np.arange(0, ruas[n].length, 4)), key=lambda p: abs(p.y - z))
        if not MUNDO.contains(p):
            continue
        t = Image.new('RGBA', (110, 16)); ImageDraw.Draw(t).text((55, 8), n, fill=(240, 228, 190, 255), font=fonte, anchor='mm')
        inclina = 90 if n != 'Broadway' else 98 
        t = t.rotate(inclina, expand=True, resample=Image.BICUBIC)
        mapa.paste(t, (int(p.x - X0 - t.width / 2), int(p.y - Z0 - t.height / 2)), t)
mapa.save('interface/icones/manhattan.png', optimize=True)

# ------------------------------------------------------------------ gravação

dados = bytearray(); indice = {'vistas': {}, 'chaos': {}, 'detalhes': {}, 'duros': {}, 'navegar': {}}


def guardar(v, tipo='<f4'):
    onde = len(dados); dados.extend(np.asarray(v, dtype=tipo).tobytes()); return [onde, len(dados) - onde]


conta = defaultdict(int)
for tema, grupos in (('vistas', vistas), ('chaos', chaos), ('detalhes', detalhes)):
    for casa, grupo in grupos.items():
        ox, oz = (X0 + casa[0] * LADO, Z0 + casa[1] * LADO) if tema != 'vistas' else (0, 0)
        lista = []
        for tinta, m in grupo.items():
            if m.i:
                p = np.array(m.p) - (ox, 0, oz); conta[tema + ' ' + tinta] += len(m.i) // 3
                s = {'m': tinta, 'p': guardar(p), 'n': guardar(m.n), 'uv': guardar(m.uv), 'i': guardar(m.i, '<i4')}
                if tinta in ('fachada_tijolo', 'pedra_nobre', 'vidro', 'terreo'):
                    s['uv2'] = guardar(m.uv2)
                if tinta in ('fachada_tijolo', 'pedra_nobre', 'vidro', 'terreo', 'ao_longe'):
                    s['c'] = guardar(m.cor)
                if tema == 'chaos':
                    s['t'] = guardar(m.t)
                lista.append(s)
        indice[tema]['%d_%d' % casa] = lista
for casa, q in quadras.items():
    ox, oz = X0 + casa[0] * LADO, Z0 + casa[1] * LADO
    folga = box(ox, oz, ox + LADO, oz + LADO)
    m = Grupo(); m.chao('x', recorta(livre, folga), DEGRAU)
    solo = [(np.array(m['x'].p[i]) - (ox, 0, oz)).tolist() for i in m['x'].i]
    parede = [(p[0] - ox, p[1], p[2] - oz) for p in duros[casa]]
    indice['duros']['%d_%d' % casa] = [guardar(solo or np.zeros((0, 3))), guardar(parede or np.zeros((0, 3)))]
    # Para os caminhos: todo o chão, com uma faixa a mais em volta e os lotes visitáveis.
    m = Grupo(); perto = folga.buffer(2, join_style='mitre')
    chao_todo = unary_union([recorta(livre, perto), recorta(rua, perto)] + [l_.intersection(perto) for l_ in lotes if l_.intersects(perto)])
    m.chao('x', chao_todo, DEGRAU)
    vizinhos = [(p[0] - ox, p[1], p[2] - oz) for x in (-1, 0, 1) for z in (-1, 0, 1) for p in duros.get((casa[0] + x, casa[1] + z), [])]
    vizinhos = [v for k in range(0, len(vizinhos), 3) for v in vizinhos[k:k + 3]
                if -20 < min(p[0] for p in vizinhos[k:k + 3]) < 84 and -20 < min(p[2] for p in vizinhos[k:k + 3]) < 84]
    indice['navegar']['%d_%d' % casa] = [guardar([(np.array(m['x'].p[i]) - (ox, 0, oz)).tolist() for i in m['x'].i] or np.zeros((0, 3))), guardar(vizinhos or np.zeros((0, 3)))]
    q['enfeites'] = dict(q['enfeites'])
indice['pisos'] = guardar(np.array(pisos), 'u1')
indice.update(credito=D['credito'], quadras={'%d_%d' % k: v for k, v in quadras.items()}, lugares=lugares, nos=[[round(x, 2), round(z, 2)] for x, z in nos], arestas=arestas,
              ruas=[[n.replace('West ', 'W '), [[round(x, 1), round(z, 1)] for x, z in ruas[n].intersection(AMPLO).coords]] for n in avenidas + travessas if ruas[n].intersects(MUNDO) and ruas[n].intersection(AMPLO).geom_type == 'LineString'])
(FORA / 'moldes.bin').write_bytes(dados); (FORA / 'moldes.json').write_text(json.dumps(indice, separators=(',', ':')))
print(dict(conta)); print(len(dados) // 2**20, 'MB;', len(nos), 'cruzamentos;', len(arestas), 'trechos;', len(sinais), 'semáforos;',
      sum(len(q['veiculos']) for q in quadras.values()), 'veículos;', sum(len(q['zumbis']) for q in quadras.values()), 'mortos na rua;',
      sum(len(q['arvores']) for q in quadras.values()), 'árvores;', {n: sum(len(q['enfeites'].get(n, [])) for q in quadras.values()) for n in sorted({n for q in quadras.values() for n in q['enfeites']})})
print('ruas com solo falho:', [n for n in ruas if ruas[n].intersection(AMPLO).geom_type != 'LineString'][:9])
