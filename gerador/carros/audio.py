"""Como surgiram os carros: narração + batida + efeitos -> audio/mix.wav (sons sintetizados iguais ao cinetico)."""
import os, subprocess, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from timeline import TOTAL, CUTS, SCENES, starts, ends, wt

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
N = int((TOTAL + 0.2) * SR)
rng = np.random.default_rng(7)


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768


def add(buf, sig, t0, gain=1.0):
    a = int(t0 * SR)
    if a < 0:
        sig, a = sig[-a:], 0
    b = min(len(buf), a + len(sig))
    if b > a:
        buf[a:b] += sig[:b - a] * gain


def tt(d):
    return np.arange(int(d * SR)) / SR


def lp(x, k):
    """passa-baixa simples (média móvel exponencial)"""
    y = np.empty_like(x)
    acc = 0.0
    a = 1.0 / k
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


# ---------------- sons sintetizados
def kick():
    t = tt(0.35)
    f = 50 + 110 * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)


def hat():
    t = tt(0.06)
    n = rng.standard_normal(len(t))
    n = n - np.concatenate([[0], n[:-1]])
    return n * np.exp(-t * 70) * 0.3


def whoosh(d=0.35, up=True):
    t = tt(d)
    n = rng.standard_normal(len(t)).astype(np.float32)
    env = np.sin(np.pi * t / d) ** 2
    k = np.linspace(14, 3, len(t)) if up else np.linspace(3, 14, len(t))
    out = np.empty_like(n)
    acc = 0.0
    for i in range(len(n)):
        acc += (n[i] - acc) / k[i]
        out[i] = acc
    return out * env * 1.6


def pop():
    t = tt(0.09)
    return np.sin(2 * np.pi * (900 - 4000 * t) * t) * np.exp(-t * 45)


def click():
    t = tt(0.025)
    return rng.standard_normal(len(t)) * np.exp(-t * 300) * 0.5


def boom():
    t = tt(1.1)
    f = 38 + 90 * np.exp(-t * 14)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 3.2)
    n = lp(rng.standard_normal(len(t)), 6) * np.exp(-t * 9) * 0.9
    return s + n


def ding(f=1320):
    t = tt(0.4)
    return (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2 * t)) * np.exp(-t * 11)


def beep(d=0.5):
    t = tt(d)
    e = np.minimum(1, np.minimum(t, d - t) * 200)
    return np.sin(2 * np.pi * 1000 * t) * e


def riser(d=1.0):
    t = tt(d)
    f = 200 + 900 * (t / d) ** 2
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * (t / d) ** 2 * 0.4



def chuff():
    t = tt(0.18)
    return lp(rng.standard_normal(len(t)), 3) * np.exp(-t * 22) * 1.4


def horn(d=0.32):
    t = tt(d)
    s = np.sign(np.sin(2 * np.pi * 370 * t)) + np.sign(np.sin(2 * np.pi * 466 * t))
    e = np.minimum(1, np.minimum(t, d - t) * 60)
    return lp(s * e * 0.35, 3)


