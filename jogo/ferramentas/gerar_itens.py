#!/usr/bin/env python3
"""Modela e pinta os itens do jogo. Todos usam uma única textura (atlas), para custar pouco no celular.

Kit médico, maçã, faca, galão e bandagem partem de modelos da Poly Haven (CC0); o resto é feito aqui.
Também cria a trama do tecido e os poros usados de perto no protagonista.

Uso, na pasta do jogo (precisa de numpy, Pillow e node):
    python3 ferramentas/gerar_itens.py PASTA_DOS_MODELOS PASTA_DO_MESHOPTIMIZER
PASTA_DOS_MODELOS tem uma pasta por modelo ou material, com os arquivos de 1k da Poly Haven.
"""
import json, struct, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ORIGEM, MESHOPT = Path(sys.argv[1]), Path(sys.argv[2])
RAIZ = Path(__file__).resolve().parent.parent
SAIDA = RAIZ / "itens" / "modelos"
SAIDA.mkdir(exist_ok=True)
LADO = 2048
rng = np.random.default_rng(8)
LETRA = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

atlas = Image.new("RGB", (LADO, LADO), (128, 128, 128))
relevo = Image.new("RGB", (LADO, LADO), (128, 128, 255))
orm = Image.new("RGB", (LADO, LADO), (255, 200, 0))


