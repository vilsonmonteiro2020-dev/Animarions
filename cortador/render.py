"""Monta o vídeo vertical 1080x1920: fundo desfocado, filme no centro, título-gancho, legenda
palavra por palavra, barra de progresso e tela final com pergunta para os comentários."""
import os
import subprocess

from .ganchos import peso_palavra

W, H, FPS = 1080, 1920, 30
FONTE = 'Inter Black'


def _cor(hex_rgb):
    r, g, b = hex_rgb[0:2], hex_rgb[2:4], hex_rgb[4:6]
    return f'&H00{b}{g}{r}&'.upper()


BRANCO, AMARELO, VERMELHO, PRETO = _cor('FFFFFF'), _cor('FFD400'), _cor('FF3B30'), _cor('000000')


def _t(s):
    s = max(0, s)
    return f'{int(s // 3600)}:{int(s // 60 % 60):02d}:{s % 60:05.2f}'


def _esc(txt):
    return txt.replace('\\', '').replace('{', '(').replace('}', ')').replace('\n', ' ')


def _quebrar(txt, max_chars):
    palavras, linhas, atual = txt.split(), [], ''
    for p in palavras:
        if len(atual) + len(p) + 1 > max_chars and atual:
            linhas.append(atual)
            atual = p
        else:
            atual = (atual + ' ' + p).strip()
    linhas.append(atual)
    return r'\N'.join(linhas)


def _mapear_palavras(falas, segmentos):
    """Palavras com tempo já no relógio do vídeo final (os segmentos são colados em sequência)."""
    out, off = [], 0.0
    for a, b in segmentos:
        for f in falas:
            if f['fim'] < a or f['inicio'] > b:
                continue
            for w in f['palavras']:
                if a - 0.05 <= w['s'] and w['e'] <= b + 0.3:
                    out.append({'w': w['w'], 's': w['s'] - a + off, 'e': min(w['e'], b) - a + off,
                                'fim_frase': w is f['palavras'][-1]})
        off += b - a
    return out


def _grupos(palavras, maximo=3):
    grupos, atual = [], []
    for w in palavras:
        if atual and (len(atual) >= maximo or w['s'] - atual[-1]['e'] > 0.6):
            grupos.append(atual)
            atual = []
        atual.append(w)
        if w['fim_frase'] or w['w'][-1:] in '.?!,':
            grupos.append(atual)
            atual = []
    if atual:
        grupos.append(atual)
    return grupos


