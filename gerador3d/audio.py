"""Mixa narração + trilha sintetizada + efeitos -> build/mix.wav"""
import os, sys, subprocess, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tempo import starts, ends, TOTAL, wt

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 48000
N = int((TOTAL + 0.2) * SR)
rng = np.random.default_rng(3)


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768


def add(buf, sig, t0, gain=1.0):
    a = int(t0 * SR)
    if a >= len(buf) or a + len(sig) <= 0:
        return
    if a < 0:
        sig, a = sig[-a:], 0
    b = min(len(buf), a + len(sig))
    buf[a:b] += sig[:b - a] * gain


def env(n, att=0.01, rel=0.2):
    e = np.ones(n, np.float32)
    na, nr = max(1, int(att * SR)), max(1, int(rel * SR))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def tt(d):
    return np.arange(int(d * SR)) / SR


# ------------------------------------------------------------------ voz
voice = np.zeros(N, np.float32)
for i, s in enumerate(starts):
    add(voice, load(os.path.join(HERE, 'build', 'audio', f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.9

# ------------------------------------------------------------------ música
music = np.zeros(N, np.float32)


def pluck(m, t0, dur=0.4, gain=0.2, bright=1.0):
    x = tt(dur)
    f = hz(m)
    s = (np.sin(2 * np.pi * f * x) + 0.35 * bright * np.sin(4 * np.pi * f * x) + 0.12 * bright * np.sin(6 * np.pi * f * x))
    s *= np.exp(-x * 7) * env(len(x), 0.003, 0.05)
    add(music, s.astype(np.float32), t0, gain)


def pad(chord, t0, dur, gain):
    x = tt(dur)
    s = sum(np.sin(2 * np.pi * hz(m) * x) + 0.25 * np.sin(2 * np.pi * hz(m) * 1.004 * x + 1) for m in chord) / len(chord)
    add(music, (s * env(len(x), 0.5, 0.8)).astype(np.float32), t0, gain)


def bass(m, t0, dur, gain=0.22):
    x = tt(dur)
    s = np.sin(2 * np.pi * hz(m) * x) * np.exp(-x * 3) * env(len(x), 0.005, 0.08)
    add(music, s.astype(np.float32), t0, gain)


BEAT = 60 / 112
PROG = [([48, 52, 55, 60], 36), ([43, 47, 50, 55], 31), ([45, 48, 52, 57], 33), ([41, 45, 48, 53], 29)]  # C G Am F
ARP = [[72, 76, 79, 76], [71, 74, 79, 74], [69, 72, 76, 72], [69, 72, 77, 72]]


def happy(a, b, gain=1.0, k0=0):
    t, k = a, k0
    while t < b:
        chord, bn = PROG[k % 4]
        bar = 4 * BEAT
        pad(chord, t, min(bar + 0.6, b - t + 0.6), 0.10 * gain)
        for j in range(8):
            tj = t + j * BEAT / 2
            if tj < b:
                pluck(ARP[k % 4][j % 4] + (12 if j in (3, 7) and k % 2 else 0), tj, 0.35, 0.10 * gain)
        for j in (0, 2):
            if t + j * BEAT < b:
                bass(bn, t + j * BEAT, BEAT * 1.6, 0.2 * gain)
        t += bar
        k += 1


def tension(a, b, gain=1.0):
    x = tt(b - a)
    drone = (np.sin(2 * np.pi * hz(38) * x) + 0.5 * np.sin(2 * np.pi * hz(45) * x) + 0.3 * np.sin(2 * np.pi * hz(50.5) * x))
    drone *= env(len(x), 0.6, 0.3) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * x))
    add(music, drone.astype(np.float32) / 1.8, a, 0.14 * gain)
    t = a
    while t < b - 0.2:  # batida de coração
        for off, g in ((0, 1.0), (0.22, 0.7)):
            y = tt(0.18)
            add(music, (np.sin(2 * np.pi * 55 * y) * np.exp(-y * 28)).astype(np.float32), t + off, 0.5 * g * gain)
        t += 0.85


night0, night1 = starts[1] - 0.2, starts[2] - 0.1
tens0 = wt(10, 'E')
fall0 = starts[13]
res0 = wt(15, 'Eu')
happy(0, night0, 1.0)
# noite: só pad suave e pluck lento
pad([45, 52, 57, 60], night0, night1 - night0 + 0.5, 0.12)
for j, m in enumerate([69, 72, 76, 74, 72, 69, 67, 69]):
    pluck(m, night0 + 0.3 + j * 0.62, 0.6, 0.07, 0.5)
happy(night1, tens0, 1.0, 0)
tension(tens0, res0 - 0.1, 1.0)
happy(res0, TOTAL, 1.15, 0)

# ------------------------------------------------------------------ efeitos
sfx = np.zeros(N, np.float32)


def whoosh(t0, dur=0.45, gain=0.12, up=True):
    n = int(dur * SR)
    nz = rng.standard_normal(n).astype(np.float32)
    e = np.sin(np.linspace(0, np.pi, n)) ** 2
    # filtro varrendo (média móvel com tamanho variável aproximado por duas faixas)
    k1 = np.convolve(nz, np.ones(24) / 24, 'same')
    k2 = np.convolve(nz, np.ones(6) / 6, 'same')
    sweep = np.linspace(0, 1, n) if up else np.linspace(1, 0, n)
    s = (k1 * (1 - sweep) + k2 * sweep) * e
    add(sfx, s / (np.abs(s).max() + 1e-6), t0 - dur * 0.5, gain)


def bell(t0, gain=0.25, base=1180.0, dur=2.2):
    x = tt(dur)
    s = np.zeros_like(x)
    for r, g, dec in ((1.0, 1.0, 2.2), (2.76, 0.55, 3.5), (5.40, 0.35, 5.0), (8.93, 0.2, 7.0), (0.5, 0.35, 1.6)):
        s += g * np.sin(2 * np.pi * base * r * x) * np.exp(-x * dec)
    add(sfx, (s * env(len(x), 0.002, 0.2) / 2.2).astype(np.float32), t0, gain)


def thud(t0, gain=0.5):
    x = tt(0.35)
    s = np.sin(2 * np.pi * (90 - 50 * x / 0.35) * x) * np.exp(-x * 14)
    add(sfx, s.astype(np.float32), t0, gain)


def wind(a, b, gain=0.15):
    n = int((b - a) * SR)
    nz = rng.standard_normal(n).astype(np.float32)
    s = np.convolve(nz, np.ones(40) / 40, 'same') * 6
    s *= np.linspace(0.3, 1.0, n) * env(n, 0.3, 0.2)
    add(sfx, s, a, gain)


def pop(t0, gain=0.2):
    x = tt(0.12)
    s = np.sin(2 * np.pi * (600 + 900 * x / 0.12) * x) * np.exp(-x * 40)
    add(sfx, s.astype(np.float32), t0, gain)


import cenas  # noqa: E402  (só para pegar os cortes)
for t0, fn, t1 in cenas.shot_table()[1:]:
    whoosh(t0, 0.4, 0.07)
bell(wt(6, 'dourado'), 0.12, 1400)
for k in range(3):
    bell(wt(7, 'Toca') + 0.12 + k * 0.28, 0.2, 1180)
for k in range(6):
    bell(wt(11, 'toquei') + 0.05 + k * 0.22, 0.25, 1180)
bell(wt(16, 'Daqui') + 0.1, 0.16, 1180, 3.0)
whoosh(wt(3, 'pé'), 0.8, 0.12)
for k in range(3):
    pop(wt(4, 'chapéus') + 0.1 + k * 0.12, 0.12)
whoosh(wt(4, 'Depois', 1) + 0.2, 0.9, 0.12)
whoosh(wt(13, 'voltou'), 0.6, 0.2, False)
wind(wt(13, 'E'), starts[14], 0.22)
whoosh(wt(14, 'passou'), 0.6, 0.2)
thud(wt(15, 'caí') + 0.1, 0.6)
for k in range(12):
    pop(wt(15, 'chover') + k * 0.17, 0.08)
pop(wt(17, 'Curte'), 0.25)
pop(wt(17, 'inscreve'), 0.25)

# ------------------------------------------------------------------ mix (ducking da música sob a voz)
venv = np.convolve(np.abs(voice), np.ones(SR // 20) / (SR // 20), 'same')
duck = 1 - 0.45 * np.clip(venv / 0.08, 0, 1)
duck = np.convolve(duck, np.ones(SR // 10) / (SR // 10), 'same')
music /= max(1e-6, np.abs(music).max())
mix = voice * 1.0 + music * 0.30 * duck + sfx * 0.9
mix /= max(1.0, np.abs(mix).max() / 0.97)
st = np.stack([mix, mix], 1)
out = os.path.join(HERE, 'build', 'mix.wav')
with wave.open(out, 'wb') as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((st * 32767).astype(np.int16).tobytes())
print('ok', out, TOTAL)
