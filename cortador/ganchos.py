"""Encontra os trechos do filme com o melhor gancho, retenção e final em aberto.

Tudo é medido numa linha do tempo de PASSO em PASSO segundos:
  - volume do áudio (gritos, tiros, música alta) e picos súbitos de volume;
  - densidade de cortes de cena (ação, discussão, perseguição);
  - falas: palavras fortes ("mentiu", "morto", "socorro"...), perguntas e exclamações.

Cada janela candidata recebe três notas:
  gancho   -> os primeiros 3 s prendem? (começa forte, já com fala, sem silêncio)
  retenção -> o meio mantém o ritmo? (intensidade, cortes, pouco silêncio morto)
  final    -> termina em suspense? (tensão subindo, pergunta no ar = comentários e "parte 2")
"""
import re
import unicodedata

import numpy as np

PASSO = 0.25

# Palavras que costumam marcar conflito, revelação ou emoção forte (pt + en para filmes legendados).
PALAVRAS = {
    3.0: ['morto', 'morta', 'morreu', 'matar', 'matou', 'mata', 'assassino', 'assassina', 'socorro', 'corre',
          'corram', 'arma', 'atira', 'bomba', 'traiu', 'traicao', 'traidor', 'mentiu', 'mentira', 'mentiroso',
          'segredo', 'verdade', 'gravida', 'gravido', 'filho', 'pai', 'mae', 'sangue', 'policia', 'sequestro',
          'dead', 'kill', 'killed', 'run', 'help', 'gun', 'lied', 'liar', 'secret', 'truth', 'pregnant', 'blood'],
    2.0: ['nunca', 'jamais', 'sempre', 'odeio', 'amo', 'te amo', 'desculpa', 'perdao', 'promete', 'prometo',
          'acabou', 'cuidado', 'espera', 'para', 'pare', 'quem', 'porque', 'por que', 'como assim', 'impossivel',
          'nao pode', 'meu deus', 'dinheiro', 'casamento', 'divorcio', 'prisao', 'medo', 'vinganca', 'culpa',
          'never', 'hate', 'love', 'sorry', 'wait', 'stop', 'who', 'why', 'impossible', 'money', 'revenge'],
    1.0: ['nao', 'sim', 'agora', 'serio', 'olha', 'escuta', 'calma', 'vem', 'sai', 'fica', 'cala', 'ninguem',
          'tudo', 'nada', 'no', 'now', 'look', 'listen', 'nobody', 'nothing', 'everything'],
}
PESO = {}
for p, ws in PALAVRAS.items():
    for w in ws:
        PESO[w] = p

CATEGORIAS = {
    'perigo': {'morto', 'morta', 'morreu', 'matar', 'matou', 'mata', 'assassino', 'assassina', 'socorro', 'corre',
               'corram', 'arma', 'atira', 'bomba', 'sangue', 'policia', 'sequestro', 'medo', 'dead', 'kill',
               'killed', 'run', 'help', 'gun', 'blood', 'cuidado'},
    'traicao': {'traiu', 'traicao', 'traidor', 'mentiu', 'mentira', 'mentiroso', 'segredo', 'verdade', 'culpa',
                'lied', 'liar', 'secret', 'truth', 'vinganca', 'revenge'},
    'amor': {'amo', 'te amo', 'casamento', 'divorcio', 'gravida', 'gravido', 'love', 'pregnant', 'promete',
             'prometo', 'perdao', 'desculpa', 'sorry'},
    'familia': {'filho', 'pai', 'mae'},
}

TITULOS = {
    'perigo': ['Ninguém imaginava o que ia acontecer aqui...', 'Ele não sabia o perigo que estava correndo',
               'Essa cena me deixou sem ar', 'Olha o que acontece no final...'],
    'traicao': ['A verdade veio à tona...', 'Ninguém esperava essa revelação', 'O segredo que mudou tudo',
                'Repara no rosto dele no final...'],
    'amor': ['Ela não esperava essa resposta...', 'Essa cena acabou comigo', 'Ninguém estava preparado pra isso',
             'O final dessa cena...'],
    'familia': ['Nenhum filho deveria ouvir isso...', 'Essa conversa mudou a família pra sempre',
                'Ninguém esperava essa reação'],
    'geral': ['Espera o final... ninguém esperava isso', 'Essa cena é muito subestimada',
              'Repara no que acontece no final...', 'Eu não acreditei no que vi'],
}
PERGUNTAS = {
    'perigo': ['O que você faria no lugar dele?', 'Você teria fugido ou enfrentado?', 'Quem sobrevive? Palpite aqui'],
    'traicao': ['Quem está mentindo aqui?', 'Você perdoaria?', 'Quem está errado nessa história?'],
    'amor': ['Você perdoaria?', 'Quem está certo aqui?', 'Você aceitaria?'],
    'familia': ['Quem está certo: o pai ou o filho?', 'Você perdoaria sua família?', 'O que você faria?'],
    'geral': ['O que acontece depois? Palpite nos comentários', 'Quem está certo aqui?',
              'Você teria feito o mesmo?'],
}


