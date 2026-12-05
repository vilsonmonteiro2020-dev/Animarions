"""Tempos do vídeo (58 s) a partir da narração."""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
LINES = json.load(open(os.path.join(HERE, 'lines.json')))
WORDS = json.load(open(os.path.join(HERE, 'audio', 'words.json')))
FPS = 24
PRE = [0.3, 0.6, 0.55, 0.55, 0.8, 0.5, 0.5, 0.8, 0.5, 0.7, 0.6, 0.9, 0.9, 0.6]

starts, ends = [], []
t = 0.0
for i, ws in enumerate(WORDS):
    t += PRE[i]
    starts.append(t)
    ends.append(t + ws[-1]['s'] + ws[-1]['d'])
    t = ends[-1]
TOTAL = 58.0


def clean(w):
    return re.sub(r"[^\wÀ-ÿ]", '', w).lower()


def wt(i, word, nth=0, end=False):
    """início (ou fim) da n-ésima palavra que começa com `word` na fala i."""
    k = 0
    for w in WORDS[i]:
        if clean(w['w']).startswith(word):
            if k == nth:
                return starts[i] + w['s'] + (w['d'] if end else 0)
            k += 1
    raise KeyError((i, word, nth))


def cut(i):
    return starts[i] - 0.1


SHOTS_B = [('regra', 0.0), ('j101', cut(1)), ('j212', cut(2)), ('j333', cut(3)), ('percebeu', cut(4)),
           ('boneca', cut(5)), ('contou', cut(6)), ('papel', cut(7)), ('porque', cut(8)), ('piada', cut(9)),
           ('riram', cut(10)), ('parado', cut(11)), ('dono', cut(12)), ('convite', wt(12, 'e', 0) - 0.1),
           ('cta', cut(13))]
SHOTS = [(n, a, SHOTS_B[k + 1][1] if k + 1 < len(SHOTS_B) else TOTAL) for k, (n, a) in enumerate(SHOTS_B)]

# palavras da legenda: (início, fim, texto, cor)
KEYS = {'mexer': 'y', 'eliminado': 'p', 'nariz': 'y', 'espirrou': 'y', 'cadarço': 'y', 'estranha': 'p',
        'apito': 'y', 'três': 'p', 'papel': 'y', 'rir': 'p', 'mexe': 'y', 'piada': 'y', 'riu': 'p', 'riram': 'p',
        'parado': 'y', 'dono': 'p', '457': 'y', 'curte': 'p', 'boneca': 'y', '456': 'y', 'corria': 'y'}
CAPS = []
for i, ws in enumerate(WORDS):
    for j, w in enumerate(ws):
        for part in w['w'].split(' '):
            pass
        a = starts[i] + w['s']
        b = starts[i] + ws[j + 1]['s'] if j + 1 < len(ws) else ends[i] + 0.3
        parts = w['w'].split(' ')
        for q, p in enumerate(parts):  # "456 percebeu" vem junto: divide o tempo
            pa = a + (b - a) * q / len(parts)
            pb = a + (b - a) * (q + 1) / len(parts)
            CAPS.append((pa, pb, p, KEYS.get(clean(p), 'w')))

if __name__ == '__main__':
    for s in SHOTS:
        print(f'{s[0]:9s} {s[1]:6.2f} {s[2]:6.2f}')
    print('fim da fala', round(ends[-1], 2))
