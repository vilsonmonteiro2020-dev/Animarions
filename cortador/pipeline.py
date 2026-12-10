"""Fluxo completo: analisa o filme, escolhe os ganchos, renderiza os cortes e escreve o relatório."""
import json
import os

from . import ganchos, midia, render, transcricao


def _hms(t):
    return f'{int(t // 3600)}:{int(t // 60 % 60):02d}:{int(t % 60):02d}'


def processar(video, saida, legendas=None, transcrever=False, modelo_whisper='small', idioma=None,
              qtd=5, dmin=30, dmax=60, flash=True, tela_final=2.0, zoom=1.0, usar_ia=False, filme='',
              so_analisar=False, preset='veryfast', progresso=print):
    os.makedirs(saida, exist_ok=True)
    filme = filme or os.path.splitext(os.path.basename(video))[0].replace('_', ' ').replace('.', ' ')

    progresso('Lendo o vídeo...', 0.02)
    inf = midia.info(video)

    falas = []
    if legendas:
        progresso('Lendo as legendas...', 0.05)
        falas = transcricao.ler_srt(legendas)
    elif transcrever:
        progresso('Transcrevendo as falas (pode demorar)...', 0.05)
        falas = transcricao.transcrever(video, modelo_whisper, idioma,
                                        lambda p: progresso('Transcrevendo as falas...', 0.05 + 0.35 * p))
        transcricao.salvar_srt(falas, os.path.join(saida, 'transcricao.srt'))

    progresso('Medindo o volume do áudio...', 0.42)
    energia = midia.energia_audio(video, ganchos.PASSO) if inf['tem_audio'] else [-60.0]
    progresso('Detectando cortes de cena...', 0.5)
    cortes = midia.cortes_de_cena(video)

    progresso('Procurando os melhores ganchos...', 0.6)
    dmax = min(dmax, inf['duracao'] * 0.9)
    dmin = min(dmin, dmax)
    L = ganchos.Linha(inf['duracao'], energia, cortes, falas)
    cands = ganchos.candidatos(L, falas, cortes, dmin, dmax)
    if not cands:
        raise RuntimeError('Vídeo curto demais para os tamanhos de corte pedidos.')

    if usar_ia:
        progresso('Pedindo ao Claude para escolher e escrever os ganchos...', 0.65)
        from . import ia
        pre = ganchos.escolher(cands, max(qtd * 3, 12), folga=2.0)
        pre.sort(key=lambda c: c['inicio'])
        refinados = ia.refinar(pre, lambda a, b: ganchos.falas_do_trecho(falas, a, b), qtd, dmin, dmax, filme)
        escolhidos = []
        for r in refinados:
            c = {'inicio': r['inicio'], 'fim': r['fim'],
                 'notas': ganchos.avaliar(L, r['inicio'], r['fim'])}
            c['notas']['ia'] = r['nota_engajamento']
            c['textos'] = {k: r[k] for k in ('titulo', 'pergunta', 'legenda', 'hashtags')}
            c['textos']['motivo'] = r['motivo']
            escolhidos.append(c)
    else:
        escolhidos = ganchos.escolher(cands, qtd)
        # Melhor menos cortes do que cortes fracos: descarta os muito abaixo do melhor.
        if escolhidos:
            corte_min = 0.35 * escolhidos[0]['notas']['total']
            escolhidos = [c for c in escolhidos if c['notas']['total'] >= corte_min] or escolhidos[:1]

    # Ordem de postagem: o melhor primeiro (ele puxa seguidores para as próximas partes).
    resultado = []
    n = len(escolhidos)
    for i, c in enumerate(escolhidos):
        trecho = ganchos.falas_do_trecho(falas, c['inicio'], c['fim'])
        textos = c.get('textos') or ganchos.textos_padrao(trecho, i, filme)
        textos['selo'] = f'PARTE {i + 1}'
        textos['proxima'] = f'PARTE {i + 2} NO PERFIL' if i + 1 < n else 'SEGUE PRA MAIS CENAS'
        segs = [(c['inicio'], c['fim'])]
        ff = None
        if flash:
            ff = ganchos.flash_forward(L, falas, c['inicio'], c['fim'])
            if ff:
                segs = [ff, (c['inicio'], c['fim'])]
        nome = f'corte_{i + 1:02d}.mp4'
        item = {
            'arquivo': nome, 'parte': i + 1,
            'inicio': round(c['inicio'], 2), 'fim': round(c['fim'], 2),
            'inicio_hms': _hms(c['inicio']), 'fim_hms': _hms(c['fim']),
            'duracao': round(sum(b - a for a, b in segs) + tela_final, 1),
            'flash_forward': [round(ff[0], 2), round(ff[1], 2)] if ff else None,
            'notas': {k: round(float(v), 2) for k, v in c['notas'].items()},
            **textos,
            'falas': [f['texto'] for f in trecho],
        }
        if not so_analisar:
            progresso(f'Renderizando corte {i + 1} de {n}...', 0.7 + 0.28 * i / max(1, n))
            render.renderizar(video, inf, falas, segs, textos, os.path.join(saida, nome), zoom=zoom,
                              tela_final=tela_final, ff_dur=(ff[1] - ff[0]) if ff else 0.0, preset=preset)
        resultado.append(item)

    with open(os.path.join(saida, 'cortes.json'), 'w', encoding='utf-8') as f:
        json.dump({'video': os.path.abspath(video), 'filme': filme, 'cortes': resultado}, f,
                  ensure_ascii=False, indent=2)
    with open(os.path.join(saida, 'relatorio.md'), 'w', encoding='utf-8') as f:
        f.write(relatorio(filme, resultado))
    progresso('Pronto!', 1.0)
    return resultado


def relatorio(filme, cortes):
    linhas = [f'# Cortes de "{filme}"', '',
              'Poste na ordem (Parte 1 primeiro). Fixe um comentário com a pergunta de cada vídeo '
              'e responda os primeiros comentários na primeira hora.', '']
    for c in cortes:
        n = c['notas']
        linhas += [f"## Parte {c['parte']} — `{c['arquivo']}`",
                   f"- Trecho do filme: {c['inicio_hms']} → {c['fim_hms']} ({c['duracao']} s no vídeo final)",
                   f"- Notas: gancho {n['gancho']}, retenção {n['retencao']}, final {n['final']}, "
                   f"total {n['total']}" + (f", IA {n['ia']}/10" if 'ia' in n else ''),
                   f"- **Texto na tela:** {c['titulo']}",
                   f"- **Pergunta para comentários:** {c['pergunta']}",
                   f"- **Legenda do post:** {c['legenda']}",
                   f"- **Hashtags:** {c['hashtags']}"]
        if c.get('motivo'):
            linhas.append(f"- Por que esse trecho: {c['motivo']}")
        if c['falas']:
            linhas.append('- Falas: ' + ' / '.join(c['falas'][:6]) + (' ...' if len(c['falas']) > 6 else ''))
        linhas.append('')
    return '\n'.join(linhas)
