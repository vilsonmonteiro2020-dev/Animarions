#!/usr/bin/env python3
"""Costura as peças do traje em cima do próprio corpo do protagonista, com o mesmo esqueleto.

Cada peça é um pedaço da roupa ou da pele, afastado do corpo e com bainha, ou um tubo em volta do membro.
Por isso ela dobra junto com o braço e serve igual na primeira pessoa. O nome da superfície diz o material.

Uso, na pasta do jogo (precisa de numpy, Pillow e node):
    python3 ferramentas/gerar_traje.py PASTA_DOS_TECIDOS PASTA_DO_MESHOPTIMIZER
"""
from modelagem import *
from pulso_macio import juntar, separar

PASTA = RAIZ / "traje" / "modelos"
bruto = (RAIZ / "jogador/personagem/personagem.glb").read_bytes()
tam = struct.unpack("<I", bruto[12:16])[0]
G = json.loads(bruto[20:20 + tam]); B = bruto[28 + tam:]


def ler(i):
    a = G["accessors"][i]; v = G["bufferViews"][a["bufferView"]]
    c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    t = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    return np.frombuffer(B, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)


JUNTAS = G["skins"][0]["joints"]
OSSOS = [G["nodes"][k]["name"] for k in JUNTAS]
IB = ler(G["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4)
lugar = {n: -IB[i][3, :3].astype(float) for i, n in enumerate(OSSOS)}
NJ = len(OSSOS)


def corpo(nome):
    """Malha do personagem: posições, normais, triângulos e o peso de cada osso em colunas."""
    m = next(m for m in G["meshes"] if m["name"] == nome)["primitives"][0]; a = m["attributes"]
    p, n = ler(a["POSITION"]).astype(float), ler(a["NORMAL"]).astype(float)
    j, w = ler(a["JOINTS_0"]).astype(int), ler(a["WEIGHTS_0"]).astype(float)
    if ler(a["WEIGHTS_0"]).dtype != np.float32: w = w / w.sum(1, keepdims=True)
    W = np.zeros((len(p), NJ)); np.add.at(W, (np.arange(len(p))[:, None], j), w); juntar(W, OSSOS)
    t = ler(m["indices"]).reshape(-1, 3).astype(int)
    # Solda o que só estava separado pela costura da pintura.
    _, um, novo = np.unique(p.round(5), axis=0, return_index=True, return_inverse=True)
    novo = novo.reshape(-1); N = np.zeros((len(um), 3)); np.add.at(N, novo, n)
    t = novo[t]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    return p[um], N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), W[um], t


def recortar(m, f):
    """Fica com a parte em que f >= 0, cortando os triângulos na linha exata."""
    p, n, W, t = m; f = np.asarray(f, float)
    dentro = f >= 0; k = dentro[t].sum(1); saida = [t[k == 3]]
    P, N, Q, meio = [p], [n], [W], {}
    total = len(p)

    def entre(a, b):
        nonlocal total
        c = (a, b) if a < b else (b, a)
        if c not in meio:
            s = f[c[0]] / (f[c[0]] - f[c[1]])
            P.append((p[c[0]] + (p[c[1]] - p[c[0]]) * s)[None]); v = n[c[0]] + (n[c[1]] - n[c[0]]) * s
            N.append((v / max(np.linalg.norm(v), 1e-9))[None]); Q.append((W[c[0]] + (W[c[1]] - W[c[0]]) * s)[None])
            meio[c] = total; total += 1
        return meio[c]
    novos = []
    for tri in t[(k == 1) | (k == 2)]:
        d = dentro[tri]
        g = int(np.argmax(d)) if d.sum() == 1 else int(np.argmin(d))
        a, b, c = tri[g], tri[(g + 1) % 3], tri[(g + 2) % 3]
        ab, ac = entre(a, b), entre(a, c)
        novos += [(a, ab, ac)] if d.sum() == 1 else [(ab, b, c), (ab, c, ac)]
    if novos: saida.append(np.array(novos))
    return limpar(np.concatenate(P), np.concatenate(N), np.concatenate(Q), np.concatenate(saida))


def limpar(p, n, W, t):
    u, novo = np.unique(t, return_inverse=True)
    return p[u], n[u], W[u], novo.reshape(-1, 3)


def menos(m, alvo, nome):
    p, n, W, t = m
    if len(t) <= alvo: return m
    p2, n2, u2, t2 = reduzir(p, n, np.stack([np.arange(len(p)) / 65536.0, np.zeros(len(p))], 1), t, alvo, nome)
    i = np.round(u2[:, 0] * 65536).astype(int)
    return p[i], n[i], W[i], t2


def inflar(m, quanto, rugas=0.0, sem=1.0):
    p, n, W, t = m
    r = rugas * (np.sin(p @ np.array([61., 97, 43]) + 2.1 * np.sin(p @ np.array([23., -37, 51]) + sem)) * .6
                 + np.sin(p @ np.array([-37., 141, 83]) + sem * 2) * .4)
    q = p + n * (np.broadcast_to(quanto, len(p)) + r)[:, None]
    return refazer((q, n, W, t))


def refazer(m):
    p, n, W, t = m
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); N = np.zeros_like(p)
    for k in range(3): np.add.at(N, t[:, k], f)
    return p, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12), W, t


def bainha(m, fundo=.008):
    """Dobra a beirada para dentro: a peça ganha grossura e não mostra o avesso."""
    p, n, W, t = m
    a = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    v = {tuple(x) for x in a.tolist()}
    borda = np.array([x for x in a.tolist() if (x[1], x[0]) not in v])
    if not len(borda): return m
    u, novo = np.unique(borda, return_inverse=True); novo = novo.reshape(-1, 2); q = len(p)
    d = p[borda[:, 1]] - p[borda[:, 0]]; lado = np.cross(d, n[borda[:, 0]]); L = np.zeros((len(u), 3))
    for k in (0, 1): np.add.at(L, novo[:, k], lado)
    L /= np.maximum(np.linalg.norm(L, axis=1, keepdims=True), 1e-9)
    P = [p, p[u], p[u] - n[u] * fundo * .35 + L * fundo * .25, p[u] - n[u] * fundo]
    N = [n, n[u], L, L]
    a, b = novo[:, 0], novo[:, 1]; T = [t]; m_ = len(u)
    for k in range(2):
        o, r = q + k * m_, q + (k + 1) * m_
        T += [np.stack([o + a, r + a, o + b], 1), np.stack([o + b, r + a, r + b], 1)]
    return np.concatenate(P), np.concatenate(N), np.concatenate([W, W[u], W[u], W[u]]), np.concatenate(T)


def juntas(*ms):
    P, N, W, T, k = [], [], [], [], 0
    for p, n, w, t in ms:
        P.append(p); N.append(n); W.append(w); T.append(t + k); k += len(p)
    return tuple(np.concatenate(x) for x in (P, N, W, T))


def pesos(**quais):
    w = np.zeros(NJ)
    for k, v in quais.items(): w[OSSOS.index(k)] = v
    return w


def grade(P, W, fecha=True):
    """Malha a partir de anéis de pontos [anel, ponto, 3] com pesos [anel, osso]."""
    a, k, _ = P.shape; i = np.arange(a * k).reshape(a, k); d = np.roll(i, -1, 1)
    if not fecha: i, d = i[:, :-1], i[:, 1:]
    t = np.concatenate([np.stack([i[:-1], i[1:], d[:-1]], -1).reshape(-1, 3), np.stack([d[:-1], i[1:], d[1:]], -1).reshape(-1, 3)])
    w = np.repeat(W[:, None], k, 1).reshape(-1, NJ) if W.ndim == 2 else W.reshape(-1, NJ)
    return refazer((P.reshape(-1, 3), np.zeros((a * k, 3)), w, t))


def virar(m):
    p, n, W, t = m
    return p, -n, W, t[:, ::-1]


# ------------------------------------------------------------ o corpo e os membros
roupa, pele, cabeca = corpo("roupa"), corpo("bracos"), corpo("cabeca")
LADO = ("L", "R")


