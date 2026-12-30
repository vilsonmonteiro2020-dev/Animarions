"""Monta o ramo de folhas e a casca das árvores, com fotos do Poly Haven (CC0).

Uso: python3 -I ferramentas/preparar_arvores.py PASTA
PASTA/island_tree_01_leaves_diff_1k.jpg, PASTA/island_tree_01_a.png (alpha), PASTA/folha_n.jpg (relevo) e PASTA/tex/bark_platanus/{cor,normal}.jpg
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ORIGEM = Path(sys.argv[1])
FOTOS = Path(__file__).resolve().parent.parent / "mundo" / "floresta" / "fotos"
LADO = 2048  # desenha em dobro e reduz: as folhas ficam com a beira limpa
sorte = np.random.default_rng(11)


def folhas():
    """As oito folhas da foto, separadas, com o cabinho para baixo."""
    cor = Image.open(ORIGEM / "island_tree_01_leaves_diff_1k.jpg").convert("RGB")
    relevo = Image.open(ORIGEM / "folha_n.jpg").convert("RGB")
    recorte = Image.open(ORIGEM / "island_tree_01_a.png").convert("L")
    # Tira os riscos finos do recorte original.
    recorte = recorte.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.MaxFilter(9))
    recorte = Image.fromarray(np.where(np.asarray(cor).max(2) > 26, np.asarray(recorte), 0).astype(np.uint8))
    lista = []
    for x0, y0, x1, y1 in ((15, 15, 158, 425), (165, 15, 352, 412), (368, 22, 508, 375), (525, 40, 685, 380), (705, 15, 850, 430),
                           (15, 635, 195, 1010), (220, 585, 370, 1022), (430, 610, 590, 1022)):
        img = cor.crop((x0, y0, x1, y1))
        img.putalpha(recorte.crop((x0, y0, x1, y1)))
        lista.append((img, relevo.crop((x0, y0, x1, y1))))
    return lista


def ramo():
    modelos = folhas()
    quadro = Image.new("RGBA", (LADO, LADO))
    fundos = Image.new("RGB", (LADO, LADO), (128, 128, 255))
    pincel = ImageDraw.Draw(quadro)
    ponteiras = []

    def galho(p, rumo, comprido, grosso, nivel):
        passos = 9
        for i in range(passos):
            rumo += sorte.normal(0, .07)
            q = p + np.array([np.sin(rumo), -np.cos(rumo)]) * comprido / passos
            pincel.line([*p, *q], fill=(74, 55, 38, 255), width=max(int(grosso * (1 - .75 * i / passos)), 4))
            p = q
            if nivel < 2 and i > 0:
                lado = 1 if i % 2 else -1
                galho(p, rumo + lado * sorte.uniform(.7, 1.15), comprido * sorte.uniform(.4, .6) * (1 - .35 * i / passos), grosso * .5, nivel + 1)
            if (nivel > 0 and i > 1) or i > 5:
                for lado in (-1, 1):
                    if sorte.random() < .42:  # o céu precisa aparecer entre as folhas
                        continue
                    ponteiras.append((p.copy(), rumo + lado * sorte.uniform(.4, 1.1)))
        ponteiras.append((p.copy(), rumo))

    galho(np.array([LADO * .5, LADO * .985]), 0.0, LADO * .6, 30, 0)
    ordem = sorte.permutation(len(ponteiras))
    for vez, qual in enumerate(ordem):
        p, rumo = ponteiras[qual]
        img, rel = modelos[sorte.integers(len(modelos))]
        alto = sorte.uniform(105, 165)
        img = img.resize((int(img.width * alto / img.height * sorte.uniform(.8, 1.1)), int(alto)), Image.LANCZOS)
        n = np.asarray(rel.resize(img.size, Image.LANCZOS)).astype(float) / 127.5 - 1
        # Cada folha virada para um lado, e arqueada em volta da nervura: é isso que a luz mostra como volume.
        meio = np.linspace(-1, 1, img.width)[None, :]
        n[..., 0] = n[..., 0] * 1.4 + meio * .55 + sorte.normal(0, .34)
        n[..., 1] = n[..., 1] * 1.4 + sorte.normal(.1, .34)
        giro = np.radians(np.degrees(rumo))
        n = np.dstack([n[..., 0] * np.cos(giro) + n[..., 1] * np.sin(giro), -n[..., 0] * np.sin(giro) + n[..., 1] * np.cos(giro), n[..., 2]])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        a = np.asarray(img).astype(float)
        # As de trás na sombra; umas amareladas, a maioria bem verde.
        luz = (.5 + .6 * vez / len(ordem)) * sorte.uniform(.85, 1.15)
        a[..., :3] *= luz * (np.array([1.25, 1.15, .8]) if sorte.random() < .04 else np.array([.78, 1.08, .72]))
        # O cabo no centro da imagem, para girar em volta dele.
        roda = Image.new("RGBA", (int(alto * 2), int(alto * 2)))
        roda.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), (int(alto - img.width / 2), 0))
        roda = roda.rotate(-np.degrees(rumo), resample=Image.BICUBIC)
        roda_n = Image.new("RGB", roda.size, (128, 128, 255))
        roda_n.paste(Image.fromarray(((n + 1) * 127.5).astype(np.uint8)), (int(alto - img.width / 2), 0))
        roda_n = roda_n.rotate(-np.degrees(rumo), resample=Image.BICUBIC)
        canto = (int(p[0] - alto), int(p[1] - alto))
        inicio = (max(-canto[0], 0), max(-canto[1], 0))
        fundos.paste(roda_n, canto, roda.getchannel("A"))
        quadro.alpha_composite(roda, (max(canto[0], 0), max(canto[1], 0)), inicio)
    a = quadro.getchannel("A")
    print("fora do quadro:", max(np.asarray(a)[0].max(), np.asarray(a)[:, 0].max(), np.asarray(a)[:, -1].max()))
    # A cor das folhas vaza para fora do recorte: sem isso, de longe aparece uma beira preta.
    cor = np.asarray(quadro.convert("RGB")).astype(np.uint8)
    peso = np.asarray(a)
    fundo = Image.fromarray(cor)
    fundo.paste((52, 70, 30), mask=Image.fromarray((peso < 128).astype(np.uint8) * 255))
    fundo.putalpha(a)
    fundo.resize((1024, 1024), Image.LANCZOS).save(FOTOS / "ramo.png", optimize=True)
    fundos.resize((1024, 1024), Image.LANCZOS).save(FOTOS / "ramo_normal.png", optimize=True)


ramo()
Image.open(ORIGEM / "tex/bark_platanus/cor.jpg").resize((512, 512), Image.LANCZOS).save(FOTOS / "platano_cor.png", optimize=True)
Image.open(ORIGEM / "tex/bark_platanus/normal.jpg").resize((512, 512), Image.LANCZOS).save(FOTOS / "platano_normal.png", optimize=True)
