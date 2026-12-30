#!/usr/bin/env python3
"""Prepara móveis e materiais da cidade: junta todas as fotos dos móveis em uma imagem só e reduz os modelos.

Uso: python3 -I ferramentas/preparar_cidade.py PASTA CAMINHO/meshoptimizer/package
PASTA/ph/<nome>/ (modelos) e PASTA/tex/<nome>/cor.jpg e normal.jpg, tudo do Poly Haven em 1k (CC0).
Grava mundo/cidade/modelos/ e mundo/cidade/materiais/. Precisa de numpy, Pillow e node.
"""
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance

AQUI = Path(__file__).resolve().parent
ORIGEM, MESHOPT = Path(sys.argv[1]), sys.argv[2]
CIDADE = AQUI.parent / "mundo" / "cidade"
MODELOS, MATERIAIS = CIDADE / "modelos", CIDADE / "materiais"
QUADRO = 512
COLUNAS, LINHAS = 8, 4

# nome no jogo: (modelo, triângulos, só os nós que começam com um destes nomes)
MOVEIS = {
    "poltrona": ("ArmChair_01", 700, None), "sofa": ("sofa_02", 800, None), "mesa": ("dining_table", 400, None),
    "cadeira": ("painted_wooden_chair_02", 280, None), "comoda": ("painted_wooden_cabinet_02", 500, None),
    "estante": ("wooden_bookshelf_worn", 700, None), "prateleira": ("steel_frame_shelves_01", 500, None),
    "fogao": ("electric_stove", 1100, None), "escrivaninha": ("metal_office_desk", 700, None),
    "carteira": ("SchoolDesk_01", 300, None), "cadeira_escola": ("SchoolChair_01", 260, None),
    "lousa": ("standing_chalkboard_01", 400, None), "caixa_registradora": ("CashRegister_01", 700, None),
    "televisao": ("Television_01", 500, None),
    "papelao": ("cardboard_box_01", 300, None), "lixeira": ("metal_trash_can", 600, ["metal_trash_can_rust"]),
    "pneu": ("old_tyre", 500, None), "ferramentas": ("metal_tool_chest", 700, None), "caixa_de_luz": ("utility_box_02", 500, None),
    "cadeira_plastica": ("plastic_monobloc_chair_01", 500, None), "mesa_de_praca": ("wooden_picnic_table", 600, None),
    "barreira": ("concrete_road_barrier", 300, None), "hidrante": ("fire_hydrant", 700, ["fire_hydrant_aged", "fire_hydrant_cap_01_aged", "fire_hydrant_cap_02_aged", "fire_hydrant_cap_03_aged"]),
    "poste": ("street_lamp_02", 900, None), "ar_condicionado": ("exterior_aircon_unit", 500, ["exterior_aircon_unit_rusted"]),
    "carro_coberto": ("covered_car", 1400, None), "botijao": ("propane_tank", 500, None),
    "caixote_militar": ("old_military_crate", 600, ["old_military_crate_lid_a", "old_military_crate_loop_a", "old_military_crate_latch_a", "old_military_crate_cloth_a", "old_military_crate_a"]),
}
# Modelos que vêm fora de escala: altura certa, em metros.
ALTURAS = {"mesa": .74, "prateleira": 1.95, "comoda": 1.9, "cadeira": 1.0, "cadeira_escola": .85, "carteira": .76, "caixa_registradora": .45, "fogao": .88}
# nome: (foto, metros por repetição, lado, brilho, saturação, aspereza)
TINTAS = {
    "tijolo": ("red_brick_03", 1.6, 1024, 1, 1, .9), "tijolo_escuro": ("brick_wall_10", 2.4, 1024, 1.25, 1, .85),
    "reboco_gasto": ("damaged_plaster", 3.2, 1024, 1, 1, .92), "reboco_mofado": ("white_plaster_rough_02", 4.0, 1024, 1, .55, .95),
    "telha": ("clay_roof_tiles_02", 3.0, 1024, .85, .9, .85), "telha_velha": ("roof_07", 3.0, 1024, 1, 1, .9),
    "calcada": ("concrete_pavement", 2.4, 1024, .68, .8, .9), "pedra": ("pavement_02", 3.0, 1024, .66, .7, .85),
    "grama": ("leafy_grass", 3.5, 1024, .85, 1, .95), "grama_seca": ("withered_grass", 3.5, 1024, .7, .85, .95),
    "grama_rala": ("sparse_grass", 3.0, 1024, 1.15, .85, .95), "folhas": ("forest_floor", 3.5, 1024, .62, .75, .95),
    "porta_de_aco": ("painted_metal_shutter", 2.0, 512, 1, 1, .5), "chapa": ("rusty_painted_metal", 2.0, 512, 1, 1, .6),
    "tabuas": ("weathered_plank_siding", 2.4, 1024, 1.35, 1, .85), "assoalho": ("wood_floor_worn", 2.2, 1024, .85, .95, .55),
    "linoleo": ("old_linoleum_flooring_01", 1.6, 1024, .85, .9, .45),
    "reboco": ("painted_plaster_wall", 3.0, 1024, 1.25, .25, .9), "ladrilho": ("floor_tiles_06", 2.4, 512, .8, .5, .5),
}
TIPOS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}
IMPORTAR = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://mundo/cidade/{2}/{0}"