def eixo_do_braco(l, de, ate, passos):
    """De 0 (ombro) a 1 (cotovelo) e a 2 (punho), com a dobra arredondada."""
    a, b, c = lugar["braco_" + l], lugar["antebraco_" + l], lugar["mao_" + l]
    s = np.linspace(de, ate, passos)
    reto = lambda x: np.where(x[:, None] < 1, a + (b - a) * x[:, None], b + (c - b) * (x[:, None] - 1))
    P = sum(reto(s + d) for d in (-.12, -.06, 0, .06, .12)) / 5
    d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    w = np.zeros((passos, NJ)); m = np.clip((s - .86) / .28, 0, 1); m = m * m * (3 - 2 * m)
    w[:, OSSOS.index("braco_" + l)] = 1 - m; w[:, OSSOS.index("antebraco_" + l)] = m
    return s, P, d, w


def tubo(l, de, ate, folga, passos=22, k=22, rugas=0.0, sem=0.0, volta=(0, 2 * np.pi)):
    """Manga: segue o contorno do braço (pele e roupa), com folga e rugas."""
    s, C, D, W = eixo_do_braco(l, de, ate, passos)
    # Referência: para fora do corpo.
    fora = np.array([1.0 if l == "R" else -1.0, .35, 0]); U = fora - D * (D @ fora)[:, None]; U /= np.linalg.norm(U, axis=1, keepdims=True)
    V = np.cross(D, U)
    fecha = volta[1] - volta[0] > 6.2
    g = np.linspace(*volta, k + 1)[:-1] if fecha else np.linspace(*volta, k)
    dirs = U[:, None] * np.cos(g)[None, :, None] + V[:, None] * np.sin(g)[None, :, None]
    # A manga dobrada da camisa não conta depois do cotovelo: o jogo a esconde debaixo destas peças.
    manga_da_camisa = recortar(roupa, .80 - ao_longo(l, "braco_", "antebraco_")(roupa[0]))
    pontos = np.concatenate([q[0][(q[2][:, [OSSOS.index("braco_" + l), OSSOS.index("antebraco_" + l)]].sum(1) > .5)] for q in (manga_da_camisa, pele)])
    r = np.zeros((passos, k))
    for i in range(passos):
        v = pontos - C[i]; ao = v @ D[i]; perto = np.abs(ao) < .022
        v = v[perto] - ao[perto][:, None] * D[i]; dist = np.linalg.norm(v, axis=1)
        co = (v / np.maximum(dist, 1e-6)[:, None]) @ dirs[i].T
        ok = dist < .10
        r[i] = np.array([np.max(np.where((co[:, q] > .92) & ok, dist, 0.0), initial=0.0) for q in range(k)])
    for i in range(passos): r[i] = np.where(r[i] > 0, r[i], r[i][r[i] > 0].mean() if (r[i] > 0).any() else .05)
    for _ in range(3):
        if fecha: r = (np.roll(r, 1, 1) + 2 * r + np.roll(r, -1, 1)) / 4
        r[1:-1] = (r[:-2] + 2 * r[1:-1] + r[2:]) / 4
    f = np.broadcast_to(np.asarray(folga, float), (passos,)) if np.ndim(folga) < 2 else folga
    r = r + (f[:, None] if np.ndim(f) == 1 else f)
    r = r + rugas * (np.sin(s[:, None] * 34 + 2.2 * np.sin(g * 2 + sem) + sem) * .6 + np.sin(s[:, None] * 61 + 3 * np.cos(g + sem)) * .4)
    P = C[:, None] + dirs * r[..., None]
    m = grade(P, W, fecha)
    return m if (np.einsum("ij,ij->i", m[1], (P - C[:, None]).reshape(-1, 3)).mean() > 0) else virar(m)


def pespontos(caminhos, tamanho=.0042, vao=.0032, alto=.0011):
    """Linha de costura: tracinhos que seguem um caminho [ponto, normal, peso] sobre a peça."""
    P, N, Q, T, k = [], [], [], [], 0
    for c, n, w in caminhos:
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
        for s in np.arange(vao, d[-1] - tamanho, tamanho + vao):
            em = lambda x, y: np.array([np.interp(x, d, y[:, i]) for i in range(y.shape[1])])
            a, b, u = em(s, c), em(s + tamanho, c), em(s, n); u /= np.linalg.norm(u) + 1e-9
            l = np.cross(b - a, u); l /= np.linalg.norm(l) + 1e-9; l = l * .00075
            q = np.array([a - l, b - l, (b + l), a + l]); P.append(np.concatenate([q + u * .0002, (a + b)[None] / 2 + u * alto])); N.append(np.tile(u, (5, 1)))
            Q.append(np.tile(em(s, w), (5, 1))); T.append(np.array([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]]) + k); k += 5
    m = (np.concatenate(P), np.concatenate(N), np.concatenate(Q), np.concatenate(T))
    f = np.cross(m[0][m[3][0, 1]] - m[0][m[3][0, 0]], m[0][m[3][0, 2]] - m[0][m[3][0, 0]])
    return m if f @ m[1][0] > 0 else (m[0], m[1], m[2], m[3][:, ::-1])


def contorno(m, f, vale=None):
    """Caminhos em que o campo f passa por zero na superfície: por onde vai a linha de costura."""
    p, n, W, t = m; f = np.asarray(f(p), float) + 1e-9; vale = np.ones(len(p), bool) if vale is None else vale(p)
    pontos, liga = {}, {}
    for tri in t:
        if not vale[tri].all(): continue
        c = []
        for a, b in ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0])):
            if (f[a] >= 0) != (f[b] >= 0):
                k = (min(a, b), max(a, b)); s = f[k[0]] / (f[k[0]] - f[k[1]])
                pontos[k] = tuple(x[k[0]] + (x[k[1]] - x[k[0]]) * s for x in (p, n, W)); c.append(k)
        if len(c) == 2:
            liga.setdefault(c[0], []).append(c[1]); liga.setdefault(c[1], []).append(c[0])
    vistos, saida = set(), []
    for k in sorted(liga, key=lambda q: len(liga[q])):
        if k in vistos: continue
        fio = [k]; vistos.add(k)
        while True:
            prox = [q for q in liga[fio[-1]] if q not in vistos]
            if not prox: break
            fio.append(prox[0]); vistos.add(prox[0])
        if len(fio) > 3: saida.append(tuple(np.array([pontos[q][i] for q in fio]) for i in range(3)))
    return saida


def costura(m, *campos):
    return pespontos([c for f in campos for c in (contorno(m, *f) if isinstance(f, tuple) else contorno(m, f))])


def fivela(centro, fora, ao_longo_, w, larga=.026, alta=.020):
    """Fivela de metal: quadro com pino, presa a uma tira."""
    fora = fora / np.linalg.norm(fora); x = ao_longo_ - fora * (ao_longo_ @ fora); x /= np.linalg.norm(x); y = np.cross(fora, x)
    m = Malha(); R = np.stack([x, y, fora], 1); e = .0028
    for lx, ly, cx, cy in ((larga, e, 0, alta / 2), (larga, e, 0, -alta / 2), (e, alta, larga / 2, 0), (e, alta, -larga / 2, 0), (larga * .9, e * .7, 0, 0)):
        almofada(m, (cx, cy, 0), (lx, ly, e), .0006, (0, 0, 1, 1), div=1)
    p, n, _, t = m.tudo()
    return p @ R.T + centro + fora * .002, n @ R.T, np.repeat(w[None], len(p), 0), t


def ambos(f):
    return juntas(*[f(l) for l in LADO])


def faixa(m, f, a, b):
    """Pedaço entre dois valores de um campo calculado nos pontos."""
    m = recortar(m, f(m[0]) - a); return recortar(m, b - f(m[0]))


def ao_longo(l, de="antebraco_", ate="mao_"):
    a, b = lugar[de + l], lugar[ate + l]; d = b - a; q = d @ d
    return lambda p: (p - a) @ d / q


pecas = {}


def peca(nome, *partes):
    """partes: (material, malha)."""
    pecas[nome] = partes


