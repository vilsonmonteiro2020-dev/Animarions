"""Prepara os modelos e fotos da floresta: separa em peças, reduz e grava em mundo/floresta/.

Uso: python3 ferramentas/preparar_floresta.py PASTA
PASTA/mint/*.glb (mint.gg) e PASTA/ph/<nome>/ (Poly Haven, 1k). Endereços em CREDITS.md. Precisa de numpy e Pillow.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ORIGEM = Path(sys.argv[1])
DESTINO = Path(__file__).resolve().parent.parent / "mundo" / "floresta"
MODELOS, FOTOS = DESTINO / "modelos", DESTINO / "fotos"
TIPOS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}
IMPORTAR = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://mundo/floresta/fotos/{0}"

[params]

compress/mode=2
compress/normal_map={1}
mipmaps/generate=true
detect_3d/compress_to=0
'''


# ---------------------------------------------------------------- glTF
def ler(j, b, malha=0):
    def dados(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        n = PARTES[a["type"]]
        return np.frombuffer(b, TIPOS[a["componentType"]], a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
    p = j["meshes"][malha]["primitives"][0]
    at = p["attributes"]
    return [dados(at[k]).astype(np.float64) for k in ("POSITION", "NORMAL", "TEXCOORD_0")] + [dados(p["indices"]).reshape(-1, 3).astype(int)]


def abrir_glb(nome):
    d = (ORIGEM / "mint" / nome).read_bytes()
    n = struct.unpack("<I", d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]
    fotos = []
    for i in j["images"]:
        v = j["bufferViews"][i["bufferView"]]
        fotos.append(Image.open(io.BytesIO(b[v.get("byteOffset", 0):][:v["byteLength"]])).convert("RGB"))
    return ler(j, b), fotos


def gravar_glb(nome, pecas):
    """pecas: {nome: (pos, normal, uv, triangulos, centro)}. O centro vira a posição da peça."""
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(pecas)))}],
         "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "buffers": []}
    bruto = b""
    def por(x, tipo, forma, alvo):
        nonlocal bruto
        x = x.astype(tipo)
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(bruto), "byteLength": x.nbytes, "target": alvo})
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if tipo == np.float32 else 5125, "count": len(x), "type": forma}
        if forma == "VEC3":
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        j["accessors"].append(a)
        bruto += x.tobytes()
        return len(j["accessors"]) - 1
    for k, (p, n, u, t, c) in pecas.items():
        usados, novo = np.unique(t, return_inverse=True)
        c = np.array(c, float)
        at = {"POSITION": por(p[usados] - c, np.float32, "VEC3", 34962), "NORMAL": por(n[usados], np.float32, "VEC3", 34962),
              "TEXCOORD_0": por(u[usados], np.float32, "VEC2", 34962)}
        j["meshes"].append({"name": k, "primitives": [{"attributes": at, "indices": por(novo.reshape(-1), np.uint32, "SCALAR", 34963)}]})
        j["nodes"].append({"name": k, "mesh": len(j["meshes"]) - 1, "translation": c.tolist()})
        print(f"  {nome} {k}: {len(t)} triângulos")
    j["buffers"] = [{"byteLength": len(bruto)}]
    texto = json.dumps(j).encode()
    texto += b" " * (-len(texto) % 4)
    (MODELOS / nome).write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(bruto)) + struct.pack("<I4s", len(texto), b"JSON")
                                 + texto + struct.pack("<I4s", len(bruto), b"BIN\0") + bruto)


def cor_dos_triangulos(uv, t, foto):
    px = np.asarray(foto).astype(float)
    m = uv[t].mean(1) % 1
    return px[(m[:, 1] * px.shape[0]).astype(int) % px.shape[0], (m[:, 0] * px.shape[1]).astype(int) % px.shape[1]]


# ---------------------------------------------------------------- fotos
def foto(nome, imagem, lado, normal=False):
    if isinstance(imagem, (str, Path)):
        imagem = Image.open(imagem)
    imagem.resize((lado, lado), Image.LANCZOS).save(FOTOS / (nome + ".png"), optimize=True)
    # Só na primeira vez: o arquivo guarda a identidade da imagem, usada pela cena exportada.
    if not (FOTOS / (nome + ".png.import")).exists():
        (FOTOS / (nome + ".png.import")).write_text(IMPORTAR.format(nome + ".png", 1 if normal else 2))


def com_recorte(cor, recorte):
    """Junta foto e transparência. A cor vaza um pouco para fora, para a borda não ficar escura."""
    cor, recorte = np.asarray(cor.convert("RGB")).astype(float), np.asarray(recorte.convert("L")).astype(float) / 255
    media = (cor * recorte[..., None]).sum((0, 1)) / max(recorte.sum(), 1)
    cor = np.where(recorte[..., None] > .35, cor, media)
    return Image.fromarray(np.dstack([cor, recorte * 255]).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- peças
def dinossauro(arquivo, saida, cabeca_z, cabeca_y, pe_y, faixa_boca, tem_dentes):
    (p, n, u, t), (cor, _, relevo) = abrir_glb(arquivo)
    p[:, 1] -= p[:, 1].min()
    c, m = cor_dos_triangulos(u, t, cor), p[t].mean(1)
    r, g, b = c.T
    cabeca = (m[:, 2] > cabeca_z) & (m[:, 1] > cabeca_y)
    na_boca = cabeca & (m[:, 1] > faixa_boca[0]) & (m[:, 1] < faixa_boca[1])
    boca = na_boca & (r > g * 1.32) & (r > 70)
    dentes = tem_dentes & na_boca & ~boca & (c.min(1) > 150) & (np.abs(m[:, 0]) < .14)
    garras = (c.max(1) < 62) & ((m[:, 1] < pe_y) | ((m[:, 2] > .2) & ~cabeca))
    normal = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    normal /= np.linalg.norm(normal, axis=1, keepdims=True) + 1e-12
    resto = ~(boca | dentes | garras)
    barriga = resto & (normal[:, 1] < -.35) & (m[:, 1] > pe_y * 2)
    grupos = {"Pele": resto & ~barriga, "Barriga": barriga, "Boca": boca, "Dentes": dentes, "Garras": garras}
    gravar_glb(saida + ".glb", {k: (p, n, u, t[v], (0, 0, 0)) for k, v in grupos.items() if v.any()})
    foto(saida + "_cor", cor, 1024)
    foto(saida + "_normal", relevo, 512, True)


def jipe():
    (p, n, u, t), (cor, orm, relevo) = abrir_glb("muddy-off-road-4x4.glb")
    p[:, 1] -= p[:, 1].min()
    p *= 2.1
    p[:, [0, 2]] *= -1  # a frente passa a ser -z
    n[:, [0, 2]] *= -1
    c, m = cor_dos_triangulos(u, t, cor), p[t].mean(1)
    r, g, b = c.T
    livres, pecas = np.ones(len(t), bool), {}
    def tirar(nome, quais, centro=(0, 0, 0)):
        nonlocal livres
        quais = quais & livres
        livres = livres & ~quais
        pecas[nome] = (p, n, u, t[quais], centro)
    # Cada roda: tudo o que cabe no cilindro do pneu, do lado de fora do eixo.
    for nome, sx, z in (("RodaFrenteE", -1, -1.22), ("RodaFrenteD", 1, -1.22), ("RodaTrasE", -1, 1.23), ("RodaTrasD", 1, 1.23)):
        tirar(nome, (m[:, 0] * sx > .68) & (np.hypot(m[:, 1] - .512, m[:, 2] - z) < .55), (sx * .95, .512, z))
    farol = (m[:, 2] < -1.5) & (np.hypot(np.abs(m[:, 0]) - .74, m[:, 1] - 1.53) < .13)
    tirar("Farois", farol)
    # Os vidros ficam junto da pintura: lataria.gdshader separa os dois pela foto.
    janelas = (m[:, 1] > 1.8) & (m[:, 1] < 2.45) & ((np.abs(m[:, 0]) > .6) | (m[:, 2] < -.35) | (m[:, 2] > 1.6))
    tirar("Pintura", ((b > r * 1.1) & (m[:, 1] > .8) & (c.max(1) > 70)) | janelas)
    tirar("Chassi", livres.copy())
    gravar_glb("jipe.glb", pecas)
    foto("jipe_cor", cor, 1024)
    foto("jipe_normal", relevo, 512, True)
    foto("jipe_orm", orm, 512)


def planta(nome, quais, saida):
    """Junta as variações escolhidas em um arquivo; cada uma vira uma peça na origem."""
    pasta = ORIGEM / "ph" / nome
    j = json.loads((pasta / f"{nome}.gltf").read_text())
    b = (pasta / f"{nome}.bin").read_bytes()
    pecas = {}
    for i in quais:
        no = j["nodes"][i]
        p, n, u, t = ler(j, b, no["mesh"])
        pecas[f"Forma{len(pecas)}"] = (p, n, u, t, (0, 0, 0))
    gravar_glb(saida + ".glb", pecas)


def copa():
    """Cacho de folhas: ramos de jacarandá do Poly Haven, sobrepostos em uma imagem só."""
    base = Image.open(ORIGEM / "ph/jacaranda_tree/textures/jacaranda_tree_leaves_diff_1k.jpg").convert("RGB")
    ramos = [base.crop(q) for q in ((150, 0, 1024, 500), (0, 310, 440, 710), (250, 580, 1024, 1024))]
    sorte = np.random.default_rng(4)
    quadro = Image.new("RGBA", (1024, 1024))
    for i in range(46):
        ramo = ramos[i % 3]
        claro = np.asarray(ramo).max(2).astype(float)
        sombra = .55 + .45 * i / 45  # os de trás ficam mais escuros
        img = Image.fromarray(np.dstack([np.asarray(ramo) * sombra, np.clip((claro - 22) * 9, 0, 255)]).astype(np.uint8), "RGBA")
        escala = sorte.uniform(.42, .7)
        giro = sorte.uniform(0, 360)
        img = img.resize((int(img.width * escala), int(img.height * escala)), Image.LANCZOS).rotate(giro, expand=True, resample=Image.BICUBIC)
        a, d = sorte.uniform(0, 2 * np.pi), 330 * np.sqrt(sorte.uniform(0, 1))
        quadro.alpha_composite(img, (int(np.clip(512 + d * np.cos(a) - img.width / 2, 0, 1023 - img.width)), int(np.clip(512 + d * np.sin(a) - img.height / 2, 0, 1023 - img.height))))
    foto("copa", com_recorte(quadro, quadro.getchannel("A")), 1024)


def escamas():
    """Escamas miúdas que se repetem sem emenda: R e G são o relevo, B é a altura."""
    lado, sorte = 512, np.random.default_rng(9)
    grade = 22
    gx, gy = np.meshgrid(np.arange(grade), np.arange(grade))
    pontos = np.stack([gx + .5 * (gy % 2) + sorte.uniform(-.17, .17, gx.shape), gy + sorte.uniform(-.17, .17, gx.shape)], -1).reshape(-1, 2) / grade
    yy, xx = np.mgrid[0:lado, 0:lado] / lado
    d = np.full((2, lado, lado), 9.0)
    for q in pontos:
        dx, dy = (xx - q[0] + .5) % 1 - .5, (yy - q[1] + .5) % 1 - .5
        e = np.hypot(dx, dy)
        d[1] = np.where(e < d[0], d[0], np.minimum(d[1], e))
        d[0] = np.minimum(d[0], e)
    altura = np.clip((d[1] - d[0]) * grade / .75, 0, 1) ** .55
    fx = (np.roll(altura, -1, 1) - np.roll(altura, 1, 1)) * 2.2
    fy = (np.roll(altura, -1, 0) - np.roll(altura, 1, 0)) * 2.2
    k = 1 / np.sqrt(fx ** 2 + fy ** 2 + 1)
    foto("escamas", Image.fromarray((np.dstack([-fx * k * .5 + .5, -fy * k * .5 + .5, altura]) * 255).astype(np.uint8)), 512)


MODELOS.mkdir(parents=True, exist_ok=True)
FOTOS.mkdir(parents=True, exist_ok=True)
dinossauro("tyrannosaurus-rex.glb", "trex", .5, 1.0, .12, (1.12, 1.38), True)
dinossauro("velociraptor.glb", "raptor", .5, .9, .1, (.98, 1.08), False)
jipe()
planta("fern_02", (2, 3), "samambaia")
planta("shrub_03", (2, 3), "arbusto")
planta("rock_moss_set_01", (2, 5), "pedra")
PH = ORIGEM / "ph"
for nome, pasta in (("casca", "bark_brown_02"), ("lama", "brown_mud_03"), ("folhas", "forest_leaves_02")):
    foto(nome + "_cor", PH / pasta / "Diffuse.jpg", 1024)
    foto(nome + "_normal", PH / pasta / "nor_gl.jpg", 512, True)
for nome, pasta in (("samambaia", "fern_02"), ("arbusto", "shrub_03")):
    recorte = next((PH / pasta).glob("[aA]lpha.*"))
    foto(nome, com_recorte(Image.open(PH / pasta / f"textures/{pasta}_diff_1k.jpg"), Image.open(recorte)), 512)
foto("pedra_cor", PH / "rock_moss_set_01/textures/rock_moss_set_01_diff_1k.jpg", 512)
foto("pedra_normal", PH / "rock_moss_set_01/textures/rock_moss_set_01_nor_gl_1k.jpg", 512, True)
copa()
escamas()
print("floresta pronta")
