#!/usr/bin/env python3
"""Junta aos materiais da cidade o mapa que diz onde cada foto é lisa, áspera, funda ou de metal (PBR completo).

Uso: python3 -I ferramentas/preparar_rugosidade.py PASTA
PASTA/<nome no Poly Haven>_arm.jpg em 1k (CC0). Grava mundo/cidade/materiais/<nome>_orm.png e liga no .tres.
"""
import sys
from pathlib import Path

from PIL import Image

MATERIAIS = Path(__file__).resolve().parent.parent / "mundo" / "cidade" / "materiais"
FOTOS = {"tijolo": "red_brick_03", "tijolo_escuro": "brick_wall_10", "reboco_gasto": "damaged_plaster", "reboco_mofado": "white_plaster_rough_02",
         "telha": "clay_roof_tiles_02", "telha_velha": "roof_07", "calcada": "concrete_pavement", "pedra": "pavement_02", "porta_de_aco": "painted_metal_shutter",
         "chapa": "rusty_painted_metal", "tabuas": "weathered_plank_siding", "assoalho": "wood_floor_worn", "linoleo": "old_linoleum_flooring_01",
         "reboco": "painted_plaster_wall", "ladrilho": "floor_tiles_06"}
METAIS = ("porta_de_aco", "chapa")

for nome, foto in FOTOS.items():
    Image.open(Path(sys.argv[1]) / f"{foto}_arm.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(MATERIAIS / f"{nome}_orm.png", optimize=True)
    importa = MATERIAIS / f"{nome}_orm.png.import"
    if not importa.exists():
        molde = (MATERIAIS / f"{nome}.png.import").read_text().splitlines()
        importa.write_text("\n".join(l.replace(f"{nome}.png", f"{nome}_orm.png") for l in molde if not l.startswith(("uid=", "path", "dest_files", "metadata"))) + "\n")
    tinta = MATERIAIS / f"{nome}.tres"
    texto = tinta.read_text()
    if "_orm.png" in texto:
        continue
    texto = texto.replace("\n[resource]\n", f'[ext_resource type="Texture2D" path="res://mundo/cidade/materiais/{nome}_orm.png" id="orm"]\n\n[resource]\n', 1)
    linhas = [l for l in texto.rstrip().splitlines() if not l.startswith("roughness =")]
    linhas += ['roughness_texture = ExtResource("orm")', "roughness_texture_channel = 1", "ao_enabled = true", "ao_light_affect = 0.4",
               'ao_texture = ExtResource("orm")', "ao_texture_channel = 0"]
    if nome in METAIS:
        # Um pouco menos metal que na foto: sem sala de espelhos em volta, metal puro fica preto.
        linhas += ["metallic = 0.6", 'metallic_texture = ExtResource("orm")', "metallic_texture_channel = 2"]
    tinta.write_text("\n".join(linhas) + "\n")