# ------------------------------------------------------------ pintura
def nuvem(w, h, celula, sem=0):
    g = np.random.default_rng(sem).random((max(2, h // celula + 2), max(2, w // celula + 2)))
    return np.asarray(Image.fromarray((g * 255).astype("u1")).resize((w, h), Image.BICUBIC), float) / 255


def gasto(img, forca=.3, sem=1):
    """Encardido e riscos, para nada parecer novo."""
    w, h = img.size
    a = np.asarray(img.convert("RGB"), float) / 255
    s = nuvem(w, h, 60, sem) * .5 + nuvem(w, h, 17, sem + 1) * .3 + nuvem(w, h, 5, sem + 2) * .2
    s = np.clip((s - .42) * 3.4, 0, 1)[..., None] * forca
    a = a * (1 - s) + np.array([.20, .16, .11]) * s
    a *= .92 + .16 * np.random.default_rng(sem).random((h, w, 1))
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1"))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(sem + 5)
    for _ in range(int(26 * forca * w / 256)):
        x, y, k = r.integers(0, w), r.integers(0, h), r.normal(size=2) * w * .06
        d.line([x, y, x + k[0], y + k[1]], fill=tuple(int(v) for v in r.integers(90, 190) * np.ones(3)), width=1)
    return im


def normal_de(img, forca=2.0):
    h = np.asarray(img.convert("L").filter(ImageFilter.GaussianBlur(.7)), float) / 255
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
    n = np.stack([-gx, gy, np.ones_like(h)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * .5 + .5) * 255).astype("u1"))


def colar(x, y, img, rug=.8, metal=0.0, normal=None, mapa=None, forca=2.0):
    """Cola no atlas e devolve o retângulo em coordenadas de textura."""
    w, h = img.size
    atlas.paste(img.convert("RGB"), (x, y))
    relevo.paste(normal or normal_de(img, forca), (x, y))
    orm.paste(mapa or Image.new("RGB", (w, h), (255, int(rug * 255), int(metal * 255))), (x, y))
    return ((x + 2) / LADO, (y + 2) / LADO, (w - 4) / LADO, (h - 4) / LADO)


def material(nome, w, h=None, tinta=None, brilho=1.0, repete=1):
    """Pedaço de material da Poly Haven, tingido."""
    h = h or w
    pecas = []
    for k in ("Diffuse", "nor_gl"):
        im = Image.open(ORIGEM / nome / (k + ".jpg")).convert("RGB").resize((w // repete, w // repete), Image.LANCZOS)
        o = Image.new("RGB", (w, h))
        for i in range(0, w, w // repete):
            for j in range(0, h, w // repete):
                o.paste(im, (i, j))
        pecas.append(o)
    a = np.asarray(pecas[0], float) / 255
    if tinta is not None:
        l = a.mean(2, keepdims=True)
        a = np.clip(.5 + (l / l.mean() - 1) * 1.1 + .5, .2, 1.8) * np.array(tinta)
    return Image.fromarray((np.clip(a * brilho, 0, 1) * 255).astype("u1")), pecas[1]


def escreve(d, xy, texto, tam, cor, ancora="mm"):
    d.text(xy, texto, font=ImageFont.truetype(LETRA, tam), fill=cor, anchor=ancora)


def rotulo(w, h, fundo, desenho, forca=.3, sem=1):
    im = Image.new("RGB", (w, h), fundo)
    desenho(ImageDraw.Draw(im))
    return gasto(im, forca, sem)


# ------------------------------------------------------------ geometria: listas de (pos, normal, uv, tri)
class Malha:
    def __init__(self):
        self.p, self.n, self.u, self.t, self.total = [], [], [], [], 0

    def por(self, p, n, u, t):
        self.p.append(np.asarray(p, float)); self.n.append(np.asarray(n, float)); self.u.append(np.asarray(u, float))
        self.t.append(np.asarray(t, int) + self.total); self.total += len(p)
        return self

    def tudo(self):
        n = np.concatenate(self.n)
        return np.concatenate(self.p), n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), np.concatenate(self.u), np.concatenate(self.t)


def no_quadro(u, r):
    return np.asarray(u) * (r[2], r[3]) + (r[0], r[1])


def torno(m, perfil, quadro, n=18, centro=(0, 0, 0), tampas=None):
    """Gira um perfil [(raio, altura)...]. Cada trecho tem normal própria, para a quina ficar viva."""
    perfil = np.array(perfil, float)
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(perfil, axis=0), axis=1))]); comp /= comp[-1]
    a = np.linspace(0, 2 * np.pi, n + 1)
    c, s = np.cos(a), np.sin(a)
    for i in range(len(perfil) - 1):
        (r0, y0), (r1, y1) = perfil[i], perfil[i + 1]
        nr, ny = y1 - y0, r0 - r1
        tampa = abs(y1 - y0) < 1e-6 and tampas is not None
        p, no, u = [], [], []
        for k, (r, y) in enumerate(((r0, y0), (r1, y1))):
            p += [np.stack([c * r, np.full(n + 1, y), s * r], 1)]
            no += [np.stack([c * nr, np.full(n + 1, ny), s * nr], 1)]
            if tampa:
                m0 = max(perfil[:, 0].max(), 1e-6)
                u += [no_quadro(np.stack([.5 + c * r / m0 * .5, .5 + s * r / m0 * .5], 1), tampas)]
            else:
                u += [no_quadro(np.stack([1 - a / (2 * np.pi), np.full(n + 1, 1 - comp[i + k])], 1), quadro)]
        q = np.arange(n)
        t = np.concatenate([np.stack([q, q + n + 1, q + 1], 1), np.stack([q + 1, q + n + 1, q + n + 2], 1)])
        m.por(np.concatenate(p) + centro, np.concatenate(no), np.concatenate(u), t)
    return m


def almofada(m, centro, tam, raio, quadro, faces=None, div=5, mole=0.0, sem=0, giro=None):
    """Caixa de cantos redondos; mole enruga a superfície, como tecido cheio."""
    tam, centro = np.array(tam, float) / 2, np.array(centro, float)
    raio = min(raio, tam.min() * .999)
    g = np.linspace(-1, 1, div + 1)
    for eixo in range(3):
        for lado in (-1, 1):
            a, b = [(2, 1), (0, 2), (0, 1)][eixo]
            U, V = np.meshgrid(g, g)
            U, V = U.ravel(), V.ravel()
            p = np.zeros((len(U), 3)); p[:, eixo] = lado; p[:, a] = U; p[:, b] = V
            p *= tam
            dentro = np.clip(p, -(tam - raio), tam - raio)
            d = p - dentro
            d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
            q = dentro + d * raio
            if mole:
                f = np.sin(q[:, 0] * 41 + sem) * np.sin(q[:, 1] * 33 + sem * 2) + .6 * np.sin(q[:, 1] * 71 + q[:, 2] * 50 + sem)
                q += d * (f * mole)[:, None]
                d = d + .35 * np.stack([np.cos(q[:, 0] * 41 + sem), np.cos(q[:, 1] * 33 + sem * 2), 0 * U], 1) * min(mole * 60, .5)
            uu = U if (eixo == 2) == (lado == 1) or eixo == 1 else -U
            nome = {(0, -1): "lado", (0, 1): "lado", (1, -1): "baixo", (1, 1): "cima", (2, -1): "tras", (2, 1): "frente"}[(eixo, lado)]
            r = (faces or {}).get(nome, quadro)
            uv = no_quadro(np.stack([uu * .5 + .5, .5 - V * .5 * (-1 if eixo == 1 and lado == 1 else 1)], 1), r)
            i = np.arange(div); I, K = np.meshgrid(i, i); o = (K * (div + 1) + I).ravel()
            t = np.concatenate([np.stack([o, o + 1, o + div + 1], 1), np.stack([o + 1, o + div + 2, o + div + 1], 1)])
            fora = np.cross(p[t[0, 1]] - p[t[0, 0]], p[t[0, 2]] - p[t[0, 0]])[eixo] * lado > 0
            # A Godot e o glTF usam frente anti-horária.
            t = t if fora else t[:, ::-1]
            if giro is not None:
                q, d = q @ giro.T, d @ giro.T
            m.por(q + centro, d, uv, t)
    return m


def fita(m, caminho, largura, grossura, quadro, eixo=(1, 0, 0)):
    """Alça ou cadarço: seção retangular seguindo um caminho."""
    c = np.array(caminho, float); e = np.array(eixo, float)
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]); comp /= comp[-1]
    tg = np.gradient(c, axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True)
    no = np.cross(tg, e); no /= np.maximum(np.linalg.norm(no, axis=1, keepdims=True), 1e-9)
    k = len(c)
    for sn in (1, -1):
        p = np.concatenate([c - e * largura / 2 + no * sn * grossura / 2, c + e * largura / 2 + no * sn * grossura / 2])
        u = np.concatenate([np.stack([np.zeros(k), comp], 1), np.stack([np.ones(k), comp], 1)])
        i = np.arange(k - 1)
        t = np.concatenate([np.stack([i, i + 1, i + k], 1), np.stack([i + k, i + 1, i + k + 1], 1)])
        f = np.cross(p[t[0, 1]] - p[t[0, 0]], p[t[0, 2]] - p[t[0, 0]]) @ (no[0] * sn)
        m.por(p, np.concatenate([no, no]) * sn, no_quadro(u, quadro), t if f > 0 else t[:, ::-1])
    for sl in (1, -1):
        p = np.concatenate([c + e * sl * largura / 2 - no * grossura / 2, c + e * sl * largura / 2 + no * grossura / 2])
        u = np.concatenate([np.stack([np.zeros(k), comp], 1), np.stack([np.full(k, .1), comp], 1)])
        i = np.arange(k - 1)
        t = np.concatenate([np.stack([i, i + 1, i + k], 1), np.stack([i + k, i + 1, i + k + 1], 1)])
        f = np.cross(p[t[0, 1]] - p[t[0, 0]], p[t[0, 2]] - p[t[0, 0]]) @ (e * sl)
        m.por(p, np.tile(e * sl, (2 * k, 1)), no_quadro(u, quadro), t if f > 0 else t[:, ::-1])
    return m


