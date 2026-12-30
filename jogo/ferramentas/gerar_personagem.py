#!/usr/bin/env python3
"""Monta o protagonista: corpo do MakeHuman (CC0) com o rosto e a roupa da imagem de referência.

A imagem (referencias/protagonista.png) é projetada na frente do modelo. Costas e laterais, que
ela não mostra, são completadas com as mesmas cores.

Os dados não ficam no projeto. Para baixar (só arquivos, nada é executado):
    npm pack ara3d-data@1.4.0 && tar xzf ara3d-data-1.4.0.tgz
Uso, na pasta do jogo (precisa de numpy e Pillow):
    python3 ferramentas/gerar_personagem.py CAMINHO/package/assets

As malhas saem separadas por parte do corpo, para o traje poder cobrir cada uma.
Os ossos ficam alinhados com os eixos do modelo, o que simplifica animar por código.
"""
import gzip, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

DADOS = Path(sys.argv[1])
SAIDA = Path(__file__).resolve().parent.parent / "jogador" / "personagem"
ESCALA = 0.1  # o MakeHuman mede em decímetros

RACAS = {"caucasian": 1.0}
IDADES = {"young": 0.55, "old": 0.45}
MUSCULO = {"averagemuscle": 0.35, "maxmuscle": 0.65}
PESO = {"averageweight": 1.0}
ROUPA, CABELO, CILIO, OLHO, SAPATO = (
    "outfit_male_casualsuit01", "hair_short01", "eyelashes_eyelashes01", "eyes_low-poly", "shoes_shoes03")

LADOS = ("L", "R")
# Osso do jogo -> (pai, osso do MakeHuman que dá a posição)
OSSOS = {"quadril": (None, "root"), "coluna1": ("quadril", "spine04"), "coluna2": ("coluna1", "spine02"),
         "peito": ("coluna2", "spine01"), "pescoco": ("peito", "neck01"), "cabeca": ("pescoco", "head"),
         "queixo": ("cabeca", "jaw")}
for l in LADOS:
    OSSOS |= {f"olho_{l}": ("cabeca", f"eye.{l}"), f"palpebra_{l}": ("cabeca", f"orbicularis03.{l}"),
              f"ombro_{l}": ("peito", f"clavicle.{l}"), f"braco_{l}": (f"ombro_{l}", f"upperarm01.{l}"),
              f"antebraco_{l}": (f"braco_{l}", f"lowerarm01.{l}"), f"mao_{l}": (f"antebraco_{l}", f"wrist.{l}"),
              f"coxa_{l}": ("quadril", f"upperleg01.{l}"), f"canela_{l}": (f"coxa_{l}", f"lowerleg01.{l}"),
              f"pe_{l}": (f"canela_{l}", f"foot.{l}"), f"dedos_{l}": (f"pe_{l}", f"toe2-1.{l}")}
    for d in range(1, 6):
        for f in range(1, 4):
            OSSOS[f"dedo{d}{f}_{l}"] = (f"mao_{l}" if f == 1 else f"dedo{d}{f-1}_{l}", f"finger{d}-{f}.{l}")
NOMES = list(OSSOS)


def ler(nome):
    b = (DADOS / nome).read_bytes()
    if b[:2] == b"\x1f\x8b":
        b = gzip.decompress(b)
    n = struct.unpack("<I", b[4:8])[0]
    j = json.loads(b[8:8 + n])
    tipos = {"Uint32Array": "<u4", "Uint16Array": "<u2", "Uint8Array": "u1", "Float32Array": "<f4"}
    return j["meta"], {a["name"]: np.frombuffer(b, tipos[a["type"]], a["length"], 8 + n + a["offset"])
                       for a in j["arrays"]}


# --- Forma do corpo -------------------------------------------------------------------------
meta, base = ler("base.pack")
pos = base["positions"].reshape(-1, 3).astype(float).copy()
tmeta, alvos = ler("targets.pack")


def aplicar(nome, peso):
    if peso == 0.0 or nome not in tmeta["targets"]:
        return
    inicio, n, passo = tmeta["targets"][nome]
    s = slice(inicio, inicio + n)
    delta = np.stack([(alvos[e + "lo"][s].astype(np.uint16) | alvos[e + "hi"][s].astype(np.uint16) << 8)
                      for e in "xyz"], 1)
    # Índices e valores vêm como diferença em relação ao anterior; a soma dá a volta em 16 bits.
    delta = np.cumsum(delta.astype(np.int64), 0).astype(np.uint16).astype(np.int16) * passo
    pos[np.cumsum(alvos["idx"][s].astype(np.int64)).astype(np.uint16)] += delta * peso


for idade, wi in IDADES.items():
    for raca, wr in RACAS.items():
        aplicar(f"macrodetails/{raca}-male-{idade}", wi * wr)
    for m, wm in MUSCULO.items():
        for p, wp in PESO.items():
            w = wi * wm * wp
            aplicar(f"macrodetails/universal-male-{idade}-{m}-{p}", w)
            aplicar(f"macrodetails/proportions/male-{idade}-{m}-{p}-idealproportions", w * 0.5)
            aplicar(f"macrodetails/height/male-{idade}-{m}-{p}-maxheight", w * 0.0)

corpo = np.where(base["regions"] != 255)[0]


# --- Esqueleto e pesos ----------------------------------------------------------------------
def junta(nome):
    return pos[meta["joints"][nome]].mean(0)


pai_mh = {o["name"]: o["parent"] for o in meta["bones"]}
cabeca_mh = {o["name"]: o["head"] for o in meta["bones"]}
do_mh = {mh: jogo for jogo, (_, mh) in OSSOS.items()}
for l in LADOS:
    do_mh |= {f"toe{d}-1.{l}": f"dedos_{l}" for d in range(1, 6)}


def osso_jogo(nome):
    while nome not in do_mh:
        nome = pai_mh[nome]
    return NOMES.index(do_mh[nome])


mapa = np.array([osso_jogo(o["name"]) for o in meta["bones"]])
pesos = np.zeros((len(pos), len(NOMES)))
dono = np.repeat(np.arange(len(pos)), np.diff(base["wOff"].astype(int)))
np.add.at(pesos, (dono, mapa[base["wBone"]]), base["wVal"])
juntas = np.array([junta(cabeca_mh[mh]) for _, mh in OSSOS.values()])
for l in LADOS:
    juntas[NOMES.index(f"dedos_{l}")] = np.mean([junta(f"toe{d}-1.{l}____head") for d in range(1, 6)], 0)


# --- Malhas ---------------------------------------------------------------------------------
def normais(p, faces):
    n = np.zeros_like(p)
    t = np.concatenate([faces[:, [0, 1, 2]], faces[:, [0, 2, 3]]])
    c = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    for i in range(3):
        np.add.at(n, t[:, i], c)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def acessorio(arquivo):
    m, a = ler(f"proxies/{arquivo}.pack")
    ref, w = a["refs"].reshape(-1, 3), a["weights"].reshape(-1, 3)
    escala = np.array([abs(pos[v1, e] - pos[v2, e]) / d for e, (v1, v2, d) in enumerate(m["scale"])])
    p = (pos[ref] * w[..., None]).sum(1) + a["offsets"].reshape(-1, 3) * escala
    pw = np.maximum((pesos[ref] * w[..., None]).sum(1), 0.0)
    f = a["faceVerts"].reshape(-1, 4).copy().astype(int)
    u = a["faceUVs"].reshape(-1, 4).copy().astype(int)
    tri = a["faceSizes"] == 3
    f[tri, 3], u[tri, 3] = f[tri, 0], u[tri, 0]
    return dict(p=p, n=normais(p, f), w=pw, f=f, u=u, uv=a["uvs"].reshape(-1, 2).copy(), apaga=a["deleteVerts"])


