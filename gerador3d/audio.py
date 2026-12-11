"""Mixagem: narração + trilha emocional sintetizada + efeitos. Uso: python3 audio.py [pasta_audio]"""
import json, os, subprocess, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
AUD = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'audio')
SR = 44100
TL = json.load(open(os.path.join(HERE, 'timeline.json')))
EV = TL['ev']
CUT = {c['name']: c['t'] for c in TL['cuts']}
N = int((TL['total'] + 0.2) * SR)
rng = np.random.default_rng(7)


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
    e = np.ones(n)
    na, nr = max(1, int(att * SR)), max(1, int(rel * SR))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def tt(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass(x, k=8):
    return np.convolve(x, np.ones(k) / k, 'same')


# ---------------------------------------------------------------- voice
voice = np.zeros(N, np.float32)
for i, s in enumerate(TL['starts']):
    add(voice, load(os.path.join(AUD, f'l{i:02d}.mp3')), s)
voice /= max(1e-6, np.abs(voice).max()) / 0.95

# ---------------------------------------------------------------- music instruments
music = np.zeros(N, np.float32)


def piano(m, t0, dur=1.6, gain=0.2):
    x = tt(dur)
    f = hz(m)
    s = sum(a * np.sin(2 * np.pi * f * k * x) * np.exp(-x * (2.2 + k * 1.3)) for k, a in ((1, 1), (2, 0.45), (3, 0.2), (4, 0.1)))
    s *= np.minimum(1, x / 0.004)
    add(music, s * env(len(x), 0.002, 0.3), t0, gain)


def pad(chord, t0, dur, gain, vib=True):
    x = tt(dur)
    s = 0
    for m in chord:
        f = hz(m)
        ph = 2 * np.pi * f * x + (0.003 * np.sin(2 * np.pi * 5 * x) * f / 5 if vib else 0)
        s = s + np.sin(ph) + 0.5 * np.sin(2 * ph * 1.002) + 0.25 * np.sin(3 * ph * 0.999)
    add(music, lowpass(s, 6) * env(len(x), min(0.8, dur / 3), min(0.8, dur / 3)) / len(chord), t0, gain)


def pluck(m, t0, gain=0.12):
    x = tt(0.4)
    s = (np.sin(2 * np.pi * hz(m) * x) + 0.4 * np.sin(4 * np.pi * hz(m) * x)) * np.exp(-x * 10)
    add(music, s, t0, gain)


# chords (MIDI)
Am, F, C, G, Em, Dm = [57, 60, 64], [53, 57, 60], [48, 55, 60, 64], [55, 59, 62], [52, 55, 59], [50, 53, 57]
PROG = [Am, F, C, G]

# 1) intro: curious plucks (0 -> vermelho)
t, k, beat = 0.0, 0, 0.25
while t < EV['vermelho'] - 0.1:
    ch = [Am, F, C, G][(k // 8) % 4]
    pluck(ch[k % len(ch)] + 12 + (12 if k % 8 == 6 else 0), t, 0.11)
    if k % 4 == 0:
        pluck(ch[0] - 12, t, 0.18)
    t += beat
    k += 1
pad(Am, 0, 4.2, 0.07); pad(F, 4.0, 2.2, 0.07); pad(C, 6.0, 2.2, 0.08); pad(G, 8.0, EV['vermelho'] - 8.0 + 0.3, 0.07)

# 2) shock: drone + clock (vermelho -> momsmile)
d0, d1 = EV['vermelho'], CUT['momsmile']
x = tt(d1 - d0 + 0.6)
dr = np.sin(2 * np.pi * 55 * x) + 0.6 * np.sin(2 * np.pi * 55.6 * x) + 0.3 * np.sin(2 * np.pi * 82.4 * x)
add(music, dr * env(len(x), 0.05, 0.6), d0, 0.2)

# 3) sad piano (momsmile -> hug)
SAD = [Am, F, C, G, Am, F, C, Em]
t, k = CUT['momsmile'], 0
bar = 1.6
while t < CUT['hug'] - 0.2:
    ch = SAD[k % len(SAD)]
    piano(ch[0] - 12, t, 2.0, 0.22)
    for j, m in enumerate([ch[0], ch[1], ch[2], ch[1]]):
        piano(m + 12, t + j * bar / 4, 1.2, 0.12 if t < CUT['couple'] else 0.14)
    if t >= CUT['couple']:
        pad(ch, t, bar + 0.4, 0.09)
    t += bar
    k += 1

# 4) hug + cry: big emotional build
t, k = CUT['hug'], 0
EMO = [F, C, G, Am]
while t < CUT['release'] - 0.1:
    ch = EMO[k % 4]
    grow = min(1, (t - CUT['hug']) / (CUT['release'] - CUT['hug']))
    pad([m + 12 for m in ch] + [ch[0]], t, bar + 0.5, 0.11 + 0.1 * grow)
    piano(ch[0] - 12, t, 2.2, 0.25)
    for j in range(4):
        piano(ch[j % 3] + 24, t + j * bar / 4, 1.0, 0.08 + 0.06 * grow)
    t += bar
    k += 1

# 5) release: soft single notes
for j, m in enumerate([69, 67, 64, 62]):
    piano(m, CUT['release'] + 0.2 + j * 0.8, 2.2, 0.13)
pad(Dm, CUT['release'], EV['virou'] - CUT['release'] + 0.3, 0.08)

# 6) question + endings: dark pulse
q0 = EV['interrogacao'] - 0.2
x = tt(TL['total'] - q0 + 0.2)
dr = np.sin(2 * np.pi * 49 * x) + 0.5 * np.sin(2 * np.pi * 73.4 * x) + 0.4 * np.sin(2 * np.pi * 98.6 * x)
puls = 0.6 + 0.4 * np.sin(2 * np.pi * 1.6 * x) ** 2
add(music, dr * puls * env(len(x), 0.1, 1.0), q0, 0.16)
t = CUT['endings']
k = 0
while t < TL['total'] - 0.5:
    piano([69, 72, 76, 74][k % 4], t, 1.4, 0.1)
    t += 0.8
    k += 1
pad([45, 52, 57, 60, 64], TL['total'] - 1.6, 1.8, 0.16)

# ---------------------------------------------------------------- sfx
sfx = np.zeros(N, np.float32)


def tick(t0, g=0.25, hi=True):
    x = tt(0.05)
    s = rng.standard_normal(len(x)) * np.exp(-x * 220) + np.sin(2 * np.pi * (2600 if hi else 1900) * x) * np.exp(-x * 160)
    add(sfx, s, t0, g)


# clock ticks: hook + old man + mom's countdown
t = 0.3
while t < CUT['me70']:
    tick(t, 0.16, int(t * 2) % 2 == 0); t += 0.5
t = EV['vermelho'] + 0.4
while t < CUT['couple'] - 0.2:
    tick(t, 0.22, int(t * 2) % 2 == 0); t += 0.5


def boom(t0, g=0.7):
    x = tt(1.4)
    b = np.sin(2 * np.pi * (42 + 70 * np.exp(-x * 9)) * x) * np.exp(-x * 3)
    n = rng.standard_normal(len(x)) * np.exp(-x * 16) * 0.3
    add(sfx, b + n, t0, g)


boom(EV['vermelho'] - 0.02, 0.8)
boom(EV['tres'] - 0.02, 0.45)
boom(EV['para'] - 0.03, 0.55)
boom(EV['interrogacao'] - 0.03, 0.95)


def pop(t0, g=0.35):
    x = tt(0.12)
    f = np.linspace(500, 1300, len(x))
    add(sfx, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 30), t0, g)


pop(EV['setenta'] - 0.03, 0.4)
for k in ('final1', 'final2', 'comenta'):
    pop(EV[k] - 0.1, 0.4)
# happy little sparkle on "70 anos"
for j, m in enumerate([84, 88, 91, 96]):
    pluck(m, EV['setenta'] + j * 0.06, 0.0)
    x = tt(0.5); add(sfx, np.sin(2 * np.pi * hz(m) * x) * np.exp(-x * 8), EV['setenta'] + j * 0.06, 0.08)


def shimmer(t0, dur, g):
    x = tt(dur)
    s = np.zeros(len(x))
    r = np.random.default_rng(3)
    for _ in range(int(dur * 14)):
        a = int(r.random() * (len(x) - SR * 0.3))
        f = hz(int(r.choice([84, 86, 88, 91, 93, 96])))
        y = np.arange(int(SR * 0.3)) / SR
        s[a:a + len(y)] += np.sin(2 * np.pi * f * y) * np.exp(-y * 14)
    add(sfx, s * env(len(x), 0.3, 0.5), t0, g)


shimmer(EV['passar'], CUT['determined'] - EV['passar'], 0.05)
shimmer(EV['abracei'], CUT['release'] - EV['abracei'], 0.06)

# heartbeat during the hug
t = CUT['hug'] + 0.3
while t < CUT['release'] - 0.3:
    for off, g in ((0, 1.0), (0.2, 0.65)):
        x = tt(0.16)
        add(sfx, np.sin(2 * np.pi * 52 * x) * np.exp(-x * 24), t + off, 0.5 * g)
    t += 0.8

# glitch on "virou"
x = tt(0.7)
gl = np.sign(np.sin(2 * np.pi * (180 + 400 * (rng.random(len(x)) > 0.9)) * x)) * (np.sin(2 * np.pi * 13 * x) > 0)
add(sfx, gl * env(len(x), 0.01, 0.1), EV['virou'] - 0.05, 0.06)

# whoosh on each cut
for c in TL['cuts'][1:]:
    x = tt(0.35)
    w = lowpass(rng.standard_normal(len(x)), 25) * np.sin(np.pi * x / x[-1])
    add(sfx, w, c['t'] - 0.15, 0.28)

# ---------------------------------------------------------------- mix with ducking
venv = np.convolve(np.abs(voice), np.ones(int(0.15 * SR)) / int(0.15 * SR), 'same')
duck = 1 - 0.45 * np.clip(venv / 0.05, 0, 1)
mix = voice + music * duck * 0.95 + sfx * (1 - 0.2 * np.clip(venv / 0.05, 0, 1))
mix /= max(1.0, np.abs(mix).max() / 0.97)
fade = np.ones(N); nf = int(0.25 * SR); fade[-nf:] = np.linspace(1, 0, nf)
out = (mix * fade * 32767).astype(np.int16)
with wave.open(os.path.join(HERE, 'mix.wav'), 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(out.tobytes())
print('ok', len(out) / SR)
