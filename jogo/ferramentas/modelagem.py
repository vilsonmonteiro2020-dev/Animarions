"""Pintura e modelagem usadas por gerar_itens.py e gerar_armas.py: atlas, sólidos e modelos da Poly Haven."""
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

ALTO = int(sys.argv[3]) if len(sys.argv) > 3 else LADO

atlas = Image.new("RGB", (LADO, ALTO), (128, 128, 128))
relevo = Image.new("RGB", (LADO, ALTO), (128, 128, 255))
orm = Image.new("RGB", (LADO, ALTO), (255, 200, 0))


# ------------------------------------------------------------ pintura
def nuvem(w, h, celula, sem=0):
    g = np.random.default_rng(sem).random((max(2, h // celula + 2), max(2, w // celula + 2)))
    return np.asarray(Image.fromarray((g * 255).astype("u1")).resize((w, h), Image.BICUBIC), float) / 255


def gasto(img, forca=.3, sem=1, riscos=True):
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
    for _ in range(int(26 * forca * w / 256) if riscos else 0):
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
    return ((x + 2) / LADO, (y + 2) / ALTO, (w - 4) / LADO, (h - 4) / ALTO)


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


def textura(nome, x, y, lado=512):
    """Cola no atlas a cor, o relevo e o brilho de um modelo da Poly Haven."""
    pasta = ORIGEM / nome
    abre = lambda k: Image.open(next(f for f in sorted(pasta.rglob(f"*{k}*.jpg")) if "accesories" not in f.name)).convert("RGB").resize((lado, lado), Image.LANCZOS)
    if list(pasta.rglob("*_arm_*")):
        mapa = abre("_arm_")
    else:
        mapa = Image.merge("RGB", [Image.new("L", (lado, lado), 255), abre("_rough_").convert("L"), Image.new("L", (lado, lado), 0)])
    return colar(x, y, abre("_diff_"), normal=abre("_nor_gl_"), mapa=mapa)


def forma(nome, r, alvo, nos=None, pular=()):
    """Malha de um modelo, com no máximo alvo triângulos. nos escolhe peças pelo nome."""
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
        if "mesh" not in no or (nos is not None and no["name"] not in nos) or no["name"] in pular:
            continue
        R = giro_do_no(no.get("rotation", (0, 0, 0, 1))); E = np.array(no.get("scale", (1, 1, 1))); T = np.array(no.get("translation", (0, 0, 0)))
        for pr in j["meshes"][no["mesh"]]["primitives"]:
            if "glass" in j["materials"][pr["material"]]["name"].lower():
                continue
            at = pr["attributes"]
            m.por(dados(at["POSITION"]) * E @ R.T + T, dados(at["NORMAL"]) @ R.T, dados(at["TEXCOORD_0"]), dados(pr["indices"]).reshape(-1, 3))
    p, n, u, t = reduzir(*m.tudo(), alvo, nome)
    return Malha().por(p, n, no_quadro(u, r), t)


def reduzir(p, n, u, t, alvo, nome=""):
    if len(t) <= alvo:
        return p, n, u, t
    with tempfile.TemporaryDirectory() as tmp:
        e, s = Path(tmp) / "e", Path(tmp) / "s"
        esc = np.ptp(p, axis=0).max()
        e.write_bytes(struct.pack("<II", len(p), t.size) + (p / esc).astype("<f4").tobytes()
                      + np.hstack([n, u]).astype("<f4").tobytes() + t.astype("<u4").tobytes())
        print(" ", nome, end=""); sys.stdout.flush()
        subprocess.run(["node", "--no-warnings", str(RAIZ / "ferramentas" / "reduzir_malha.mjs"), str(MESHOPT), str(e), str(s), str(alvo)], check=True)
        t = np.frombuffer(s.read_bytes(), "<u4").reshape(-1, 3).astype(int)
    usados, novo = np.unique(t, return_inverse=True)
    return p[usados], n[usados], u[usados], novo.reshape(-1, 3)


def modelo(nome, x, y, alvo, lado=512):
    return forma(nome, textura(nome, x, y, lado), alvo)


class Gravador:
    """Junta malhas em um arquivo .glb: a primeira superfície é comum e a segunda, transparente."""

    def __init__(self):
        self.j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [],
                  "materials": [{"name": "item"}, {"name": "vidro", "alphaMode": "BLEND"}], "bufferViews": []}
        self.bruto = b""

    def por(self, x, tipo, forma_, alvo):
        j, x = self.j, x.astype(tipo)
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bruto), "byteLength": x.nbytes, "target": alvo})
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if tipo == np.float32 else 5125, "count": len(x), "type": forma_}
        if forma_ == "VEC3":
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        j["accessors"].append(a); self.bruto += x.tobytes()
        return len(j["accessors"]) - 1

    def malha(self, nome, partes, centrar=True):
        j = self.j
        baixo, alto = partes[0][0].min(0), partes[0][0].max(0)
        if len(partes) > 1:
            baixo, alto = np.minimum(baixo, partes[1][0].min(0)), np.maximum(alto, partes[1][0].max(0))
        meio = np.array([(baixo[0] + alto[0]) / 2, baixo[1], (baixo[2] + alto[2]) / 2]) * centrar
        pr = []
        for k, (p, n, u, t) in enumerate(partes):
            pr.append({"attributes": {"POSITION": self.por(p - meio, np.float32, "VEC3", 34962), "NORMAL": self.por(n, np.float32, "VEC3", 34962),
                                      "TEXCOORD_0": self.por(u, np.float32, "VEC2", 34962)}, "indices": self.por(t.reshape(-1), np.uint32, "SCALAR", 34963), "material": k})
        j["meshes"].append({"name": nome, "primitives": pr})
        j["nodes"].append({"name": nome, "mesh": len(j["meshes"]) - 1}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
        print(f"  {nome}: {sum(len(x[3]) for x in partes)} triângulos, {np.round(alto - baixo, 3).tolist()}")

    def salvar(self, caminho):
        self.j["buffers"] = [{"byteLength": len(self.bruto)}]
        texto = json.dumps(self.j).encode(); texto += b" " * (-len(texto) % 4)
        caminho.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(self.bruto)) + struct.pack("<I4s", len(texto), b"JSON")
                            + texto + struct.pack("<I4s", len(self.bruto), b"BIN\0") + self.bruto)


def salvar_texturas(nome):
    atlas.save(SAIDA / (nome + ".png"), optimize=True)
    relevo.save(SAIDA / (nome + "_normal.png"), optimize=True)
    orm.resize((LADO // 2, ALTO // 2), Image.LANCZOS).save(SAIDA / (nome + "_orm.png"), optimize=True)