def separar(m, faces):
    """Vértices únicos por posição + UV, triangulados."""
    f, u = m["f"][faces], m["u"][faces]
    par, inv = np.unique(np.stack([f.ravel(), u.ravel()], 1), axis=0, return_inverse=True)
    q = inv.reshape(-1, 4)
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    uv = m["uv"][par[:, 1]].copy()
    uv[:, 1] = 1.0 - uv[:, 1]
    return dict(p=m["p"][par[:, 0]], n=m["n"][par[:, 0]], w=m["w"][par[:, 0]], uv=uv, t=t)


def juntar(*partes):
    o, r = 0, {k: [] for k in ("p", "n", "w", "uv", "t")}
    if "cor" in partes[0]:
        r["cor"] = []
    for m in partes:
        for k in r:
            r[k].append(m[k] + (o if k == "t" else 0))
        o += len(m["p"])
    return {k: np.concatenate(v) for k, v in r.items()}


todas = base["faceVerts"].reshape(-1, 4).astype(int)
fu = base["faceUVs"].reshape(-1, 4).astype(int)
so_corpo = (base["regions"][todas] != 255).all(1)
pele = dict(p=pos, n=normais(pos, todas[so_corpo]), w=pesos, f=todas, u=fu, uv=base["uvs"].reshape(-1, 2))
roupa, cabelo, cilio, olho, bota = map(acessorio, (ROUPA, CABELO, CILIO, OLHO, SAPATO))


FOTO = np.asarray(Image.open(Path(__file__).resolve().parent / "referencias" / "protagonista.png").convert("RGB"), float) / 255


def tex(nome, modo="RGB", tam=None):
    im = Image.open(DADOS / "textures" / nome).convert(modo)
    return np.asarray(im if tam is None else im.resize(tam, Image.LANCZOS), float) / 255


def amostra(img, x, y):
    h, w = img.shape[:2]
    x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001)
    i, k = x.astype(int), y.astype(int)
    fx, fy = (x - i)[..., None], (y - k)[..., None]
    return ((img[k, i] * (1 - fx) + img[k, i + 1] * fx) * (1 - fy)
            + (img[k + 1, i] * (1 - fx) + img[k + 1, i + 1] * fx) * fy)


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ruido(x, y, semente):
    """Ruído suave em duas dimensões, de 0 a 1, com células de tamanho 1."""
    g = np.random.default_rng(semente).random((64, 64))
    i, k = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = suave(0, 1, x - i), suave(0, 1, y - k)
    v = lambda a, b: g[(k + b) % 64, (i + a) % 64]
    return (v(0, 0) * (1 - fx) + v(1, 0) * fx) * (1 - fy) + (v(0, 1) * (1 - fx) + v(1, 1) * fx) * fy


def salvar(nome, img):
    Image.fromarray((np.clip(img, 0, 1) * 255).astype("u1")).save(SAIDA / nome, optimize=True)


def assar(m, tam, extra=None):
    """Para cada ponto da textura: posição e normal no modelo, e o triângulo de onde veio."""
    P, N, F = np.zeros((tam, tam, 3)), np.zeros((tam, tam, 3)), np.full((tam, tam), -1)
    E = np.zeros((tam, tam, 3))
    uv = m["uv"] * tam - 0.5
    for i, t in enumerate(m["t"]):
        a, b, c = uv[t]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1, tam - 1)
        if abs(area) < 1e-9 or x1 < x0 or y1 < y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / area
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / area
        w = np.stack([1 - w1 - w2, w1, w2], 2)
        dentro = w.min(2) >= -0.02
        P[y0:y1 + 1, x0:x1 + 1][dentro] = (w @ m["p"][t])[dentro]
        N[y0:y1 + 1, x0:x1 + 1][dentro] = (w @ m["n"][t])[dentro]
        F[y0:y1 + 1, x0:x1 + 1][dentro] = i
        if extra is not None:
            E[y0:y1 + 1, x0:x1 + 1][dentro] = (w @ extra[t])[dentro]
    return P, N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9), F, E


def sangrar(img, cheio, vezes=10):
    """Estica as bordas para fora, senão a cor do fundo aparece nas costuras."""
    img, cheio = img.copy(), cheio.copy()
    for _ in range(vezes):
        soma, n = np.zeros_like(img), np.zeros(cheio.shape)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            viz = np.roll(cheio, (dy, dx), (0, 1))
            soma += np.roll(img, (dy, dx), (0, 1)) * viz[..., None]
            n += viz
        novo = ~cheio & (n > 0)
        img[novo] = soma[novo] / n[novo][:, None]
        cheio |= novo
    img[~cheio] = img[cheio].mean(0)
    return img


def normal_do_relevo(cinza, forca, raio):
    """Poros, rugas e dobras: o detalhe fino da imagem vira relevo."""
    im = Image.fromarray((np.clip(cinza, 0, 1) * 255).astype("u1"))
    h = np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)), float) - np.asarray(im.filter(ImageFilter.GaussianBlur(raio)), float)
    h /= 255
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
    n = np.stack([-gx, gy, np.ones_like(h)], 2)
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


# --- Rosto: pontos do modelo e os mesmos pontos no recorte ampliado da imagem ----------
topo = pos[corpo, 1].max()
MARCAS = np.array([
    # vértice do MakeHuman, x e y na imagem (recorte ampliado 4x, a partir de x=440)
    (1317, 268, 527), (8009, 478, 531), (12, 228, 524), (6796, 512, 533)
   , (4867, 318, 535), (11485, 428, 537), (297, 372, 638), (311, 376, 678)
   , (287, 318, 642), (7056, 430, 645), (513, 380, 755), (407, 312, 752)
   , (7167, 445, 755), (204, 262, 490), (6979, 490, 490), (735, 188, 752)
   , (7455, 618, 752), (5754, 182, 525), (12351, 604, 531), (780, 370, 900)
   , (5192, 378, 335), (239, 250, 350), (7010, 510, 345)])
m2 = pos[MARCAS[:, 0]][:, :2]
alvo2 = MARCAS[:, 1:] / 4 + (440, 0)


def nucleo(d):
    return np.where(d > 1e-9, d * d * np.log(np.maximum(d, 1e-9)), 0)


_n = len(m2)
_L = np.zeros((_n + 3, _n + 3))
_L[:_n, :_n] = nucleo(np.linalg.norm(m2[:, None] - m2[None], axis=2)) + np.eye(_n) * 2e-3
_L[:_n, _n:] = np.c_[np.ones(_n), m2]
_L[_n:, :_n] = _L[:_n, _n:].T
_coef = np.linalg.solve(_L, np.r_[alvo2, np.zeros((3, 2))])


def rosto_na_foto(x, y):
    q = np.stack([x, y], -1)
    r = _coef[_n] + x[..., None] * _coef[_n + 1] + y[..., None] * _coef[_n + 2]
    for i in range(_n):
        r += nucleo(np.linalg.norm(q - m2[i], axis=-1))[..., None] * _coef[i]
    return r


# --- Roupa: encurta mangas e calça, com a barra dobrada -------------------------------------
J = {n: juntas[i] for i, n in enumerate(NOMES)}
grupo_osso = np.array([1 if n[:-2] in ("braco", "antebraco", "mao") or n.startswith("dedo") and n[4].isdigit()
                       else 2 if n[:-2] in ("coxa", "canela", "pe", "dedos") else 0 for n in NOMES])