def gerar_ass(caminho, falas, segmentos, textos, y_legenda, tela_final, ff_dur):
    total = sum(b - a for a, b in segmentos)
    fim_total = total + tela_final
    ev = []

    def add(ini, fim, estilo, texto, camada=0):
        ev.append(f'Dialogue: {camada},{_t(ini)},{_t(fim)},{estilo},,0,0,0,,{texto}')

    # Legenda palavra por palavra: palavra atual em amarelo, palavras fortes em vermelho.
    ws = _mapear_palavras(falas, segmentos)
    grupos = _grupos(ws)
    for gi, g in enumerate(grupos):
        prox = grupos[gi + 1][0]['s'] if gi + 1 < len(grupos) else g[-1]['e'] + 0.4
        for wi, w in enumerate(g):
            ini = w['s']
            fim = g[wi + 1]['s'] if wi + 1 < len(g) else min(prox, g[-1]['e'] + 0.4)
            if fim <= ini:
                continue
            partes = []
            for x in g:
                cor = VERMELHO if peso_palavra(x['w']) >= 2 else (AMARELO if x is w else BRANCO)
                escala = r'\fscx112\fscy112' if x is w else r'\fscx100\fscy100'
                partes.append(f'{{\\c{cor}{escala}}}{_esc(x["w"].upper())}')
            add(ini, min(fim, total), 'Leg', f'{{\\pos({W // 2},{y_legenda})}}' + ' '.join(partes), 2)

    # Título-gancho no topo (com "pop" de entrada) + número da parte.
    t_tit = (ff_dur + 2.5) if ff_dur else 4.0
    pop = r'{\fad(80,200)\t(0,180,\fscx104\fscy104)\t(180,320,\fscx100\fscy100)}'
    add(0, t_tit, 'Titulo', pop + _quebrar(_esc(textos['titulo']), 22), 3)
    if textos.get('selo'):
        add(0, total, 'Parte', _esc(textos['selo']), 3)
    if ff_dur:
        add(ff_dur, ff_dur + 1.6, 'Aviso', r'{\fad(100,150)}MOMENTOS ANTES...', 4)

    # Tela final: escurece e chama para comentar / ver a próxima parte.
    if tela_final > 0:
        caixa = r'{\an7\pos(0,0)\c&H000000&\1a&H50&\bord0\shad0\p1}m 0 0 l %d 0 %d %d 0 %d{\p0}' % (W, W, H, H)
        add(total, fim_total, 'Fim', r'{\fad(150,0)}' + caixa, 5)
        add(total, fim_total, 'Fim', r'{\fad(150,0)\pos(540,760)\c' + AMARELO + '}COMENTA AQUI:', 6)
        add(total, fim_total, 'Fim', r'{\fad(150,0)\pos(540,960)}' + _quebrar(_esc(textos['pergunta'].upper()), 20), 6)
        if textos.get('proxima'):
            add(total, fim_total, 'Fim', r'{\fad(250,0)\pos(540,1240)\fs60\c' + AMARELO + '}'
                + _esc(textos['proxima'].upper()), 6)

    cab = f"""[Script Info]
ScriptType: v4.00+
PlayResX: {W}
PlayResY: {H}
WrapStyle: 2
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Leg,{FONTE},84,{BRANCO},{BRANCO},{PRETO},&H80000000&,0,0,0,0,100,100,0,0,1,7,3,5,40,40,0,1
Style: Titulo,{FONTE},64,{PRETO},{PRETO},{BRANCO},&H00000000&,0,0,0,0,100,100,0,0,3,18,0,8,80,80,250,1
Style: Parte,{FONTE},44,{AMARELO},{AMARELO},{PRETO},&H00000000&,0,0,0,0,100,100,1,0,1,5,0,8,60,60,130,1
Style: Aviso,{FONTE},58,{AMARELO},{AMARELO},{PRETO},&H00000000&,0,0,0,0,100,100,2,0,1,6,0,5,60,60,0,1
Style: Fim,{FONTE},74,{BRANCO},{BRANCO},{PRETO},&H00000000&,0,0,0,0,100,100,0,0,1,7,0,5,60,60,0,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
    with open(caminho, 'w', encoding='utf-8') as f:
        f.write(cab + '\n'.join(ev) + '\n')
    return fim_total


def renderizar(video, info, falas, segmentos, textos, saida, zoom=1.0, tela_final=2.0, ff_dur=0.0,
               preset='veryfast'):
    """segmentos: [(inicio, fim), ...] em segundos do filme, colados nessa ordem."""
    video = os.path.abspath(video)
    pasta, nome = os.path.split(os.path.abspath(saida))
    base = os.path.splitext(nome)[0]
    # Altura do filme no centro, para posicionar a legenda logo abaixo.
    fg_w = int(W * zoom)
    fg_h = int(round(info['altura'] * fg_w / info['largura'] / 2)) * 2
    if fg_h > H * 0.8:  # vídeo já vertical/quadrado: limita a altura sem distorcer
        fg_h = int(H * 0.8) // 2 * 2
        fg_w = int(round(info['largura'] * fg_h / info['altura'] / 2)) * 2
    y_fg = (H - fg_h) // 2 - 40
    y_legenda = min(H - 260, y_fg + fg_h + 150)
    ass = base + '.ass'
    total = sum(b - a for a, b in segmentos)
    fim_total = gerar_ass(os.path.join(pasta, ass), falas, segmentos, textos, y_legenda, tela_final, ff_dur)

    entradas = ['-i', video]
    if not info['tem_audio']:
        entradas += ['-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo']
    fonte_a = '0:a' if info['tem_audio'] else '1:a'
    fc, rot = [], ''
    for k, (a, b) in enumerate(segmentos):
        fc.append(f'[0:v]trim={a:.3f}:{b:.3f},setpts=PTS-STARTPTS,fps={FPS},'
                  f'scale={W}:-2,setsar=1[v{k}]')
        fc.append(f'[{fonte_a}]atrim={a:.3f}:{b:.3f},asetpts=PTS-STARTPTS,'
                  f'aresample=48000,aformat=channel_layouts=stereo[a{k}]')
        rot += f'[v{k}][a{k}]'
    fc.append(f'{rot}concat=n={len(segmentos)}:v=1:a=1[vc][ac]')
    fc.append(f'[vc]tpad=stop_mode=clone:stop_duration={tela_final:.2f},split[x1][x2]')
    fc.append(f'[x1]scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H},'
              f'gblur=sigma=28,eq=brightness=-0.12:saturation=1.2[fundo]')
    fc.append(f'[x2]scale={fg_w}:{fg_h},crop=min(iw\\,{W}):ih[frente]')
    fc.append(f'[fundo][frente]overlay=x=(W-w)/2:y={y_fg}[comp]')
    fc.append(f'color=c=0xFFD400:s={W}x14:r={FPS}[barra]')
    fc.append(f'[comp][barra]overlay=x=-w+w*t/{total:.3f}:y={H - 14}:shortest=1[cb]')
    fc.append(f"[cb]ass={ass}[vout]")
    fc.append(f'[ac]apad,atrim=0:{fim_total:.3f},afade=t=out:st={max(0, total - 0.3):.3f}:d={tela_final + 0.3:.2f},'
              f'loudnorm=I=-14:TP=-1.5:LRA=11[aout]')
    cmd = (['ffmpeg', '-y', '-v', 'error'] + entradas
           + ['-filter_complex', ';'.join(fc), '-map', '[vout]', '-map', '[aout]',
              '-t', f'{fim_total:.3f}', '-c:v', 'libx264', '-preset', preset, '-crf', '20', '-pix_fmt', 'yuv420p',
              '-c:a', 'aac', '-b:a', '160k', '-ar', '48000', '-movflags', '+faststart', nome])
    proc = subprocess.run(cmd, cwd=pasta, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError('ffmpeg falhou:\n' + proc.stderr[-2000:])
    os.remove(os.path.join(pasta, ass))
    return os.path.join(pasta, nome)