# ---------------- narração
voice = np.zeros(N, np.float32)
for i, s in enumerate(starts):
    add(voice, load(os.path.join(HERE, 'audio', f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.95

# ---------------- batida
music = np.zeros(N, np.float32)
beat = 60 / 118
K, Hh = kick(), hat()
b, t = 0, 0.2
while t < TOTAL - 1.2:
    add(music, K, t, 0.5)
    add(music, Hh, t + beat / 2, 0.45)
    if b % 2:
        add(music, Hh, t + beat * 0.75, 0.22)
    bt = tt(beat * 0.45)
    note = [40, 40, 43, 38][(b // 4) % 4]
    fq = 440 * 2 ** ((note - 69) / 12)
    add(music, np.sign(np.sin(2 * np.pi * fq * bt)) * np.exp(-bt * 6) * 0.12, t + beat / 2)
    t += beat
    b += 1
envv = np.convolve(np.abs(voice), np.ones(2048) / 2048, mode='same')
music *= 1 - 0.45 * np.clip(envv / 0.08, 0, 1)

# ---------------- efeitos
sfx = np.zeros(N, np.float32)
for k, c in enumerate(CUTS):
    add(sfx, whoosh(0.32, k % 2 == 0), c - 0.2, 0.35)
sc = {s[0]: s for s in SCENES}
# vapor do trator (hook, cugnot e muro)
for (a, z) in ((starts[0], wt(0, 'muro')), (wt(1, 'trator') - 0.2, sc['cugnot'][2]), (sc['muro'][1], wt(10, 'muro'))):
    x = a
    while x < z:
        add(sfx, chuff(), x, 0.45)
        x += 0.34
for tb in (wt(0, 'muro'), wt(10, 'muro')):
    add(sfx, boom(), tb - 0.02, 0.9)
    add(sfx, lp(rng.standard_normal(int(0.7 * SR)), 2) * np.exp(-tt(0.7) * 6), tb, 0.6)
for tb in (wt(1, 'em1769'), wt(3, 'karl'), wt(4, 'três'), wt(5, 'queria'), wt(5, 'bertha'), wt(7, 'plot'),
           wt(8, 'henry'), wt(8, 'hora'), wt(9, 'despencou'), wt(11, 'carro')):
    add(sfx, boom(), tb - 0.02, 0.45)
for tb in (wt(0, 'primeiro'), wt(0, 'história'), wt(1, 'frança'), wt(1, 'vapor'), wt(1, 'canhão'), wt(2, 'quatro'),
           wt(2, 'você'), wt(3, 'mais'), wt(4, 'menos'), wt(4, 'cavalo'), wt(6, 'filhos'), wt(6, 'farmácia'),
           wt(7, 'um'), wt(7, 'cada'), wt(7, 'três'), wt(8, 'linha'), wt(8, 'modelo'), wt(8, 'doze'), wt(9, 'preço'),
           wt(9, 'coisa'), wt(10, 'hoje'), wt(10, 'rodando'), wt(11, 'comenta'), wt(11, 'parte')):
    add(sfx, pop(), tb, 0.35)
add(sfx, ding(1320), wt(7, 'elétrico'), 0.3)
add(sfx, boom(), wt(3, 'gasolina') - 0.05, 0.4)
add(sfx, boom(), wt(5, 'sem') - 0.05, 0.35)
# buzina do Benz
add(sfx, horn(), sc['specs'][1] + 0.15, 0.5)
add(sfx, horn(), sc['specs'][1] + 0.55, 0.5)
add(sfx, horn(0.5), wt(5, 'pegou') + 0.3, 0.45)
# tique dos contadores
for (a, z) in ((wt(3, 'em1886') - 0.25, wt(3, 'em1886') + 0.35), (wt(6, 'dirigiu'), wt(6, 'quilômetros', end=True) + 0.5),
               (wt(10, 'mais'), wt(10, 'bilhão', end=True))):
    x = a
    while x < z:
        add(sfx, click(), x, 0.5)
        x += 0.06
# risco do 12h e do "rico"
add(sfx, whoosh(0.35, True), wt(8, 'doze', end=True), 0.3)
add(sfx, whoosh(0.3, True), wt(9, 'rico', end=True) - 0.05, 0.3)
# digitação do comentário
x = ends[11] + 0.2
while x < ends[11] + 0.8:
    add(sfx, click(), x, 0.45)
    x += 0.09
add(sfx, ding(1760), ends[11] + 0.95, 0.25)

mix = voice + music * 0.55 + sfx * 0.8
mix /= max(1e-6, np.abs(mix).max()) / 0.95
fade = int(0.8 * SR)
mix[-fade:] *= np.linspace(1, 0, fade)
with wave.open(os.path.join(HERE, 'audio', 'mix.wav'), 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())
print('ok', round(len(mix) / SR, 2))
