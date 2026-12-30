#!/usr/bin/env python3
"""Prepara carros, motos, armadura do zumbi e armário: põe em metros, vira a frente para -Z, reduz e grava.

Uso: python3 ferramentas/gerar_veiculos.py PASTA_DOS_GLB CAMINHO/meshoptimizer/package
Os .glb vêm de mint.gg (CC0); endereços em CREDITS.md. Precisa de numpy, Pillow e node.
"""
import io
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

AQUI = Path(__file__).resolve().parent
JOGO = AQUI.parent
ORIGEM, MESHOPT = Path(sys.argv[1]), sys.argv[2]
CARROS, ZUMBIS, MOVEIS = "veiculos/modelos", "zumbis/modelos", "interacao/modelos"
# nome no jogo: (arquivo, pasta, eixo medido, tamanho real em metros, triângulos, lado da textura)
MODELOS = {
    "carro_popular": ("1990s-compact-hatchback", CARROS, 2, 3.9, 7000, 1024),
    "seda": ("1990s-family-sedan", CARROS, 2, 4.6, 7000, 1024),
    "viatura": ("black-and-white-police-car", CARROS, 2, 4.9, 7000, 1024),
    "ambulancia": ("box-ambulance-truck", CARROS, 2, 5.7, 7500, 1024),
    "picape_velha": ("rusty-old-pickup-truck", CARROS, 2, 4.9, 7000, 1024),
    "carro_enferrujado": ("rusty-abandoned-car", CARROS, 2, 4.4, 7000, 1024),
    "moto_policia": ("police-motorcycle", CARROS, 2, 2.4, 7500, 1024),
    "moto_popular": ("red-commuter-motorcycle", CARROS, 2, 2.0, 7500, 1024),
    "moto_viagem": ("adventure-touring-motorcycle", CARROS, 2, 2.25, 7500, 1024),
    "moto_custom": ("chopper-motorcycle", CARROS, 2, 2.4, 7500, 1024),
    "capacete": ("military-combat-helmet", ZUMBIS, 0, .27, 1200, 512),
    "colete_tatico": ("black-tactical-vest", ZUMBIS, 1, .52, 1800, 512),
    "armario_vestiario": ("metal-school-locker", MOVEIS, 1, 2.0, 1500, 512),
}
TIPOS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}
IMPORTAR = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{2}/{0}"

[params]

compress/mode=2
compress/normal_map={1}
mipmaps/generate=true
detect_3d/compress_to=0
'''
TINTA = '''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://{1}/{0}.png" id="1"]
[ext_resource type="Texture2D" path="res://{1}/{0}_normal.png" id="2"]
[ext_resource type="Texture2D" path="res://{1}/{0}_orm.png" id="3"]

[resource]
albedo_texture = ExtResource("1")
{2}metallic = 0.7
metallic_texture = ExtResource("3")
metallic_texture_channel = 2
roughness = 0.9
roughness_texture = ExtResource("3")
roughness_texture_channel = 1
normal_enabled = true
normal_texture = ExtResource("2")
rim_enabled = true
rim = 0.15
'''

PINTURA = '''[gd_resource type="ShaderMaterial" format=3]

[ext_resource type="Shader" path="res://veiculos/veiculo.gdshader" id="0"]
[ext_resource type="Texture2D" path="res://{1}/{0}.png" id="1"]
[ext_resource type="Texture2D" path="res://{1}/{0}_normal.png" id="2"]
[ext_resource type="Texture2D" path="res://{1}/{0}_orm.png" id="3"]
[ext_resource type="Texture2D" path="res://mundo/materiais/manchas_clima.png" id="4"]
[ext_resource type="Texture2D" path="res://veiculos/modelos/gotas.png" id="5"]