[params]

compress/mode=2
compress/normal_map={1}
mipmaps/generate=true
detect_3d/compress_to=0
'''
TINTA = '''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://mundo/cidade/{pasta}/{nome}.png" id="1"]
[ext_resource type="Texture2D" path="res://mundo/cidade/{pasta}/{nome}_normal.png" id="2"]

[resource]
vertex_color_use_as_albedo = true
albedo_texture = ExtResource("1")
roughness = {aspereza}
normal_enabled = true
normal_texture = ExtResource("2")
uv1_scale = Vector3({escala}, {escala}, {escala})
'''


def salvar(pasta, nome, imagem, normal=False):
    imagem.convert("RGB").save(pasta / f"{nome}.png", optimize=True)
    # Só na primeira vez: o arquivo guarda a identidade da imagem.
    if not (pasta / f"{nome}.png.import").exists():
        (pasta / f"{nome}.png.import").write_text(IMPORTAR.format(f"{nome}.png", 1 if normal else 2, pasta.name))


def girar(q, v):
    q = np.array(q, float)
    return v + 2 * np.cross(q[:3], np.cross(q[:3], v) + q[3] * v)


def abrir(modelo, prefixos):
    """Devolve as peças do modelo no lugar certo: (pos, normal, uv, triângulos, foto de cor, foto de relevo)."""
    pasta = ORIGEM / "ph" / modelo
    j = json.loads((pasta / f"{modelo}.gltf").read_text())
    b = (pasta / j["buffers"][0]["uri"]).read_bytes()

    def dados(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = PARTES[a["type"]]
        return np.frombuffer(b, TIPOS[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)

    def foto(ref):
        return pasta / j["images"][j["textures"][ref["index"]]["source"]]["uri"] if ref else None

    def visitar(i, rot, pos):
        no = j["nodes"][i]
        r, t = no.get("rotation", [0, 0, 0, 1]), np.array(no.get("translation", [0, 0, 0]), float)
        def aplicar(v, ponto):
            v = girar(r, v) + (t if ponto else 0)
            for r2, t2 in reversed(list(zip(rot, pos))):
                v = girar(r2, v) + (t2 if ponto else 0)
            return v
        if "mesh" in no and (prefixos is None or (no["name"] in prefixos or modelo in ("metal_trash_can",) and no["name"].startswith(prefixos[0]))):
            for p in j["meshes"][no["mesh"]]["primitives"]:
                at, m = p["attributes"], j["materials"][p["material"]]
                pbr = m["pbrMetallicRoughness"]
                vidro = "glass" in m["name"] or "bulb" in m["name"] or "baseColorTexture" not in pbr
                yield (aplicar(dados(at["POSITION"]).astype(float), True), aplicar(dados(at["NORMAL"]).astype(float), False),
                       dados(at["TEXCOORD_0"]).astype(float), dados(p["indices"]).reshape(-1, 3).astype(int),
                       None if vidro else foto(pbr["baseColorTexture"]), None if vidro else foto(m.get("normalTexture")))
        for f in no.get("children", []):
            yield from visitar(f, rot + [r], pos + [t])
    for i in j["scenes"][0]["nodes"]:
        yield from visitar(i, [], [])


def reduzir(pos, nor, uv, tri, alvo):
    with tempfile.TemporaryDirectory() as t:
        e, s = Path(t) / "e", Path(t) / "s"
        v = pos.astype("<f4").tobytes() + np.c_[nor, uv].astype("<f4").tobytes()
        e.write_bytes(struct.pack("<II", len(pos), tri.size) + v + tri.astype("<u4").tobytes())
        subprocess.run(["node", str(AQUI / "reduzir_malha.mjs"), MESHOPT, e, s, str(alvo)], check=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        return np.frombuffer(s.read_bytes(), "<u4").reshape(-1, 3).astype(int)


def gravar(caminho, pecas):
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(pecas)))}],
         "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    bruto = b""

    def por(x, forma):
        nonlocal bruto
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(bruto), "byteLength": x.nbytes})
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if x.dtype == np.float32 else 5125, "count": len(x), "type": forma}
        if forma == "VEC3":
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        j["accessors"].append(a)
        bruto += x.tobytes()
        return len(j["accessors"]) - 1

    for nome, (p, n, u, t) in pecas.items():
        usados, novo = np.unique(t, return_inverse=True)
        at = {"POSITION": por(p[usados].astype(np.float32), "VEC3"), "NORMAL": por(n[usados].astype(np.float32), "VEC3"),
              "TEXCOORD_0": por(u[usados].astype(np.float32), "VEC2")}
        j["nodes"].append({"name": nome, "mesh": len(j["meshes"])})
        j["meshes"].append({"name": nome, "primitives": [{"attributes": at, "indices": por(novo.reshape(-1).astype(np.uint32), "SCALAR")}]})
    j["buffers"] = [{"byteLength": len(bruto)}]
    texto = json.dumps(j).encode()
    texto += b" " * (-len(texto) % 4)
    caminho.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(bruto)) + struct.pack("<I4s", len(texto), b"JSON")
                        + texto + struct.pack("<I4s", len(bruto), b"BIN\0") + bruto)


def moveis():
    cor = Image.new("RGB", (COLUNAS * QUADRO, LINHAS * QUADRO), (90, 90, 90))
    relevo = Image.new("RGB", cor.size, (128, 128, 255))
    quadros, pecas = {}, {}

    def quadro(foto, normal):
        if foto not in quadros:
            n = len(quadros)
            canto = (n % COLUNAS * QUADRO, n // COLUNAS * QUADRO)
            if canto[1] >= cor.height:
                raise SystemExit("faltou espaço na imagem dos móveis")
            cor.paste(Image.open(foto).convert("RGB").resize((QUADRO, QUADRO), Image.LANCZOS), canto)
            if normal:
                relevo.paste(Image.open(normal).convert("RGB").resize((QUADRO, QUADRO), Image.LANCZOS), canto)
            quadros[foto] = canto
        return quadros[foto]

    for nome, (modelo, alvo, prefixos) in MOVEIS.items():
        juntos, base, tamanho = [[], [], [], []], 0, np.array(cor.size, float)
        for p, n, u, t, foto, normal in abrir(modelo, prefixos):
            if foto is None:  # vidro e lâmpada: um ponto escuro reservado no canto da imagem
                novo = np.full_like(u, 1.0) - 6 / tamanho
            else:
                x, y = quadro(foto, normal)
                u = u - np.floor(u.min(0) + 1e-4)
                novo = (np.array([x, y]) + 3 + np.clip(u, 0, 1) * (QUADRO - 6)) / tamanho
            for lista, v in zip(juntos, (p, n, novo, t + base)):
                lista.append(v)
            base += len(p)
        p, n, u, t = [np.concatenate(v) for v in juntos]
        p[:, [0, 2]] -= (p[:, [0, 2]].max(0) + p[:, [0, 2]].min(0)) / 2
        p[:, 1] -= p[:, 1].min()
        if nome in ALTURAS:
            p *= ALTURAS[nome] / p[:, 1].max()
        t = reduzir(p, n, u, t, alvo)
        pecas[nome] = (p, n, u, t)
        print(f"{nome:20s} {len(t):5d} triângulos  {np.round(np.ptp(p, axis=0), 2)}")
    cor.paste((14, 16, 18), (cor.width - 16, cor.height - 16, cor.width, cor.height))
    print(len(quadros), "quadros de", COLUNAS * LINHAS)
    salvar(MODELOS, "moveis", ImageEnhance.Color(cor).enhance(.85))
    salvar(MODELOS, "moveis_normal", relevo.resize((cor.width // 2, cor.height // 2), Image.LANCZOS), True)
    (MODELOS / "moveis.tres").write_text(TINTA.format(pasta="modelos", nome="moveis", aspereza=.72, escala=1))
    gravar(MODELOS / "moveis.glb", pecas)


MODELOS.mkdir(parents=True, exist_ok=True)
MATERIAIS.mkdir(parents=True, exist_ok=True)
moveis()
for nome, (foto, metros, lado, brilho, viva, aspereza) in TINTAS.items():
    im = Image.open(ORIGEM / "tex" / foto / "cor.jpg").convert("RGB").resize((lado, lado), Image.LANCZOS)
    salvar(MATERIAIS, nome, ImageEnhance.Brightness(ImageEnhance.Color(im).enhance(viva)).enhance(brilho))
    salvar(MATERIAIS, nome + "_normal", Image.open(ORIGEM / "tex" / foto / "normal.jpg").resize((512, 512), Image.LANCZOS), True)
    (MATERIAIS / f"{nome}.tres").write_text(TINTA.format(pasta="materiais", nome=nome, aspereza=aspereza, escala=round(1 / metros, 4)))
