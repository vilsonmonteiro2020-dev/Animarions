"""Falas do filme com tempo por palavra: vindas de um .srt ou transcritas com faster-whisper."""
import re

TAG = re.compile(r'<[^>]+>|\{[^}]+\}')


def _t(s):
    h, m, rest = s.replace('.', ',').split(':')
    sec, ms = rest.split(',')
    return int(h) * 3600 + int(m) * 60 + int(sec) + int(ms.ljust(3, '0')[:3]) / 1000


def ler_srt(caminho):
    """Retorna lista de falas: {inicio, fim, texto, palavras:[{w, s, e}]}."""
    for enc in ('utf-8-sig', 'cp1252', 'latin-1'):
        try:
            txt = open(caminho, encoding=enc).read()
            break
        except UnicodeDecodeError:
            continue
    falas = []
    for bloco in re.split(r'\n\s*\n', txt.replace('\r', '')):
        linhas = [l for l in bloco.strip().split('\n') if l.strip()]
        idx = next((i for i, l in enumerate(linhas) if '-->' in l), None)
        if idx is None:
            continue
        a, b = [p.strip().split(' ')[0] for p in linhas[idx].split('-->')]
        texto = TAG.sub('', ' '.join(linhas[idx + 1:])).strip()
        if texto:
            falas.append(_fala(_t(a), _t(b), texto))
    return falas


def _fala(inicio, fim, texto):
    """Distribui o tempo da legenda entre as palavras, proporcional ao tamanho delas."""
    ws = texto.split()
    tot = sum(len(w) + 2 for w in ws)
    palavras, t = [], inicio
    for w in ws:
        d = (fim - inicio) * (len(w) + 2) / tot
        palavras.append({'w': w, 's': t, 'e': t + d})
        t += d
    return {'inicio': inicio, 'fim': fim, 'texto': texto, 'palavras': palavras}


def transcrever(caminho, modelo='small', idioma=None, progresso=None):
    """Transcreve com faster-whisper (pip install faster-whisper). Baixa o modelo na 1ª vez."""
    try:
        from faster_whisper import WhisperModel
    except ImportError as e:
        raise RuntimeError('Para transcrever sem legenda, instale: pip install faster-whisper') from e
    m = WhisperModel(modelo, device='auto', compute_type='int8')
    segs, inf = m.transcribe(caminho, language=idioma, word_timestamps=True, vad_filter=True)
    falas = []
    for s in segs:
        ws = [{'w': w.word.strip(), 's': w.start, 'e': w.end} for w in (s.words or []) if w.word.strip()]
        if not ws:
            continue
        falas.append({'inicio': s.start, 'fim': s.end, 'texto': s.text.strip(), 'palavras': ws})
        if progresso:
            progresso(min(0.99, s.end / max(1, inf.duration)))
    return falas


def salvar_srt(falas, caminho):
    def f(t):
        ms = int(round(t * 1000))
        return f'{ms // 3600000:02d}:{ms // 60000 % 60:02d}:{ms // 1000 % 60:02d},{ms % 1000:03d}'
    with open(caminho, 'w', encoding='utf-8') as fp:
        for i, x in enumerate(falas, 1):
            fp.write(f"{i}\n{f(x['inicio'])} --> {f(x['fim'])}\n{x['texto']}\n\n")