[resource]
shader = ExtResource("0")
shader_parameter/cor = ExtResource("1")
shader_parameter/relevo = ExtResource("2")
shader_parameter/orm = ExtResource("3")
shader_parameter/manchas = ExtResource("4")
shader_parameter/gotas = ExtResource("5")
shader_parameter/farol = Vector4({2})
shader_parameter/lanterna = Vector4({3})
shader_parameter/giroflex = Vector4({4})
'''
# Meio do farol, da lanterna e do giroflex esquerdos, em metros, e o raio de cada um.
# Escurece peças de cor viva demais para o clima do jogo.
TONS = {"armario_vestiario": "0.95, 0.72, 0.6"}
NADA = "0, 0, 0, 0"
LUZES = {
    "carro_popular": ("0.66, 0.78, -1.78, 0.21", "0.75, 0.9, 1.78, 0.24", NADA),
    "seda": ("0.68, 0.7, -2.08, 0.2", "0.74, 0.85, 2.12, 0.26", NADA),
    "viatura": ("0.78, 0.73, -2.2, 0.28", "0.85, 0.87, 2.3, 0.3", "0.35, 1.58, 0, 0.42"),
    "ambulancia": ("0.85, 1.0, -2.45, 0.24", "0.95, 1.17, 2.63, 0.27", "0.5, 2.62, -0.6, 0.6"),
    "picape_velha": ("0.72, 0.95, -2.2, 0.2", NADA, NADA),
    "carro_enferrujado": ("0.6, 0.85, -2.05, 0.18", NADA, NADA),
    "moto_policia": ("0.1, 1.15, -0.85, 0.2", NADA, "0.28, 1.52, -0.65, 0.22"),
    "moto_popular": ("0, 1.07, -0.62, 0.15", "0, 0.9, 0.9, 0.13", NADA),
    "moto_viagem": ("0.05, 1.2, -0.82, 0.11", NADA, NADA),
    "moto_custom": ("0, 1.07, -0.55, 0.12", NADA, NADA),
}


def gotas():
    """Pingos parados na lataria: inclinação em vermelho e verde, presença em azul. Repete sem emenda."""
    sorte, n = np.random.default_rng(8), 512
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy, tem = np.zeros((n, n)), np.zeros((n, n)), np.zeros((n, n))
    for _ in range(520):
        cx, cy, r = sorte.uniform(0, n), sorte.uniform(0, n), sorte.gamma(2.2, 1.7) + 2
        u = (x - cx + n / 2) % n - n / 2
        v = ((y - cy + n / 2) % n - n / 2) / sorte.uniform(1, 1.5)
        d = np.hypot(u, v) / r
        ali = d < 1
        dx[ali], dy[ali], tem[ali] = (u / r)[ali], (v / r)[ali], np.clip((1 - d[ali]) * 4, 0, 1)
    pasta = JOGO / CARROS
    Image.fromarray((np.dstack([dx * .5 + .5, dy * .5 + .5, tem]) * 255).astype("u1")).save(pasta / "gotas.png", optimize=True)
    if not (pasta / "gotas.png.import").exists():
        (pasta / "gotas.png.import").write_text(IMPORTAR.format("gotas.png", 2, CARROS))


def abrir(arquivo):
    d = (ORIGEM / (arquivo + ".glb")).read_bytes()
    n = struct.unpack("<I", d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]

    def dados(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = PARTES[a["type"]]
        return np.frombuffer(b, TIPOS[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)

    p = j["meshes"][0]["primitives"][0]
    at, m = p["attributes"], j["materials"][p["material"]]

    def foto(ref):
        v = j["bufferViews"][j["images"][j["textures"][ref["index"]]["source"]]["bufferView"]]
        return Image.open(io.BytesIO(b[v.get("byteOffset", 0):][:v["byteLength"]])).convert("RGB")

    pbr = m["pbrMetallicRoughness"]
    return ([dados(at[k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0")], dados(p["indices"]).reshape(-1, 3).astype(int),
            foto(pbr["baseColorTexture"]), foto(pbr["metallicRoughnessTexture"]), foto(m["normalTexture"]))


def reduzir(pos, nor, uv, tri, alvo):
    with tempfile.TemporaryDirectory() as t:
        e, s = Path(t) / "e", Path(t) / "s"
        v = pos.astype("<f4").tobytes() + np.c_[nor, uv].astype("<f4").tobytes()
        e.write_bytes(struct.pack("<II", len(pos), tri.size) + v + tri.astype("<u4").tobytes())
        subprocess.run(["node", str(AQUI / "reduzir_malha.mjs"), MESHOPT, e, s, str(alvo)], check=True)
        return np.frombuffer(s.read_bytes(), "<u4").reshape(-1, 3).astype(int)


def gravar(pasta, nome, pos, nor, uv, tri):
    usados, novo = np.unique(tri, return_inverse=True)
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": nome, "mesh": 0}],
         "meshes": [], "accessors": [], "bufferViews": []}
    bruto = b""

    def por(x, forma):
        nonlocal bruto
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(bruto), "byteLength": x.nbytes})
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if x.dtype == np.float32 else 5125, "count": len(x) if forma != "SCALAR" else x.size, "type": forma}
        if forma == "VEC3":
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        j["accessors"].append(a)
        bruto += x.tobytes()
        return len(j["accessors"]) - 1

    at = {"POSITION": por(pos[usados].astype(np.float32), "VEC3"), "NORMAL": por(nor[usados].astype(np.float32), "VEC3"),
          "TEXCOORD_0": por(uv[usados].astype(np.float32), "VEC2")}
    j["meshes"].append({"name": nome, "primitives": [{"attributes": at, "indices": por(novo.reshape(-1).astype(np.uint32), "SCALAR")}]})
    j["buffers"] = [{"byteLength": len(bruto)}]
    texto = json.dumps(j).encode()
    texto += b" " * (-len(texto) % 4)
    (pasta / (nome + ".glb")).write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(bruto)) + struct.pack("<I4s", len(texto), b"JSON")
                                          + texto + struct.pack("<I4s", len(bruto), b"BIN\0") + bruto)


gotas()
for nome, (arquivo, destino, eixo, medida, alvo, lado) in MODELOS.items():
    if len(sys.argv) > 3 and nome not in sys.argv[3:]:
        continue
    pasta = JOGO / destino
    pasta.mkdir(parents=True, exist_ok=True)
    (pos, nor, uv), tri, cor, orm, relevo = abrir(arquivo)
    pos = pos * medida / np.ptp(pos[:, eixo])
    pos -= [(pos[:, 0].max() + pos[:, 0].min()) / 2, pos[:, 1].min(), (pos[:, 2].max() + pos[:, 2].min()) / 2]
    pos[:, [0, 2]] *= -1  # a frente passa a ser -z
    nor[:, [0, 2]] *= -1
    tri = reduzir(pos, nor, uv, tri, alvo)
    gravar(pasta, nome, pos, nor, uv, tri)
    for sufixo, im, tamanho in (("", cor, lado), ("_normal", relevo, 512), ("_orm", orm, lado // 2)):
        arq = f"{nome}{sufixo}.png"
        im.resize((tamanho, tamanho), Image.LANCZOS).save(pasta / arq, optimize=True)
        if not (pasta / (arq + ".import")).exists():
            (pasta / (arq + ".import")).write_text(IMPORTAR.format(arq, 1 if sufixo == "_normal" else 2, destino))
    if destino == CARROS:
        (pasta / (nome + ".tres")).write_text(PINTURA.format(nome, destino, *LUZES.get(nome, (NADA, NADA, NADA))))
    elif destino != "zumbis/modelos":  # capacete e colete usam zumbis/armadura.gdshader
        (pasta / (nome + ".tres")).write_text(TINTA.format(nome, destino, f"albedo_color = Color({TONS[nome]}, 1)\n" if nome in TONS else ""))
    print(nome, len(tri), "triângulos", np.round(np.ptp(pos, axis=0), 2))
