"""Trilha da parte 3: voz, música e efeitos sintetizados."""
import json, os, subprocess, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
TL = json.load(open(os.path.join(HERE, 'timeline3.json')))
N = int((TL['total'] + 0.3) * SR)
S = TL['scene_t']
rng = np.random.default_rng(2)
voice, music, sfx = (np.zeros(N) for _ in range(3))


def tt(d):
    return np.arange(int(d * SR)) / SR


def add(buf, sig, t0, g=1.0):
    a = int(t0 * SR)
    b = min(N, a + len(sig))
    if a < b:
        buf[a:b] += sig[:b - a] * g


def env(n, att, rel):
    x = np.arange(n) / SR
    return np.clip(x / att, 0, 1) * np.clip((n / SR - x) / rel, 0, 1)


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def sen(f, x):
    return np.sin(2 * np.pi * f * x)


for i, s in enumerate(TL['starts']):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(HERE, 'audio3', f'l{i:02d}.mp3'), '-f', 's16le', '-ac', '1',
                          '-ar', str(SR), '-'], capture_output=True, check=True).stdout
    add(voice, np.frombuffer(raw, np.int16) / 32768, s)
voice *= 0.92 / np.abs(voice).max()


def pad(ch, t0, d, g):
    x = tt(d)
    add(music, sum(sen(hz(m), x) + .3 * sen(hz(m) * 2.003, x) for m in ch) * env(len(x), .4, .6) / len(ch), t0, g)


def pluck(m, t0, g):
    x = tt(.45)
    add(music, (sen(hz(m), x) + .4 * sen(2 * hz(m), x)) * np.exp(-x * 8), t0, g)


def trecho(a, b, acordes, passo, g, gp, bumbo=False):
    t, k = a, 0
    while t < b - .3:
        d = min(8 * passo, b - t)
        ch = acordes[k % len(acordes)]
        pad(ch, t, d + .4, g)
        for j in range(int(d / passo)):
            pluck(ch[1 + j % 3] + 12 + (12 if j % 8 > 3 else 0), t + j * passo, gp)
            if bumbo and j % 2 == 0:
                x = tt(.08)
                add(music, sen(70, x) * np.exp(-x * 40), t + j * passo, .35)
        t += 8 * passo
        k += 1


def tensao(a, b, g):  # bordão grave com coração acelerando
    x = tt(b - a)
    add(music, (sen(55, x) + .6 * sen(55.7, x) + .3 * sen(82.4, x)) * env(len(x), .6, .06) * np.linspace(.5, 1, len(x)), a, g)
    t, gap = a + .4, .95
    while t < b - .2:
        for off, k in ((0, 1), (.18, .6)):
            y = tt(.15)
            add(music, sen(50, y) * np.exp(-y * 25), t + off, .55 * k)
        t += gap
        gap = max(.5, gap - .05)


MAIOR = [[48, 55, 60, 64], [43, 50, 59, 62], [45, 52, 57, 60], [41, 48, 57, 60]]
MENOR = [[45, 52, 57, 60], [41, 48, 57, 60], [38, 50, 57, 62], [40, 52, 56, 59]]
trecho(0, S[1], MENOR, .45, .18, .08)
trecho(S[1], TL['quevo'] - .1, MAIOR, .3, .2, .12)
tensao(TL['quevo'] + .3, TL['luz'], .22)
trecho(TL['luz'] + .1, S[9], MAIOR, .22, .2, .14, True)
trecho(S[9], S[10], MAIOR, .42, .18, .09)
trecho(S[10], TL['grito'] - .05, MAIOR, .2, .2, .14, True)
trecho(TL['grito'] + 1.0, TL['buzz'][1], MAIOR, .3, .18, .1)
tensao(TL['buzz'][1] + .4, TL['total'], .22)
pad([46, 53, 58, 61, 65], TL['fim'], 2.6, .3)

for b in TL['buzz']:
    x = tt(.8)
    add(sfx, (np.sign(sen(160, x)) + sen(160, x)) * .5 * (sen(6, x) > -.2) * env(len(x), .01, .05), b, .25)
for m in TL['msg']:
    x = tt(.09)
    add(sfx, np.sin(2 * np.pi * np.cumsum(np.linspace(700, 1500, len(x))) / SR) * np.exp(-x * 30), m, .35)
for b, g in ((TL['quevo'], .55), (TL['vulto'], .8), (TL['vazias'], .7), (TL['fim'], .6)):
    x = tt(1.2)
    add(sfx, sen(45, x + .12 * (1 - np.exp(-x * 8))) * np.exp(-x * 3.5) + rng.standard_normal(len(x)) * np.exp(-x * 14) * .25, b, g * .7)
a, b = TL['passos']
t = a + .1
while t < b - .15:
    x = tt(.09)
    add(sfx, (sen(95, x) + .4 * rng.standard_normal(len(x))) * np.exp(-x * 45), t, .5)
    t += .35
x = tt(.04)
add(sfx, rng.standard_normal(len(x)) * np.exp(-x * 160), TL['luz'], .7)  # interruptor
for k, m in enumerate((72, 76, 79, 84)):
    pluck(m, TL['luz'] + .05 + k * .06, .25)
x = tt(.35)
for c in S[1:-1]:
    add(sfx, np.convolve(rng.standard_normal(len(x)), np.ones(30) / 30, 'same') * np.sin(np.pi * x / x[-1]), c - .15, .22)

n = int(.15 * SR)
duck = 1 - .5 * np.clip(np.convolve(np.abs(voice), np.ones(n) / n, 'same') / .05, 0, 1)
mix = voice + music * duck * .9 + sfx
mix /= max(1, np.abs(mix).max() / .97)
with wave.open(os.path.join(HERE, 'mix3.wav'), 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())
print('ok', len(mix) / SR)
