"""Gera as texturas provisórias do cenário (obra própria, CC0).

Uso: python3 ferramentas/gerar_texturas.py   (precisa de numpy e pillow)
Cada textura cobre 2 x 2 metros e se repete sem emenda.
"""
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
SAIDA = Path(__file__).resolve().parent.parent / "mundo" / "materiais"
rng = np.random.default_rng(7)


def ruido(expoente: float, corte: float = 0.0) -> np.ndarray:
    """Ruído de 0 a 1 que se repete sem emenda (filtrado em frequência)."""
    f = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    f[0, 0] = 1
    filtro = f ** -expoente * (f >= corte)
    filtro[0, 0] = 0
    r = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * filtro).real
    lo, hi = np.percentile(r, [1, 99])
    return np.clip((r - lo) / (hi - lo), 0, 1)


def faixa(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def salvar(nome: str, cor: np.ndarray, altura: np.ndarray, forca: float) -> None:
    Image.fromarray((np.clip(cor, 0, 1) * 255).astype(np.uint8)).save(SAIDA / f"{nome}_cor.png")
    dx = (np.roll(altura, -1, 1) - np.roll(altura, 1, 1)) * forca
    dy = (np.roll(altura, -1, 0) - np.roll(altura, 1, 0)) * forca
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(SAIDA / f"{nome}_normal.png")


def tinta(base, variacao):
    return np.array(base)[None, None, :] * (1 + variacao[:, :, None])


yy, xx = np.mgrid[0:N, 0:N]
mancha, fino, medio = ruido(1.9), ruido(0.3), ruido(1.2)

# Piso vinílico de hospital: placas de 50 cm, gastas e encardidas.
P = N // 4
borda = np.minimum(np.minimum(xx % P, P - xx % P), np.minimum(yy % P, P - yy % P))
junta = 1 - faixa(borda, 0.5, 2.5)
tom = rng.uniform(-0.07, 0.07, (4, 4))[(yy // P), (xx // P)]
sujo = faixa(mancha, 0.5, 0.95)
cor = tinta([0.50, 0.53, 0.50], tom + (fino - 0.5) * 0.12)
cor = cor * (1 - 0.45 * sujo[..., None]) * (1 - 0.6 * junta[..., None])
salvar("piso_hospital", cor, medio * 0.15 - junta * 0.5, 2.0)

# Parede de reboco pintado, descascando em alguns pontos.
descasca = faixa(ruido(1.7), 0.93, 0.97)
cor = tinta([0.60, 0.63, 0.57], (mancha - 0.5) * 0.25 + (fino - 0.5) * 0.06)
cor = cor * (1 - descasca[..., None]) + tinta([0.42, 0.39, 0.35], (medio - 0.5) * 0.4) * descasca[..., None]
salvar("parede_reboco", cor, medio * 0.25 - descasca * 0.7, 1.6)

# Concreto com manchas e furinhos.
furos = faixa(ruido(0.8, 20), 0.93, 1.0)
cor = tinta([0.40, 0.39, 0.37], (mancha - 0.5) * 0.5 + (fino - 0.5) * 0.2 - furos * 0.35)
salvar("concreto", cor, medio * 0.5 + fino * 0.1 - furos * 0.4, 3.0)

# Asfalto granulado com rachaduras.
racha = 1 - faixa(np.abs(ruido(1.5) - 0.5), 0.0, 0.012)
cor = tinta([0.25, 0.25, 0.255], (mancha - 0.5) * 0.5 + (fino - 0.5) * 0.9 - racha * 0.6)
salvar("asfalto", cor, fino * 0.5 - racha * 0.8, 3.0)

# Madeira de caixote: tábuas de 25 cm.
T = N // 8
tabua = yy // T
veio = np.sin((yy + ruido(2.2) * 90) * 0.55 + tabua * 9) * 0.5 + 0.5
fresta = 1 - faixa(np.minimum(yy % T, T - yy % T), 0.5, 3)
tom = rng.uniform(-0.18, 0.18, 8)[tabua]
cor = tinta([0.40, 0.29, 0.19], tom + (veio - 0.5) * 0.25 + (fino - 0.5) * 0.15 - sujo * 0.3)
cor *= 1 - 0.75 * fresta[..., None]
salvar("madeira", cor, veio * 0.2 - fresta * 0.9, 3.0)

# Azulejo branco de 25 cm, com rejunte escuro e sujeira escorrida.
Q = N // 8
borda = np.minimum(np.minimum(xx % Q, Q - xx % Q), np.minimum(yy % Q, Q - yy % Q))
rejunte = 1 - faixa(borda, 0.5, 2.0)
tom = rng.uniform(-0.05, 0.05, (8, 8))[(yy // Q), (xx // Q)]
cor = tinta([0.62, 0.66, 0.64], tom + (fino - 0.5) * 0.05)
cor = cor * (1 - 0.35 * faixa(mancha, 0.55, 1.0)[..., None]) * (1 - 0.65 * rejunte[..., None])
salvar("azulejo", cor, medio * 0.05 - rejunte * 0.6, 2.0)