def grupo(w):
    """0 tronco, 1 braços, 2 pernas."""
    return np.stack([w[:, grupo_osso == g].sum(1) for g in range(3)], 1).argmax(1)


def membro(p, nomes):
    """Posição num membro: t (0, 1, 2 nas juntas), ângulo (0 frente, + à direita de quem vê) e raio."""
    lado = np.where(p[..., 0] > 0, "L", "R")
    t, ang, raio = np.zeros(p.shape[:-1]), np.zeros(p.shape[:-1]), np.zeros(p.shape[:-1])
    for l in LADOS:
        a, b, c = (J[f"{n}_{l}"] for n in nomes)
        s = lado == l
        q = p[s]
        t1 = ((q - a) @ (b - a)) / ((b - a) @ (b - a))
        t2 = ((q - b) @ (c - b)) / ((c - b) @ (c - b))
        baixo = t2 > 0
        t[s] = np.where(baixo, 1 + t2, np.minimum(t1, 1))
        eixo = np.where(baixo[:, None], c - b, b - a)
        eixo = eixo / np.linalg.norm(eixo, axis=1, keepdims=True)
        r = q - np.where(baixo[:, None], b + t2[:, None] * (c - b), a + t1[:, None] * (b - a))
        frente = np.array([0, 0, 1.0]) - eixo * eixo[:, 2:]
        frente /= np.linalg.norm(frente, axis=1, keepdims=True)
        direita = np.cross(frente, -eixo) * -1.0
        direita *= np.sign(direita[:, :1])
        ang[s] = np.arctan2((r * direita).sum(1), (r * frente).sum(1))
        raio[s] = np.linalg.norm(r, axis=1)
    return t, ang, raio


BRACO, PERNA = ("braco", "antebraco", "mao"), ("coxa", "canela", "pe")
CORTE_MANGA, CORTE_CALCA = 1.2, 1.70
gv = grupo(roupa["w"])
tb, tp = membro(roupa["p"], BRACO)[0], membro(roupa["p"], PERNA)[0]
fora = (gv == 1) & (tb > CORTE_MANGA) | (gv == 2) & (tp > CORTE_CALCA)
guarda = ~fora[roupa["f"]].any(1)
engorda = np.where(gv == 1, 0.05 + 0.14 * suave(CORTE_MANGA - 0.22, CORTE_MANGA - 0.17, tb),
                   np.where(gv == 2, 0.05 + 0.13 * suave(0.2, 0.6, tp) + 0.12 * suave(CORTE_CALCA - 0.1, CORTE_CALCA - 0.06, tp), 0.03))
roupa["p"] = roupa["p"] + roupa["n"] * engorda[:, None]

# Bota: a meia do sapato vira o cano de couro.
cano = suave(-7.45, -7.1, bota["p"][:, 1] - pos[corpo, 1].min() - 8.19)
bota["p"] = bota["p"] + bota["n"] * (0.02 + 0.13 * cano)[:, None]

# O que a roupa cobre não entra no jogo: nem malha, nem textura.
regiao = np.sort(base["regions"][todas], axis=1)[:, 1]
centro = pos[todas].mean(1)
t_pele = membro(centro, BRACO)[0]
visivel = so_corpo & (np.isin(regiao, (0, 1)) | (regiao == 6) | (regiao == 5) & (t_pele > 1.02)
                      | (regiao == 2) & (centro[:, 1] > 5.9) & (centro[:, 2] > 0) & (abs(centro[:, 0]) < 0.9))
partes = {"cabeca": visivel & np.isin(regiao, (0, 1, 2)), "bracos": visivel & np.isin(regiao, (5, 6))}
malhas = {k: separar(pele, v) for k, v in partes.items()}
malhas["roupa"] = separar(roupa, guarda)


# --- Bolsa, bolsos e relógio ----------------------------------------------------------------
def caixa(centro, meio, osso, quadro, gira=0.0, n=10):
    """Caixa de cantos arredondados; todas as faces usam o mesmo quadro da textura."""
    p, uv, t = [], [], []
    for eixo in range(3):
        for s in (-1, 1):
            o = len(p)
            for i in range(n + 1):
                for k in range(n + 1):
                    v = np.zeros(3)
                    a, b = [(2, 1), (0, 2), (0, 1)][eixo]
                    v[eixo], v[a], v[b] = s, 2 * i / n - 1, 2 * k / n - 1
                    v = np.sign(v) * abs(v) ** 0.8
                    v = v / (abs(v) ** 7).sum() ** (1 / 7)
                    p.append(v)
                    uv.append((i / n, 1 - k / n))
            for i in range(n):
                for k in range(n):
                    q = [o + i * (n + 1) + k, o + (i + 1) * (n + 1) + k, o + (i + 1) * (n + 1) + k + 1, o + i * (n + 1) + k + 1]
                    t += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    p, t = np.array(p), np.array(t)
    c, s_ = np.cos(gira), np.sin(gira)
    nn = np.sign(p) * abs(p) ** 6 / np.array(meio)
    rot = np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1]])
    inverte = (np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]) * p[t[:, 0]]).sum(1) < 0
    t[inverte] = t[inverte][:, ::-1]
    p, nn = (p * meio) @ rot.T + centro, nn @ rot.T
    w = np.zeros((len(p), len(NOMES)))
    w[:, NOMES.index(osso)] = 1
    x, y, lx, ly = quadro
    return dict(p=p, n=nn / np.linalg.norm(nn, axis=1, keepdims=True), w=w, uv=np.array(uv) * (lx, ly) + (x, y), t=t)