# ------------------------------------------------------------ jaqueta de couro
W = roupa[2]; ix = lambda *n: [i for i, o in enumerate(OSSOS) if o.split("_")[0] in n]
torso = W[:, ix("coluna1", "coluna2", "peito", "pescoco", "ombro", "braco", "antebraco")].sum(1) + W[:, ix("quadril")].sum(1)
tronco = recortar(roupa, roupa[0][:, 1] - .955)
# ------------------------------------------------------------ medidas do pescoço, para tudo o que se veste nele
def raio_do_pescoco():
    """Raio da pele em volta do eixo do pescoço, por altura e direção."""
    pele, _, _, tri = corpo("cabeca"); b = np.random.default_rng(1).dirichlet((1, 1, 1), 30)
    q = np.einsum("kb,tbc->tkc", b, pele[tri]).reshape(-1, 3) - (0, 0, EIXO); r = np.hypot(q[:, 0], q[:, 2]); a = np.arctan2(np.abs(q[:, 0]), -q[:, 2])
    R = np.full((len(ALT), len(DIR)), np.nan)
    for i, y in enumerate(ALT):
        for k, g in enumerate(DIR):
            s = r[(np.abs(q[:, 1] - y) < .006) & (np.abs(a - g) < .13) & (r < .10)]
            if len(s) > 3: R[i, k] = np.quantile(s, .75)
    # Onde a pele acaba, vale a altura mais próxima que tem medida.
    for k in range(len(DIR)):
        bom = ~np.isnan(R[:, k]); R[:, k] = np.interp(ALT, ALT[bom], R[bom, k])
    # O queixo e a mandíbula não contam: o pescoço quase não alarga para cima.
    R = np.minimum(R, .073 - .004 * (1 - np.cos(DIR)) / 2)
    for _ in range(3):
        f = np.pad(R, 1, "edge"); f[:, 0], f[:, -1] = f[:, 2], f[:, -3]; R = (f[:-2, 1:-1] + f[2:, 1:-1] + f[1:-1, :-2] + f[1:-1, 2:] + 2 * f[1:-1, 1:-1]) / 6
    return R
EIXO, ALT, DIR = -.02, np.arange(1.435, 1.580, .009), np.linspace(0, np.pi, 19)
PESCOCO = raio_do_pescoco()
def no_pescoco(g, y, folga):
    """Ponto a uma folga da pele, na direção g (0 é a frente) e altura y."""
    g, y = np.broadcast_arrays(np.asarray(g, float), np.asarray(y, float)); d = np.abs((g + np.pi) % (2 * np.pi) - np.pi)
    a = np.clip((y - ALT[0]) / (ALT[1] - ALT[0]), 0, len(ALT) - 1.001); b = d / (DIR[1] - DIR[0]); b = np.clip(b, 0, len(DIR) - 1.001)
    i, k = a.astype(int), b.astype(int); a, b = a - i, b - k
    r = (PESCOCO[i, k] * (1 - a) + PESCOCO[i + 1, k] * a) * (1 - b) + (PESCOCO[i, k + 1] * (1 - a) + PESCOCO[i + 1, k + 1] * a) * b + folga
    return np.stack([np.sin(g) * r, y, EIXO - np.cos(g) * r], -1)


def longe_do_braco(p):
    return np.minimum(*[.42 - ao_longo(l, "braco_", "antebraco_")(p) for l in LADO])
# Só o braço é cortado; a barriga, que fica no mesmo plano, continua inteira.
tronco = recortar(tronco, np.maximum(longe_do_braco(tronco[0]), .30 - tronco[2][:, ix("braco", "antebraco")].sum(1)))
tronco = recortar(tronco, 1.545 - tronco[0][:, 1] - .5 * np.maximum(-tronco[0][:, 2] - .02, 0))
for l in LADO:
    q = ao_longo(l, "braco_", "antebraco_")(roupa[0])[roupa[2][:, ix("braco", "antebraco")].sum(1) > .5]; print("camisa vai até", q.max().round(2))
tronco = menos(tronco, 3200, "tronco")
altura = tronco[0][:, 1]
colete_ = .013 + .004 * np.clip((1.02 - altura) / .06, 0, 1) + .009 * np.clip((altura - 1.41) / .05, 0, 1)
couro = inflar(tronco, colete_, .0022, 1)
# O colarinho da camisa deixaria bolhas no couro. Acima do peito a jaqueta é uma pala lisa, medida
# pelo contorno de fora, com gola em pé presa nela.
CP2 = np.array([0, 1.36, EIXO]); AZ, EL = np.linspace(0, 2 * np.pi, 61)[:-1], np.linspace(.15, 1.15, 26)
def contorno_da_pala():
    b = np.random.default_rng(2).dirichlet((1, 1, 1), 24); q = np.einsum("kb,tbc->tkc", b, couro[0][couro[3]]).reshape(-1, 3) - CP2
    r = np.linalg.norm(q, axis=1); e = np.arcsin(q[:, 1] / r); a = np.arctan2(q[:, 0], -q[:, 2]) % (2 * np.pi); R = np.full((len(EL), len(AZ)), np.nan)
    # O ombro sobe até o pescoço: a pala passa por cima da pele também.
    b = np.random.default_rng(4).dirichlet((1, 1, 1), 24); q = np.einsum("kb,tbc->tkc", b, cabeca[0][cabeca[3]]).reshape(-1, 3); q = q[q[:, 1] < 1.525] - CP2
    rp = np.linalg.norm(q, axis=1); ep = np.arcsin(q[:, 1] / rp); ap = np.arctan2(q[:, 0], -q[:, 2]) % (2 * np.pi); P_ = np.zeros_like(R)
    for i, v in enumerate(EL):
        for k, g in enumerate(AZ):
            d = np.abs((a - g + np.pi) % (2 * np.pi) - np.pi); s = r[(np.abs(e - v) < .035) & (d < .09)]
            if len(s) > 4: R[i, k] = np.quantile(s, .72)
            s = rp[(np.abs(ep - v) < .05) & (np.abs((ap - g + np.pi) % (2 * np.pi) - np.pi) < .12)]
            if len(s) > 2: P_[i, k] = s.max() + .011
    for k in range(len(AZ)):
        bom = ~np.isnan(R[:, k]); R[:, k] = np.interp(EL, EL[bom], R[bom, k])
    for _ in range(26):
        R = .5 * R + .125 * (np.roll(R, 1, 1) + np.roll(R, -1, 1) + np.concatenate([R[:1], R[:-1]]) + np.concatenate([R[1:], R[-1:]]))
        R = np.maximum(R, P_)
    return R
PALA = contorno_da_pala()
def barra_da_pala(g): return .30 + .34 * np.sin(g) ** 2 - .02 * np.cos(g)
def na_pala(g, v, folga):
    """v: 0 na costura do peito, 1 no pé da gola."""
    g, v = np.broadcast_arrays(np.asarray(g, float) % (2 * np.pi), np.asarray(v, float)); c = np.cos(g)
    e1 = 1.03 - .16 * c - .16 * c ** 2; raio_pe = .094 + .009 * c; e = barra_da_pala(g) + (e1 - barra_da_pala(g)) * v
    a = np.clip((e - EL[0]) / (EL[1] - EL[0]), 0, len(EL) - 1.001); b = g / (AZ[1]); i, k = a.astype(int), b.astype(int) % len(AZ); a, b = a - i, b - b.astype(int); k2 = (k + 1) % len(AZ)
    r = (PALA[i, k] * (1 - a) + PALA[i + 1, k] * a) * (1 - b) + (PALA[i, k2] * (1 - a) + PALA[i + 1, k2] * a) * b + folga
    s = np.clip((v - .45) / .55, 0, 1); s = s * s * (3 - 2 * s); r = r * (1 - s) + np.maximum(raio_pe / np.cos(e1), r - .012) * s
    return np.stack([np.sin(g) * np.cos(e) * r, np.sin(e) * r, -np.cos(g) * np.cos(e) * r], -1) + CP2
def pesos_da_pala(P):
    """Cada ponto copia o osso do couro mais próximo."""
    d = ((P[:, None] - couro[0][None, ::3]) ** 2).sum(2); k = np.argsort(d, 1)[:, :6]; w = 1 / (np.take_along_axis(d, k, 1) + 1e-5); w /= w.sum(1, keepdims=True)
    return (couro[2][::3][k] * w[..., None]).sum(1)
def pano_da_pala(g0, g1, v0, v1, folga, n, m_, fecha=False):
    g = np.linspace(g0, g1, n + 1)[:-1] if fecha else np.linspace(g0, g1, n); P = np.array([na_pala(g, v, folga) for v in np.linspace(v0, v1, m_)])
    m = grade(P, np.zeros((m_, NJ)), fecha); m = m if (m[1] * (m[0] - CP2)).sum() > 0 else virar(m); return m[0], m[1], pesos_da_pala(m[0]), m[3]
