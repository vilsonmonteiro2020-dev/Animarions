"""Round 6 em blocos: narração + trilha de suspense + efeitos -> audio/mix.wav"""
import os, subprocess, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from timeline import TOTAL, SHOTS, starts, ends, wt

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



def note(m):
    return 440 * 2 ** ((m - 69) / 12)


def tone(f, d, att=0.01, rel=0.2, kind='sin'):
    t = tt(d)
    if kind == 'sq':
        s = np.sign(np.sin(2 * np.pi * f * t)) * 0.5
    elif kind == 'tri':
        s = 2 / np.pi * np.arcsin(np.sin(2 * np.pi * f * t))
    else:
        s = np.sin(2 * np.pi * f * t)
    e = np.minimum(1, t / att) * np.minimum(1, (d - t) / rel)
    return s * np.clip(e, 0, 1)


def whistle(d=0.55):
    t = tt(d)
    f = 2900 + 120 * np.sin(2 * np.pi * 38 * t)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.15 * rng.standard_normal(len(t))
    return s * np.minimum(1, t / 0.02) * np.minimum(1, (d - t) / 0.05) * 0.5


def crumble(d=0.7):
    out = np.zeros(int(d * SR), np.float32)
    for k in range(14):
        a = int(rng.uniform(0, d * 0.6) * SR)
        p = pop() * rng.uniform(0.3, 0.8)
        b = min(len(out), a + len(p))
        out[a:b] += p[:b - a]
    return out + lp(rng.standard_normal(len(out)), 4) * np.exp(-tt(d) * 6) * 0.4


# ---------------- narração
voice = np.zeros(N, np.float32)
for i, s in enumerate(starts):
    add(voice, load(os.path.join(HERE, 'audio', f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.95

sh = {s[0]: s for s in SHOTS}
# ---------------- trilha: suspense em lá menor (pulsos graves + caixinha de música), festa no fim
music = np.zeros(N, np.float32)
beat = 60 / 100
t = 0.0
b = 0
end_tension = sh['parado'][1]
mel = [69, 72, 76, 74, 72, 71, 69, 64]
while t < end_tension:
    add(music, tone(note(33 if (b // 8) % 2 == 0 else 31), beat * 0.9, 0.02, 0.3, 'tri'), t, 0.35)
    if b % 2 == 0:
        add(music, tone(note(mel[(b // 2) % 8]), beat * 1.6, 0.005, 1.2) * np.exp(-tt(beat * 1.6) * 3), t, 0.18)
    add(music, hat(), t + beat / 2, 0.25)
    t += beat
    b += 1
# festa / vitória
t = end_tension
fan = [60, 64, 67, 72, 67, 72, 76, 79]
for k, m in enumerate(fan):
    add(music, tone(note(m), 0.22, 0.005, 0.1, 'sq'), t + k * 0.12, 0.25)
# sala do dono: tom grave
add(music, tone(note(36), sh['cta'][2] - sh['dono'][1], 0.5, 1.0, 'tri'), sh['dono'][1], 0.3)
add(music, tone(note(43), sh['cta'][2] - sh['dono'][1], 0.5, 1.0, 'tri'), sh['dono'][1], 0.15)
envv = np.convolve(np.abs(voice), np.ones(2048) / 2048, mode='same')
music *= 1 - 0.4 * np.clip(envv / 0.08, 0, 1)

# ---------------- efeitos
sfx = np.zeros(N, np.float32)
for s in SHOTS[1:]:
    add(sfx, whoosh(0.3, True), s[1] - 0.18, 0.25)
for line in (1, 2, 3):
    te = wt(line, 'eliminado')
    add(sfx, crumble(), te, 0.8)
    add(sfx, boom(), te, 0.35)
add(sfx, whistle(), wt(5, 'apito') - 0.05, 0.6)
for k, key in enumerate(('um', 'dois', 'três')):
    add(sfx, ding(880 + 220 * k), wt(6, key), 0.35)
add(sfx, ding(1320), wt(5, 'três'), 0.25)
x = wt(6, 'corria')
while x < sh['contou'][2]:
    add(sfx, click(), x, 0.6)
    x += 0.16
add(sfx, pop(), wt(7, 'papel'), 0.5)
add(sfx, boom(), wt(8, 'mexe'), 0.4)
add(sfx, ding(1760), wt(9, 'piada', end=True) + 0.15, 0.4)
x = wt(10, 'riu')
while x < wt(10, 'mexeu'):
    add(sfx, pop(), x, 0.3)
    x += 0.11
tm = wt(10, 'mexeu')
add(sfx, crumble(1.2), tm, 1.0)
add(sfx, boom(), tm + 0.15, 0.8)
add(sfx, boom(), wt(12, 'convite'), 0.4)
add(sfx, ding(1320), wt(13, 'curte'), 0.3)
add(sfx, ding(1760), wt(13, 'curte') + 0.2, 0.3)
add(sfx, lp(rng.standard_normal(int(0.6 * SR)), 2) * np.exp(-tt(0.6) * 4), wt(13, 'não'), 0.35)

mix = voice + music * 0.6 + sfx * 0.75
mix /= max(1e-6, np.abs(mix).max()) / 0.95
fade = int(0.8 * SR)
mix[-fade:] *= np.linspace(1, 0, fade)
with wave.open(os.path.join(HERE, 'audio', 'mix.wav'), 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())
print('ok', round(len(mix) / SR, 2))
