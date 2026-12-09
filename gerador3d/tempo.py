"""Linha do tempo: início de cada fala e de cada palavra (compartilhado por render e montagem)."""
import json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
FPS = 30
LINES = json.load(open(os.path.join(HERE, 'falas.json')))
WORDS = json.load(open(os.path.join(HERE, 'build', 'audio', 'words.json')))
#        0     1     2     3     4     5     6     7     8     9    10    11    12    13    14    15    16    17
PREGAP = [0.10, 0.45, 0.30, 0.40, 0.30, 0.30, 0.40, 0.30, 0.40, 0.40, 0.40, 0.35, 0.25, 0.30, 0.45, 0.30, 0.55, 0.40]
TAIL = 1.4

starts, ends = [], []
_t = 0.0
for i, ws in enumerate(WORDS):
    _t += PREGAP[i]
    starts.append(_t)
    ends.append(_t + ws[-1]['s'] + ws[-1]['d'])
    _t = ends[-1]
TOTAL = ends[-1] + TAIL
NFRAMES = int(TOTAL * FPS) + 1


def clean(w):
    return re.sub(r"[^\wÀ-ÿ\-]", '', w)


def wt(i, word=None, nth=0):
    """tempo global da palavra `word` (n-ésima ocorrência) da fala i; sem palavra = início da fala."""
    if word is None:
        return starts[i]
    k = 0
    for w in WORDS[i]:
        if clean(w['w']).lower() == word.lower():
            if k == nth:
                return starts[i] + w['s']
            k += 1
    raise KeyError((i, word, nth))