pala = pano_da_pala(0, 2 * np.pi, 0, 1, .0035, 72, 14, True)
def gola_em_pe(g, v, folga):
    pe = na_pala(g, 1.0, 0); c = np.cos(g); alto = no_pescoco(g, 1.540 - .036 * c - .006 * c ** 2, .0165 + .007 * np.clip(c, 0, 1) ** 4)
    v = np.asarray(v, float)[..., None]; P = pe + (alto - pe) * v; fora_ = P - (0, 0, EIXO); fora_[..., 1] = 0; fora_ /= np.linalg.norm(fora_, axis=-1, keepdims=True)
    return P + fora_ * (np.asarray(folga)[..., None] + .004 * np.sin(np.pi * v))
def malha_da_gola():
    g = np.linspace(.085, 2 * np.pi - .085, 61); L = [(-.05, .004), (.05, .0050), (.12, .0036), (.3, .0036), (.5, .0036), (.7, .0036), (.88, .0036), (.93, .0048), (.985, .0046), (1.01, .002), (.99, -.0008), (.85, -.0022), (.5, -.0022), (.1, -.0022)]
    m = grade(np.array([gola_em_pe(g, np.full(61, v), np.full(61, f)) for v, f in L]), np.array([pesos(pescoco=.12 + .38 * max(v, 0), peito=.88 - .38 * max(v, 0)) for v, _ in L]), False)
    k = np.arange(61 * 7); return m if (m[1][k] * (m[0][k] - (0, 1.5, EIXO)) * (1, 0, 1)).sum() > 0 else virar(m)
gola = malha_da_gola()
ziper_alto = pano_da_pala(-.045, .045, 0, 1, .0062, 5, 10)
q = couro[0] - CP2; e = np.arcsin(q[:, 1] / np.linalg.norm(q, axis=1)); couro = recortar(couro, barra_da_pala(np.arctan2(q[:, 0], -q[:, 2])) + .10 - e)
cos = faixa(inflar(tronco, .0185, .0004, 3), lambda p: p[:, 1], .950, 1.004)
frente = recortar(couro, -couro[0][:, 2] + .02)
ziper = faixa(inflar(frente, .0022), lambda p: p[:, 0], -.0065, .0065)
abas = [faixa(faixa(inflar(frente, .0032), lambda p, x=x: p[:, 0] * x, .020, .034), lambda p: p[:, 1], .99, 1.42) for x in (-1, 1)]
def bolso(x):
    m = inflar(frente, .0034)
    return faixa(faixa(m, lambda p: p[:, 0] * x + .45 * (p[:, 1] - 1.11), .070, .096), lambda p: p[:, 1], 1.055, 1.165)
ombreira = [faixa(faixa(inflar(couro, .0042), ao_longo(l, "braco_", "antebraco_"), -.30, .34), lambda p: p[:, 1], 1.402, 1.6) for l in LADO]
peca("jaqueta_couro", ("couro", juntas(bainha(couro), bainha(pala, .009), bainha(gola, .003), bainha(cos, .010), *[bainha(a, .004) for a in abas],
                                       bainha(bolso(1), .004), bainha(bolso(-1), .004), *[bainha(o, .005) for o in ombreira])),
     ("metal", juntas(bainha(ziper, .003), bainha(ziper_alto, .003), *[fivela(np.array([x * .055, .978, c[2]]), np.array([0, 0, -1.]), np.array([1., 0, 0]), pesos(quadril=.6, coluna1=.4), .030, .026)
                      for x in (-1, 1) for c in [cos[0][np.argmin(np.abs(cos[0][:, 0] - x * .055) + np.abs(cos[0][:, 1] - .978) * 2 + (cos[0][:, 2] > 0))]]])),
     ("linha", costura(couro, lambda p: p[:, 1] - 1.012, *[(lambda p, x=x: p[:, 0] * x - .0125, lambda p: (p[:, 2] < 0) & (p[:, 1] < 1.44)) for x in (-1, 1)],
                       *[(lambda p, x=x: p[:, 0] * x - .118, lambda p, x=x: (np.abs(p[:, 1] - 1.21) < .17)) for x in (-1, 1)],
                       (lambda p: p[:, 1] - 1.372 + .35 * np.abs(p[:, 0]), lambda p: (np.abs(p[:, 0]) < .17)))))
manga = ambos(lambda l: juntas(bainha(tubo(l, .30, 1.93, np.interp(np.linspace(0, 1, 26), [0, .3, 1], [.011, .010, .012]), 26, 22, .0030, 1.0 if l == "L" else 2.4), .010),
                               bainha(tubo(l, 1.80, 1.94, .0155, 5, 22), .009),
                               bainha(tubo(l, .86, 1.20, .0145, 7, 12, .002, 3, (2.2, 4.9)), .005)))
def pontos_da_manga(l):
    m = tubo(l, .30, 1.93, np.interp(np.linspace(0, 1, 26), [0, .3, 1], [.0118, .0108, .0128]), 26, 22, .0030, 1.0 if l == "L" else 2.4)
    a = ao_longo(l); v = np.array([0, 0, 1.0]); e = lugar["antebraco_" + l]; d = lugar["mao_" + l] - e; d /= np.linalg.norm(d); v = v - d * (v @ d)
    lado = np.cross(d, v)
    return costura(m, (lambda p: (p - e) @ lado, lambda p: ((p - e) @ v > 0) & (a(p) > .22)), lambda p: a(p) - .775, lambda p: a(p) - .79)
peca("jaqueta_couro_manga", ("couro", manga), ("linha", ambos(pontos_da_manga)),
     ("metal", ambos(lambda l: (lambda q, d: fivela(q[0], q[1], d, pesos(**{"antebraco_" + l: 1}), .016, .016))(
         *[((m[0][k], m[1][k]), np.cross(m[1][k], lugar["mao_" + l] - lugar["antebraco_" + l])) for m in [tubo(l, 1.80, 1.94, .0162, 5, 22)] for k in [int(np.argmax(m[0][:, 1] - 9 * np.abs(ao_longo(l)(m[0]) - .87)))]][0]))))

# ------------------------------------------------------------ braçadeiras de pano: voltas de tecido e barbante
def voltas(l):
    g = np.linspace(0, 1, 34)
    dente = .0075 + .0042 * np.abs(((g * 7) % 1) - .25)
    return bainha(tubo(l, 1.24, 1.90, dente, 34, 24, .0016, 5 if l == "L" else 8), .008)
def cordas(l):
    return juntas(*[bainha(tubo(l, a, a + .035, .0145, 4, 20), .004) for a in (1.30, 1.54, 1.79)])
peca("bracadeiras", ("pano", ambos(voltas)), ("couro", ambos(cordas)))

# ------------------------------------------------------------ protetor de braço: casca dura por fora, espuma e fivelas
def casca(l, de, ate, folga, passos, volta):
    f = np.full((passos, 15), folga); x = np.linspace(-1, 1, 15); y = np.linspace(-1, 1, passos)
    f += (.0065 * np.clip(1 - np.abs(x) ** 3, 0, 1))[None] * np.clip(1.15 - np.abs(y) ** 5, 0, 1)[:, None]
    f += .0028 * (np.abs(x)[None] < .28) * (np.abs(y)[:, None] < .80)       # friso no meio
    return tubo(l, de, ate, f, passos, 15, 0, 0, volta)
def lado_de_fora(l):
    return (-1.45, 1.45)
espuma = ambos(lambda l: bainha(tubo(l, .70, 1.90, np.interp(np.linspace(0, 1, 18), [0, .2, 1], [.013, .010, .0085]), 18, 22, .0004), .008))
plast = ambos(lambda l: juntas(bainha(casca(l, 1.16, 1.86, .0125, 15, lado_de_fora(l)), .007), bainha(casca(l, .86, 1.12, .0175, 9, lado_de_fora(l)), .008)))
tiras = ambos(lambda l: juntas(*[bainha(tubo(l, a, a + .085, .0112, 4, 22), .004) for a in (1.24, 1.68)]))
peca("protetor_braco", ("espuma", espuma), ("plastico", plast), ("couro", tiras))

# ------------------------------------------------------------ luvas
def luva(l, folga, punho, alvo):
    t = ao_longo(l); m = recortar(pele, t(pele[0]) - punho)
    m = recortar(m, (m[0][:, 0] if l == "R" else -m[0][:, 0]))
    m = menos(m, alvo, "luva_" + l)
    return m
