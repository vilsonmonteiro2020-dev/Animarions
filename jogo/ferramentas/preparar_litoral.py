"""Prepara o que é do litoral e da serra: ramo e casca de pinheiro, areia, brita, pedra do castelo e o relevo da água.

Uso: python3 -I ferramentas/preparar_litoral.py PASTA
PASTA tem as fotos de 1k do Poly Haven (CC0): fir_tree_01_twig_{diff,alpha,nor_gl}, casca, casca_n,
coast_sand_01, gravel_stones e medieval_blocks_02 (_cor e _normal). A água é calculada aqui.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

DE = Path(sys.argv[1])
JOGO = Path(__file__).resolve().parent.parent / "mundo"
LADO = 1024
sorte = np.random.default_rng(4)


def ramo():
    cor = Image.open(DE / "fir_tree_01_twig_diff.jpg").convert("RGB")
    corte = Image.open(DE / "fir_tree_01_twig_alpha.jpg").convert("L")
    cor = ImageEnhance.Color(ImageEnhance.Brightness(cor).enhance(1.05)).enhance(0.72)
    cor.putalpha(corte)
    moldes = [cor.crop(c) for c in ((318, 400, 655, 800), (662, 455, 985, 858), (664, 36, 970, 384), (198, 36, 450, 326))]
    folha = Image.new("RGBA", (LADO, LADO))
    lapis = ImageDraw.Draw(folha)
    for i in range(40):
        y = LADO * (.99 - .8 * i / 40)
        lapis.line([(LADO / 2, y), (LADO / 2, y - LADO * .021)], fill=(62, 47, 36, 255), width=max(int(15 * (1 - i / 44)), 4))
    pecas = []
    for i in range(15):
        t = i / 14
        for lado in (-1, 1):
            pecas.append((t, lado * (62 - 24 * t) + sorte.normal(0, 5), 1.16 * (1 - .52 * t) * (.55 + .45 * min(1, t * 4 + .35))))
    pecas.append((.93, 0, .62))
    # De baixo para cima e das pontas para o meio: o talo fica coberto.
    for t, giro, tamanho in pecas:
        m = moldes[int(sorte.integers(len(moldes)))]
        m = ImageEnhance.Brightness(m).enhance(sorte.uniform(.78, 1.18))
        alto = int(LADO * .5 * tamanho)
        m = m.resize((int(m.width * alto / m.height), alto), Image.LANCZOS)
        quadro = Image.new("RGBA", (alto * 2, alto * 2))
        quadro.paste(m, (alto - m.width // 2, 0), m)
        quadro = quadro.rotate(-giro, Image.BICUBIC)
        x, y = int(LADO / 2 - alto), int(LADO * (.95 - .78 * t) - alto)
        tela = Image.new("RGBA", (LADO, LADO))
        tela.paste(quadro, (x, y), quadro)
        folha = Image.alpha_composite(folha, tela)
    folha = folha.resize((512, 512), Image.LANCZOS)
    a = np.asarray(folha).astype("f4")
    # A cor das folhas se espalha pelo vazio: a beirada não fica escura.
    media = (a[..., :3] * a[..., 3:]).sum((0, 1)) / a[..., 3].sum()
    a[..., :3] = np.where(a[..., 3:] > 8, a[..., :3], media)
    Image.fromarray(a.astype("u1"), "RGBA").save(JOGO / "floresta/fotos/ramo_pinho.png", optimize=True)


def foto(nome, para, lado=512, brilho=1.0, cor=1.0, normal=True, forca=1.0):
    f = Image.open(DE / (nome + ("_cor.jpg" if nome != "casca" else ".jpg"))).convert("RGB").resize((lado, lado), Image.LANCZOS)
    ImageEnhance.Color(ImageEnhance.Brightness(f).enhance(brilho)).enhance(cor).save(JOGO / (para + ".png"), optimize=True)
    if normal:
        n = Image.open(DE / (nome + ("_normal.jpg" if nome != "casca" else "_n.jpg"))).convert("RGB").resize((lado, lado), Image.LANCZOS)
        n.save(JOGO / (para + "_normal.png"), optimize=True)


def agua():
    """Soma de ondas que se emendam nas beiradas: só o relevo, em 256 x 256."""
    n = 256
    v, u = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    alto = np.zeros((n, n))
    for _ in range(70):
        a = int(sorte.integers(-9, 10)); b = int(sorte.integers(1, 12))
        f = np.hypot(a, b)
        alto += np.sin(a * u + b * v + sorte.uniform(0, 6.3)) / f ** 1.15
    dx = np.roll(alto, -1, 1) - np.roll(alto, 1, 1); dz = np.roll(alto, -1, 0) - np.roll(alto, 1, 0)
    q = np.stack([-dx * 2.2, dz * 2.2, np.ones_like(dx)], -1); q /= np.linalg.norm(q, axis=-1, keepdims=True)
    Image.fromarray(((q * .5 + .5) * 255).astype("u1")).save(JOGO / "cidade/vale/agua_normal.png", optimize=True)


ramo()
foto("casca", "floresta/fotos/casca_pinho", brilho=1.35, cor=.9)
foto("coast_sand_01", "cidade/vale/areia", brilho=1.12, cor=.85, normal=False)
foto("gravel_stones", "cidade/materiais/brita", brilho=1.25, cor=.8)
foto("medieval_blocks_02", "cidade/materiais/pedra_antiga", brilho=.62, cor=.32)
agua()
