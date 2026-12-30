"""Modela a bateria e o pneu avulso (itens/modelos/itens_carro.glb), com as ferramentas de modelar_jipe.py.

Uso: python modelar_itens_carro.py PASTA_DE_SAIDA [lado] [amostras]   (precisa do pacote bpy)
"""
import bpy

import modelar_jipe as j
from modelar_jipe import BORRACHA, CROMO, GRUPO, MARCADOR, PECAS, PRETO, SOMBRA, VERMELHO, caixa, cilindro, dois, torno, tubo


def bateria():
    GRUPO["nome"] = "bateria_carro"
    caixa("caixa", (0, 0, 0.080), (0.250, 0.170, 0.160), PRETO, 0.010, partes=3)
    caixa("tampa", (0, 0, 0.172), (0.258, 0.178, 0.030), PRETO, 0.007, partes=3)
    caixa("rotulo", (0, 0.0862, 0.080), (0.190, 0.002, 0.095), VERMELHO, 0.0)
    caixa("faixa", (0, 0.0876, 0.095), (0.150, 0.002, 0.020), MARCADOR, 0.0)
    caixa("rotulo_tras", (0, -0.0862, 0.080), (0.190, 0.002, 0.095), VERMELHO, 0.0)
    for k in range(6):
        torno("bujao", [(0.0, 0.013), (0.006, 0.013), (0.008, 0.010), (0.008, 0.001)], (-0.090 + k * 0.036, 0.020, 0.187), (0, 0, 1), SOMBRA, 14, False)
    for x, cor in ((-0.092, VERMELHO), (0.092, SOMBRA)):
        torno("colar", [(0.0, 0.021), (0.004, 0.019), (0.004, 0.009)], (x, -0.050, 0.187), (0, 0, 1), cor, 18, False)
        cilindro("polo", (x, -0.050, 0.186), (x, -0.050, 0.208), 0.0095, CROMO, 16, 0.002)
    tubo("alca", [(-0.100, -0.012, 0.185), (-0.080, -0.012, 0.230), (0.080, -0.012, 0.230), (0.100, -0.012, 0.185)], 0.0065, SOMBRA, 8, 0.02)


def pneu():
    GRUPO["nome"] = "pneu"
    # Deitado: o furo olha para cima.
    torno("carcaca", [(0.030, 0.205), (0.012, 0.225), (0.004, 0.270), (0.018, 0.312), (0.050, 0.330), (0.150, 0.330), (0.182, 0.312), (0.196, 0.270),
                      (0.188, 0.225), (0.170, 0.205), (0.150, 0.212), (0.140, 0.290), (0.060, 0.290), (0.050, 0.212)], (0, 0, 0), (0, 0, 1), BORRACHA, 48, True)
    import math
    for k in range(40):
        a = math.tau * k / 40
        for z, s in ((0.068, 0.22), (0.132, -0.22)):
            g = j.gira("Z", math.degrees(a)) @ j.gira("X", s * 60)
            caixa("gomo", (math.cos(a) * 0.331, math.sin(a) * 0.331, z), (0.014, 0.034, 0.052), BORRACHA, 0.003, g)


j.SAIDA.mkdir(parents=True, exist_ok=True)
bateria()
pneu()
prontos = {n: j.juntar(n) for n in PECAS}
j.desdobrar(list(prontos.values()), 0.003)
prontos["pneu"].location.x = 3.0
bpy.context.view_layer.update()
j.assar(list(prontos.values()), "itens_carro", j.LADO)
prontos["pneu"].location.x = 0.0
bpy.context.view_layer.update()
j.exportar(list(prontos.values()), "itens_carro")
