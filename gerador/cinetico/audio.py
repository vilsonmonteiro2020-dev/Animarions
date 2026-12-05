"""Mixa narração + batida + efeitos sonoros -> audio/mix.wav (tempos vindos de timeline.py)."""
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


# ---------------- narração
voice = np.zeros(N, np.float32)
for i, s in enumerate(starts):
    add(voice, load(os.path.join(HERE, 'audio', f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.95

# ---------------- batida (124 bpm), pausa no PORR* e no fim
music = np.zeros(N, np.float32)
bpm = 124
beat = 60 / bpm
porra = [s for s in SCENES if s[0] == 'porra'][0]
K, Hh = kick(), hat()
b = 0
t = starts[0]
while t < TOTAL - 1.2:
    if not (porra[1] - 0.05 <= t < porra[2]):
        add(music, K, t, 0.55)
        add(music, Hh, t + beat / 2, 0.5)
        if b % 2 == 1:
            add(music, Hh, t + beat * 0.75, 0.25)
        # baixo
        bt = tt(beat * 0.45)
        note = [41, 41, 44, 39][(b // 4) % 4]
        fq = 440 * 2 ** ((note - 69) / 12)
        add(music, np.sign(np.sin(2 * np.pi * fq * bt)) * np.exp(-bt * 6) * 0.12, t + beat / 2)
    t += beat
    b += 1
# ducking sob a voz
envv = np.convolve(np.abs(voice), np.ones(2048) / 2048, mode='same')
duck = 1 - 0.45 * np.clip(envv / 0.08, 0, 1)
music *= duck

# ---------------- efeitos
sfx = np.zeros(N, np.float32)
for k, c in enumerate(CUTS):
    add(sfx, whoosh(0.32, k % 2 == 0), c - 0.2, 0.35)
# glitch da risada
add(sfx, lp(rng.standard_normal(int(0.9 * SR)), 2) * 0.3, 0.1)
for x in np.arange(0.1, 1.0, 0.11):
    add(sfx, click(), x, 0.6)
# impactos
for tb in (wt(0, 'fala'), wt(0, 'trouxa'), wt(2, 'postando'), wt(4, 'diretor'), wt(10, 'sem'), wt(10, 'só'),
           wt(11, 'gerador')):
    add(sfx, boom(), tb - 0.02, 0.5)
add(sfx, riser(1.0), porra[1] - 1.0, 0.5)
add(sfx, boom(), porra[1], 0.9)
add(sfx, beep(0.55), porra[1] + 0.05, 0.25)
# pops nas palavras que entram
for tb in (wt(1, 'quanto'), wt(1, 'instagram'), wt(2, 'e'), wt(2, 'todo'), wt(3, 'e'), wt(3, 'claude'),
           wt(3, 'controlando'), wt(3, 'after'), wt(4, 'isso'), wt(5, 'você'), wt(5, 'faz'), wt(6, 'eu'),
           wt(6, 'formas'), wt(7, 'seu'), wt(8, 'agora'), wt(9, 'e'), wt(9, 'vídeo'), wt(11, 'comenta'),
           wt(11, 'código')):
    add(sfx, pop(), tb, 0.35)
for key in ('after', 'camadas', 'keyframes', 'editor', 'render'):
    add(sfx, pop(), wt(7, key) - 0.05, 0.25)
for key in ('claude', 'prompt', 'gerar', 'render'):
    add(sfx, pop(), wt(8, key) - 0.05, 0.3)
# risco ondulado e carimbos
add(sfx, whoosh(0.6, True), ends[7] - 0.1, 0.25)
add(sfx, boom(), wt(8, 'sem') - 0.05, 0.45)
add(sfx, boom(), wt(2, 'abrir'), 0.35)
# checks
for key in ('roteiro', 'voz', 'animação', 'efeitos', 'legenda', 'render'):
    add(sfx, ding(1320), wt(5, key) + 0.25, 0.18)
# digitação
for (t0, t1) in ((wt(5, 'descreve'), [s for s in SCENES if s[0] == 'descreve'][0][2] - 0.1),
                 (wt(6, 'faz'), ends[6]), (wt(11, 'código') + 0.5, wt(11, 'código') + 1.2)):
    x = t0
    while x < t1:
        add(sfx, click(), x, 0.45)
        x += 0.055 + rng.uniform(0, 0.05)
add(sfx, ding(1760), wt(11, 'código') + 1.35, 0.25)
# tique do contador
x = wt(1, 'rolando')
while x < ends[1] + 0.3:
    add(sfx, click(), x, 0.5)
    x += 0.07

mix = voice * 1.0 + music * 0.55 + sfx * 0.8
mix /= max(1e-6, np.abs(mix).max()) / 0.95
fade = int(0.8 * SR)
mix[-fade:] *= np.linspace(1, 0, fade)
with wave.open(os.path.join(HERE, 'audio', 'mix.wav'), 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())
print('ok', round(len(mix) / SR, 2))