def normalizar(s):
    s = unicodedata.normalize('NFKD', s.lower())
    s = ''.join(c for c in s if not unicodedata.combining(c))
    return re.sub(r'[^a-z0-9 ]+', ' ', s).strip()


def peso_palavra(w):
    return PESO.get(normalizar(w), 0.0)


def _suave(x, seg):
    k = max(1, int(seg / PASSO))
    return np.convolve(x, np.ones(k) / k, mode='same')


def _z(x):
    lo, hi = np.percentile(x, 10), np.percentile(x, 95)
    return np.clip((x - lo) / max(1e-6, hi - lo), 0, 1.5)


class Linha:
    """Sinais do filme em passos de PASSO segundos + somas acumuladas para médias rápidas."""

    def __init__(self, duracao, energia_db, cortes, falas):
        self.dur = duracao
        n = int(duracao / PASSO) + 1
        self.n = n
        db = np.full(n, -60.0)
        m = min(n, len(energia_db))
        db[:m] = np.maximum(energia_db[:m], -60)
        alto = _z(_suave(db, 1.0))
        pico = _z(np.maximum(0, db - _suave(db, 4.0)))
        corte = np.zeros(n)
        for c in cortes:
            i = int(c / PASSO)
            if i < n:
                corte[i] = 1
        dens = np.clip(_suave(corte, 4.0) * 4.0 / PASSO / 4.0, 0, 1)  # cortes por segundo, saturado em 1
        fala = np.zeros(n)
        palavra = np.zeros(n)
        pergunta = np.zeros(n)
        for f in falas:
            a, b = int(f['inicio'] / PASSO), int(f['fim'] / PASSO) + 1
            fala[a:b] = 1
            for w in f['palavras']:
                i = int(w['s'] / PASSO)
                if i < n:
                    palavra[i] += peso_palavra(w['w'])
            t = f['texto'].strip()
            if t.endswith('?') or t.endswith('!'):
                i = min(n - 1, b - 1)
                pergunta[i] += 1.5 if t.endswith('?') else 0.8
        pal = np.clip(_suave(palavra, 2.0) * 2.0 / 3.0, 0, 1.5)
        self.silencio = ((fala == 0) & (alto < 0.15)).astype(float)
        self.intens = 0.4 * alto + 0.3 * pico + 0.3 * dens + 0.5 * pal + 0.3 * fala
        self.fala = fala
        self.pergunta = pergunta
        self.palavra = palavra
        self.corte = corte
        self._c = {k: np.concatenate([[0], np.cumsum(getattr(self, k))])
                   for k in ('intens', 'silencio', 'fala', 'pergunta', 'palavra', 'corte')}

    def i(self, t):
        return int(np.clip(round(t / PASSO), 0, self.n))

    def media(self, k, a, b):
        ia, ib = self.i(a), self.i(b)
        return (self._c[k][ib] - self._c[k][ia]) / max(1, ib - ia)

    def soma(self, k, a, b):
        return self._c[k][self.i(b)] - self._c[k][self.i(a)]


def _ajustar(falas, inicio, fim):
    """Não começa nem termina no meio de uma frase."""
    for f in falas:
        if f['inicio'] < inicio < f['fim']:
            inicio = f['inicio'] - 0.15
        if f['inicio'] < fim < f['fim']:
            fim = f['fim'] + 0.25 if f['fim'] - fim < 2.5 else f['inicio'] - 0.1
    return max(0.0, inicio), fim


