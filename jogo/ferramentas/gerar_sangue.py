"""Gera sangue/sangue.png: respingos, poças e escorridos (obra própria, CC0).

Uso: python3 ferramentas/gerar_sangue.py   (precisa de numpy, scipy e pillow)

Folha de 4 x 2 desenhos. R = espessura do líquido, G = quando aquela parte aparece
(o sangue se espalha), B e A = inclinação da superfície, que faz o brilho parecer molhado.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

L = 256
A = 2  # desenha maior e reduz, para a borda sair lisa
N = L * A
rng = np.random.default_rng(11)
Y, X = np.mgrid[0:N, 0:N] / N * 2 - 1
SAIDA = Path(__file__).resolve().parent.parent / "sangue" / "sangue.png"


def nuvem(escala):
    r = nd.gaussian_filter(rng.normal(size=(N, N)), N / escala, mode="wrap")
    return r / np.abs(r).max()


def gota(x, y, r, dx=0.0, dy=0.0, cauda=0.0):
    """Gota com cauda: a massa vai na frente e o rastro afina."""
    px, py = X - x, Y - y
    if cauda:
        n = np.hypot(dx, dy); dx, dy = dx / n, dy / n
        ao = np.clip(-(px * dx + py * dy), 0, cauda)
        px, py = px + ao * dx, py + ao * dy
        r = r * (1 - 0.8 * ao / cauda)
    return r - np.hypot(px, py)


def juntar(partes, liga=0.02):
    """União macia: gotas próximas se grudam como líquido."""
    return liga * np.log(sum(np.exp(np.clip(p / liga, -60, 60)) for p in partes))


def respingo(raio, quantas, alcance):
    partes = [gota(0, 0, raio)]
    for _ in range(6):
        a = rng.uniform(0, 2 * np.pi)
        partes.append(gota(np.cos(a) * raio * 0.8, np.sin(a) * raio * 0.8, raio * rng.uniform(0.35, 0.6)))
    for _ in range(quantas):
        a = rng.uniform(0, 2 * np.pi); d = raio + (alcance - raio) * rng.uniform(0.05, 1) ** 1.3
        r = rng.uniform(0.010, 0.040) * (1.25 - d / alcance * 0.7)
        partes.append(gota(np.cos(a) * d, np.sin(a) * d, r, np.cos(a), np.sin(a), rng.uniform(0.02, 0.22) * (1 - d * 0.5)))
    campo = juntar(partes, 0.012) + nuvem(26) * 0.012
    return campo, np.hypot(X, Y) * 0.7


def poca(alonga):
    dist = np.hypot(X * alonga, Y / alonga)
    ang = nuvem(7) * 0.20 + nuvem(16) * 0.06
    partes = [0.62 + ang - dist]
    for _ in range(7):
        a = rng.uniform(0, 2 * np.pi); d = rng.uniform(0.72, 0.9)
        partes.append(gota(np.cos(a) * d, np.sin(a) * d, rng.uniform(0.012, 0.035)))
    return juntar(partes, 0.02), np.clip(dist - ang, 0, 1)


def escorrido():
    topo = -0.62
    partes = [gota(0, topo, 0.15)]
    tempo = np.clip(np.hypot(X, Y - topo), 0, 1) * 0.35
    for _ in range(26):
        a = rng.uniform(0, 2 * np.pi); d = rng.uniform(0.12, 0.34)
        partes.append(gota(np.cos(a) * d * 1.5, topo + np.sin(a) * d * 0.9, rng.uniform(0.008, 0.035)))
    for x in np.linspace(-0.26, 0.26, 6) + rng.uniform(-0.04, 0.04, 6):
        fim = topo + rng.uniform(0.45, 1.45) * (1 - abs(x) * 1.1)
        curva = x + 0.018 * np.sin(Y * rng.uniform(4, 8) + rng.uniform(0, 6))
        larg = rng.uniform(0.013, 0.026)
        faixa = larg * (0.75 + 0.25 * np.sin(Y * 9 + x * 30)) - np.abs(X - curva)
        faixa = np.minimum(faixa, np.minimum(Y - topo, fim - Y))
        partes += [faixa, gota(x + 0.018 * np.sin(fim * 6), fim, larg * 1.6, 0, 1, 0.12)]
    desce = np.clip((Y - topo - 0.1) / 1.45, 0, 1)
    return juntar(partes, 0.010), tempo + 0.62 * desce


def pronto(campo, tempo):
    beira = 1 - np.clip((np.maximum(np.abs(X), np.abs(Y)) - 0.93) / 0.05, 0, 1)
    campo = np.where(beira > 0, campo, -1)
    # Tensão superficial: sobe depressa na borda e fica quase plano no meio.
    fundo = np.clip(campo, 0, None)
    alto = (1 - np.exp(-fundo / 0.035)) * (0.86 + 0.14 * nuvem(9)) * beira
    macio = nd.gaussian_filter(alto, 2.2 * A)
    gy, gx = np.gradient(macio)
    f = N / 34
    img = np.stack([alto, np.clip(tempo, 0, 1), np.clip(0.5 - gx * f, 0, 1), np.clip(0.5 - gy * f, 0, 1)], -1)
    return img.reshape(L, A, L, A, 4).mean((1, 3))


folhas = [respingo(0.20, 60, 0.9), respingo(0.13, 75, 0.92), respingo(0.27, 34, 0.85), respingo(0.42, 16, 0.8),
          poca(1.0), poca(1.12), escorrido(), escorrido()]
d = [pronto(*f) for f in folhas]
folha = np.concatenate([np.concatenate(d[:4], 1), np.concatenate(d[4:], 1)], 0)
SAIDA.parent.mkdir(exist_ok=True)
Image.fromarray((folha * 255 + 0.5).astype("u1"), "RGBA").save(SAIDA)
print(SAIDA, folha.shape)
