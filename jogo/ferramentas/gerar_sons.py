"""Gera os sons provisórios do jogo por síntese (obra própria, CC0).

Uso: python3 ferramentas/gerar_sons.py   (precisa de numpy)
"""
import wave
from pathlib import Path

import numpy as np

T = 22050
SAIDA = Path(__file__).resolve().parent.parent / "sons"
rng = np.random.default_rng(3)


def eixo(s): return np.arange(int(T * s)) / T
def cai(t, v): return np.exp(-t * v)
def suave_(x): return np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def ruido(s, baixo=20.0, alto=9000.0):
    """Ruído só com as frequências entre baixo e alto."""
    n = int(T * s)
    e = np.fft.rfft(rng.normal(size=n))
    f = np.fft.rfftfreq(n, 1 / T)
    e *= 1 / (1 + (baixo / np.maximum(f, 1)) ** 4) / (1 + (f / alto) ** 4)
    r = np.fft.irfft(e, n)
    return r / np.abs(r).max()


def salvar(nome, x, pico=0.7, laco=False):
    x = np.asarray(x, float)
    if not laco:  # evita estalo no começo e no fim
        n = min(len(x) // 4, 200)
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * pico
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(T)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def juntar(s, *partes):
    x = np.zeros(int(T * s))
    for inicio, p in partes:
        i = int(inicio * T)
        p = p[: len(x) - i]
        x[i:i + len(p)] += p
    return x


t = eixo(0.13); salvar("bipe", np.sin(2 * np.pi * 960 * t) * np.minimum(1, (0.13 - t) * 60), 0.5)
t = eixo(1.6); salvar("bipe_final", np.sin(2 * np.pi * (960 - 330 * t ** 2) * t) * (1 + 0.4 * np.sign(np.sin(70 * t ** 2))) * cai(t, 0.9), 0.5)
t = eixo(0.9)
salvar("porta", np.sin(2 * np.pi * (170 + 60 * np.sin(6 * t)) * t) * np.abs(ruido(0.9, 5, 40)) * 0.8 + ruido(0.9, 200, 1500) * 0.25 * np.sin(np.pi * t / 0.9), 0.55)
b = lambda: ruido(0.07, 300, 3000) * cai(eixo(0.07), 60)
salvar("porta_trancada", juntar(0.4, (0, b()), (0.1, b()), (0.22, b())), 0.7)
salvar("gaveta", juntar(0.45, (0, ruido(0.35, 200, 2200) * np.sin(np.pi * eixo(0.35) / 0.35) * 0.5), (0.32, b())), 0.6)
salvar("pegar", ruido(0.16, 400, 4000) * cai(eixo(0.16), 22), 0.5)
salvar("papel", ruido(0.4, 1500, 8000) * np.abs(ruido(0.4, 5, 25)), 0.45)
m = lambda: ruido(0.12, 300, 2500) * cai(eixo(0.12), 28)
salvar("comer", juntar(0.9, (0, m()), (0.25, m()), (0.48, m()), (0.7, m())), 0.5)
g = lambda f: np.sin(2 * np.pi * (f + 900 * eixo(0.12)) * eixo(0.12)) * np.sin(np.pi * eixo(0.12) / 0.12)
salvar("beber", juntar(1.0, (0, g(210)), (0.27, g(240)), (0.54, g(200)), (0.8, g(230))), 0.5)
salvar("bandagem", juntar(0.7, (0, ruido(0.3, 900, 6000) * np.linspace(0.2, 1, int(T * 0.3))), (0.35, ruido(0.3, 900, 6000) * cai(eixo(0.3), 10))), 0.45)
salvar("interruptor", juntar(0.12, (0, b()), (0.045, b() * 0.6)), 0.6)
v = lambda f: np.sin(2 * np.pi * f * eixo(0.25)) * cai(eixo(0.25), 25)
salvar("vidro", juntar(0.6, *[(rng.uniform(0, 0.25), v(rng.uniform(2200, 6500))) for _ in range(14)]), 0.6)
t = eixo(0.35); salvar("dor", (np.sin(2 * np.pi * (130 - 60 * t) * t) + 0.3 * ruido(0.35, 200, 900)) * cai(t, 9), 0.6)
c = lambda: np.sin(2 * np.pi * 52 * eixo(0.16)) * cai(eixo(0.16), 22)
salvar("coracao", juntar(1.0, (0, c()), (0.22, c() * 0.7)), 0.8)
# Motor do gerador: a partida acelera, o laço tem períodos inteiros.
t = eixo(2.6); f = 9 + 19 * np.clip(t / 2.2, 0, 1) ** 2; fase = np.cumsum(f) / T
puxa = np.abs(np.sin(2 * np.pi * fase)) ** 3
salvar("gerador_partida", puxa * (np.sin(2 * np.pi * 62 * t) + 0.7 * ruido(2.6, 60, 900)), 0.8)
t = eixo(2.0)
salvar("gerador", np.abs(np.sin(np.pi * 28 * t)) ** 3 * (np.sin(2 * np.pi * 56 * t) + 0.5 * ruido(2.0, 60, 700)) + 0.15 * np.sin(2 * np.pi * 112 * t), 0.7, True)
t = eixo(3.2); salvar("portao", (np.sin(2 * np.pi * 95 * t) * 0.5 + ruido(3.2, 100, 1800)) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t)), 0.6)
# Laços: ruído filtrado em frequência já se repete sem emenda.
t = eixo(1.0); salvar("zumbido", np.sin(2 * np.pi * 120 * t) + 0.5 * np.sin(2 * np.pi * 240 * t) + 0.25 * np.sin(2 * np.pi * 600 * t) + 0.1 * ruido(1.0, 1000, 5000), 0.3, True)
t = eixo(2.0); salvar("fita", ruido(2.0, 900, 7000) * 0.5 + 0.15 * np.sin(2 * np.pi * 60 * t), 0.18, True)
t = eixo(12.0)
vento = ruido(12.0, 40, 260) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 12) * np.sin(2 * np.pi * t / 4))
salvar("ambiente", vento + 0.22 * np.sin(2 * np.pi * 41 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 6)), 0.5, True)
# Chuva forte: chiado cheio, mais pingos soltos. O laço fecha porque tudo dá a volta.
pingos = np.zeros(int(T * 6))
for _ in range(900):
    i, p = rng.integers(len(pingos)), np.sin(2 * np.pi * rng.uniform(900, 4200) * eixo(0.02)) * cai(eixo(0.02), 260) * rng.uniform(0.1, 0.6)
    pingos[(i + np.arange(len(p))) % len(pingos)] += p
