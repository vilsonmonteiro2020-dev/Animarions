"""Monta a linha do tempo (início de cada fala, legendas palavra a palavra, eventos de corte)."""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
AUD = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'audio')
LINES = json.load(open(os.path.join(HERE, 'lines.json')))
WORDS = json.load(open(os.path.join(AUD, 'words.json')))
PREGAP = [0.08, 0.3, 0.3, 0.4, 0.3, 0.45, 0.4, 0.35, 0.45, 0.5]
TAIL = 0.7


def clean(w):
    return re.sub(r"[^\wÀ-ÿ]", '', w).lower()


starts, ends, t = [], [], 0.0
for i, ws in enumerate(WORDS):
    t += PREGAP[i]
    starts.append(round(t, 3))
    t += ws[-1]['s'] + ws[-1]['d']
    ends.append(round(t, 3))
total = round(t + TAIL, 3)


def wt(i, word, nth=0):
    k = 0
    for w in WORDS[i]:
        if clean(w['w']) == word:
            if k == nth:
                return round(starts[i] + w['s'], 3)
            k += 1
    raise KeyError((i, word))


caps = []
for i, ws in enumerate(WORDS):
    for j, w in enumerate(ws):
        t0 = starts[i] + w['s']
        t1 = starts[i] + ws[j + 1]['s'] if j + 1 < len(ws) else min(ends[i] + 0.3, (starts[i + 1] if i + 1 < len(starts) else total))
        word = re.sub(r"[^\wÀ-ÿ!?]", '', w['w'])
        caps.append({'t0': round(t0, 3), 't1': round(t1, 3), 'w': word, 'key': clean(w['w']) == LINES[i]['key']})

ev = {
    'vermelho': wt(3, 'vermelho'), 'tres': wt(3, 'três'),
    'abracar': wt(5, 'abraçar'), 'segredo': wt(5, 'segredo'), 'passar': wt(5, 'passar'),
    'abracei': wt(6, 'abracei'), 'cair': wt(6, 'cair'),
    'gritou': wt(7, 'gritou'), 'para': wt(7, 'para'),
    'soltei': wt(8, 'soltei'), 'virou': wt(8, 'virou'), 'interrogacao': wt(8, 'interrogação'),
    'final1': wt(9, 'final'), 'final2': wt(9, 'final', 1), 'comenta': wt(9, 'comenta'),
    'setenta': wt(2, 'setenta'), 'numero': wt(0, 'número'),
}
# cortes de cena: [t0, nome]
cuts = [
    (0.0, 'crowd'), (starts[1] - 0.1, 'oldman'), (starts[2] - 0.1, 'me70'), (starts[3] - 0.1, 'door'),
    (ev['vermelho'] - 0.15, 'mom3'), (starts[4] - 0.1, 'momsmile'), (starts[5] - 0.1, 'couple'),
    (ev['abracar'] - 0.6, 'determined'), (starts[6] - 0.1, 'hug'), (starts[7] - 0.1, 'cry'),
    (starts[8] - 0.1, 'release'), (ev['virou'] - 0.1, 'question'), (starts[9] - 0.1, 'endings'),
]
json.dump({'starts': starts, 'ends': ends, 'total': total, 'caps': caps, 'ev': ev,
           'cuts': [{'t': round(a, 3), 'name': b} for a, b in cuts]},
          open(os.path.join(HERE, 'timeline.json'), 'w'), ensure_ascii=False, indent=1)
print('total', total)
