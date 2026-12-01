import json, os, subprocess, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
TL = json.load(open(os.path.join(HERE, 'timeline.json')))
N = int((TL['total'] + 0.3) * SR)
t_all = np.arange(N) / SR


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768


def add(buf, sig, t0, gain=1.0):
    a = int(t0 * SR)
    if a >= len(buf):
        return
    b = min(len(buf), a + len(sig))
    buf[a:b] += sig[:b - a] * gain


def env(n, att=0.01, rel=0.2):
    e = np.ones(n)
    na, nr = int(att * SR), int(rel * SR)
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def note(f):
    return 440 * 2 ** ((f - 69) / 12)


# ---------- voice
voice = np.zeros(N, np.float32)
for i, s in enumerate(TL['starts']):
    add(voice, load(os.path.join(HERE, 'audio', f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.92

# ---------- music
music = np.zeros(N, np.float32)
ev = TL['events']
tens0, cong, vo, riso, fin_s = ev['door'] - 1.0, ev['congelei'], ev['vo'], ev['riso'], TL['scene_t'][12]


def pad(chord, t0, dur, gain):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    s = sum(np.sin(2 * np.pi * note(m) * tt) + 0.3 * np.sin(2 * np.pi * note(m) * 2.003 * tt) for m in chord)
    add(music, s * env(n, 0.4, 0.6) / len(chord), t0, gain)


def pluck(m, t0, dur=0.35, gain=0.25):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    s = (np.sin(2 * np.pi * note(m) * tt) + 0.4 * np.sin(4 * np.pi * note(m) * tt)) * np.exp(-tt * 9)
    add(music, s, t0, gain)


calm = [[48, 55, 64, 67], [43, 50, 62, 67], [45, 52, 60, 64], [41, 48, 60, 65]]  # C G Am F
arp = [[60, 64, 67, 72], [59, 62, 67, 71], [57, 60, 64, 69], [57, 60, 65, 69]]


def calm_section(a, b, gain=0.22, step=0.375, arpg=0.12):
    t, k = a, 0
    while t < b - 0.3:
        dur = min(3.0, b - t)
        pad(calm[k % 4], t, dur + 0.4, gain)
        for j in range(int(dur / step)):
            pluck(arp[k % 4][j % 4] + (12 if j % 8 >= 4 else 0), t + j * step, gain=arpg)
        t += 3.0
        k += 1


calm_section(0, tens0)
# tension: drone + heartbeat
n = int((cong - tens0) * SR)
tt = np.arange(n) / SR
dr = (np.sin(2 * np.pi * 55 * tt) + 0.6 * np.sin(2 * np.pi * 55.7 * tt) + 0.3 * np.sin(2 * np.pi * 82.4 * tt))
add(music, dr * env(n, 0.8, 0.05) * np.linspace(0.5, 1.0, n), tens0, 0.22)
beat_t = tens0 + 0.6
while beat_t < cong - 0.2:
    for off, g in ((0, 1.0), (0.18, 0.6)):
        m = int(0.15 * SR)
        x = np.arange(m) / SR
        add(music, np.sin(2 * np.pi * 50 * x) * np.exp(-x * 25), beat_t + off, 0.55 * g)
    beat_t += 0.85
# reveal / warm section
calm_section(vo + 0.5, riso, gain=0.18, step=0.5, arpg=0.08)
# happy bouncy
t = riso
k = 0
while t < fin_s:
    pad(calm[k % 4], t, 1.6, 0.2)
    for j in range(8):
        pluck(arp[k % 4][j % 4] + 12, t + j * 0.2, gain=0.14)
        if j % 2 == 0:
            m = int(0.08 * SR)
            x = np.arange(m) / SR
            add(music, np.sin(2 * np.pi * 70 * x) * np.exp(-x * 40), t + j * 0.2, 0.35)
    t += 1.6
    k += 1
# final suspense + sting
n = int((TL['total'] - fin_s) * SR)
tt = np.arange(n) / SR
add(music, (np.sin(2 * np.pi * 58.27 * tt) + 0.5 * np.sin(2 * np.pi * 87.3 * tt)) * env(n, 0.5, 0.8), fin_s, 0.18)
pad([46, 53, 58, 61, 65], ev['parte3'], 2.0, 0.3)

# ---------- sfx
sfx = np.zeros(N, np.float32)
for tb in (ev['buzz1'], ev['buzz2']):
    m = int(0.8 * SR)
    x = np.arange(m) / SR
    sq = np.sign(np.sin(2 * np.pi * 160 * x)) * 0.5 + np.sin(2 * np.pi * 160 * x) * 0.5
    gate = (np.sin(2 * np.pi * 6 * x) > -0.2).astype(float)
    add(sfx, sq * gate * env(m, 0.01, 0.05), tb, 0.25)
for tm in ev['msg']:
    m = int(0.09 * SR)
    x = np.arange(m) / SR
    f = np.linspace(700, 1500, m)
    add(sfx, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 30), tm, 0.35)
for tb, g in ((ev['congelei'], 0.9), (ev['vo'] - 0.05, 1.0)):
    m = int(1.2 * SR)
    x = np.arange(m) / SR
    boom = np.sin(2 * np.pi * (45 + 60 * np.exp(-x * 8)) * x) * np.exp(-x * 3.5)
    noise = np.random.default_rng(1).standard_normal(m) * np.exp(-x * 14) * 0.25
    add(sfx, boom + noise, tb, g * 0.7)
# soft whoosh on cuts
rng = np.random.default_rng(2)
for tc in TL['scene_t'][1:-1]:
    m = int(0.35 * SR)
    x = np.arange(m) / SR
    w = rng.standard_normal(m)
    w = np.convolve(w, np.ones(30) / 30, 'same') * np.sin(np.pi * x / x[-1])
    add(sfx, w, tc - 0.15, 0.25)
door = ev['door']
m = int(1.0 * SR)
x = np.arange(m) / SR
creak = np.sin(2 * np.pi * (300 + 80 * np.sin(2 * np.pi * 3 * x)) * x) * (np.sin(2 * np.pi * 23 * x) > 0) * env(m, 0.05, 0.3)
add(sfx, creak, door, 0.12)

# ---------- mix with ducking
venv = np.convolve(np.abs(voice), np.ones(int(0.15 * SR)) / int(0.15 * SR), 'same')
duck = 1 - 0.5 * np.clip(venv / 0.05, 0, 1)
mix = voice + music * duck * 0.9 + sfx
mix /= max(1.0, np.abs(mix).max() / 0.97)
out = (mix * 32767).astype(np.int16)
with wave.open(os.path.join(HERE, 'mix.wav'), 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(out.tobytes())
print('ok', len(out) / SR)