salvar("chuva", ruido(6.0, 500, 7000) + 0.6 * ruido(6.0, 90, 500) + 0.5 * pingos, 0.55, True)
t = eixo(5.0)
estalo = juntar(5.0, (0.0, ruido(0.5, 200, 5000) * cai(eixo(0.5), 9)), (0.18, ruido(0.6, 120, 2500) * cai(eixo(0.6), 6)))
ronco = ruido(5.0, 25, 190) * cai(t, 0.75) * (0.65 + 0.35 * ruido(5.0, 0.5, 5))
salvar("trovao", ronco * np.minimum(1, t * 14) + 0.5 * estalo, 0.9)


def garganta(segundos, grave, agudo, aspero):
    """Voz sem fala: pulsos graves e irregulares, filtrados como por uma boca aberta."""
    t = eixo(segundos)
    tom = grave + (agudo - grave) * np.sin(np.pi * t / segundos) ** 2 + 9 * ruido(segundos, 1, 9)
    pulso = np.maximum(0, np.sin(2 * np.pi * np.cumsum(tom) / T)) ** 6 * (1 + 0.6 * ruido(segundos, 8, 45))
    f = np.fft.rfftfreq(len(t), 1 / T)
    boca = sum(p * np.exp(-((f - c) / l) ** 2) for c, l, p in ((420, 130, 1.0), (980, 190, 0.5), (2300, 380, 0.16)))
    som = np.fft.irfft(np.fft.rfft(pulso - pulso.mean()) * boca, len(t))
    ar = ruido(segundos, 350, 3200) * (0.5 + 0.5 * ruido(segundos, 6, 40))
    return (som / np.abs(som).max() + aspero * ar) * np.sin(np.pi * t / segundos) ** 0.6