def avaliar(L, ini, fim):
    dur = fim - ini
    g = (L.media('intens', ini, ini + 3) * 1.0
         + min(1.5, L.soma('palavra', ini, ini + 3) / 3)
         + min(1.0, L.soma('pergunta', ini, ini + 4))
         + 0.6 * L.media('fala', ini, ini + 1.5)
         - 1.2 * L.media('silencio', ini, ini + 2))
    r = (L.media('intens', ini, fim)
         + min(0.6, L.soma('corte', ini, fim) / dur * 6)
         - 1.0 * L.media('silencio', ini, fim))
    fin_i = L.media('intens', fim - 4, fim)
    f = (fin_i + 0.8 * max(0, fin_i - L.media('intens', ini, fim))
         + min(1.0, L.soma('pergunta', fim - 3, fim + 0.25))
         + min(0.8, L.soma('palavra', fim - 4, fim) / 4)
         - 0.8 * L.media('silencio', fim - 2, fim))
    return {'gancho': g, 'retencao': r, 'final': f, 'total': 0.45 * g + 0.25 * r + 0.30 * f}


def candidatos(L, falas, cortes, dmin, dmax):
    pontos = sorted(set([round(f['inicio'], 2) for f in falas] + [round(c, 2) for c in cortes]
                        + [float(t) for t in np.arange(0, L.dur, 4.0)]))
    passos = np.arange(dmin, dmax + 0.01, 5.0)
    vistos = set()
    out = []
    for p in pontos:
        for d in passos:
            ini, fim = _ajustar(falas, p, p + d)
            if fim > L.dur - 0.5 or fim - ini < dmin * 0.8 or fim - ini > dmax * 1.15:
                continue
            chave = (round(ini, 1), round(fim, 1))
            if chave in vistos:
                continue
            vistos.add(chave)
            nota = avaliar(L, ini, fim)
            out.append({'inicio': ini, 'fim': fim, 'notas': nota})
    return out


def escolher(cands, qtd, folga=5.0):
    """Melhores trechos sem sobreposição."""
    esc = []
    for c in sorted(cands, key=lambda c: -c['notas']['total']):
        if all(c['fim'] + folga < e['inicio'] or c['inicio'] > e['fim'] + folga for e in esc):
            esc.append(c)
            if len(esc) >= qtd:
                break
    return esc


def flash_forward(L, falas, ini, fim, dur=3.0):
    """Momento mais forte do meio do corte, para mostrar logo no início ("como chegou aqui?")."""
    a, b = ini + 0.3 * (fim - ini), fim - 0.2 * (fim - ini) - dur
    if b <= a:
        return None
    melhor, t = -1, a
    for x in np.arange(a, b, PASSO):
        v = L.media('intens', x, x + dur) + 0.3 * L.soma('palavra', x, x + dur)
        if v > melhor:
            melhor, t = v, x
    for f in falas:  # alinha com o começo de uma frase próxima
        if abs(f['inicio'] - t) < 1.0 and f['fim'] - f['inicio'] < 5:
            return (f['inicio'] - 0.1, max(f['fim'] + 0.2, f['inicio'] + 2.0))
    return (t, t + dur)


def falas_do_trecho(falas, ini, fim):
    return [f for f in falas if f['fim'] > ini and f['inicio'] < fim]


def categoria(texto):
    ws = set(normalizar(texto).split())
    texto_n = normalizar(texto)
    cont = {c: sum(1 for k in ks if (k in ws if ' ' not in k else k in texto_n)) for c, ks in CATEGORIAS.items()}
    c = max(cont, key=cont.get)
    return c if cont[c] else 'geral'


def textos_padrao(trecho_falas, idx, filme=''):
    """Título-gancho, pergunta para comentários, legenda do post e hashtags (sem IA)."""
    texto = ' '.join(f['texto'] for f in trecho_falas)
    cat = categoria(texto)
    titulo = TITULOS[cat][idx % len(TITULOS[cat])]
    if trecho_falas:
        primeira = trecho_falas[0]['texto'].strip()
        forte = any(peso_palavra(w) >= 2 for w in primeira.split())
        if primeira.endswith('?') and forte and 8 < len(primeira) < 55:
            titulo = f'"{primeira}"'
    pergunta = PERGUNTAS[cat][idx % len(PERGUNTAS[cat])]
    tag_filme = ('#' + re.sub(r'[^A-Za-z0-9]', '', normalizar(filme).title())) if filme else ''
    hashtags = ' '.join(x for x in ['#filmes', '#cenasdefilmes', '#cortesdefilmes', '#cinema', '#fyp',
                                     '#viral', tag_filme] if x)
    legenda = f"{titulo.strip(chr(34))} {pergunta} Comenta aqui e segue pra ver a próxima parte!"
    return {'titulo': titulo, 'pergunta': pergunta, 'legenda': legenda, 'hashtags': hashtags,
            'categoria': cat}