def pulseira(l, quadro, n=24):
    a, b = J[f"antebraco_{l}"], J[f"mao_{l}"]
    e = (b - a) / np.linalg.norm(b - a)
    c = a + (b - a) * 0.90
    perto = pos[corpo][abs((pos[corpo] - c) @ e) < 0.12]
    perto = perto[np.linalg.norm(perto - c, axis=1) < 0.8]
    c = c + (perto - c).mean(0) - e * ((perto - c).mean(0) @ e)
    f = np.cross(e, [0, 1.0, 0]); f /= np.linalg.norm(f)
    g_ = np.cross(e, f)
    p, nn, uv, t = [], [], [], []
    d = perto - c
    for i in range(n + 1):
        th = i / n * 2 * np.pi
        dir_ = f * np.cos(th) + g_ * np.sin(th)
        r = np.quantile(d @ dir_, 0.97) + 0.03
        for k, (x, alt) in enumerate(((-.11, 0), (-.09, .05), (.09, .05), (.11, 0))):
            p.append(c + e * x + dir_ * (r + alt)); nn.append(dir_ + e * x * 3); uv.append((i / n, k / 3))
    for i in range(n):
        for k in range(3):
            q = [i * 4 + k, i * 4 + k + 1, i * 4 + k + 5, i * 4 + k + 4]
            t += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    p, nn, t = np.array(p), np.array(nn), np.array(t)
    if (np.cross(p[t[0, 1]] - p[t[0, 0]], p[t[0, 2]] - p[t[0, 0]]) @ nn[0]) < 0:
        t = t[:, ::-1]
    # Costas do pulso: lado de fora, para cima.
    cima = np.array([.6, .8, 0]) * (1 if l == "L" else -1, 1, 1)
    cima -= e * (cima @ e); cima /= np.linalg.norm(cima)
    w = np.zeros((len(p), len(NOMES))); w[:, NOMES.index(f"antebraco_{l}")] = 1
    x, y, lx, ly = quadro
    faixa = dict(p=p, n=nn / np.linalg.norm(nn, axis=1, keepdims=True), w=w, uv=np.array(uv) * (lx, ly * .3) + (x, y + ly * .7), t=t)
    r = np.quantile(d @ cima, 0.97) + 0.07
    v = np.cross(cima, e)
    mp, mt, muv = [c + cima * (r + .07)], [], [(.5, .35)]
    for i in range(20):
        th = i / 20 * 2 * np.pi
        dd = e * np.cos(th) + v * np.sin(th)
        mp += [c + cima * (r + .07) + dd * .17, c + cima * r + dd * .2, c + cima * (r - .1) + dd * .2]
        q = np.array([np.cos(th), np.sin(th)])
        muv += [tuple((.5, .35) + q * (.42, .29)), tuple((.5, .35) + q * (.5, .35)), tuple((.5, .35) + q * (.48, .33))]
        a0, b0 = 1 + i * 3, 1 + (i + 1) % 20 * 3
        mt += [[0, a0, b0], [a0, a0 + 1, b0 + 1], [a0, b0 + 1, b0], [a0 + 1, a0 + 2, b0 + 2], [a0 + 1, b0 + 2, b0 + 1]]
    mp, mt = np.array(mp), np.array(mt)
    n_ = np.cross(mp[mt[0, 1]] - mp[0], mp[mt[0, 2]] - mp[0])
    if n_ @ cima < 0:
        mt = mt[:, ::-1]
    mn = np.zeros_like(mp); np.add.at(mn, mt.ravel(), np.repeat(np.cross(mp[mt[:, 1]] - mp[mt[:, 0]], mp[mt[:, 2]] - mp[mt[:, 0]]), 3, 0))
    mw = np.zeros((len(mp), len(NOMES))); mw[:, NOMES.index(f"antebraco_{l}")] = 1
    return juntar(faixa, dict(p=mp, n=mn / np.linalg.norm(mn, axis=1, keepdims=True), w=mw, uv=np.array(muv) * (lx, ly) + (x, y), t=mt))


def na_coxa(l, t, para_fora):
    """Ponto na superfície de fora da calça, na altura t da coxa."""
    tt, ang, _ = membro(roupa["p"], PERNA)
    sinal = 1 if l == "L" else -1
    s = (gv == 2) & (np.sign(roupa["p"][:, 0]) == sinal) & (abs(tt - t) < .06) & (abs(ang - sinal * np.pi / 2) < .5)
    return roupa["p"][s].mean(0) + np.array([sinal * para_fora, 0, 0])


sola = separar(bota, slice(None))
sola["uv"] = sola["uv"] * (0.5, 1)
QUADROS = {"bolsa": (.52, .02, .2, .46), "bolso_L": (.76, .02, .2, .46), "bolso_R": (.52, .52, .2, .46), "relogio": (.76, .52, .22, .46)}
quadril_x = roupa["p"][(gv != 1) & (abs(roupa["p"][:, 1] - 1.6) < .15)][:, 0].max()
malhas["botas"] = juntar(
    sola,
    caixa(np.array([quadril_x + .16, 1.45, .25]), (.24, .72, .4), "quadril", QUADROS["bolsa"], -.06),
    caixa(na_coxa("L", .52, .05), (.2, .82, .46), "coxa_L", QUADROS["bolso_L"], .07),
    caixa(na_coxa("R", .48, .05), (.2, .82, .46), "coxa_R", QUADROS["bolso_R"], -.07))
malhas["relogio"] = pulseira("L", QUADROS["relogio"])  # à parte: também aparece em primeira pessoa
malhas["olhos"] = separar(olho, slice(None))


# --- Barba: camadas finas, cada uma com menos fios que a anterior ---------------------------
def no_atlas(m, x, y, w, h):
    s = separar(m, slice(None))
    s["uv"] = np.clip(s["uv"], 0.002, 0.998) * (w, h) + (x, y)
    s["cor"] = np.ones((len(s["p"]), 4))
    return s


EIXO_Z = .45
cabeca_v = corpo[(base["regions"][corpo] == 0) & (abs(pos[corpo, 0]) < .74) & (pos[corpo, 2] > EIXO_Z)]
cabeca_v = cabeca_v[(pele["n"][cabeca_v] * (pos[cabeca_v] - (0, 0, EIXO_Z)) * (1, 0, 1)).sum(1) > 0.0]
cth = np.arctan2(pos[cabeca_v, 0], pos[cabeca_v, 2] - EIXO_Z)
crr = np.hypot(pos[cabeca_v, 0], pos[cabeca_v, 2] - EIXO_Z)
Y_OLHO, Y_BOCA = m2[0, 1], m2[10, 1]
Y_QUEIXO = pos[corpo][(abs(pos[corpo, 0]) < .1) & (pos[corpo, 2] > 1.0) & (base["regions"][corpo] == 0)][:, 1].min()
TH_MAX = np.radians(84)


def limite_barba(th):
    """Altura de cima da barba: bigode no centro, bochecha baixa, costeleta perto da orelha."""
    g = abs(np.degrees(th))
    return Y_BOCA + np.interp(g, [0, 14, 24, 34, 48, 62, 74, 84], [.20, .18, .10, .0, .10, .36, .62, .78])


COL, LIN, CAMADAS = 30, 12, 6
barba = []
for k in range(CAMADAS):
    fora_ = k / (CAMADAS - 1)
    pts, uvs = [], []
    for i in range(COL + 1):
        th = (2 * i / COL - 1) * TH_MAX
        frente = np.cos(np.clip(th * 1.05, -np.pi / 2, np.pi / 2)) ** 1.6
        cima, baixo = limite_barba(th), Y_QUEIXO - .02 - .34 * frente + .5 * suave(.75, 1.4, abs(th))
        for q in range(LIN + 1):
            v = q / LIN
            y = cima + (baixo - cima) * v
            d2 = ((cth - th) * .7) ** 2 + (pos[cabeca_v, 1] - max(y, Y_QUEIXO + .16)) ** 2
            perto = np.argsort(d2)[:20]
            perto = perto[crr[perto] > crr[perto].max() * .93][:6]  # ignora o lado de dentro da boca
            w_ = 1 / (d2[perto] + 1e-3)
            r = (crr[perto] * w_).sum() / w_.sum()
            queda = np.clip((Y_QUEIXO + .16 - y) / .52, 0, 1)
            grossura = (.010 + .035 * suave(0, .25, v) + .10 * frente * suave(.35, .7, v)) * (1 - queda ** 3)
            r -= .05 * suave(.7, 1.2, abs(th))
            r = r * (1 - .42 * queda ** 2.2) + .012 + grossura * (.35 + fora_)
            pts.append((np.sin(th) * r, y - .03 * fora_ * v, EIXO_Z + np.cos(th) * r))
            uvs.append((.5 + .5 * i / COL, .5 * v))
    p = np.array(pts)
    q = np.array([[i * (LIN + 1) + a, i * (LIN + 1) + a + 1, (i + 1) * (LIN + 1) + a + 1, (i + 1) * (LIN + 1) + a]
                  for i in range(COL) for a in range(LIN)])
    n_ = normais(p, q)
    w = np.zeros((len(p), len(NOMES)))
    w[:, NOMES.index("cabeca")] = 1
    cor = np.ones((len(p), 4))
    cor[:, :3] = .55 + .45 * fora_
    cor[:, 3] = 1 - .62 * fora_
    barba.append(dict(p=p, n=n_, w=w, uv=np.array(uvs), cor=cor,
                      t=np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])))
