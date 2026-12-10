"""Leitura de mídia com ffmpeg: duração, energia do áudio e cortes de cena."""
import json
import re
import subprocess

import numpy as np

SR = 16000  # taxa usada só para análise


def info(caminho):
    out = subprocess.run(
        ['ffprobe', '-v', 'error', '-print_format', 'json', '-show_format', '-show_streams', caminho],
        capture_output=True, check=True, text=True).stdout
    d = json.loads(out)
    v = next((s for s in d['streams'] if s['codec_type'] == 'video'), None)
    a = next((s for s in d['streams'] if s['codec_type'] == 'audio'), None)
    if v is None:
        raise ValueError('O arquivo não tem trilha de vídeo.')
    return {
        'duracao': float(d['format']['duration']),
        'largura': int(v['width']),
        'altura': int(v['height']),
        'tem_audio': a is not None,
    }


def energia_audio(caminho, passo=0.25):
    """Volume (dB) em janelas de `passo` segundos. Retorna array numpy."""
    raw = subprocess.run(
        ['ffmpeg', '-v', 'error', '-i', caminho, '-vn', '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.int16).astype(np.float32) / 32768
    n = int(SR * passo)
    k = len(x) // n
    if k == 0:
        return np.zeros(1)
    rms = np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(axis=1) + 1e-10)
    return 20 * np.log10(rms)


def cortes_de_cena(caminho, limiar=0.3):
    """Instantes (s) em que a cena muda, analisando o vídeo em baixa resolução."""
    proc = subprocess.run(
        ['ffmpeg', '-hide_banner', '-i', caminho, '-an', '-sn',
         '-vf', f"fps=6,scale=160:-2,select='gt(scene,{limiar})',showinfo", '-f', 'null', '-'],
        capture_output=True, text=True)
    return [float(m) for m in re.findall(r'pts_time:([0-9.]+)', proc.stderr)]
