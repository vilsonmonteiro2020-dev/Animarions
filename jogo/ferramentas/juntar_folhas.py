"""Junta as folhas assadas por modelar_jipe.py e modelar_cabines.py nas três texturas que o jogo usa.

Uso: python juntar_folhas.py PASTA NOME DESTINO [lado]   (precisa de pillow e numpy)

NOME.png: cor já com a sombra das frestas. NOME_orm.png: oclusão, aspereza e metal. NOME_normal.png: relevo.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

pasta, nome, destino = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
lado = int(sys.argv[4]) if len(sys.argv) > 4 else 0


def ler(passo, modo):
    foto = Image.open(pasta / f"{nome}_{passo}.png").convert(modo)
    return foto.resize((lado, lado), Image.LANCZOS) if lado else foto


ao = np.asarray(ler("ao", "L"), dtype=np.float32) / 255.0
# O teto e o céu tapam bastante: sem levantar os meios-tons, tudo ficaria apagado.
ao = np.clip(ao * 1.25, 0.0, 1.0) ** 0.8
cor = np.asarray(ler("cor", "RGB"), dtype=np.float32) * (0.30 + 0.70 * ao[..., None])
Image.fromarray(cor.clip(0, 255).astype(np.uint8)).save(destino / f"{nome}.png", optimize=True)
orm = np.stack([(ao * 255).astype(np.uint8), np.asarray(ler("aspero", "L")), np.asarray(ler("metal", "L"))], -1)
Image.fromarray(orm).save(destino / f"{nome}_orm.png", optimize=True)
ler("normal", "RGB").save(destino / f"{nome}_normal.png", optimize=True)