cabelo["p"] = cabelo["p"] + cabelo["n"] * .03
malhas["pelos"] = juntar(no_atlas(cabelo, 0, 0, .5, 1), *barba, no_atlas(cilio, .5, .5, .5, .5))

# --- GLB ------------------------------------------------------------------------------------
chao = bota["p"][:, 1].min()
vira = np.array([-1.0, 1.0, -1.0])  # a frente do jogo é -Z


def espaco(p):
    return ((p - (0, chao, 0)) * ESCALA * vira).astype("<f4")


buf, vistas, acess = bytearray(), [], []


def guardar(a, tipo, comp, alvo=None):
    while len(buf) % 4:
        buf.append(0)
    vistas.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes} | ({"target": alvo} if alvo else {}))
    buf.extend(a.tobytes())
    d = {"bufferView": len(vistas) - 1, "componentType": comp, "count": len(a), "type": tipo}
    if tipo == "VEC3":
        d |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
    acess.append(d)
    return len(acess) - 1


j = espaco(juntas)
nos = [{"name": "personagem", "children": [1] + list(range(1 + len(NOMES), 1 + len(NOMES) + len(malhas)))}]
for i, n in enumerate(NOMES):
    p = OSSOS[n][0]
    t = j[i] - (j[NOMES.index(p)] if p else 0)
    filhos = [1 + k for k, o in enumerate(NOMES) if OSSOS[o][0] == n]
    nos.append({"name": n, "translation": [float(x) for x in t]} | ({"children": filhos} if filhos else {}))
inversas = np.tile(np.eye(4, dtype="<f4"), (len(NOMES), 1, 1))
inversas[:, 3, :3] = -j
ibm = guardar(inversas.reshape(-1, 16), "MAT4", 5126)
gm, total = [], 0
for nome, m in malhas.items():
    ordem = np.argsort(-m["w"], axis=1)[:, :4]
    w = np.take_along_axis(m["w"], ordem, 1)
    w = (w / w.sum(1, keepdims=True)).astype("<f4")
    ordem = np.where(w > 0, ordem, 0).astype("<u2")
    gm.append({"name": nome, "primitives": [{"attributes": {
        "POSITION": guardar(espaco(m["p"]), "VEC3", 5126, 34962),
        "NORMAL": guardar((m["n"] * vira).astype("<f4"), "VEC3", 5126, 34962),
        "TEXCOORD_0": guardar(m["uv"].astype("<f4"), "VEC2", 5126, 34962),
        "TEXCOORD_1": guardar(m["uv"].astype("<f4"), "VEC2", 5126, 34962),  # trama fina, repetida pelo material
        "JOINTS_0": guardar(ordem, "VEC4", 5123, 34962), "WEIGHTS_0": guardar(w, "VEC4", 5126, 34962)}
        | ({"COLOR_0": guardar(m["cor"].astype("<f4"), "VEC4", 5126, 34962)} if "cor" in m else {}),
        "indices": guardar(m["t"].astype("<u4").reshape(-1), "SCALAR", 5125, 34963)}]})
    nos.append({"name": "malha_" + nome, "mesh": len(gm) - 1, "skin": 0})
    total += len(m["t"])
    print(f"{nome}: {len(m['t'])} triângulos")
while len(buf) % 4:
    buf.append(0)
g = {"asset": {"version": "2.0", "generator": "gerar_personagem.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
     "nodes": nos, "meshes": gm, "skins": [{"inverseBindMatrices": ibm, "skeleton": 1,
     "joints": list(range(1, 1 + len(NOMES)))}], "accessors": acess, "bufferViews": vistas,
     "buffers": [{"byteLength": len(buf)}]}
txt = json.dumps(g, separators=(",", ":")).encode()
txt += b" " * (-len(txt) % 4)
(SAIDA / "personagem.glb").write_bytes(
    struct.pack("<4sII", b"glTF", 2, 28 + len(txt) + len(buf)) + struct.pack("<II", len(txt), 0x4E4F534A) + txt
    + struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))
altura = (topo - chao) * ESCALA
print(f"total: {total} triângulos, {len(NOMES)} ossos, altura {altura:.2f} m")


# --- Textura da pele ------------------------------------------------------------------------
def faixas(tabela, x):
    t = np.array(tabela, float)
    return [np.interp(x, t[:, 0], t[:, i]) for i in range(1, t.shape[1])]


TAM = 2048
junta_pele = juntar(malhas["cabeca"], malhas["bracos"])
P, N, F, _ = assar(junta_pele, TAM)
cheio = F >= 0
clara = tex("skin_middleage_caucasian_male.jpg", tam=(TAM, TAM))
# Leva a pele do MakeHuman para o tom da imagem.
pele_foto = np.concatenate([FOTO[95:118, 520:570].reshape(-1, 3), FOTO[142:160, 552:585].reshape(-1, 3)])
rosto_mh = cheio & (abs(P[..., 0]) < .4) & (abs(P[..., 1] - (Y_OLHO - .22)) < .2) & (N[..., 2] > .5)
tom = np.median(pele_foto, 0) / np.median(clara[rosto_mh], 0)
cor = np.clip(clara * tom, 0, 1) ** 1.12
cor = cor * .88 + cor.mean(2, keepdims=True) * .12
velho = ruido(P[..., 0] * 9 + P[..., 2] * 7, P[..., 1] * 9, 5) * .6 + ruido(P[..., 0] * 31 + P[..., 2] * 23, P[..., 1] * 31, 6) * .4
cor *= (.93 - .09 * suave(.35, .85, velho))[..., None]
xy = rosto_na_foto(P[..., 0], P[..., 1])
f = FOTO.copy()
for ex, ey in ((507, 132), (559.5, 133)):  # os olhos são peças de verdade; tira os pintados
    yy, xx = np.mgrid[0:f.shape[0], 0:f.shape[1]]
    a = suave(1.25, .8, np.hypot((xx - ex) / 9.5, (yy - ey) / 4.0))[..., None]
    f = f * (1 - a) + np.array([.30, .17, .13]) * a
frente = amostra(f, xy[..., 0], xy[..., 1])
brilho = frente.mean(2)
usa = (suave(.12, .5, N[..., 2]) * suave(.74, .58, abs(P[..., 0]))
       * suave(Y_QUEIXO - .05, Y_QUEIXO + .15, P[..., 1]) * suave(Y_OLHO + .66, Y_OLHO + .5, P[..., 1]) * suave(.012, .035, brilho)
       * np.maximum(suave(Y_BOCA - .25, Y_BOCA - .05, P[..., 1]), suave(.5, .3, abs(P[..., 0]))))