def costas(l):
    """Quanto o ponto fica nas costas da mão: 1 em cima, -1 na palma."""
    a, b, c = lugar["mao_" + l], lugar["dedo21_" + l], lugar["dedo51_" + l]
    n = np.cross(b - a, c - a); n /= np.linalg.norm(n)
    return n if n[1] > 0 else -n
def luva_couro(l):
    m = luva(l, .0, .90, 2600)
    m = inflar(m, .0026, .0003, 2)
    return juntas(bainha(m, .003), bainha(tubo(l, 1.86, 1.985, np.linspace(.0115, .0065, 5), 5, 22), .008))
def frisos(l):
    """Três costuras nas costas da mão, uma para cada tendão, e a da barra."""
    m = inflar(luva(l, 0, .90, 2600), .0030, .0003, 2); up = costas(l); f = []
    a = lugar["mao_" + l]; e = lugar["dedo51_" + l] - lugar["dedo21_" + l]; e /= np.linalg.norm(e); q = ao_longo(l)
    m = recortar(m, m[1] @ up - .35)
    for d in (2, 3, 4):
        meio = (lugar["dedo%d1_%s" % (d, l)] + lugar["dedo%d1_%s" % (d + 1, l)]) / 2; rumo = meio - a
        lado = np.cross(rumo, up); lado /= np.linalg.norm(lado)
        f.append((lambda p, lado=lado: (p - a) @ lado, lambda p, rumo=rumo: np.abs((p - a) @ rumo / (rumo @ rumo) - .62) < .30))
    return costura(m, *f)
def barra(l):
    return costura(tubo(l, 1.86, 1.985, np.linspace(.0120, .0070, 5), 5, 22), lambda p: ao_longo(l)(p) - .885)
peca("luvas_couro", ("couro", ambos(luva_couro)), ("linha", ambos(lambda l: juntas(frisos(l), barra(l)))))
def dedos_de(l): return [OSSOS.index("dedo%d1_%s" % (d, l)) for d in range(2, 6)]
def luva_tatica(l):
    m = inflar(luva(l, 0, .90, 2600), .0029, .0002, 3)
    return juntas(bainha(m, .003), bainha(tubo(l, 1.84, 1.97, np.linspace(.0095, .0085, 5), 5, 22), .008))
def placa_da_mao(l):
    """Casca dura sobre os nós dos dedos e nas costas da mão."""
    m = inflar(luva(l, 0, .90, 2600), .0062); up = costas(l)
    m = recortar(m, m[1] @ up - .45)
    a = lugar["mao_" + l]; nos = np.mean([lugar["dedo%d1_%s" % (d, l)] for d in range(2, 6)], 0); d = nos - a; q = (m[0] - a) @ d / (d @ d)
    m = recortar(m, np.minimum(q - .74, 1.13 - q)); a2, b2 = lugar["dedo21_" + l], lugar["dedo51_" + l]; e = b2 - a2
    q = (m[0] - a2) @ e / (e @ e)
    return bainha(recortar(m, np.minimum(q + .16, 1.14 - q)), .0045)
peca("luvas_taticas", ("kevlar", ambos(luva_tatica)), ("plastico", ambos(placa_da_mao)),
     ("couro", ambos(lambda l: bainha(tubo(l, 1.885, 1.935, .0118, 4, 22), .004))))

# ------------------------------------------------------------ pernas
botas = corpo("botas")
tudo = juntas(roupa, botas)
def perna(l, de, ate, folga, passos, k, rugas=0.0, sem=0.0, volta=None):
    """Tubo em volta da coxa e da canela, medido na calça e na bota. de/ate em altura (m)."""
    a, b, c = lugar["coxa_" + l], lugar["canela_" + l], lugar["pe_" + l]
    y = np.linspace(de, ate, passos)
    C = np.array([a + (b - a) * (a[1] - v) / (a[1] - b[1]) if v > b[1] else b + (c - b) * (b[1] - v) / (b[1] - c[1]) for v in y])
    g = np.linspace(0, 2 * np.pi, k + 1)[:-1] if volta is None else np.linspace(*volta, k)
    dirs = np.stack([np.sin(g), 0 * g, -np.cos(g)], 1)      # 0 = frente
    x = tudo[2][:, [OSSOS.index("coxa_" + l), OSSOS.index("canela_" + l)]].sum(1) > .5; pontos = tudo[0][x]
    r = np.zeros((passos, k))
    for i in range(passos):
        v = pontos - C[i]; v = v[np.abs(v[:, 1]) < .02] * (1, 0, 1); dist = np.linalg.norm(v, axis=1); co = v @ dirs.T / np.maximum(dist, 1e-6)[:, None]
        r[i] = [np.max(np.where((co[:, q] > .94) & (dist < .16), dist, 0), initial=0) for q in range(k)]
        r[i] = np.where(r[i] > 0, r[i], r[i][r[i] > 0].mean() if (r[i] > 0).any() else .08)
    for _ in range(2):
        if volta is None: r = (np.roll(r, 1, 1) + 2 * r + np.roll(r, -1, 1)) / 4
        r[1:-1] = (r[:-2] + 2 * r[1:-1] + r[2:]) / 4
    f = np.asarray(folga, float); r = r + (f[:, None] if f.ndim == 1 else f)
    r = r + rugas * (np.sin(y[:, None] * 95 + 2 * np.sin(g * 2 + sem)) * .6 + np.sin(y[:, None] * 170 + 3 * np.cos(g + sem)) * .4)
    P = C[:, None] + dirs[None] * r[..., None]
    w = np.zeros((passos, NJ)); m = np.clip((b[1] + .05 - y) / .10, 0, 1); m = m * m * (3 - 2 * m)
    w[:, OSSOS.index("coxa_" + l)] = 1 - m; w[:, OSSOS.index("canela_" + l)] = m
    malha = grade(P, w, volta is None)
    return malha if np.einsum("ij,ij->i", malha[1], (P - C[:, None]).reshape(-1, 3)).mean() > 0 else virar(malha)

pern = ambos(lambda l: juntas(bainha(perna(l, .82, .19, .0095, 26, 24, .0026, 1 if l == "L" else 4), .009), bainha(perna(l, .235, .185, .0135, 4, 24), .006)))
fecho = ambos(lambda l: juntas(*[bainha(perna(l, a, a - .026, .0135, 3, 24), .004) for a in (.735, .44, .32)]))
def lateral(l):
    m = perna(l, .82, .19, .0103, 26, 24, .0026, 1 if l == "L" else 4); x = 1 if l == "R" else -1
    return costura(m, *[(lambda p, d=d: p[:, 2] - lugar["coxa_" + l][2] * np.clip((p[:, 1] - .1) / .86, 0, 1) - lugar["pe_" + l][2] * (1 - np.clip((p[:, 1] - .1) / .86, 0, 1)) - d,
                         lambda p: x * p[:, 0] > x * lugar["canela_" + l][0]) for d in (-.004, .004)], lambda p: p[:, 1] - .805)
def fivelas_da_perna(l):
    x = 1.0 if l == "R" else -1.0; saida = []
    for y in (.722, .427, .307):
        m = perna(l, y + .013, y - .013, .0142, 3, 24); k = int(np.argmax(m[0][:, 0] * x - m[0][:, 2] * .9 - np.abs(m[0][:, 1] - y) * 3))
        saida.append(fivela(m[0][k], m[1][k], np.cross(m[1][k], [0, 1., 0]), m[2][k], .028, .026))
    return juntas(*saida)
peca("perneiras_couro", ("couro", juntas(pern, fecho)), ("linha", ambos(lateral)), ("metal", ambos(fivelas_da_perna)))

def concha(l, alto, baixo, passos, folga, abre):
    x = np.linspace(-1, 1, 15); y = np.linspace(-1, 1, passos)
    f = folga + (.013 * np.clip(1 - np.abs(x) ** 2.5, 0, 1))[None] * np.clip(1.1 - np.abs(y) ** 4, 0, 1)[:, None] + .003 * (np.abs(x)[None] < .30) * (np.abs(y)[:, None] < .7)
    return bainha(perna(l, alto, baixo, f, passos, 15, 0, 0, (-abre, abre)), .010)
