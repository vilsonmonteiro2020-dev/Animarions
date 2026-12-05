"""Linha do tempo do vídeo 'como surgiram os carros' (tudo vem dos tempos da narração)."""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
LINES = json.load(open(os.path.join(HERE, 'lines.json')))
WORDS = json.load(open(os.path.join(HERE, 'audio', 'words.json')))

PRE = [0.35, 0.55, 0.35, 0.45, 0.3, 0.4, 0.15, 0.5, 0.45, 0.35, 0.4, 0.5]
TAIL = 2.6

starts, ends = [], []
t = 0.0
for i, ws in enumerate(WORDS):
    t += PRE[i]
    starts.append(t)
    ends.append(t + ws[-1]['s'] + ws[-1]['d'])
    t = ends[-1]
TOTAL = ends[-1] + TAIL


def clean(w):
    return re.sub(r"[^\wÀ-ÿ]", '', w).lower()


def wt(i, word, nth=0, end=False):
    k = 0
    for w in WORDS[i]:
        if clean(w['w']) == word:
            if k == nth:
                return starts[i] + w['s'] + (w['d'] if end else 0)
            k += 1
    raise KeyError((i, word, nth))


def cut(i):
    return starts[i] - 0.08


_b = [
    ('hook', 0.0),
    ('cugnot', cut(1)),
    ('lento', cut(2)),
    ('benz', cut(3)),
    ('specs', cut(4)),
    ('ninguem', cut(5)),
    ('bertha', wt(5, 'até') - 0.1),
    ('viagem', cut(6)),
    ('twist', cut(7)),
    ('ford', cut(8)),
    ('linha', wt(8, 'em1913') - 0.1),
    ('preco', cut(9)),
    ('bilhao', cut(10)),
    ('muro', wt(10, 'e') - 0.1),
    ('cta', cut(11)),
]
SCENES = [(n, t0, _b[k + 1][1] if k + 1 < len(_b) else TOTAL) for k, (n, t0) in enumerate(_b)]
CUTS = [s[1] for s in SCENES[1:]]

if __name__ == '__main__':
    for s in SCENES:
        print(f'{s[0]:10s} {s[1]:6.2f} {s[2]:6.2f}')
    print('total', round(TOTAL, 2))