usa = np.where(cheio, usa, 0)[..., None]
# Cabelo pintado na testa da imagem não serve de pele.
cinzento = suave(.17, .09, frente.max(2) - frente.min(2)) * suave(Y_OLHO + .33, Y_OLHO + .45, P[..., 1])
usa *= 1 - cinzento[..., None]
cor = cor * (1 - usa) + np.clip(frente * 1.1, 0, 1) * usa
# Camiseta escura por baixo da camisa aberta.
gola = suave(.0, .05, J["pescoco"][1] - .55 + .5 * P[..., 0] ** 2 - P[..., 1]) * (abs(P[..., 0]) < 1.0) * (P[..., 1] > 5)
cor = cor * (1 - gola[..., None]) + np.array([.10, .10, .09]) * gola[..., None]
# Braços vividos: veias, pelos, manchas de sol, arranhões e sujeira entre os dedos.
t_, ang_, _ = membro(P, BRACO)
no_braco = (abs(P[..., 0]) > 1.6) & (P[..., 1] < 7.2)
antebraco = no_braco * suave(.8, 1.05, t_) * suave(2.02, 1.9, t_)
q = P[..., 0] * 1.7 + P[..., 2] * 1.3
veia = 1 - abs(ruido(q * 2.2 + 3 * ruido(q, P[..., 1] * 1.1, 41), P[..., 1] * 1.1, 42) * 2 - 1)
veia = suave(.9, .99, veia) * no_braco * suave(-.2, .35, -N[..., 2] * .3 + abs(N[..., 0]))
fio = suave(.72, .90, ruido(ang_ * 62 + t_ * 14, t_ * 34, 43)) * suave(.3, .7, ruido(ang_ * 5, t_ * 7, 52)) * antebraco * suave(-.5, .3, abs(N[..., 0]))
mancha = suave(.66, .82, ruido(P[..., 0] * 13 + P[..., 2] * 9, P[..., 1] * 13, 44)) * no_braco
risco = 1 - abs(ruido(P[..., 0] * 3 + P[..., 1] * 2.3, P[..., 1] * .9 - P[..., 0] * 2 + P[..., 2], 45) * 2 - 1)
risco = suave(.975, .995, risco) * antebraco * suave(.5, .7, ruido(P[..., 1] * 3, q * 3, 46))
suja = ruido(q * 2.3, P[..., 1] * 2.3, 47) * .55 + ruido(q * 9, P[..., 1] * 9, 48) * .3 + ruido(q * 33, P[..., 1] * 33, 49) * .15
suja = suave(.46, .72, suja) * (no_braco * .75 + .45 * (P[..., 2] < 0) * (~no_braco))
rubor = no_braco * suave(1.95, 2.15, t_) * .5
for peso, tinta in ((mancha * .30, (.40, .22, .14)), (rubor * .15, (.62, .34, .26)), (veia * .22, (.40, .34, .33)),
                    (fio * .32, (.24, .17, .12)), (risco * .55, (.42, .14, .10)), (suja * .42, (.20, .145, .10))):
    cor = cor * (1 - peso[..., None]) + np.array(tinta) * peso[..., None]