peca("joelheiras", ("espuma", ambos(lambda l: bainha(perna(l, .665, .245, .0085, 16, 22, .0005), .008))),
     ("plastico", ambos(lambda l: juntas(concha(l, .640, .470, 11, .013, 1.25), concha(l, .458, .262, 12, .012, 1.15)))),
     ("couro", ambos(lambda l: juntas(*[bainha(perna(l, a, a - .03, .0115, 3, 22), .004) for a in (.655, .465, .30)]))))

# ------------------------------------------------------------ pescoço
def anel(centro, rx, rz, perfil, k=36, nado=None, inclina=0.25):
    """perfil: [(afastamento, altura)] em volta do pescoço."""
    g = np.linspace(0, 2 * np.pi, k + 1)[:-1]; P = []
    for i, (r, h) in enumerate(perfil):
        e = nado(g, i) if nado else 0
        x, z = np.sin(g) * (rx + r + e), -np.cos(g) * (rz + r + e)
        P.append(np.stack([centro[0] + x, centro[1] + h + inclina * z, centro[2] + z], 1))
    return np.array(P)
pg = cabeca[0][(np.abs(cabeca[0][:, 1] - 1.49) < .012)]
print("pescoço", pg.min(0).round(3), pg.max(0).round(3))
CP = np.array([0, 1.475, -.022])
def volta_do_lenco(sem, desce, grosso, alto):
    """Um rolo de pano: justo na nuca, por cima do colarinho, e solto na frente."""
    g = np.linspace(0, 2 * np.pi, 57)[:-1]; c = np.cos(g); fr = np.clip((c + 1) / 2, 0, 1); P = []
    for q in np.linspace(2 * np.pi, 0, 15):
        dobra = .0030 * np.sin(g * 3 + sem + q * 2) + .0022 * np.sin(g * 8 + q * 3 + sem * 2)
        gr = grosso * (.42 + .58 * fr); y = 1.527 - .039 * c + desce * fr + alto * (.62 + .38 * fr) * np.sin(q) + dobra * .6
        P.append(no_pescoco(g, y, .003 + gr * (1 + np.cos(q)) + dobra * (np.cos(q) + 1) / 2))
    m = grade(np.array(P), np.repeat(pesos(pescoco=.55, peito=.45)[None], len(P), 0)); return m if m[1][np.argmin(m[0][:, 2])][2] < 0 else virar(m)
def frente_da_camisa():
    """Quanto o peito avança em cada altura, no meio."""
    y = np.arange(1.20, 1.48, .01); p = roupa[0]; z = np.array([p[(np.abs(p[:, 0]) < .075) & (np.abs(p[:, 1] - v) < .014)][:, 2].min() for v in y]); f = np.pad(z, 3, "edge")
    return y, np.convolve(f, np.ones(7) / 7, "valid")
FY, FZ = frente_da_camisa(); NO_Z = -.112; ponta = []
for i, (x0, comp, incl) in enumerate(((.020, .215, .10), (-.016, .165, -.13))):
    y = np.linspace(0, 1, 18); u = np.linspace(-1, 1, 11); g, h = np.meshgrid(u, y); larg = .019 + .017 * np.minimum(h * 2.2, 1) + .004 * h
    X = x0 * (.35 + .65 * h) + g * larg + incl * comp * h * .5 + .004 * np.sin(h * 6 + i); Y = 1.468 - comp * h + .004 * g * np.sin(3 * i + 2)
    solta = np.clip(h / .32, 0, 1); solta = solta * solta * (3 - 2 * solta); Z = NO_Z + (np.interp(Y, FY, FZ) - .006 - NO_Z) * solta - .0065 * (1 - i) - .0042 * np.cos(g * 8 + h * 3 + i) * (1.15 - h * .5) 
    P = np.stack([X, Y, Z], -1); w = np.array([pesos(pescoco=.25 * (1 - v), peito=.75 + .25 * v) for v in y])
    m = grade(P, w, False); ponta.append(bainha(m if m[1][:, 2].mean() < 0 else virar(m), .004))
# O nó, por cima das pontas.
a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 19)[:-1], np.linspace(-1.45, 1.45, 9)); d = 1 + .07 * np.sin(a * 5 + b * 3)
no_ = grade(np.stack([.004 + .029 * np.cos(b) * np.cos(a) * d, 1.463 + .024 * np.sin(b) * d, NO_Z - .004 + .017 * np.cos(b) * np.sin(a) * d], -1), np.repeat(pesos(pescoco=.3, peito=.7)[None], 9, 0))
no_ = no_ if (no_[1] * (no_[0] - no_[0].mean(0))).sum() > 0 else virar(no_)
lenco = juntas(volta_do_lenco(1, -.016, .0105, .021), volta_do_lenco(4, .008, .0085, .018), no_)
peca("cachecol", ("pano", juntas(lenco, *ponta)))
# A gola vai por dentro da camisa: a barra some no colarinho e no peito aberto.
def altura_da_gola(g, v):
    """v vai de 0 na barra a 1 na borda. Desce sob a barba e sobe na nuca."""
    c = np.cos(g); topo = 1.547 - .031 * c - .002 * c ** 2; barra = 1.468 - .020 * np.clip(c, 0, 1)
    return barra + (topo - barra) * v
def pesos_da_gola(v): return pesos(pescoco=.35 + .5 * v, peito=.65 - .5 * v)
g = np.linspace(0, 2 * np.pi, 49)[:-1]
# Kevlar acolchoado: três gomos rasos, e a borda enrolada e costurada em cima.
linhas = [(v, .0042 + .0011 * np.abs(np.sin(v * 3 * np.pi)) ** .6) for v in np.linspace(0, .93, 14)] + [(.96, .0062), (.985, .0066), (1.0, .0056), (1.005, .0038), (.99, .0020), (.95, .0012)]
P = np.array([no_pescoco(g, altura_da_gola(g, v), f) for v, f in linhas])
gola_k = grade(P, np.array([pesos_da_gola(v) for v, _ in linhas])); gola_k = gola_k if gola_k[1][np.argmin(gola_k[0][:, 2])][2] < 0 else virar(gola_k)
# Placa rígida na garganta, curvada junto com a gola, e a tira que fecha atrás.
def placa_na_gola(g0, g1, v0, v1, folga, n=15):
    a, b = np.meshgrid(np.linspace(g0, g1, n), np.linspace(v0, v1, 7)); u = np.maximum(np.abs(np.linspace(-1, 1, n))[None] ** 4, np.abs(np.linspace(-1, 1, 7))[:, None] ** 6)
    a = (g0 + g1) / 2 + (a - (g0 + g1) / 2) * (1 - .10 * np.abs(np.linspace(-1, 1, 7))[:, None] ** 3)
    P = no_pescoco(a, altura_da_gola(a, b), folga - .0022 * u); m = grade(P, np.array([pesos_da_gola(v) for v in np.linspace(v0, v1, 7)]), False)
    fora_ = (m[0] - (0, 1.5, EIXO)) * (1, 0, 1); return m if (m[1] * fora_).sum() > 0 else virar(m)
babador = juntas(placa_na_gola(-.62, .62, .30, .86, .0088), placa_na_gola(2.45, 3.05, .32, .80, .0074, 9))
peca("gola_kevlar", ("kevlar", gola_k), ("plastico", bainha(babador, .005)))

# ------------------------------------------------------------ máscara de receptor de beisebol: grade de aço, almofadas e tiras
CC = np.array([0, 1.652, -.050])
MEIO = 1.637        # altura do meio do rosto: olhos em 1,651, queixo em 1,545, começo do cabelo em 1,745
def frente(x, y, recuo=0.0):
    """Superfície da grade, dois dedos à frente do rosto: avança no nariz e fecha nas têmporas."""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float) + MEIO)
    z = -(.171 + .021 * np.exp(-((y - 1.608) / .048) ** 2) + .010 * np.exp(-((y - 1.545) / .03) ** 2)) + (.062 + .016 * np.clip((1.615 - y) / .05, 0, 1)) * np.abs(x / .080) ** 2.3 + .012 * np.clip((y - 1.70) / .05, 0, 2) ** 2
    z = z + .020 * np.clip((1.531 - y) / .022, 0, 2) ** 2  # fecha por baixo do queixo
    return np.stack([x, y, z + recuo], -1)
