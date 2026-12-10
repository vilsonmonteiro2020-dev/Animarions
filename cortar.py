#!/usr/bin/env python3
"""Corta um filme longo em vídeos curtos verticais com gancho forte.

Exemplos:
  python cortar.py filme.mp4 --legendas filme.srt
  python cortar.py filme.mp4 --transcrever --qtd 8 --min 40 --max 75
  python cortar.py filme.mp4 --legendas filme.srt --ia --filme "Nome do Filme"
"""
import argparse
import sys

from cortador.pipeline import processar


def main():
    ap = argparse.ArgumentParser(description='Cortes de filmes com gancho para TikTok, Reels e Shorts.')
    ap.add_argument('video', help='arquivo do filme (mp4, mkv, mov...)')
    ap.add_argument('-o', '--saida', default='cortes', help='pasta de saída (padrão: cortes)')
    ap.add_argument('--legendas', help='arquivo .srt do filme (recomendado: deixa a análise muito melhor)')
    ap.add_argument('--transcrever', action='store_true', help='sem .srt: transcreve com faster-whisper')
    ap.add_argument('--modelo-whisper', default='small', help='tiny, base, small, medium, large-v3')
    ap.add_argument('--idioma', help='idioma das falas, ex.: pt, en (padrão: detecta)')
    ap.add_argument('--qtd', type=int, default=5, help='quantos cortes gerar (padrão: 5)')
    ap.add_argument('--min', dest='dmin', type=float, default=30, help='duração mínima em segundos')
    ap.add_argument('--max', dest='dmax', type=float, default=60, help='duração máxima em segundos')
    ap.add_argument('--sem-flash', action='store_true',
                    help='não abrir o vídeo com o momento mais forte do corte ("momentos antes...")')
    ap.add_argument('--tela-final', type=float, default=2.0, help='segundos da tela "comenta aqui" (0 desliga)')
    ap.add_argument('--zoom', type=float, default=1.0, help='aumenta o filme no centro, ex.: 1.3')
    ap.add_argument('--ia', action='store_true', help='usa o Claude para escolher e escrever os ganchos')
    ap.add_argument('--filme', default='', help='nome do filme (títulos e hashtag)')
    ap.add_argument('--so-analisar', action='store_true', help='só gera o relatório, sem renderizar vídeos')
    a = ap.parse_args()

    def prog(msg, frac):
        print(f'[{frac * 100:5.1f}%] {msg}', flush=True)

    try:
        res = processar(a.video, a.saida, legendas=a.legendas, transcrever=a.transcrever,
                        modelo_whisper=a.modelo_whisper, idioma=a.idioma, qtd=a.qtd, dmin=a.dmin, dmax=a.dmax,
                        flash=not a.sem_flash, tela_final=a.tela_final, zoom=a.zoom, usar_ia=a.ia,
                        filme=a.filme, so_analisar=a.so_analisar, progresso=prog)
    except Exception as e:
        print(f'Erro: {e}', file=sys.stderr)
        sys.exit(1)
    print()
    for c in res:
        print(f"Parte {c['parte']}: {c['inicio_hms']}-{c['fim_hms']}  nota {c['notas']['total']}  "
              f"\"{c['titulo']}\"  -> {c['arquivo']}")
    print(f'\nVídeos, cortes.json e relatorio.md em: {a.saida}/')


if __name__ == '__main__':
    main()