def deitar(m):
    """Põe em pé o que foi feito no eixo Y ao longo do eixo X."""
    for lista in (m.p, m.n):
        lista[:] = [np.stack([a[:, 1], -a[:, 0], a[:, 2]], 1) for a in lista]
    return m


# ------------------------------------------------------------ modelos da Poly Haven
def giro_do_no(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def modelo(nome, x, y, alvo, lado=512):
    pasta = ORIGEM / nome
    j = json.loads((pasta / (nome + ".gltf")).read_text())
    b = (pasta / j["buffers"][0]["uri"]).read_bytes()

    def dados(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        ti = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        return np.frombuffer(b, ti, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
    m = Malha()
    for no in j["nodes"]:
        if "mesh" not in no:
            continue
        R = giro_do_no(no.get("rotation", (0, 0, 0, 1))); E = np.array(no.get("scale", (1, 1, 1))); T = np.array(no.get("translation", (0, 0, 0)))
        for pr in j["meshes"][no["mesh"]]["primitives"]:
            at = pr["attributes"]
            m.por(dados(at["POSITION"]) * E @ R.T + T, dados(at["NORMAL"]) @ R.T, dados(at["TEXCOORD_0"]), dados(pr["indices"]).reshape(-1, 3))
    p, n, u, t = m.tudo()
    if len(t) > alvo:
        with tempfile.TemporaryDirectory() as tmp:
            e, s = Path(tmp) / "e", Path(tmp) / "s"
            esc = np.ptp(p, axis=0).max()
            e.write_bytes(struct.pack("<II", len(p), t.size) + (p / esc).astype("<f4").tobytes()
                          + np.hstack([n, u]).astype("<f4").tobytes() + t.astype("<u4").tobytes())
            print(" ", nome, end=""); sys.stdout.flush()
            subprocess.run(["node", "--no-warnings", str(RAIZ / "ferramentas" / "reduzir_malha.mjs"), str(MESHOPT), str(e), str(s), str(alvo)], check=True)
            t = np.frombuffer(s.read_bytes(), "<u4").reshape(-1, 3).astype(int)
        usados, novo = np.unique(t, return_inverse=True)
        p, n, u, t = p[usados], n[usados], u[usados], novo.reshape(-1, 3)
    abre = lambda k: Image.open(next(pasta.rglob(f"*{k}*.jpg"))).convert("RGB").resize((lado, lado), Image.LANCZOS)
    if list(pasta.rglob("*_arm_*")):
        mapa = abre("_arm_")
    else:
        mapa = Image.merge("RGB", [Image.new("L", (lado, lado), 255), abre("_rough_").convert("L"), Image.new("L", (lado, lado), 0)])
    r = colar(x, y, abre("_diff_"), normal=abre("_nor_gl_"), mapa=mapa)
    return Malha().por(p, n, no_quadro(u, r), t)


pecas = {}
# ------------------------------------------------------------ linha 1 do atlas
pecas["kit_medico"] = modelo("medical_box", 0, 0, 1400)
pecas["maca"] = modelo("food_apple_01", 512, 0, 700)
pecas["faca_cozinha"] = modelo("fish_knife", 1024, 0, 1200)
pecas["galao_gasolina"] = modelo("metal_jerrycan", 1536, 0, 2200)

# ------------------------------------------------------------ mochilas: painel da frente pintado, resto só tecido
def tecido(x, y, tinta, sem):
    im, no = material("denim_fabric_04", 512, tinta=tinta, repete=2)
    return colar(x, y, gasto(im, .45, sem), rug=.93, normal=no)


AZUL, OLIVA, CINZA = (.13, .20, .33), (.26, .28, .16), (.27, .245, .205)
t_azul = tecido(0, 512, AZUL, 11)
t_cinza = tecido(512, 512, CINZA, 14)
im, no = material("denim_fabric_04", 512, tinta=OLIVA, repete=2)
a = np.asarray(im, float)
c1, c2 = nuvem(512, 512, 70, 3) > .56, nuvem(512, 512, 55, 4) > .62
a = np.where(c1[..., None], a * (.62, .58, .55), a); a = np.where(c2[..., None], a * (1.5, 1.35, 1.35), a)
t_oliva = colar(1024, 512, gasto(Image.fromarray(np.clip(a, 0, 255).astype("u1")), .4, 17), rug=.94, normal=no)
im, no = material("rough_linen", 512, tinta=(.34, .285, .22), repete=2)
im = gasto(im, .4, 20)
t_casaco = colar(1536, 512, im, rug=.97, normal=no)

# ------------------------------------------------------------ miudezas, em quadros de 256
im, no = material("fabric_leather_01", 256, tinta=(.055, .05, .045))
q_tira = colar(0, 1024, gasto(im, .35, 21), rug=.75, normal=no)
q_aco = colar(256, 1024, gasto(Image.new("RGB", (256, 256), (168, 166, 160)), .35, 22), rug=.38, metal=.9)
im, no = material("rusty_metal_02", 512)
q_cano = colar(512, 1024, Image.blend(im, gasto(Image.new("RGB", (512, 512), (112, 113, 114)), .5, 23), .45), rug=.6, metal=.55, normal=no)
madeira = np.zeros((256, 256, 3))
Y, X = np.mgrid[0:256, 0:256]
veio = nuvem(256, 256, 9, 25)[:, :1] * .0 + np.sin(Y * .35 + 5 * nuvem(256, 256, 90, 26) + 1.5 * nuvem(256, 256, 30, 27)) * .5 + .5
madeira[:] = np.array([.52, .37, .22]) * (.62 + .5 * veio + .12 * rng.random((256, 256)))[..., None]
q_madeira = colar(1024, 1024, gasto(Image.fromarray((np.clip(madeira, 0, 1) * 255).astype("u1")), .3, 28), rug=.8)
im, no = material("rough_linen", 256, tinta=(.72, .69, .61))
q_gaze = colar(1280, 1024, gasto(im, .28, 29), rug=.96, normal=no)
q_plastico = colar(1024, 1280, gasto(Image.new("RGB", (256, 256), (32, 78, 150)), .15, 30), rug=.45)
q_branco = colar(1280, 1280, gasto(Image.new("RGB", (256, 256), (222, 220, 212)), .22, 31), rug=.5)
q_borracha = colar(0, 1280, gasto(Image.new("RGB", (256, 256), (92, 44, 38)), .2, 32), rug=.85)
g = Image.new("RGB", (256, 256), (185, 182, 172)); d = ImageDraw.Draw(g)
for r_ in range(8, 124, 14):
    d.ellipse([128 - r_, 128 - r_, 128 + r_, 128 + r_], outline=(120, 118, 112), width=3)
q_tampa = colar(256, 1280, gasto(g, .35, 33), rug=.4, metal=.85, forca=4.0)


def feijao(d):
    d.rectangle([0, 0, 512, 34], fill=(196, 160, 60)); d.rectangle([0, 222, 512, 256], fill=(196, 160, 60))
    for k in range(2):
        cx = 128 + 256 * k
        d.ellipse([cx - 96, 52, cx + 96, 158], fill=(240, 226, 190))
        escreve(d, (cx, 92), "FEIJÃO", 38, (120, 28, 18)); escreve(d, (cx, 128), "PRONTO", 22, (70, 40, 24))
        for i in range(9):
            x, y = cx - 84 + i * 21, 190 + (i % 3) * 7
            d.ellipse([x - 11, y - 7, x + 11, y + 7], fill=(66, 30, 20)); d.ellipse([x - 6, y - 5, x + 1, y - 1], fill=(128, 80, 58))


def cafe(d):
    d.rectangle([0, 200, 512, 212], fill=(214, 178, 96))
    for k in range(2):
        cx = 128 + 256 * k
        escreve(d, (cx, 74), "CAFÉ", 60, (236, 208, 140)); escreve(d, (cx, 122), "TORRADO", 24, (214, 178, 96))
        for i in range(5):
            x = cx - 60 + i * 30
            d.ellipse([x - 9, 152, x + 9, 180], fill=(120, 74, 40)); d.line([x, 154, x + 2, 178], fill=(40, 22, 14), width=3)


q_feijao = colar(1536, 1024, rotulo(512, 256, (150, 34, 24), feijao, .4, 34), rug=.7)
q_cafe = colar(1536, 1280, rotulo(512, 256, (48, 26, 18), cafe, .3, 35), rug=.55)


def remedio(nome, sub, cor):
    def f(d):
        d.rectangle([0, 0, 256, 60], fill=cor); d.rectangle([0, 224, 256, 256], fill=cor)
        escreve(d, (128, 110), nome, 30, (30, 34, 44)); escreve(d, (128, 150), sub, 20, (80, 84, 92))
        d.rectangle([116, 12, 140, 48], fill="white"); d.rectangle([110 - 0, 24, 146, 36], fill="white")
        for i in range(3):
            d.line([40, 178 + i * 13, 216 - i * 30, 178 + i * 13], fill=(170, 172, 176), width=4)
    return f


q_analgesico = colar(0, 1536, rotulo(256, 256, (234, 234, 228), remedio("ANALGÉSICO", "20 comprimidos", (196, 52, 42)), .3, 36), rug=.7)
q_antibiotico = colar(256, 1536, rotulo(256, 256, (238, 236, 226), remedio("ANTIBIÓTICO", "500 mg", (44, 122, 96)), .3, 37), rug=.65)
q_soro = colar(512, 1536, rotulo(256, 256, (228, 236, 242), remedio("SORO K-7", "uso restrito", (120, 60, 160)), .15, 38), rug=.5)


def barra(d):
    d.polygon([(0, 90), (256, 40), (256, 150), (0, 200)], fill=(236, 182, 60))
    escreve(d, (128, 112), "CEREAL", 42, (110, 48, 20)); escreve(d, (128, 215), "mel e aveia", 24, (250, 236, 200))


q_barra = colar(768, 1536, rotulo(256, 256, (128, 62, 30), barra, .2, 39), rug=.32, metal=.15)
pao = np.array([.74, .50, .26]) * (.72 + .4 * nuvem(256, 256, 40, 40) + .16 * nuvem(256, 256, 6, 41))[..., None]
q_casca = colar(1024, 1536, Image.fromarray((np.clip(pao, 0, 1) * 255).astype("u1")), rug=.85)
miolo = np.array([.88, .80, .62]) * (.80 + .2 * nuvem(256, 256, 7, 42) + .1 * nuvem(256, 256, 3, 43))[..., None]
q_miolo = colar(1280, 1536, Image.fromarray((np.clip(miolo, 0, 1) * 255).astype("u1")), rug=.95)
q_folha = colar(1536, 1536, gasto(Image.fromarray((np.array([.24, .42, .12]) * (.6 + .8 * nuvem(128, 128, 9, 44))[..., None] * 255).clip(0, 255).astype("u1")), .1, 45), rug=.6)
q_queijo = colar(1664, 1536, gasto(Image.new("RGB", (128, 128), (226, 172, 60)), .1, 46), rug=.5)
q_agua = colar(1536, 1664, Image.new("RGB", (128, 128), (120, 165, 190)), rug=.08)
sujo = np.array([.36, .29, .15]) * (.7 + .6 * nuvem(128, 128, 14, 47))[..., None]
q_agua_suja = colar(1664, 1664, Image.fromarray((np.clip(sujo, 0, 1) * 255).astype("u1")), rug=.12)
q_pet = colar(1792, 1536, Image.new("RGB", (128, 128), (190, 205, 210)), rug=.06)
q_soro_liquido = colar(1792, 1664, Image.new("RGB", (128, 128), (122, 70, 190)), rug=.06)
q_ambar = colar(1920, 1536, Image.new("RGB", (128, 128), (176, 84, 20)), rug=.15)


def agua(d):
    d.rectangle([0, 0, 512, 128], fill=(30, 96, 160))
    d.polygon([(0, 100), (90, 40), (150, 84), (240, 26), (330, 90), (420, 44), (512, 100), (512, 128), (0, 128)], fill=(210, 228, 238))
    for k in range(2):
        escreve(d, (128 + 256 * k, 40), "ÁGUA MINERAL", 26, "white")


q_rotulo_agua = colar(0, 1792, rotulo(512, 128, (30, 96, 160), agua, .25, 48), rug=.6)
q_etiqueta_f = colar(512, 1792, rotulo(128, 128, (180, 40, 34), lambda d: escreve(d, (64, 64), "FARM.", 32, "white"), .3, 49), rug=.5)
q_etiqueta_g = colar(640, 1792, rotulo(128, 128, (196, 160, 40), lambda d: escreve(d, (64, 64), "GAR.", 34, (30, 30, 30)), .3, 50), rug=.5)
pecas["bandagem"] = modelo("medical_tape", 768, 1792, 700, 256)
q_latao = colar(1024, 1792, gasto(Image.new("RGB", (128, 128), (176, 140, 72)), .35, 51), rug=.35, metal=.9)

# ------------------------------------------------------------ peças feitas aqui; a segunda malha é o que é transparente
vidros = {}


def lata(q, r, h):
    m = Malha()
    torno(m, [(0, 0), (r * .93, 0)], q_aco, tampas=q_tampa)
    torno(m, [(r * .93, 0), (r, .003), (r, .007), (r * .97, .009)], q_aco)
    torno(m, [(r * .97, .009), (r * .97, h - .009)], q)
    torno(m, [(r * .97, h - .009), (r, h - .007), (r, h - .002), (r * .95, h), (r * .92, h - .004)], q_aco)
    return torno(m, [(r * .92, h - .004), (0, h - .004)], q_aco, tampas=q_tampa)


pecas["lata_feijao"] = lata(q_feijao, .04, .11)
pecas["cafe"] = lata(q_cafe, .044, .13)


def garrafa(liquido, rotulo_):
    m = Malha()
    if liquido is not None:
        torno(m, [(.004, .004), (.0295, .004), (.031, .012), (.031, .148), (0, .148)], liquido)
    if rotulo_:
        torno(m, [(.0338, .075), (.0338, .125)], q_rotulo_agua)
    torno(m, [(.0145, .198), (.0155, .200), (.0155, .216), (.0135, .219), (0, .219)], q_plastico, 14)
    v = torno(Malha(), [(0, .002), (.026, 0), (.033, .008), (.033, .03), (.0315, .034), (.033, .038), (.033, .062), (.0318, .067),
                        (.033, .072), (.033, .13), (.0315, .135), (.033, .14), (.032, .155), (.024, .178), (.0135, .190), (.0125, .199)], q_pet)
    return m, v


pecas["agua_limpa"], vidros["agua_limpa"] = garrafa(q_agua, True)
pecas["agua_suja"], vidros["agua_suja"] = garrafa(q_agua_suja, False)
pecas["garrafa_vazia"], vidros["garrafa_vazia"] = garrafa(None, True)

pecas["analgesico"] = almofada(Malha(), (0, .0125, 0), (.1, .025, .06), .002, q_branco, {"cima": q_analgesico, "baixo": q_analgesico}, 2)
m = Malha()
torno(m, [(.0285, .014), (.0285, .060)], q_antibiotico)
torno(m, [(.0275, .076), (.0285, .078), (.0285, .096), (.026, .1), (0, .1)], q_branco)
r_ = np.random.default_rng(5)
torno(m, [(0, .003), (.025, .003), (.025, .034), (0, .040)], q_borracha, 12)
pecas["antibiotico"] = m
vidros["antibiotico"] = torno(Malha(), [(0, .0), (.026, 0), (.028, .003), (.028, .072), (.024, .077)], q_ambar)
m = Malha()
torno(m, [(0, .003), (.0195, .003), (.0205, .008), (.0205, .062), (0, .062)], q_soro_liquido)
torno(m, [(.0228, .016), (.0228, .058)], q_soro)
torno(m, [(.0135, .094), (.0145, .095), (.0145, .115), (.0125, .118), (0, .118)], q_aco, 14)
torno(m, [(.0, .1185), (.008, .1185)], q_borracha, 12, tampas=q_borracha)
pecas["soro_raro"] = m
vidros["soro_raro"] = torno(Malha(), [(0, 0), (.020, 0), (.0222, .003), (.0222, .074), (.018, .086), (.0115, .092), (.0115, .097)], q_pet)

m = almofada(Malha(), (0, .009, 0), (.104, .017, .036), .008, q_barra, div=4)
for x_ in (-1, 1):  # pontas serrilhadas da embalagem
    almofada(m, (x_ * .056, .009, 0), (.012, .0016, .038), .0007, q_barra, div=1)
pecas["barra_cereal"] = m

m = Malha()
almofada(m, (0, .011, 0), (.124, .021, .118), .009, q_miolo, {"baixo": q_miolo, "lado": q_casca, "frente": q_casca, "tras": q_casca}, 5, .0012, 1)
almofada(m, (.002, .0245, .001), (.128, .006, .122), .0028, q_folha, div=7, mole=.0026, sem=4)
almofada(m, (-.002, .030, 0), (.118, .005, .114), .002, q_queijo, div=2)
almofada(m, (0, .044, 0), (.124, .023, .118), .010, q_miolo, {"cima": q_miolo, "lado": q_casca, "frente": q_casca, "tras": q_casca}, 5, .0012, 7)
pecas["sanduiche"] = m

m = Malha()
almofada(m, (0, .007, -.024), (.4, .008, .030), .002, q_madeira, div=2)
almofada(m, (0, .007, .024), (.4, .008, .030), .002, q_madeira, div=2)
for x_ in (-.13, 0, .13):
    almofada(m, (x_, .008, 0), (.042, .015, .092), .006, q_gaze, div=4, mole=.0008, sem=x_ * 50)
pecas["tala"] = m


def chave(etiqueta):
    m = Malha()
    torno(m, [(.0055, -.0012), (.0115, -.0012), (.0115, .0012), (.0055, .0012), (.0055, -.0012)], q_latao, 16, (-.024, .0015, 0))
    almofada(m, (.004, .0015, 0), (.036, .0022, .0055), .0008, q_latao, div=1)
    for i, k in enumerate((.004, .0025, .0045, .003)):
        almofada(m, (.006 + i * .0045, .0015, .0028 + k / 2), (.0035, .002, k), .0004, q_latao, div=1)
    almofada(m, (-.040, .002, .012), (.024, .0028, .018), .0012, etiqueta, div=2, giro=None)
    a = np.linspace(0, 2 * np.pi, 13)
    fita(m, np.stack([-.030 + .0085 * np.cos(a), np.full(13, .003), .004 + .0085 * np.sin(a)], 1), .001, .001, q_aco, (0, 1, 0))
    return m


pecas["chave_farmacia"], pecas["chave_garagem"] = chave(q_etiqueta_f), chave(q_etiqueta_g)

# Cano com luva de emenda, rosca e fita gasta no cabo.
m = torno(Malha(), [(0, -.35), (.0155, -.35), (.0175, -.348), (.0175, .262)], q_cano, 14)
torno(m, [(.0175, .262), (.0245, .264), (.0245, .300), (.0215, .303), (.0215, .309), (.0245, .312), (.0245, .346), (.0225, .35), (.0135, .35), (.0135, .32), (0, .32)], q_cano, 14)
torno(m, [(.0175, -.335), (.0197, -.333), (.0197, -.292), (.0190, -.290), (.0199, -.287), (.0197, -.245), (.0190, -.243), (.0199, -.240), (.0196, -.195), (.0175, -.193)], q_tira, 14)
pecas["cano"] = deitar(m)


def mochila(w, h, f, t, bolsos, rolo):
    m = Malha()
    almofada(m, (0, h * .47, 0), (w, h * .94, f), f * .42, t, div=8, mole=.004, sem=w * 90)
    almofada(m, (0, h * .90, f * .06), (w * .98, h * .16, f * 1.10), h * .07, t, div=7, mole=.003, sem=3)       # aba
    almofada(m, (0, h * .30, f * .56), (w * .74, h * .42, f * .36), f * .16, t, div=6, mole=.003, sem=5)        # bolso
    almofada(m, (0, h * .50, f * .60), (w * .78, h * .10, f * .36), h * .035, t, div=5, mole=.002, sem=6)
    if bolsos:
        for s_ in (-1, 1):
            almofada(m, (s_ * w * .52, h * .30, 0), (w * .20, h * .40, f * .66), w * .08, t, div=5, mole=.003, sem=8 + s_)
            almofada(m, (s_ * w * .53, h * .50, 0), (w * .21, h * .08, f * .68), h * .03, t, div=4, mole=.002, sem=2)
    for s_ in (-1, 1):  # tiras com fivela na frente
        x_ = s_ * w * .22
        fita(m, [(x_, h * .965, f * .30), (x_, h * .93, f * .60), (x_, h * .78, f * .66), (x_, h * .56, f * .80), (x_, h * .40, f * .765)], .026, .005, q_tira)
        almofada(m, (x_, h * .66, f * .75), (.036, .026, .010), .003, q_aco, div=2)
        # alças das costas
        a = np.linspace(0, 1, 9)
        fita(m, np.stack([np.full(9, s_ * w * .24), h * (.90 - .78 * a), -f * .48 - .075 * np.sin(a * np.pi)], 1), .05, .014, q_tira)
    fita(m, [(-.045, h * .95, -f * .3), (-.035, h * 1.0, -f * .3), (.035, h * 1.0, -f * .3), (.045, h * .95, -f * .3)], .022, .008, q_tira, (0, 0, 1))
    if rolo:  # manta enrolada em cima
        r0 = Malha(); torno(r0, [(0, -.19), (.050, -.19), (.055, -.18), (.055, .18), (.050, .19), (0, .19)], t_casaco, 16)
        deitar(r0)
        p, n, u, t_ = r0.tudo(); m.por(p + (0, h * 1.02, 0), n, u, t_)
        for x_ in (-.1, .1):
            a = np.linspace(0, 2 * np.pi, 15)
            fita(m, np.stack([np.full(15, x_), h * 1.02 + .058 * np.cos(a), .058 * np.sin(a)], 1), .022, .004, q_tira)
    return m


pecas["mochila_pequena"] = mochila(.30, .40, .15, t_azul, False, False)
pecas["mochila_media"] = mochila(.33, .50, .18, t_cinza, True, False)
pecas["mochila_militar"] = mochila(.37, .56, .21, t_oliva, True, True)

m = Malha()  # casaco dobrado
almofada(m, (0, .024, 0), (.40, .046, .30), .02, t_casaco, div=9, mole=.004, sem=1)
almofada(m, (.004, .062, -.004), (.385, .040, .285), .018, t_casaco, div=9, mole=.004, sem=5)
almofada(m, (-.06, .086, .02), (.15, .022, .20), .010, t_casaco, div=6, mole=.003, sem=9)
almofada(m, (.07, .086, .02), (.12, .020, .21), .009, t_casaco, div=6, mole=.003, sem=3)
almofada(m, (0, .092, -.10), (.22, .030, .075), .013, t_casaco, div=6, mole=.003, sem=7)
for z_ in (-.04, .03, .10):
    torno(m, [(.010, 0), (.0105, .003), (.008, .004), (0, .003)], q_tira, 12, (.012, .097, z_))
pecas["casaco"] = m


# ------------------------------------------------------------ gravação
def tamanho_do_item(nome):
    for linha in (RAIZ / "itens" / "dados" / (nome + ".tres")).read_text().splitlines():
        if linha.startswith("tamanho"):
            return np.array([float(v) for v in linha.split("(")[1].rstrip(")").split(",")])


j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [],
     "materials": [{"name": "item"}, {"name": "vidro", "alphaMode": "BLEND"}], "bufferViews": []}
bruto = b""


def por(x, tipo, forma, alvo):
    global bruto
    x = x.astype(tipo)
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(bruto), "byteLength": x.nbytes, "target": alvo})
    a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if tipo == np.float32 else 5125, "count": len(x), "type": forma}
    if forma == "VEC3":
        a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
    j["accessors"].append(a); bruto += x.tobytes()
    return len(j["accessors"]) - 1