def cano(c, raio, k=6, plano=1.0, fecha=False, ponta=False):
    """Vareta que segue um caminho; plano achata, para virar almofada ou tira."""
    c = np.asarray(c, float); d = np.roll(c, -1, 0) - np.roll(c, 1, 0) if fecha else np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True); f = c - CC - (0, 0, .02); f -= d * (f * d).sum(1, keepdims=True); f /= np.linalg.norm(f, axis=1, keepdims=True)
    l = np.cross(d, f); g = np.linspace(0, 2 * np.pi, k + 1)[:-1]
    e = np.ones(len(c)) if not ponta else np.clip(1 - np.abs(np.linspace(-1, 1, len(c))) ** 6, .02, 1) ** .5
    P = c[:, None] + (l[:, None] * np.cos(g)[None, :, None] + f[:, None] * np.sin(g)[None, :, None] * plano) * raio * e[:, None, None]
    if fecha: P = np.concatenate([P, P[:1]])
    m = grade(P, np.repeat(pesos(cabeca=1)[None], len(P), 0)); return m if (m[1] * (m[0] - np.repeat(np.concatenate([c, c[:1]]) if fecha else c, k, 0))).sum() > 0 else virar(m)
ALTO, BAIXO = .112, .131  # do meio até a testa e até debaixo da barba
def ate_o_aro(x):
    """Altura do aro de baixo em cada distância do meio."""
    y = np.linspace(-BAIXO, 0, 400); return y[np.argmax(beira(y) >= abs(x))]
def beira(y):
    """Meia largura do aro em cada altura: segue as têmporas, as bochechas e o queixo."""
    y = np.asarray(y, float); baixo = np.clip(-(y + .02) / .10, 0, 1)
    return .0835 * np.clip(1 - np.abs(y / np.where(y < 0, BAIXO, ALTO)) ** 3.2, 0, 1) ** .5 * (1 - .10 * baixo ** 1.5 - .06 * np.clip(y / .11, 0, 1))
g = np.linspace(0, 2 * np.pi, 49)[:-1]; ya = np.where(np.sin(g) < 0, BAIXO, ALTO) * np.sign(np.sin(g)) * np.abs(np.sin(g)) ** .9
xa = np.sign(np.cos(g)) * beira(ya); xa[np.abs(np.cos(g)) < 1e-6] = 0
arames = [cano(frente(xa, ya), .0042, 7, fecha=True)]
# A faixa dos olhos fica livre; o resto da grade é mais fechado.
for y in (.084, .062, .039, -.010, -.035, -.060, -.085, -.109): arames.append(cano(frente(np.linspace(-1, 1, 17) * beira(np.array(y)), y), .0028))
for x, trechos in ((0, ((-BAIXO, -.010), (.039, ALTO))), *[(x * .027, ((ate_o_aro(.027), -.010), (.039, .110))) for x in (1, -1)], *[(x * .054, ((ate_o_aro(.054), .096),)) for x in (1, -1)]):
    for y0, y1 in trechos: arames.append(cano(frente(x, np.linspace(y0, y1, 13), -.0040), .0028))
# Almofadas encostadas na testa, nas bochechas e no queixo.
a = np.linspace(-1, 1, 21); testa = frente(a * .064, .080 - .010 * a ** 2, .013)
# A de baixo acompanha o maxilar: desce das bochechas, dobra no canto e abraça o queixo por baixo.
q = np.linspace(-1, 1, 49) * 1.85; yq = -.016 - .097 * np.cos(q); xq = np.sign(q) * .0715 * np.abs(np.sin(np.clip(q, -1.57, 1.57))) ** .72
queixo = frente(xq, yq, .0142)
fofas = juntas(cano(testa, .0155, 12, .62, ponta=True), cano(queixo, .0140, 12, .75, ponta=True))
# Tiras elásticas. Uma tira esticada segue o contorno convexo do que está embaixo: a cabeça e o
# cabelo de verdade, medidos aqui. Assim ela não flutua nem afunda.
def cabeca_e_cabelo():
    """Pontos da pele e da parte do cabelo que se enxerga (a pintura tem partes transparentes)."""
    pele, _, _, tri = corpo("cabeca")
    q = pele[tri].mean(1); pontos = [pele, q]
    m = next(m for m in G["meshes"] if m["name"] == "pelos")["primitives"][0]
    p, uv = ler(m["attributes"]["POSITION"]).astype(float), ler(m["attributes"]["TEXCOORD_0"]).astype(float); t = ler(m["indices"]).reshape(-1, 3).astype(int)
    alfa = np.asarray(Image.open(RAIZ / "jogador/personagem/pelos.png").convert("RGBA"))[..., 3]
    rng = np.random.default_rng(3); b = rng.dirichlet((1, 1, 1), 40)
    P = np.einsum("kb,tbc->tkc", b, p[t]).reshape(-1, 3); U = np.einsum("kb,tbc->tkc", b, uv[t]).reshape(-1, 2) % 1.0
    pontos.append(P[alfa[(U[:, 1] * (alfa.shape[0] - 1)).astype(int), (U[:, 0] * (alfa.shape[1] - 1)).astype(int)] > 128])
    return [P[P[:, 1] > 1.56] for P in (np.concatenate(pontos[:2]), pontos[2])]
PELE, CABELO = cabeca_e_cabelo()
def contorno_firme(pontos, origem, u, v, d, dir_, quanto):
    """Raio do contorno convexo de uma fatia, em cada direção."""
    w = np.cross(u, v); q = pontos - origem; q = q[np.abs(q @ w - d) < .005]; q = np.stack([q @ u, q @ v], 1)
    ang, r = np.arctan2(q[:, 1], q[:, 0]), np.linalg.norm(q, axis=1); c = np.linspace(-np.pi, np.pi, 73); lim = []
    for k in range(72):
        s = r[(ang >= c[k]) & (ang < c[k + 1])]
        if len(s): lim.append((np.quantile(s, quanto), (c[k] + c[k + 1]) / 2))
    lim = np.array(lim); lim = np.stack([lim[:, 0] * np.cos(lim[:, 1]), lim[:, 0] * np.sin(lim[:, 1])], 1)
    g = np.linspace(0, 2 * np.pi, 181)[:-1]; n = np.stack([np.cos(g), np.sin(g)], 1); h = (lim @ n.T).max(0)
    c = dir_ @ n.T; return np.where(c > .05, h / np.maximum(c, .05), 9).min(1)
def tira(origem, u, v, de, ate, passos, largura=.020, folga=.0006, grossa=.0022):
    """Tira no plano (u, v), do ângulo de ao ate em volta da origem. Cada borda encosta por conta própria."""
    u, v = np.array(u, float) / np.linalg.norm(u), np.array(v, float) / np.linalg.norm(v); w = np.cross(u, v)
    a = np.linspace(de, ate, passos); dir_ = np.stack([np.cos(a), np.sin(a)], 1); trilhos = []
    for d in np.linspace(-.5, .5, 5) * largura:
        # Fios soltos ficam por cima e a tira aperta o cabelo, mas nunca entra na pele.
        raio = np.maximum(contorno_firme(PELE, origem, u, v, d, dir_, 1.0) + .001, contorno_firme(CABELO, origem, u, v, d, dir_, .90) - .0012)
        trilhos.append((raio, d))
    R = np.stack([r for r, _ in trilhos], 1); D = np.array([d for _, d in trilhos])
    f = np.pad(R, ((2, 2), (0, 0)), "edge"); R = (f[:-4] + 2 * f[1:-3] + 3 * f[2:-2] + 2 * f[3:-1] + f[4:]) / 9
    fora_ = lambda e: origem + (R + folga + e)[..., None] * (dir_[:, None, :1] * u + dir_[:, None, 1:] * v) + D[None, :, None] * w
    volta_ = np.concatenate([fora_(grossa), fora_(-.003)[:, ::-1]], 1)
    return volta_
def malha_da_tira(P):
    m = grade(P, np.repeat(pesos(cabeca=1)[None], len(P), 0)); return m if (m[1] * (m[0] - CC)).sum() > 0 else virar(m)
def ligar(P, x):
    """Estica a ponta da tira até a presilha no aro."""
    ini = frente(np.array([x * .0815]), P[0].mean(0)[1] - MEIO, .004)[0]; meio = P[0].mean(0); s = np.linspace(0, 1, 6)[:-1, None, None]
    return np.concatenate([(P[0] - meio) + ini + (meio - ini) * s, P])