# Zumbis.
salvar("gemido1", garganta(2.4, 62, 84, 0.22), 0.6)
salvar("gemido2", garganta(1.7, 74, 58, 0.35), 0.6)
salvar("zumbi_ataque", garganta(0.95, 88, 132, 0.6), 0.75)

# Golpes: ar cortado, pancada surda no corpo e corte.
t = eixo(0.24); salvar("golpe_ar", ruido(0.24, 350, 2600) * np.sin(np.pi * t / 0.24) ** 3, 0.5)
t = eixo(0.3)
pancada = np.sin(2 * np.pi * (95 - 130 * t) * t) * cai(t, 16) + 0.6 * ruido(0.3, 80, 900) * cai(t, 34)
salvar("golpe_corpo", pancada + 0.25 * ruido(0.3, 900, 4500) * cai(t, 60), 0.8)
t = eixo(0.28); salvar("golpe_corte", 0.7 * ruido(0.28, 1200, 7000) * cai(t, 30) + ruido(0.28, 120, 900) * cai(t, 20) * 0.7, 0.7)

# Passos conforme o piso: calcanhar surdo e raspada da sola.
def passo(nome, baque, grave, agudo, raspa, dura=0.2):
    t = eixo(dura)
    som = np.sin(2 * np.pi * baque * t) * cai(t, 34) + raspa * ruido(dura, grave, agudo) * cai(t, 26)
    salvar(nome, som + 0.4 * raspa * juntar(dura, (0.07, ruido(0.1, grave, agudo) * cai(eixo(0.1), 40))), 0.6)


passo("passo_azulejo", 110, 900, 5200, 0.55, 0.17)
passo("passo_concreto", 85, 350, 2600, 0.6, 0.18)
passo("passo_lama", 62, 120, 1100, 1.1, 0.27)
passo("passo_mato", 70, 1300, 7500, 1.0, 0.26)
t = eixo(0.32); salvar("passo_agua", ruido(0.32, 500, 5200) * np.sin(np.pi * t / 0.32) ** 0.7 * cai(t, 7) + 0.6 * np.sin(2 * np.pi * (320 + 900 * t) * t) * cai(t, 22), 0.6)
t = eixo(0.45); salvar("batida_porta", np.sin(2 * np.pi * 72 * t) * cai(t, 15) + 0.5 * ruido(0.45, 90, 1300) * cai(t, 22) + 0.2 * ruido(0.45, 1500, 5000) * cai(t, 45), 0.85)
# Grito: a garganta sobe rasgada e segura o agudo.
t = eixo(1.7)
tom = 340 + 420 * suave_(t / 0.35) - 160 * suave_((t - 1.1) / 0.6) + 30 * ruido(1.7, 3, 22)
fase = 2 * np.pi * np.cumsum(tom) / T
grito = np.sin(fase) + 0.7 * np.sin(2 * fase + 1.5 * ruido(1.7, 20, 160)) + 0.45 * np.sin(3 * fase) + 0.55 * ruido(1.7, 900, 4800)
salvar("grito", np.tanh(1.6 * grito * (0.7 + 0.5 * ruido(1.7, 25, 90))) * np.minimum(1, t * 16) * np.minimum(1, (1.7 - t) * 3), 0.85)
# Alarme de carro: duas notas alternadas; o laço tem períodos inteiros.
t = eixo(0.8)
nota = np.where(t < 0.4, 2 * np.pi * 880 * t, 2 * np.pi * 660 * t)
salvar("alarme", np.tanh(2.5 * np.sin(nota)) + 0.3 * np.sin(2 * nota), 0.6, True)
t = eixo(0.5); salvar("mordida", juntar(0.5, (0, ruido(0.2, 300, 3800) * cai(eixo(0.2), 18)), (0.12, np.sin(2 * np.pi * 80 * eixo(0.3)) * cai(eixo(0.3), 14)), (0.16, ruido(0.3, 150, 1500) * cai(eixo(0.3), 12))), 0.8)

