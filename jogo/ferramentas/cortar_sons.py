#!/usr/bin/env python3
"""Corta e prepara as gravações reais de porta, gaveta, armário e geladeira (todas CC0; autores em CREDITS.md).

Uso: python3 ferramentas/cortar_sons.py PASTA [começo do nome...]   (precisa de numpy e ffmpeg)
Com nomes, refaz só os sons que começam assim; "musica" refaz as três camadas da trilha.
A pasta tem as gravações em ID.ogg: o número é o do Freesound (https://freesound.org/s/ID/);
as que têm nome vêm do pacote RPG Audio, da Kenney.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

T = 44100
ORIGEM = Path(sys.argv[1])
SO = tuple(sys.argv[2:])
SAIDA = Path(__file__).resolve().parent.parent / "sons"

# nome: volume (média do trecho mais forte, em dB) e lista de (gravação, começo, fim[, velocidade])
SONS = {
    "porta_abre": (-17, [("doorOpen_1", 0, 0.92), ("doorOpen_2", 0, 1.38), ("457042", 0.05, 0.75)]),
    "porta_range": (-22, [("219499", 0.2, 0.9), ("219492", 0.2, 1.3)]),
    "porta_trancada": (-18, [("216875", 0, 1.25), ("216875", 0.78, 1.95), ("829092", 0.4, 1.25)]),
    "destranca": (-18, [("418846", 0.2, 0.8), ("187352", 0.38, 1.0)]),
    "batida_porta": (-12, [("697785", 0.31, 0.66, 0.85), ("657774", 2.80, 3.26, 0.85), ("657774", 3.86, 4.3, 0.85)]),
    "gaveta_madeira_abre": (-19, [("364106", 0, 1.15), ("364105", 0, 1.0), ("383157", 0.45, 1.9)]),
    "gaveta_metal_abre": (-19, [("643502", 0, 0.98), ("581404", 0.12, 1.65), ("581404", 5.15, 6.6)]),
    "armario_metal_abre": (-18, [("442370", 0.1, 1.95), ("637481", 0.45, 2.4)]),
    "armario_madeira_abre": (-19, [("402141", 0, 1.1), ("509112", 0.1, 0.65)]),
    "geladeira_abre": (-19, [("643537", 0.12, 0.7), ("209533", 0.08, 0.95)]),
    "tampa_metal_abre": (-18, [("467205", 0.5, 1.15), ("386698", 0.45, 0.95)]),
    "roupa": (-21, [("cloth1", 0, 0.59), ("cloth3", 0, 0.46)]),
    "pegar_arma": (-17, [("817926", 0.05, 0.9)]),
    "motor_partida": (-15, [("401558", 0.25, 2.3)]),
    "motor_falha": (-18, [("520773", 0.15, 2.9)]),
    "porta_carro_abre": (-19, [("433585", 0.3, 0.75)]),
    "porta_carro_fecha": (-16, [("173009", 0.3, 0.72)]),
    "buzina": (-10, [("349922", 2.52, 3.16)]),
    "batida_carro": (-10, [("592388", 0, 2.1), ("332058", 0, 0.85)]),
    "freada": (-15, [("76805", 2.85, 4.4)]),
    "tiro_pistola": (-8, [("427592", 0.105, 1.6), ("828786", 0, 1.4)]),
    "tiro_revolver": (-8, [("683175", 0.055, 2.3), ("683186", 0.025, 0.9, 0.97)]),
    "tiro_escopeta": (-7, [("159710", 0.055, 1.5), ("159710", 0.055, 1.5, 0.95)]),
    "tiro_rifle": (-7, [("414827", 0.12, 2.9), ("432366", 0.04, 2.2)]),
    "tiro_abafado": (-15, [("489069", 0, 0.42), ("693855", 0, 0.22)]),
    "arma_seca": (-18, [("674568", 0, 0.28), ("725402", 0.02, 0.4), ("119168", 0.33, 0.7)]),
    "pente_fora": (-18, [("171208", 0.48, 0.85)]),
    "pente_dentro": (-16, [("171209", 1.02, 1.45)]),
    "ferrolho_pistola": (-16, [("442560", 0.88, 1.3), ("442560", 3.24, 3.62)]),
    "ferrolho_abre": (-16, [("802673", 0.06, 0.72)]),
    "ferrolho_fecha": (-16, [("802673", 0.98, 1.75)]),
    "bomba": (-14, [("449614", 0, 0.48), ("613801", 0.01, 0.5)]),
    "cartucho": (-18, [("108793", 0.06, 0.45), ("500293", 1.0, 1.25)]),
    "tambor": (-19, [("795318", 0.6, 0.95), ("795318", 1.48, 1.85)]),
    "janela_quebra": (-12, [("613879", 0.2, 2.25), ("648134", 0.03, 2.6)]),
    "batida_corpo": (-10, [("504626", 0.42, 1.3), ("346694", 0.56, 1.2)]),
    "corpo_cai": (-15, [("395331", 0.13, 0.8), ("504617", 0.44, 1.1)]),
    "capsulas": (-22, [("693125", 0.02, 1.1)]),
    "socorro_mulher": (-15, [("391361", 0.3, 1.75), ("391361", 2.8, 4.7), ("391361", 5.35, 6.75)]),
    "socorro_homem": (-17, [("128227", 1.1, 1.85), ("128227", 8.7, 9.4), ("256603", 3.55, 4.5)]),
    "dor_homem": (-16, [("256603", 0.24, 1.05), ("256603", 3.6, 4.35), ("256603", 6.95, 7.7), ("128227", 2.13, 2.6)]),
    "dor_mulher": (-17, [("241573", 0.12, 0.8), ("241573", 0.12, 0.8, 0.93), ("241573", 0.12, 0.45, 1.06)]),
    "morte_homem": (-14, [("795690", 0.1, 0.9), ("178313", 0.95, 3.0)]),
    "morte_mulher": (-15, [("241573", 0.12, 1.0, 0.88)]),
    "gemido": (-17, [("58626", 3.0, 5.75), ("58626", 6.55, 8.3), ("426628", 0.2, 3.7), ("426628", 0.2, 3.7, 0.84), ("323819", 0.0, 3.3, 0.9)]),
    "zumbi_ataque": (-13, [("393749", 0.46, 1.2), ("393749", 2.0, 2.65), ("393749", 5.5, 6.2), ("393749", 7.35, 8.1)]),
    "zumbi_morre": (-16, [("393749", 3.7, 4.65, 0.8), ("426637", 2.75, 3.4, 0.85)]),
    "grito": (-10, [("179345", 0.1, 2.6)]),
    "passo_concreto": (-16, [("521590", t, t + 0.4) for t in (0.08, 0.66, 1.24, 1.78, 2.37, 2.98)]),
    "passo_azulejo": (-16, [("50725", t, t + 0.36) for t in (2.51, 4.03, 5.58, 6.86, 7.82, 9.13)]),
    "passo_madeira": (-16, [("543685", t, t + 0.5) for t in (0.98, 1.86, 6.82, 7.82, 8.86)]),
    "passo_mato": (-18, [("521587", t, t + 0.5) for t in (0.08, 0.78, 1.47, 2.26, 3.04, 3.78)]),
    "passo_lama": (-18, [("353799", t, t + 0.5) for t in (0.3, 1.3, 2.26, 3.18, 4.16, 5.12)]),
    "passo_agua": (-17, [("861369", t, t + 0.52) for t in (0.7, 1.23, 1.8, 2.36, 2.9)]),
    "vidro": (-19, [("511784", 2.9, 3.3), ("511784", 3.95, 4.4), ("511784", 4.7, 5.05)]),
    "martelo": (-13, [("540139", t, t + 0.42) for t in (0.96, 1.56, 2.12, 2.68)]),
    "gerador_partida": (-13, [("431478", 1.6, 4.4)]),
    "portao": (-15, [("545024", 1.1, 4.4)]),
}
# Tocam sem parar: o fim é misturado com o começo, para não se ouvir a emenda.
CONTINUOS = {
    "motor_carro": (-15, "386792", 0.2, 7.9),
    "radio_carro": (-19, "110980", 0.2, 9.9),
    "gerador": (-14, "876887", 2.0, 9.5),
    "ofegante": (-20, "321669", 5.02, 9.95),
}
# Fechar: a batida fica sempre no mesmo instante, para casar com o movimento na tela.
# nome: (volume, instante da batida no arquivo pronto, [(gravação, instante da batida nela, fim)])
# Os instantes estão em interacao/porta.gd (ANTES_DA_BATIDA) e interacao/recipiente.gd (FECHA).
BATIDAS = {
    "porta_fecha": (-13, .12, [("457042", 1.53, 2.15), ("184307", 0.96, 1.6), ("455541", 0.47, 1.0), ("402465", 3.07, 3.6)]),
    "gaveta_madeira_fecha": (-17, .5, [("364106", 3.94, 4.15), ("364105", 3.22, 3.6), ("552153", 3.01, 3.5)]),
    "gaveta_metal_fecha": (-17, .5, [("643502", 1.86, 2.17), ("581404", 3.75, 4.4), ("185842", 2.95, 3.4)]),
    "armario_metal_fecha": (-17, .3, [("442370", 5.57, 6.05), ("646890", 0.53, 0.99)]),
    "armario_madeira_fecha": (-17, .3, [("402143", 2.96, 3.6), ("402142", 2.6, 3.1), ("509112", 1.15, 1.55)]),
    "geladeira_fecha": (-17, .3, [("643537", 1.3, 1.75), ("209533", 3.77, 4.5)]),
    "tampa_metal_fecha": (-17, .3, [("467205", 1.68, 2.25)]),
}


def ler(nome, ini, fim, vel=1.0):
    cru = subprocess.run(["ffmpeg", "-v", "error", "-i", str(ORIGEM / f"{nome}.ogg"), "-ac", "1", "-ar", str(round(T / vel)),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(cru, "<f4").astype(float)[int(max(ini, 0) * T / vel):int(fim * T / vel)]


def salvar(nome, x, alvo):
    # Tira o ronco abaixo de 55 Hz, que no alto-falante do celular só rouba volume.
    e = np.fft.rfft(x, len(x) * 2); f = np.fft.rfftfreq(len(x) * 2, 1 / T)
    x = np.fft.irfft(e / (1 + (55 / np.maximum(f, 1)) ** 4))[:len(x)]
    a, b = int(.004 * T), min(int(.09 * T), len(x) // 3)
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 1.5
    n = int(.08 * T); forte = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "valid").max())
    x *= 10 ** (alvo / 20) / forte
    pico = np.abs(x).max()
    if pico > .9:  # arredonda só as pontas, sem baixar o resto
        x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .32 * np.tanh((np.abs(x) - .6) / .32)), x)
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(T)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{nome:26s} {len(x) / T:.2f}s  pico {np.abs(x).max():.2f} (antes {pico:.2f})")


def continuo(nome, x, alvo):
    x = np.clip(x * 10 ** (alvo / 20) / np.sqrt((x ** 2).mean()), -.95, .95)
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(T)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{nome:26s} {len(x) / T:.2f}s  sem emenda")


def quer(nome):
    return not SO or nome.startswith(SO)


def numerar(nome, lista):
    return [(nome + (str(i + 1) if len(lista) > 1 else ""), c) for i, c in enumerate(lista)]


for nome, (alvo, lista) in SONS.items():
    if not quer(nome):
        continue
    for final, corte in numerar(nome, lista):
        salvar(final, ler(*corte), alvo)
for nome, (alvo, pousa, lista) in BATIDAS.items():
    if not quer(nome):
        continue
    for final, (quem, batida, fim) in numerar(nome, lista):
        # O ponto mais forte perto do instante anotado é a batida.
        perto = ler(quem, batida - .06, batida + .06)
        batida = max(batida - .06, 0) + np.abs(perto).argmax() / T
        x = ler(quem, batida - pousa, fim)
        falta = int(max(pousa - batida, 0) * T)
        salvar(final, np.concatenate([np.zeros(falta), x]), alvo)

# Sons da cidade. Ambientes repetem sem emenda: o fim se mistura com o começo.
# nome: (volume, gravação, começo, fim, segundos de mistura)
AMBIENTES = {"vento": (-24, "536776", 0, 7.9, 1.6), "grilos": (-26, "646057", 0.2, 9.2, 1.0),
             "mar": (-22, "829627", 6.0, 22.0, 2.0)}
CIDADE = {"aviao": (-13, "507446", 0, 9.1), "tiroteio": (-15, "842326", 0, 7.6), "corvo": (-20, "708181", 0, 3.2), "coruja": (-20, "558214", 0, 5.0)}
for nome, (alvo, *corte) in CIDADE.items():
    if not quer(nome):
        continue
    salvar(nome, ler(*corte), alvo)
for nome, (alvo, quem, ini, fim, mistura) in AMBIENTES.items():
    if not quer(nome):
        continue
    x = ler(quem, ini, fim); n = int(mistura * T); p = np.linspace(0, 1, n)
    x = np.concatenate([x[-n:] * np.sqrt(1 - p) + x[:n] * np.sqrt(p), x[n:-n]])
    x *= 10 ** (alvo / 20) / np.sqrt((x ** 2).mean())
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(T)
        w.writeframes((np.clip(x, -.95, .95) * 32767).astype("<i2").tobytes())
for nome, (alvo, quem, ini, fim) in CONTINUOS.items():
    if not quer(nome):
        continue
    x = ler(quem, ini, fim); n = int(.35 * T); s = np.linspace(0, 1, n)
    x[:n] = x[:n] * np.sqrt(s) + x[-n:] * np.sqrt(1 - s)
    continuo(nome, x[:-n], alvo)


# Trilha: três camadas do mesmo tamanho, que tocam juntas e só mudam de volume (nucleo/trilha.gd).
def sem_emenda(x, mistura):
    n = int(mistura * T); p = np.linspace(0, 1, n)
    return np.concatenate([x[-n:] * np.sqrt(1 - p) + x[:n] * np.sqrt(p), x[n:-n]])


def tambor(faixa, som, quando, forca):
    i = int(quando * T) % len(faixa); fim = min(len(som), len(faixa) - i)
    faixa[i:i + fim] += som[:fim] * forca
    faixa[:len(som) - fim] += som[fim:] * forca


def trilha():
    batida = 60 / 92; dura = 48 * batida  # 12 compassos de 4
    n = int(dura * T)
    calma = sem_emenda(ler("397091", 4, 4 + dura + 5), 5)[:n]
    tensao = sem_emenda(ler("368146", 24, 24 + dura + 4), 4)[:n]
    caca = sem_emenda(ler("371194", 3, 3 + dura + 4), 4)[:n]
    seco = ler("486140", 0.0, 0.42); seco *= np.exp(-np.arange(len(seco)) / T * 7)
    fundo = ler("255111", 0.0, 2.4) * np.linspace(1, 0, int(2.4 * T))
    seco /= np.abs(seco).max(); fundo /= np.abs(fundo).max()
    bate = np.zeros(n)
    for compasso in range(12):
        c = compasso * 4 * batida
        tambor(bate, fundo, c, 0.9)
        for tempo, forca in [(0, 1), (0.75, .45), (1.5, .7), (2, .85), (2.75, .5), (3, .6), (3.5, .75)] + ([(3.25, .5), (3.75, .6)] if compasso % 4 == 3 else []):
            tambor(bate, seco, c + tempo * batida, forca * .8)
    # Um pulso surdo a cada dois tempos dá pressa à tensão, sem virar perseguição.
    pulso = np.zeros(n)
    for vez in range(24):
        tambor(pulso, fundo[:int(.6 * T)] * np.linspace(1, 0, int(.6 * T)), vez * 2 * batida, .8 if vez % 2 == 0 else .45)
    rms = lambda x: np.sqrt((x ** 2).mean()) + 1e-9
    camadas = {"calma": calma / rms(calma) * .07, "tensao": tensao / rms(tensao) * .07 + pulso * .22,
               "caca": caca / rms(caca) * .075 + bate * .34}
    for nome, x in camadas.items():
        x = np.tanh(x * 1.1) * .9
        destino = SAIDA / "musica" / f"{nome}.ogg"
        destino.parent.mkdir(exist_ok=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(T), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                        "-q:a", "3", "-map_metadata", "-1", str(destino)], input=x.astype("<f4").tobytes(), check=True)
        print(f"musica/{nome:10s} {len(x) / T:.2f}s  média {20 * np.log10(rms(x)):.1f} dB  pico {np.abs(x).max():.2f}")


if quer("musica"):
    trilha()