O = np.array([0, 1.665, -.055])
esq_ = tira(O, (1, 0, 0), (0, -.10, 1), -.10, np.pi / 2, 24); dir2 = tira(O, (1, 0, 0), (0, -.10, 1), np.pi + .10, np.pi / 2, 24)
topo = tira(np.array([0, 1.655, -.055]), (0, 0, -1), (0, 1, 0), .98, np.pi + .02, 36)
ponta_ = frente(np.array([0.]), ALTO - .002, .002)[0]; m_ = topo[0].mean(0); s = np.linspace(0, 1, 6)[:-1, None, None]
topo = np.concatenate([(topo[0] - m_) + ponta_ + (m_ - ponta_) * s, topo])
tiras_m = juntas(*[malha_da_tira(P) for P in (ligar(esq_, 1), ligar(dir2, -1), topo)])
prende = juntas(*[fivela(P[4].mean(0) + (x * .003, 0, 0), np.array([x, 0, 0.]), np.array([0, 0, 1.]), pesos(cabeca=1), .024, .026) for x, P in ((1, esq_), (-1, dir2))])
print("tiras: lado", esq_[4].mean(0).round(3), "nuca", esq_[-1].mean(0).round(3), "alto", topo[20].mean(0).round(3))
peca("mascara_beisebol", ("aco", juntas(*arames)), ("couro", fofas), ("kevlar", tiras_m), ("metal", prende))

# ------------------------------------------------------------ gravação
MATERIAIS = ["linha", "couro", "pano", "kevlar", "plastico", "espuma", "metal", "aco"]
METROS = {"linha": 1.0, "couro": .28, "pano": .16, "kevlar": .12, "plastico": .30, "espuma": .10, "metal": .06, "aco": .30}


def pintar(m, metros):
    """Projeta a trama pelos três lados: cada triângulo usa o lado para onde está virado."""
    p, n, W, t = m
    lado = np.abs(n[t].sum(1)).argmax(1); chave = (t * 3 + lado[:, None]).reshape(-1)
    u, novo = np.unique(chave, return_inverse=True); v, e = u // 3, u % 3
    uv = np.where((e == 0)[:, None], p[v][:, [2, 1]], np.where((e == 1)[:, None], p[v][:, [0, 2]], p[v][:, [0, 1]])) / metros
    cor = np.concatenate([np.clip(p[v] / 2 * (1, 1, 1) + (.5, 0, .5), 0, 1), sombra(m)[v][:, None]], 1)
    return p[v], n[v], uv, W[v], novo.reshape(-1, 3), cor


def sombra(m):
    """1 no meio da peça, menor junto das bordas: é a sujeira que se junta na costura."""
    p, n, W, t = m
    chave = np.unique(p.round(5), axis=0, return_inverse=True)[1].reshape(-1); s = chave[t]
    a = np.sort(np.concatenate([s[:, [0, 1]], s[:, [1, 2]], s[:, [2, 0]]]), 1)
    par, vezes = np.unique(a, axis=0, return_counts=True)
    longe = np.ones(chave.max() + 1); longe[par[vezes == 1].reshape(-1)] = .0
    for _ in range(2):
        novo = longe.copy()
        for x, y in ((0, 1), (1, 0)): np.minimum.at(novo, par[:, x], longe[par[:, y]] + .5)
        longe = np.minimum(novo, 1)
    return longe[chave]


class Costura(Gravador):
    def __init__(self, com_ossos):
        super().__init__(); self.j["materials"] = [{"name": m} for m in MATERIAIS]; self.ossos = com_ossos
        if com_ossos:
            # As malhas do personagem saem e os ossos mudam de número.
            novo = {k: i for i, k in enumerate(k for k, n in enumerate(G["nodes"]) if "mesh" not in n)}
            self.j["nodes"] = [{c: v for c, v in G["nodes"][k].items() if c in ("name", "translation", "rotation", "scale")} for k in novo]
            for k, i in novo.items():
                filhos = [novo[c] for c in G["nodes"][k].get("children", ()) if c in novo]
                if filhos: self.j["nodes"][i]["children"] = filhos
            self.j["scenes"][0]["nodes"] = [0]
            self.j["skins"] = [dict(G["skins"][0], joints=[novo[k] for k in JUNTAS], inverseBindMatrices=self.guarda(IB.reshape(-1, 16).astype("<f4"), "MAT4", 5126, None))]

    def guarda(self, x, tipo, comp, alvo):
        v = {"buffer": 0, "byteOffset": len(self.bruto), "byteLength": x.nbytes}
        if alvo: v["target"] = alvo
        self.j["bufferViews"].append(v); self.j["accessors"].append({"bufferView": len(self.j["bufferViews"]) - 1, "componentType": comp, "count": len(x), "type": tipo})
        self.bruto += x.tobytes(); return len(self.j["accessors"]) - 1

    def vestir(self, nome, partes, giro=None):
        pr, tri = [], 0
        tudo_ = np.concatenate([m[0] for _, m in partes])
        if giro is not None: tudo_ = tudo_ @ giro.T
        meio = np.array([(tudo_[:, 0].min() + tudo_[:, 0].max()) / 2, tudo_[:, 1].min(), (tudo_[:, 2].min() + tudo_[:, 2].max()) / 2])
        for mat, m in partes:
            p, n, uv, W, t, cor = pintar(m, METROS[mat]); tri += len(t)
            if not self.ossos: p, n = p @ giro.T - meio, n @ giro.T
            at = {"POSITION": self.por(p, np.float32, "VEC3", 34962), "NORMAL": self.por(n, np.float32, "VEC3", 34962), "TEXCOORD_0": self.por(uv, np.float32, "VEC2", 34962),
                  "COLOR_0": self.guarda(cor.astype("<f4"), "VEC4", 5126, 34962)}
            if self.ossos:
                W = separar(W.copy(), OSSOS); o = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, o, 1); w = (w / w.sum(1, keepdims=True)).astype("<f4")
                at["JOINTS_0"] = self.guarda(o.astype("<u2"), "VEC4", 5123, 34962); at["WEIGHTS_0"] = self.guarda(w, "VEC4", 5126, 34962)
            pr.append({"attributes": at, "indices": self.por(t.reshape(-1), np.uint32, "SCALAR", 34963), "material": MATERIAIS.index(mat)})
        self.j["meshes"].append({"name": nome, "primitives": pr})
        no = {"name": nome, "mesh": len(self.j["meshes"]) - 1}
        if self.ossos: no["skin"] = 0
        self.j["nodes"].append(no); k = len(self.j["nodes"]) - 1
        (self.j["nodes"][0]["children"] if self.ossos else self.j["scenes"][0]["nodes"]).append(k)
        print(f"  {nome}: {tri} triângulos, {(tudo_.max(0) - tudo_.min(0)).round(3).tolist()}")


vestido, solto = Costura(True), Costura(False)
deitado = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)      # de costas no chão, frente para cima
for nome, partes in pecas.items():
    vestido.vestir(nome, partes)
    if not nome.endswith("_manga"):
        todas = list(partes) + list(pecas.get(nome + "_manga", ()))
        # Pares de braço: no chão e na mochila, um fica ao lado do outro.
        vao = min(np.abs(m[0][:, 0]).min() for _, m in todas)
        if vao > .1: todas = [(mat, (m[0] - np.sign(m[0][:, :1]) * (vao - .02) * (1, 0, 0), *m[1:])) for mat, m in todas]
        solto.vestir(nome, todas, np.eye(3) if nome in ("mascara_beisebol", "gola_kevlar", "cachecol") else deitado)
vestido.salvar(PASTA / "traje.glb"); solto.salvar(PASTA / "itens_traje.glb")

# ------------------------------------------------------------ tecidos
def tecido(nome, origem, tinta, forca, sem):
    im, no = material(origem, 512, tinta=tinta)
    gasto(im, forca, sem, riscos=False).save(PASTA / f"{nome}.png", optimize=True)
    (no if isinstance(no, Image.Image) else Image.fromarray(no)).save(PASTA / f"{nome}_normal.png", optimize=True)


tecido("couro", "fabric_leather_01", (.155, .095, .062), .45, 101)
tecido("pano", "rough_linen", (.36, .13, .10), .35, 102)
tecido("kevlar", "denim_fabric_04", (.075, .080, .088), .30, 103)