# --- Sangue e curativos ----------------------------------------------------
# Batida molhada: pancada grave, estalo de líquido e gotas caindo depois.
bolha = lambda f, s=0.05: np.sin(2 * np.pi * (f + f * 6 * eixo(s)) * eixo(s)) * cai(eixo(s), 60)
salvar("respingo", juntar(0.5, (0, ruido(0.12, 250, 2600) * cai(eixo(0.12), 34)), (0.02, 0.8 * ruido(0.2, 1200, 7000) * cai(eixo(0.2), 22)),
                          *[(rng.uniform(0.08, 0.4), bolha(rng.uniform(350, 900)) * rng.uniform(0.15, 0.5)) for _ in range(9)]), 0.6)
salvar("pingo", juntar(0.12, (0, bolha(620, 0.06)), (0.012, 0.35 * ruido(0.05, 900, 5000) * cai(eixo(0.05), 90))), 0.5)
# Comprimidos batendo dentro da caixa.
grao = lambda: ruido(0.03, 1800, 8000) * cai(eixo(0.03), 160) + 0.4 * np.sin(2 * np.pi * rng.uniform(900, 1500) * eixo(0.03)) * cai(eixo(0.03), 140)
salvar("comprimido", juntar(0.75, *[(rng.uniform(0, 0.25), grao() * rng.uniform(0.3, 1)) for _ in range(12)],
                            *[(0.4 + rng.uniform(0, 0.2), grao() * rng.uniform(0.3, 1)) for _ in range(9)]), 0.5)
t = eixo(0.4); salvar("engolir", np.sin(2 * np.pi * (150 + 170 * suave_((t - 0.1) / 0.15)) * t) * np.sin(np.pi * t / 0.4) ** 3
                     + juntar(0.4, (0.06, 0.5 * ruido(0.05, 300, 1800) * cai(eixo(0.05), 60)), (0.24, 0.6 * ruido(0.06, 200, 1400) * cai(eixo(0.06), 50))), 0.5)
# Faixa saindo do rolo: um chiado de pano por volta e um puxão no fim.
volta = lambda: ruido(0.34, 900, 6500) * np.sin(np.pi * eixo(0.34) / 0.34) ** 2
salvar("faixa", juntar(3.2, *[(k * 0.40, volta() * rng.uniform(0.55, 1)) for k in range(7)],
                       (2.86, 1.2 * ruido(0.16, 500, 5000) * cai(eixo(0.16), 16))), 0.42)

# --- Armas -----------------------------------------------------------------
def tiro(nome, corpo, estalo, dura, eco, pico=0.95):
    """Estampido seco, coice grave e a rolagem do som pelo lugar."""
    t = eixo(dura)
    x = 1.3 * ruido(dura, 500, 9000) * cai(t, estalo) + 1.1 * ruido(dura, 60, 900) * cai(t, estalo * .35)
    x += 1.5 * np.sin(2 * np.pi * (corpo * np.exp(-t * 9) + corpo * .45) * t) * cai(t, 13)
    x += eco * ruido(dura, 90, 1700) * cai(t, 4.2) * (0.6 + 0.4 * ruido(dura, 6, 40))
    salvar(nome, np.tanh(2.6 * x / np.abs(x).max()), pico)


tiro("tiro_pistola", 150, 60, 0.75, 0.22)
tiro("tiro_revolver", 115, 46, 0.95, 0.30)
tiro("tiro_escopeta", 82, 30, 1.25, 0.42)
tiro("tiro_rifle", 98, 50, 1.6, 0.50)
t = eixo(0.32); salvar("tiro_abafado", ruido(0.32, 300, 3200) * cai(t, 34) + 0.6 * np.sin(2 * np.pi * 120 * t) * cai(t, 30) + 0.35 * ruido(0.32, 2500, 8000) * cai(t, 80), 0.6)
# Peças de metal: cada estalo soma alguns modos agudos e um toque de ruído.
def metal(f, dura=0.09, seco=55):
    t = eixo(dura)
    return (sum(p * np.sin(2 * np.pi * f * k * t + k) for k, p in ((1, .6), (1.63, .5), (2.41, .35), (3.9, .2))) * 0.5 + ruido(dura, 1200, 8500)) * cai(t, seco)


