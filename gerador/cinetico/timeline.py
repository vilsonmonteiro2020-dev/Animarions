"""Linha do tempo compartilhada por render.py e audio.py (tudo vem dos tempos da narração)."""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
LINES = json.load(open(os.path.join(HERE, 'lines.json')))
WORDS = json.load(open(os.path.join(HERE, 'audio', 'words.json')))

INTRO = 1.15          # "kkkkk" com glitch antes da primeira fala
PORRA = 1.25          # batida do "PORR*" entre o prompt e a ficha
PRE = [INTRO, 0.35, 0.35, 0.4, 0.35, 0.3, 0.4, PORRA + 0.25, 0.35, 0.5, 0.35, 0.45]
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


# (nome, início, fim)
_b = [
    ('kkk', 0.0),
    ('fala', cut(0)),
    ('insta', cut(1)),
    ('euaqui', cut(2)),
    ('plugin', cut(3)),
    ('diretor', cut(4)),
    ('descreve', cut(5)),
    ('resto', wt(5, 'o', 1) - 0.12),
    ('prompt', cut(6)),
    ('porra', ends[6] + 0.2),
    ('ficha', cut(7)),
    ('esse', cut(9)),
    ('sem', cut(10)),
    ('cta', cut(11)),
]
SCENES = [(n, t0, _b[k + 1][1] if k + 1 < len(_b) else TOTAL) for k, (n, t0) in enumerate(_b)]
CUTS = [s[1] for s in SCENES[1:]]

if __name__ == '__main__':
    for s in SCENES:
        print(f'{s[0]:10s} {s[1]:6.2f} {s[2]:6.2f}')
    print('total', round(TOTAL, 2))