# A foto deixa o rosto quente; nas mãos o mesmo tom ficaria vermelho demais.
bronze = (cor.mean(2, keepdims=True) * np.array([1.26, .97, .77]) * 1.12)
cor = np.where(no_braco[..., None], cor * .15 + bronze * .85, cor)
relevo_pele = veia * .22 + fio * .05 - risco * .15
cor = sangrar(cor, cheio)
relevo = normal_do_relevo(clara.mean(2) * .5 + cor.mean(2) * .5 + relevo_pele, 5.0, 7)
relevo[~cheio] = (.5, .5, 1)
# Testa, nariz e maçãs do rosto suados; sujeira e barba foscas.
oleoso = suave(.45, .75, ruido(P[..., 0] * 5, P[..., 1] * 5, 50)) * .12 + (P[..., 1] > Y_OLHO - .3) * suave(.6, .95, N[..., 2]) * .13
rugosa = np.where(cheio, .66 - oleoso + .22 * suja + .12 * (ruido(P[..., 0] * 40, P[..., 1] * 40, 51) - .5), .66)
Image.fromarray((np.clip(rugosa, 0, 1) * 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(SAIDA / "pele_rugosidade.png", optimize=True)
reduz = lambda im, t=1024: np.asarray(Image.fromarray((np.clip(im, 0, 1) * 255).astype("u1")).resize((t, t), Image.LANCZOS), float) / 255
salvar("pele.png", reduz(cor, 2048))
salvar("pele_normal.png", relevo)

# --- Textura da roupa -----------------------------------------------------------------------
m = malhas["roupa"]
P, N, F, E = assar(m, TAM, np.stack([m["w"][:, grupo_osso == g].sum(1) for g in range(3)], 1))
cheio = F >= 0
gt = E.argmax(2)
orig = tex(ROUPA + ".jpg", tam=(TAM, TAM)).mean(2)
im = Image.fromarray((sangrar(orig[..., None].repeat(3, 2), cheio, 24)[..., 0] * 255).astype("u1"))
dobras = np.clip((np.asarray(im, float) + 12) / (np.asarray(im.filter(ImageFilter.GaussianBlur(45)), float) + 12), .5, 1.6)
x, y, z = P[..., 0], P[..., 1], P[..., 2]
# Tronco: altura do modelo -> altura na imagem -> bordas esquerda e direita na imagem.
iy = np.interp(y, [-1, .9, 2.2, 2.45, 2.75, 5.5, 6.66, 7.74], [860, 745, 628, 600, 572, 365, 285, 205])
esq, dir_ = faixas([(205, 480, 610), (240, 432, 688), (285, 396, 722), (350, 402, 698), (450, 408, 688),
                    (570, 414, 680), (628, 408, 686), (745, 386, 704), (860, 372, 712)], iy)
tronco = grupo(roupa["w"]) != 1
alt = np.arange(-1, 7.4, .3)
larg = [np.quantile(abs(roupa["p"][tronco & (abs(roupa["p"][:, 1] - a) < .3), 0]), .98) for a in alt]
s = np.clip(x / np.interp(y, alt, larg), -1, 1)
ix = (esq + dir_) / 2 + (dir_ - esq) / 2 * s * .95


def lado_membro(ang):
    s = ang / (np.pi / 2)
    return np.where(abs(s) > 1, np.sign(s) * (2 - abs(s)), s)  # atrás, a imagem volta espelhada


t, ang, _ = membro(P, PERNA)
s = lado_membro(ang) * .86
d = x > 0
py = np.interp(t, [0, .2, 1, CORTE_CALCA], [661, 745, 935, 1200])
e1, d1 = faixas([(661, 400, 540), (745, 396, 525), (800, 388, 514), (920, 368, 494), (1000, 374, 500),
                 (1100, 376, 488), (1165, 364, 514), (1200, 374, 506)], py)
e2, d2 = faixas([(661, 540, 690), (745, 528, 694), (800, 542, 704), (920, 556, 706), (1000, 566, 692),
                 (1100, 576, 706), (1165, 576, 710), (1200, 592, 686)], py)
px = np.where(d, (e2 + d2) / 2 + (d2 - e2) / 2 * s, (e1 + d1) / 2 + (d1 - e1) / 2 * s)
k = suave(1.1, .1, y) * (gt == 2)
ix, iy = ix * (1 - k) + px * k, iy * (1 - k) + py * k
t, ang, _ = membro(P, BRACO)
# Gira a imagem no braço do emblema, para ele aparecer inteiro do lado de fora.
ang = np.where(d, (ang - .6 + np.pi) % (2 * np.pi) - np.pi, ang)
s = lado_membro(ang) * .84
ex, ey, dx, dy = faixas([(0, 385, 255, 420, 300), (.35, 368, 330, 412, 350), (.7, 345, 400, 408, 420),
                         (1, 325, 470, 400, 485), (CORTE_MANGA, 312, 522, 396, 546)], t)
Ex, Ey, Dx, Dy = faixas([(0, 690, 300, 735, 255), (.35, 692, 350, 760, 310), (.7, 696, 420, 780, 400),
                         (1, 712, 490, 803, 470), (CORTE_MANGA, 726, 552, 814, 522)], t)
b = gt == 1
w = (s + 1) / 2
ix = np.where(b, np.where(d, Ex + (Dx - Ex) * w, ex + (dx - ex) * w), ix)
iy = np.where(b, np.where(d, Ey + (Dy - Ey) * w, ey + (dy - ey) * w), iy)
frente = amostra(FOTO, ix, iy)

# Costas do tronco: mesmas cores, com os suspensórios cruzando para trás.
caqui, verde, tira = np.array([.66, .55, .41]), np.array([.20, .245, .225]), np.array([.115, .13, .13])
sint = np.where((y > 5.75)[..., None], caqui, verde) * dobras[..., None]
sint = np.where((gt == 1)[..., None], caqui * 1.22 * dobras[..., None], sint)
costura = abs(y - 5.75) < .025
sint[costura] *= .55
centro_tira = np.interp(y, [2.4, 4.6, 7.6], [.95, .55, .95])
dist = abs(abs(x) - centro_tira)
na_tira = (dist < .19) & (y > 2.6) & (gt == 0)
sint[na_tira] = (tira * (.85 + .3 * dobras[..., None]))[na_tira]
sint[(abs(dist - .165) < .012) & na_tira] *= 1.7
sint[(dist >= .19) & (dist < .23) & (y > 2.6) & (gt == 0)] *= .7
cinto = (abs(y - 2.42) < .17) & (gt != 1)
sint[cinto] = (tira * dobras[..., None])[cinto]
# Amassados de verdade: vincos finos e compridos, mais fortes na cintura, nas axilas e nas mangas.
def vincos(a, b, sem):
    dobra = ruido(a * .8, b * .8, sem) * 2.4
    v1 = 1 - abs(ruido(a * .9 + dobra, b * 3.1 + dobra, sem + 1) * 2 - 1)
    v2 = 1 - abs(ruido(a * 1.7 + dobra, b * 6.3 + dobra * 1.5, sem + 2) * 2 - 1)
    return v1 ** 2 * .65 + v2 ** 2 * .35
la = np.where(gt == 1, ang * 1.2, x)
vinco = vincos(la + z * .3, np.where(gt == 1, t * 3.2, y + abs(x) * .55), 61)
forca = np.where(gt == 1, .75, .35 + .5 * suave(1.6, .3, abs(y - 2.9)) + .45 * suave(1.0, 2.0, abs(x)) * (y > 3.5))
amassado = (vinco - .42) * forca
sint = sint * (1 + 1.25 * amassado)[..., None]
# Fio gasto, desbotado de sol nos ombros e suor no meio das costas.
desbota = suave(.40, .72, ruido(x * 2.1 + z, y * 2.1, 64)) * .5 + suave(6.0, 7.2, y) * .5
sint = sint * (1 - .22 * desbota[..., None]) + np.array([.50, .47, .40]) * .22 * desbota[..., None]
suor = suave(1.15, .2, abs(x) + .35 * ruido(x * 3, y * 2, 65)) * suave(2.9, 4.2, y) * suave(6.9, 5.6, y) * (gt == 0)
sint *= (1 - .34 * suor)[..., None]
# Costuras duplas: pala, meio das costas e laterais do painel.
ponto = np.sin(np.where(abs(y - 5.75) < .12, x, y) * 46) > -.2
for linha in (abs(abs(y - 5.75) - .07), np.where((y > 2.6) & (y < 5.75), abs(abs(x) - .05), 9), abs(abs(y - 2.72) - .03)):
    pesponto = (linha < .013) & (gt == 0)
    sint[pesponto & ponto] = np.array([.60, .52, .36])
    sint[pesponto & ~ponto] *= .55
# Remendo costurado à mão no ombro esquerdo das costas.
rx, ry = (x + .75) / .42, (y - 4.75) / .36
rem = np.maximum(abs(rx + .12 * ry), abs(ry - .08 * rx))
remendo = (rem < 1) & (gt == 0) & (N[..., 2] < 0)
sint[remendo] = (np.array([.33, .27, .20]) * (.8 + .5 * ruido(x * 20, y * 20, 66)[..., None]) * (1 + amassado)[..., None])[remendo]
sint[(abs(rem - .9) < .05) & remendo & (np.sin((rx + ry) * 16) > 0)] = (.70, .64, .50)
alto_da_manga = np.where(gt == 1, suave(.05, .32, t), 1.0)
sujo = ruido(x * 1.3 + z, y * 1.3, 7) * .5 + ruido(x * 4 + z * 3, y * 4, 8) * .3 + ruido(x * 15 + z * 11, y * 15, 9) * .2
terra = suave(.48, .75, sujo)[..., None] * np.array([.35, .27, .19])
sint = sint * (1 - .35 * suave(.48, .75, sujo)[..., None]) + terra * .3
respingo = suave(.80, .88, ruido(x * 5 + z * 3, y * 5, 67) * .6 + ruido(x * 13 + z * 9, y * 13, 68) * .4)
graxa = suave(.62, .80, ruido(x * 2.7 - z * 2, y * 2.7, 69) * .7 + ruido(x * 11, y * 11 + z * 7, 70) * .3)
usa = np.where(gt == 0, suave(-.05, .3, N[..., 2]), 1.0) * suave(.012, .03, frente.mean(2)) * alto_da_manga
usa = np.where((gt == 2) & (y > .3), usa * np.clip(suave(-.05, .3, N[..., 2]) + suave(.9, .3, y), 0, 1), usa)[..., None]
cor = frente * (.9 + .1 * dobras[..., None]) * 1.3 * usa + sint * (1 - usa)
# Manchas por cima de tudo, também na parte que veio da imagem.
cor = cor * (1 - .42 * graxa[..., None]) + np.array([.10, .085, .065]) * .42 * graxa[..., None]
cor = cor * (1 - .6 * respingo[..., None]) + np.array([.24, .17, .11]) * .6 * respingo[..., None]
barro = suave(-5.2, -8.2, y + 1.4 * ruido(x * 3 + z * 2, y * 2, 71)) * (gt == 2)
cor = cor * (1 - .5 * barro[..., None]) + np.array([.30, .22, .15]) * .5 * barro[..., None]
cor = sangrar(cor, cheio)
salvar("roupa.png", cor)
# Brilho: couro das tiras e do cinto, fivelas de metal, graxa e suor; o resto é pano fosco.
l_ = cor.mean(2)
fivela = suave(.45, .7, l_) * suave(.13, .06, cor.max(2) - cor.min(2)) * (gt == 0) * (N[..., 2] > 0)
couro_ = np.maximum((na_tira | cinto) * 1.0, suave(.16, .09, l_) * (gt == 0) * (N[..., 2] > 0))
rug = .95 - .36 * couro_ - .30 * graxa - .16 * suor * (N[..., 2] < 0) - .5 * fivela + .08 * (ruido(x * 30, y * 30, 72) - .5)
Image.fromarray((np.clip(np.where(cheio, rug, .95), .2, 1) * 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(SAIDA / "roupa_rugosidade.png", optimize=True)
n1 = tex(ROUPA + "_normal.jpg", tam=(TAM, TAM)) * 2 - 1
n2 = normal_do_relevo(cor.mean(2) + amassado * .35 * (1 - usa[..., 0]), 5.0, 14) * 2 - 1
n = np.stack([n1[..., 0] * .7 + n2[..., 0], n1[..., 1] * .7 + n2[..., 1], np.ones((TAM, TAM))], 2)
salvar("roupa_normal.png", n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5)

# --- Textura das botas e acessórios ---------------------------------------------------------
P, N, F, _ = assar(sola, 1024)
cheio = F >= 0
orig = tex(ler(f"proxies/{SAPATO}.pack")[0]["material"]["diffuse"], tam=(512, 1024)).mean(2)
o = np.zeros((1024, 1024)); o[:, :512] = orig
chao_b = bota["p"][:, 1].min()
h = P[..., 1] - chao_b
x, z = P[..., 0] - np.sign(P[..., 0]) * abs(J["pe_L"][0]), P[..., 2]
r = ruido(x * 5 + z * 4, h * 5, 11) * .5 + ruido(x * 17 + z * 13, h * 17, 12) * .3 + ruido(x * 60 + z * 47, h * 60, 13) * .2
couro = np.array([.27, .175, .13]) * (.55 + .85 * r[..., None]) * (1 + 1.2 * np.minimum(o, .35))[..., None]
gasta = suave(.62, .8, r)[..., None]
couro = couro * (1 - .4 * gasta) + np.array([.5, .36, .26]) * .4 * gasta
couro[(h < .28)] = (np.array([.13, .10, .085]) * (.6 + .8 * r[..., None]))[h < .28]
couro[(h < .28) & (np.sin(z * 26) > .3) & (h < .15)] *= .5
frente_b = (N[..., 2] > .35) & (h > .75) & (h < 2.6)
q = (h * 3.4) % 1
cordao = frente_b & (abs(x) < .3) & ((abs(q - .5 - x * 1.1) < .1) | (abs(q - .5 + x * 1.1) < .1))
couro[frente_b & (abs(x) < .33)] *= .72
couro[cordao] = np.array([.42, .33, .24])
couro[frente_b & (np.hypot(abs(x) - .32, (q - .5) / 3.4) < .04)] = np.array([.45, .42, .38])
cor = sangrar(couro, cheio)
for nome, (x0, y0, x1, y1) in {"bolsa": (662, 640, 720, 766), "bolso_L": (656, 788, 712, 938), "bolso_R": (656, 788, 712, 938)}.items():
    u, v, lu, lv = [int(a * 1024) for a in QUADROS[nome]]
    r_ = Image.fromarray((FOTO[y0:y1, x0:x1] * 255).astype("u1")).resize((lu, lv), Image.LANCZOS)
    r_ = np.asarray(r_, float) / 255
    r_ = np.maximum(r_[:, ::-1] if nome == "bolso_R" else r_, np.array([.07, .08, .075])) * 1.1
    cor[v:v + lv, u:u + lu] = r_
u, v, lu, lv = [int(a * 1024) for a in QUADROS["relogio"]]
Y, X = np.mgrid[0:lv, 0:lu]
raio = np.hypot(X / lu - .5, (Y / lv - .35) / .7) / .5
rel = np.full((lv, lu, 3), .06) + .04 * ((X // 12) % 2)[..., None] * (Y / lv > .7)[..., None]
rel[(raio < 1) & (raio > .82)] = .28
rel[raio < .82] = (.035, .04, .045)
a_ = np.arctan2(Y / lv - .35, (X / lu - .5) * .7)
rel[(raio < .76) & (raio > .62) & (abs((a_ / (np.pi / 6) + .5) % 1 - .5) < .12)] = .75
for g_, comp in ((.6, .5), (2.4, .36)):
    p_ = (X / lu - .5) * np.cos(g_) + (Y / lv - .35) / .7 * np.sin(g_)
    c_ = -(X / lu - .5) * np.sin(g_) + (Y / lv - .35) / .7 * np.cos(g_)
    rel[(p_ > 0) & (p_ < comp * .6) & (abs(c_) < .015)] = .7
cor[v:v + lv, u:u + lu] = rel
salvar("botas.png", cor)
salvar("botas_normal.png", normal_do_relevo(cor.mean(2), 4.0, 6))

# --- Cabelo, barba e cílios -----------------------------------------------------------------
atlas = np.zeros((1024, 2048, 4))
c = tex(CABELO + ".png", "RGBA", (1024, 1024))
l_ = c[..., :3].mean(2)
l_ = np.clip((l_ - np.quantile(l_[c[..., 3] > .5], .03)) / np.ptp(np.quantile(l_[c[..., 3] > .5], [.03, .97])), 0, 1)
Y, X = np.mgrid[0:1024, 0:1024]
fio = ruido(X / 3.0, Y / 60.0, 21) * .6 + ruido(X / 1.6, Y / 90.0, 22) * .4
l_ = np.clip(l_ * .65 + fio * .45, 0, 1)[..., None]
atlas[:, :1024, :3] = np.array([.13, .115, .105]) * (1 - l_) + np.array([.56, .53, .50]) * l_
atlas[:, :1024, 3] = c[..., 3]
Y, X = np.mgrid[0:512, 0:1024]
th, v = (X / 1023 * 2 - 1) * TH_MAX, Y / 511
frente = np.cos(np.clip(th * 1.05, -np.pi / 2, np.pi / 2)) ** 1.6
baixo = Y_QUEIXO - .02 - .34 * frente + .5 * suave(.75, 1.4, abs(th))
y = limite_barba(th) + (baixo - limite_barba(th)) * v
xy = rosto_na_foto(np.sin(np.clip(th, -1.05, 1.05)) * .70, y)
foto_b = np.asarray(Image.fromarray((FOTO * 255).astype("u1")), float) / 255
c = amostra(foto_b, xy[..., 0], xy[..., 1])
fio = ruido(X / 3.2 + 3 * ruido(X / 40, Y / 50, 31), Y / 45.0, 32) * .5 + ruido(X / 1.7 + 4 * ruido(X / 30, Y / 40, 33), Y / 70.0, 34) * .5
cinza = np.interp(abs(np.degrees(th)), [0, 35, 70, 92], [.66, .56, .42, .34]) * np.interp(v, [0, .3, .7, 1], [.72, .85, 1.05, 1.1])
proc = cinza[..., None] * np.array([1, .97, .92]) * (.55 + .8 * fio[..., None])
pelo = suave(.16, .09, c.max(2) - c.min(2)) * suave(.22, .36, c.mean(2)) * suave(.95, .6, abs(th))
c = c * 1.05 * pelo[..., None] + proc * (1 - pelo[..., None])
boca = np.hypot(np.sin(th) * .7 / .21, (y - (Y_BOCA - .015)) / .055)
borda = suave(0, .16, v + (fio - .5) * .12) * suave(1.02, .86, v + (fio - .5) * .2) * suave(0, .08, 1 - abs(th) / TH_MAX)
alfa = np.clip(.42 + .75 * fio + .18, 0, 1) * borda * suave(.8, 1.25, boca + (fio - .5) * .3)
atlas[:512, 1024:, :3], atlas[:512, 1024:, 3] = np.clip(c, 0, 1), alfa
c = tex(CILIO + ".png", "RGBA", (1024, 512))
atlas[512:, 1024:, :3], atlas[512:, 1024:, 3] = (.07, .055, .05), c[..., 3]
salvar("pelos.png", atlas)
c = tex("eyes_brown.png", tam=(512, 512))
salvar("olhos.png", c * .35 + c.mean(2, keepdims=True) * .6)


# --- Osso do meio do pulso ------------------------------------------------------------------
from pulso_macio import dividir
dividir(SAIDA / "personagem.glb")