raspa_ = lambda d, a=800, b=6000: ruido(d, a, b) * np.sin(np.pi * eixo(d) / d) ** .7
salvar("arma_seca", metal(2100, 0.05, 110), 0.5)
salvar("pente_fora", juntar(0.3, (0, metal(1500)), (0.03, 0.5 * raspa_(0.2))), 0.55)
salvar("pente_dentro", juntar(0.3, (0, 0.5 * raspa_(0.1)), (0.09, 1.3 * metal(900, 0.15, 34))), 0.65)
salvar("ferrolho", juntar(0.36, (0, metal(1300)), (0.03, 0.55 * raspa_(0.12)), (0.17, 1.3 * metal(980, 0.16, 32))), 0.65)
salvar("bomba", juntar(0.5, (0, 0.7 * raspa_(0.12, 400, 4500)), (0.11, metal(720, 0.14, 34)), (0.24, 0.7 * raspa_(0.11, 400, 4500)), (0.34, 1.3 * metal(640, 0.16, 30))), 0.75)
salvar("cartucho", juntar(0.2, (0, 0.5 * raspa_(0.07)), (0.06, metal(1050, 0.12, 44))), 0.5)
salvar("tambor", juntar(0.34, (0, metal(1700)), *[(0.06 + 0.035 * k, 0.35 * metal(2300, 0.03, 160)) for k in range(5)], (0.25, metal(1200, 0.09, 45))), 0.55)
latao = lambda f, s=0.16: sum(p * np.sin(2 * np.pi * f * k * eixo(s)) for k, p in ((1, 1), (2.76, .5), (5.4, .25))) * cai(eixo(s), 26)
salvar("capsula", juntar(0.42, (0, latao(3100)), (0.12, .5 * latao(3350)), (0.2, .25 * latao(3000))), 0.4)
salvar("capsulas", juntar(0.7, *[(rng.uniform(0, 0.4), latao(rng.uniform(2700, 3600)) * rng.uniform(0.3, 0.9)) for _ in range(9)]), 0.45)
t = eixo(0.22); salvar("impacto", ruido(0.22, 300, 5200) * cai(t, 36) + 0.6 * np.sin(2 * np.pi * 170 * t) * cai(t, 40), 0.6)
salvar("garrafa_quebra", juntar(0.9, (0, 1.4 * ruido(0.12, 1500, 9500) * cai(eixo(0.12), 38)),
                                *[(rng.uniform(0.01, 0.5) ** 1.4, latao(rng.uniform(2300, 6200), 0.12) * rng.uniform(0.1, 0.5)) for _ in range(34)]), 0.85)
# Campainha de corda: o martelo bate vinte e poucas vezes por segundo.
t = eixo(0.8); sino = sum(p * np.sin(2 * np.pi * f * t) for f, p in ((2350, 1), (3170, .7), (4890, .4)))
salvar("despertador", sino * np.abs(np.sin(2 * np.pi * 13 * t)) ** 1.6, 0.75)
fogo = 0.7 * ruido(4.0, 60, 700) * (0.7 + 0.3 * ruido(4.0, 2, 9)) + 0.12 * ruido(4.0, 1500, 6000)
for _ in range(60):
    i, p = rng.integers(len(fogo)), ruido(0.02, 900, 8000) * cai(eixo(0.02), 200) * rng.uniform(0.3, 1.1)
    fogo[(i + np.arange(len(p))) % len(fogo)] += p
salvar("fogo", fogo, 0.6, True)
salvar("rasgo", juntar(0.5, *[(0.022 * k, ruido(0.03, 1000, 7500) * cai(eixo(0.03), 60) * rng.uniform(0.4, 1)) for k in range(16)]), 0.6)
martelo = lambda f: metal(f, 0.22, 24)
salvar("conserto", juntar(1.15, (0, martelo(1180)), (0.27, martelo(1250)), (0.54, 1.1 * martelo(1130)), *[(0.8 + 0.045 * k, 0.35 * metal(1900, 0.03, 130)) for k in range(6)]), 0.6)
