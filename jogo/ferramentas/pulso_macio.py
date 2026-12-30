#!/usr/bin/env python3
"""Põe um osso a mais no pulso, que gira metade do que a mão gira.

Com a dobra inteira em uma junta só, a pele do pulso murcha quando a mão vira. Dividida em duas, ela
mantém a grossura. O jogo move esse osso em jogador/pulso_macio.gd. Pode rodar de novo sem estragar.

Uso, na pasta do jogo (precisa de numpy):
    python3 ferramentas/pulso_macio.py jogador/personagem/personagem.glb
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

TIPOS = {5121: "u1", 5123: "<u2", 5126: "<f4"}


def dividir(caminho):
    bruto = Path(caminho).read_bytes(); tam = struct.unpack("<I", bruto[12:16])[0]
    g = json.loads(bruto[20:20 + tam]); b = bytearray(bruto[28 + tam:])
    nos, pele = g["nodes"], g["skins"][0]
    nomes = [nos[k]["name"] for k in pele["joints"]]
    if "punho_L" in nomes:
        return False

    def ver(i):
        a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]
        assert "byteStride" not in v or v["byteStride"] == {"VEC4": 4, "MAT4": 16}[a["type"]] * np.dtype(TIPOS[a["componentType"]]).itemsize
        n = {"VEC4": 4, "MAT4": 16}[a["type"]]
        return np.frombuffer(b, TIPOS[a["componentType"]], a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    feitos = set()
    for m in g["meshes"]:
        for parte in m["primitives"]:
            at = parte["attributes"]
            if "JOINTS_0" not in at or at["JOINTS_0"] in feitos:
                continue
            feitos.add(at["JOINTS_0"])
            j, w = ver(at["JOINTS_0"]), ver(at["WEIGHTS_0"])
            cheio = np.zeros((len(j), len(nomes) + 2)); np.add.at(cheio, (np.arange(len(j))[:, None], j.astype(int)), w.astype(float))
            separar(cheio, nomes + ["punho_L", "punho_R"])
            o = np.argsort(-cheio, 1, kind="stable")[:, :4]; novo = np.take_along_axis(cheio, o, 1)
            novo *= (w.sum(1) / novo.sum(1))[:, None]
            j[:] = np.where(novo > 0, o, 0)
            w[:] = novo if w.dtype == np.float32 else np.round(novo)
    ib = ver(pele["inverseBindMatrices"]).copy(); del j, w
    for l in "LR":
        mao = next(k for k, n in enumerate(nos) if n.get("name") == "mao_" + l)
        pai = next(n for n in nos if mao in n.get("children", ()))
        nos.append({"name": "punho_" + l, **{k: v for k, v in nos[mao].items() if k in ("translation", "rotation", "scale")}})
        pai["children"].append(len(nos) - 1); pele["joints"].append(len(nos) - 1)
        ib = np.concatenate([ib, ib[nomes.index("mao_" + l)][None]])
    a = g["accessors"][pele["inverseBindMatrices"]]
    b += b"\0" * (-len(b) % 4)
    g["bufferViews"].append({"buffer": 0, "byteOffset": len(b), "byteLength": ib.nbytes}); b += ib.tobytes()
    a.update(bufferView=len(g["bufferViews"]) - 1, byteOffset=0, count=len(ib)); g["buffers"][0]["byteLength"] = len(b)
    texto = json.dumps(g, separators=(",", ":")).encode(); texto += b" " * (-len(texto) % 4)
    Path(caminho).write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(texto) + len(b)) + struct.pack("<I4s", len(texto), b"JSON")
                              + texto + struct.pack("<I4s", len(b), b"BIN\0") + bytes(b))
    return True


def separar(pesos, nomes):
    """O que a mão e o antebraço dividem passa para o osso do meio."""
    for l in "LR":
        a, h = nomes.index("antebraco_" + l), nomes.index("mao_" + l)
        meio = 2 * np.minimum(pesos[:, a], pesos[:, h])
        pesos[:, a] -= meio / 2; pesos[:, h] -= meio / 2; pesos[:, nomes.index("punho_" + l)] = meio
    return pesos


def juntar(pesos, nomes):
    """O contrário, para quem costura roupa em cima do corpo: devolve o peso ao antebraço e à mão."""
    for l in "LR":
        if "punho_" + l in nomes:
            k = nomes.index("punho_" + l)
            for n in ("antebraco_", "mao_"):
                pesos[:, nomes.index(n + l)] += pesos[:, k] / 2
            pesos[:, k] = 0
    return pesos


if __name__ == "__main__":
    for arquivo in sys.argv[1:]:
        print(arquivo, "dividido" if dividir(arquivo) else "já estava dividido")