for nome, m in sorted(pecas.items()):
    partes = [m.tudo()] + ([vidros[nome].tudo()] if nome in vidros else [])
    if nome in ("kit_medico", "maca", "faca_cozinha", "galao_gasolina", "bandagem"):
        p = partes[0][0]
        tam = tamanho_do_item(nome)
        n = partes[0][1]
        if nome == "faca_cozinha":  # comprida em X, lâmina para +X
            eixo = np.ptp(p, axis=0).argmax()
            ordem = [eixo] + [k for k in np.argsort(np.ptp(p, axis=0)) if k != eixo]
            R = np.eye(3)[ordem]
            R[2] *= np.sign(np.linalg.det(R))
            p, n = p @ R.T, n @ R.T
            # O cabo é a metade mais grossa.
            if np.ptp(p[p[:, 0] > np.median(p[:, 0])][:, 1]) > np.ptp(p[p[:, 0] < np.median(p[:, 0])][:, 1]):
                p, n = p * (-1, 1, -1), n * (-1, 1, -1)
        if nome == "kit_medico" and np.ptp(p, axis=0).argmin() != 1:
            p, n = p[:, [0, 2, 1]] * (1, 1, -1), n[:, [0, 2, 1]] * (1, 1, -1)
        esc = tam.max() / np.ptp(p, axis=0).max()
        partes[0] = (p * esc, n, *partes[0][2:])
    baixo, alto = partes[0][0].min(0), partes[0][0].max(0)
    if len(partes) > 1:
        baixo, alto = np.minimum(baixo, partes[1][0].min(0)), np.maximum(alto, partes[1][0].max(0))
    meio = np.array([(baixo[0] + alto[0]) / 2, baixo[1], (baixo[2] + alto[2]) / 2])
    pr = []
    for k, (p, n, u, t) in enumerate(partes):
        pr.append({"attributes": {"POSITION": por(p - meio, np.float32, "VEC3", 34962), "NORMAL": por(n, np.float32, "VEC3", 34962),
                                  "TEXCOORD_0": por(u, np.float32, "VEC2", 34962)}, "indices": por(t.reshape(-1), np.uint32, "SCALAR", 34963), "material": k})
    j["meshes"].append({"name": nome, "primitives": pr})
    j["nodes"].append({"name": nome, "mesh": len(j["meshes"]) - 1}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    print(f"  {nome}: {sum(len(x[3]) for x in partes)} triângulos, {np.round(alto - baixo, 2)}")
j["buffers"] = [{"byteLength": len(bruto)}]
texto = json.dumps(j).encode(); texto += b" " * (-len(texto) % 4)
(SAIDA / "itens.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(bruto)) + struct.pack("<I4s", len(texto), b"JSON")
                                  + texto + struct.pack("<I4s", len(bruto), b"BIN\0") + bruto)
atlas.save(SAIDA / "itens.png", optimize=True)
relevo.save(SAIDA / "itens_normal.png", optimize=True)
orm.resize((1024, 1024), Image.LANCZOS).save(SAIDA / "itens_orm.png", optimize=True)

# ------------------------------------------------------------ trama e poros do protagonista
CORPO = RAIZ / "jogador" / "personagem"
for nome, fonte, alfa, contraste in (("trama", "rough_linen", 130, 1.5), ("poros", "leather_white", 120, 1.6)):
    a = np.asarray(Image.open(ORIGEM / fonte / "Diffuse.jpg").convert("L").resize((512, 512), Image.LANCZOS), float)
    macio = np.asarray(Image.fromarray(a.astype("u1")).filter(ImageFilter.GaussianBlur(30)), float)
    a = np.clip(.86 + (a / macio - 1) * contraste, .35, 1)
    Image.fromarray(np.dstack([a * 255] * 3 + [np.full_like(a, alfa)]).astype("u1"), "RGBA").save(CORPO / (nome + ".png"), optimize=True)
    Image.open(ORIGEM / fonte / "nor_gl.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(CORPO / (nome + "_normal.png"), optimize=True)

# Pano da manga em primeira pessoa, no tom da camisa.
im, no = material("rough_linen", 512, tinta=(.66, .55, .40), repete=1)
im = gasto(im, .14, 60)
im.save(RAIZ / "camera" / "manga.png", optimize=True)
no.save(RAIZ / "camera" / "manga_normal.png", optimize=True)
