"""Monta mundo/hospital/hospital.tscn a partir da planta abaixo.

ATENÇÃO: rodar de novo apaga qualquer mudança feita à mão no editor.
Uso: python3 ferramentas/gerar_hospital.py

Planta (metros; x para leste, z para sul). O corredor vai de z=0 a z=3.
  norte: quarto | quarto 2 | enfermaria | farmácia | cozinha
  sul:   necrotério | garagem | recepção -> saída
"""
from math import pi
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
H, E = 2.8, 0.2  # pé-direito e espessura das paredes
ext, subs, nos, usados = {}, [], [], {}


def f(v): return f"{round(v, 4):g}"
def v3(*v): return f"Vector3({', '.join(map(f, v))})"


def recurso(caminho, tipo):
    if caminho not in ext:
        ext[caminho] = (f"r{len(ext) + 1}", tipo)
    return f'ExtResource("{ext[caminho][0]}")'


def script(c): return recurso(f"res://{c}.gd", "Script")
def mat(m): return recurso(f"res://mundo/materiais/{m}.tres", "Material")
def item(i): return recurso(f"res://itens/dados/{i}.tres", "Resource")


def sub(tipo, *linhas):
    subs.append(f'[sub_resource type="{tipo}" id="s{len(subs) + 1}"]\n' + "\n".join(linhas))
    return f'SubResource("s{len(subs)}")'


def no(nome, tipo, pai, *linhas, unico=False):
    chave = (pai, nome)
    usados[chave] = usados.get(chave, 0) + 1
    if usados[chave] > 1:
        nome += str(usados[chave])
    linhas = (["unique_name_in_owner = true"] if unico else []) + [l for l in linhas if l]
    nos.append(f'[node name="{nome}" type="{tipo}" parent="{pai}"]\n' + "\n".join(linhas))
    return nome if pai == "." else f"{pai}/{nome}"


def lugar(pos, giro=0): return f"position = {v3(*pos)}" + (f"\nrotation = {v3(0, giro, 0)}" if giro else "")


def bloco(c, nome, pos, tam, m):
    no(nome, "StaticBody3D", c, lugar(pos), "collision_mask = 0", f"script = {script('mundo/construcao/bloco')}",
       f"tamanho = {v3(*tam)}", f"material = {mat(m)}")


def comodo(nome): return no(nome, "Node3D", ".", f"script = {script('mundo/construcao/comodo')}")


def pilha(i, q=1, idade=0):
    return sub("Resource", f"script = {script('itens/item_quantidade')}", f"item = {item(i)}", f"quantidade = {q}",
               f"idade_horas = {f(idade)}")


def recip(c, nome, tipo, pos, giro, tam, m, itens):
    lista = ", ".join(pilha(*i) if isinstance(i, tuple) else pilha(i) for i in itens)
    no(nome, "Node3D", c, lugar(pos, giro), f"script = {script('interacao/recipiente')}", f"tipo = {tipo}",
       f"tamanho = {v3(*tam)}", f"material = {mat(m)}", f'nome = &"RECIPIENTE_{nome.upper()}"',
       f"conteudo = Array[{script('itens/item_quantidade')}]([{lista}])")


def solto(c, i, pos, giro=0, q=1, idade=0):
    no(f"Item_{i}", "Node3D", c, lugar(pos, giro), f"script = {script('interacao/item_no_chao')}", f"entrada = {pilha(i, q, idade)}")


DOC = {}
def doc(c, ident, tipo, pos, giro=0):
    dados = sub("Resource", f"script = {script('historia/dados_documento')}", f'id = &"{ident}"', f"tipo = {tipo}")
    no(f"Doc_{ident}", "Node3D", c, lugar(pos, giro), f"script = {script('interacao/documento')}", f"dados = {dados}")


def porta(c, x, z, chave="", m="tinta_porta"):
    no("Porta", "Node3D", c, lugar((x - 0.54, 0, z)), f"script = {script('interacao/porta')}", f"material = {mat(m)}",
       f'chave = &"{chave}"' if chave else "")


def lampada(c, x, z, tipo=0, circuito="", energia=.95, alcance=5.5, y=2.74):
    no("Lampada", "Node3D", c, lugar((x, y, z)), f"script = {script('mundo/construcao/lampada')}", f"tipo = {tipo}",
       f"energia = {energia}", f"alcance = {alcance}", f'circuito = &"{circuito}"' if circuito else "")


def interruptor(c, x, z, circuito):
    no("Interruptor", "Node3D", c, lugar((x, 1.2, z)), f"script = {script('interacao/interruptor')}", f'circuito = &"{circuito}"')


def parede_x(c, nome, z, x0, x1, vaos=(), m="parede_reboco", vao=1.1):
    """Parede ao longo de x, com vãos de porta centrados nas posições dadas."""
    ini = x0
    for d in [*sorted(vaos), None]:
        fim = x1 if d is None else d - vao / 2
        if fim - ini > 0.01:
            bloco(c, nome, ((ini + fim) / 2, 0, z), (fim - ini, H, E), m)
        if d is not None:
            bloco(c, nome + "Verga", (d, 2.15, z), (vao, H - 2.15, E), m)
            ini = d + vao / 2


def parede_z(c, nome, x, z0, z1, m="parede_reboco"):
    bloco(c, nome, (x, 0, (z0 + z1) / 2), (E, H, z1 - z0), m)


def piso_teto(c, x0, x1, z0, z1, piso="piso_hospital", teto="concreto"):
    cx, cz, lx, lz = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    bloco(c, "Piso", (cx, -0.1, cz), (lx, 0.1, lz), piso)
    bloco(c, "Teto", (cx, H, cz), (lx, 0.2, lz), teto)


def cama(c, x, z, dormir=True, cabeca=-1):
    """Cama ao longo de x, com a cabeceira do lado indicado."""
    bloco(c, "CamaBase", (x, 0.35, z), (2.0, 0.12, 0.95), "metal")
    bloco(c, "Colchao", (x, 0.47, z), (1.95, 0.14, 0.9), "lencol")
    bloco(c, "Travesseiro", (x + cabeca * 0.72, 0.61, z), (0.36, 0.09, 0.6), "plastico")
    for lado, alto in ((cabeca, 1.0), (-cabeca, 0.65)):
        bloco(c, "CamaPe", (x + lado * 0.97, 0, z), (0.05, alto, 0.95), "metal")
    if dormir:
        no("Cama", "Node3D", c, lugar((x, 0.65, z)), f"script = {script('interacao/cama')}")


def pia(c, x, z, giro):
    bloco(c, "Pia", (x, 0.0, z), (0.6, 0.85, 0.45), "plastico")
    bloco(c, "Torneira", (x, 0.85, z), (0.05, 0.22, 0.05), "metal")
    no("PiaUso", "Node3D", c, lugar((x, 0.95, z), giro), f"script = {script('interacao/pia')}")


def mesa(c, x, z, tam=(1.4, 0.76, 0.7), m="madeira"):
    bloco(c, "MesaTampo", (x, tam[1] - 0.05, z), (tam[0], 0.05, tam[2]), m)
    for dx in (-1, 1):
        bloco(c, "MesaPe", (x + dx * (tam[0] / 2 - 0.05), 0, z), (0.06, tam[1] - 0.05, tam[2] - 0.08), "metal_escuro")


def vidro(c, x, z, tam):
    no("VidroQuebrado", "Area3D", c, lugar((x, 0, z)), f"script = {script('sobrevivencia/vidro_quebrado')}",
       f"tamanho = Vector2({f(tam[0])}, {f(tam[1])})")


def placa(c, chave, pos, giro=0, tam=0.005):
    no("Placa", "Label3D", c, lugar(pos, giro), f"pixel_size = {tam}", f'text = "{chave}"', "font_size = 40",
       "outline_size = 6", "shaded = true", "modulate = Color(0.85, 0.88, 0.85, 1)")


# ---------------------------------------------------------------- estrutura
c = comodo("Corredor")
for x0, x1 in ((0, 15), (15, 30), (30, 44)):
    piso_teto(c, x0, x1, 0, 3)
parede_z(c, "FimOeste", -0.1, -0.1, 3.1)
parede_z(c, "FimLeste", 44.1, -0.1, 3.1)
parede_x(c, "Norte", 0, 0, 44, [4.5, 7.5, 18, 27.5, 34])
parede_x(c, "Sul", 3, 0, 32, [5, 20])
parede_x(c, "Sul", 3, 32, 44, [36], vao=3.0)
for x, chave in ((4.5, ""), (7.5, ""), (18, ""), (27.5, "chave_farmacia"), (34, "")):
    porta(c, x, 0, chave)
porta(c, 5, 3, m="metal")
porta(c, 20, 3, "chave_garagem", "porta_vermelha")
for x in (3, 12, 21, 30.5, 40):
    lampada(c, x, 1.5, energia=0.9)
for x, z in ((9.5, .25), (16, 2.75), (26, .25), (38.5, .25)):
    lampada(c, x, z, 1, energia=0.55, alcance=5, y=2.35)
lampada(c, 6.5, 1.5, 2, energia=0.8)
for x, n in ((7.5, "QUARTO2"), (18, "ENFERMARIA"), (27.5, "FARMACIA"), (34, "COZINHA")):
    placa(c, "PLACA_" + n, (x, 2.36, 0.11))
for x, n in ((5, "NECROTERIO"), (20, "GARAGEM"), (36, "RECEPCAO")):
    placa(c, "PLACA_" + n, (x, 2.36, 2.89), pi)
# Barricada: só passa quem se agacha.
bloco(c, "Barricada", (23.4, 0, 0.55), (0.9, 2.1, 0.9), "metal_escuro")
bloco(c, "Barricada", (23.4, 0, 2.6), (0.9, 1.9, 0.6), "tinta_porta")
bloco(c, "BarricadaTampo", (23.4, 1.3, 1.65), (0.8, 0.14, 1.35), "madeira")
bloco(c, "BarricadaTopo", (23.4, 1.44, 1.65), (0.6, 0.75, 1.3), "metal")
bloco(c, "BarricadaTopo", (23.4, 2.19, 1.5), (0.5, 0.6, 2.8), "lencol")
placa(c, "PLACA_ABAIXE", (22.93, 1.75, 1.65), -pi / 2)
bloco(c, "Maca", (10.4, 0.55, 2.4), (1.9, 0.12, 0.65), "lencol")
bloco(c, "MacaPe", (10.4, 0, 2.4), (1.5, 0.55, 0.4), "metal_escuro")
bloco(c, "Mancha", (13.2, 0.001, 1.9), (1.6, 0.006, 0.9), "sangue_seco")
vidro(c, 14.2, 1.1, (1.8, 1.9))
bloco(c, "Cadeira", (31, 0, 2.6), (0.5, 0.45, 0.5), "plastico")
bloco(c, "Cadeira", (31.7, 0, 2.6), (0.5, 0.45, 0.5), "plastico")
doc(c, "corredor", 0, (10.0, 0.672, 2.4), 0.3)
solto(c, "barra_cereal", (31.0, 0.452, 2.6), 0.4)

# --------------------------------------------------------------- quarto
c = comodo("Quarto")
piso_teto(c, 0, 6, -7, 0)
parede_z(c, "Oeste", -0.1, -7.1, -0.1)
parede_z(c, "Leste", 6, -7, -0.1)
parede_x(c, "Fundo", -7.1, 0, 12)
cama(c, 1.25, -5.4, cabeca=-1)
bloco(c, "Suporte", (1.75, 0, -6.6), (0.4, 1.15, 0.4), "metal")
no("Monitor", "Node3D", c, lugar((1.75, 1.32, -6.5), -pi / 4), f"script = {script('mundo/hospital/monitor_cardiaco')}")
bloco(c, "SoroHaste", (0.5, 0, -6.4), (0.04, 1.9, 0.04), "metal")
bloco(c, "SoroBolsa", (0.5, 1.6, -6.36), (0.14, 0.24, 0.05), "plastico")
recip(c, "Criado", 1, (0.4, 0, -4.3), pi / 2, (0.5, 0.6, 0.45), "madeira", [("agua_limpa", 1)])
recip(c, "Armario", 0, (3.4, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", ["casaco", ("maca", 1, 90)])
mesa(c, 5.4, -4.2, (0.9, 0.76, 1.4))
doc(c, "ficha_rasgada", 1, (5.35, 0.762, -4.4), 1.3)
bloco(c, "Janela", (4.9, 1.0, -6.98), (1.3, 1.1, 0.05), "madeira")
pia(c, 0.35, -1.0, 0)
lampada(c, 3, -3.6, 2, energia=0.9, alcance=6)
interruptor(c, 3.7, -0.12, "quarto")

# --------------------------------------------------------------- quarto 2
c = comodo("Quarto2")
piso_teto(c, 6, 12, -7, 0)
parede_z(c, "Leste", 12, -7, -0.1)
cama(c, 10.8, -5.4, cabeca=1)
cama(c, 10.8, -2.4, dormir=False, cabeca=1)
bloco(c, "Lencol", (10.7, 0.61, -2.4), (1.6, 0.22, 0.6), "lencol")
bloco(c, "Mancha", (10.2, 0.83, -2.4), (0.5, 0.005, 0.4), "sangue_seco")
recip(c, "Criado", 1, (11.7, 0, -3.9), -pi / 2, (0.5, 0.6, 0.45), "madeira", ["analgesico"])
recip(c, "Mala", 2, (7.0, 0, -6.3), 0, (0.8, 0.35, 0.5), "lataria", [("barra_cereal", 2), "cafe"])
doc(c, "acompanhante", 0, (8.6, 0.002, -4.4), 0.7)
lampada(c, 9, -3.6)
lampada(c, 6.2, -5, 1, energia=0.4, alcance=4.5, y=2.3)

# --------------------------------------------------------------- enfermaria
c = comodo("Enfermaria")
piso_teto(c, 12, 24, -7, 0)
parede_x(c, "Fundo", -7.1, 12, 24)
parede_z(c, "Leste", 24, -7, -0.1)
for x in (13.3, 22.7):
    for z in (-5.9, -3.9, -1.9):
        cama(c, x, z, dormir=False, cabeca=-1 if x < 18 else 1)
bloco(c, "Balcao", (18, 0, -4.4), (3.0, 1.0, 0.6), "plastico")
recip(c, "Gaveteiro", 1, (17.1, 0, -5.3), 0, (0.6, 0.8, 0.5), "metal", ["chave_farmacia", ("bandagem", 1)])
recip(c, "Gaveteiro", 1, (18.9, 0, -5.3), 0, (0.6, 0.8, 0.5), "metal", ["tala"])
recip(c, "Armario", 0, (16.4, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("bandagem", 3), "analgesico"])
recip(c, "Armario", 0, (19.6, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", ["mochila_pequena"])
doc(c, "plantao", 1, (18.4, 1.002, -4.4), -0.2)
doc(c, "gravacao_enfermeira", 2, (17.4, 1.002, -4.35), 0.3)
pia(c, 21, -6.75, 0)
lampada(c, 15, -3.6, circuito="enfermaria")
lampada(c, 21, -3.6, circuito="enfermaria")
lampada(c, 18, -6.85, 1, energia=0.6, alcance=6, y=2.35)
interruptor(c, 17.1, -0.12, "enfermaria")

# --------------------------------------------------------------- farmácia
c = comodo("Farmacia")
piso_teto(c, 24, 31, -7, 0)
parede_x(c, "Fundo", -7.1, 24, 31)
parede_z(c, "Leste", 31, -7, -0.1)
for z in (-2.4, -4.6):
    bloco(c, "Prateleira", (27.2, 0, z), (3.6, 1.7, 0.4), "metal")
    for i in range(7):
        bloco(c, "Caixas", (25.7 + i * 0.5, 1.7, z), (0.3, 0.12 + (i * 7 % 5) * 0.04, 0.25), ("plastico", "lencol", "lataria")[i % 3])
recip(c, "Armario", 0, (25.2, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("antibiotico", 2), "bandagem"])
recip(c, "Armario", 0, (27.5, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("analgesico", 2), "kit_medico"])
recip(c, "Cofre", 0, (30.6, 0, -5.8), -pi / 2, (0.6, 0.8, 0.5), "metal_escuro", ["soro_raro"])
mesa(c, 30.3, -2.6, (0.8, 0.8, 1.6))
doc(c, "farmaceutico", 0, (30.3, 0.802, -2.6), 1.4)
vidro(c, 25.0, -1.2, (1.3, 1.3))
lampada(c, 27.5, -3.5)
lampada(c, 27.5, -6.85, 1, energia=0.55, alcance=6, y=2.35)

# --------------------------------------------------------------- cozinha
c = comodo("Cozinha")
piso_teto(c, 31, 42, -7, 0, "azulejo")
parede_x(c, "Fundo", -7.1, 31, 42, m="azulejo")
parede_z(c, "Leste", 42, -7, -0.1, "azulejo")
bloco(c, "BalcaoCentral", (36.5, 0, -3.6), (4.5, 0.9, 1.0), "metal")
bloco(c, "Fogao", (33.0, 0, -6.6), (1.4, 0.9, 0.8), "metal_escuro")
bloco(c, "Coifa", (33.0, 1.9, -6.6), (1.4, 0.4, 0.8), "metal")
pia(c, 35.2, -6.75, 0)
recip(c, "Geladeira", 0, (37.2, 0, -6.6), 0, (1.0, 1.95, 0.75), "plastico", [("sanduiche", 1, 60), ("maca", 2, 100), ("agua_limpa", 2)])
recip(c, "Despensa", 0, (39.0, 0, -6.72), 0, (1.2, 1.9, 0.5), "madeira", [("lata_feijao", 3), ("barra_cereal", 2)])
recip(c, "Gaveteiro", 1, (41.6, 0, -4.5), -pi / 2, (0.9, 0.85, 0.55), "metal", ["garrafa_vazia", "cafe"])
solto(c, "faca_cozinha", (36.1, 0.902, -3.5), 0.5)
solto(c, "lata_feijao", (37.6, 0.902, -3.7))
doc(c, "cozinheira", 0, (35.2, 0.902, -3.4), 0.2)
bloco(c, "MesaVirada", (40, 0, -1.6), (1.6, 0.8, 0.08), "madeira")
lampada(c, 34, -3.6, circuito="cozinha")
lampada(c, 39, -3.6, circuito="cozinha")
lampada(c, 41.85, -2.5, 1, energia=0.6, alcance=6.5, y=2.35)
interruptor(c, 34.9, -0.12, "cozinha")

# --------------------------------------------------------------- necrotério
c = comodo("Necroterio")
piso_teto(c, 0, 10, 3, 11, "azulejo")
parede_z(c, "Oeste", -0.1, 3.1, 11.1, "azulejo")
parede_z(c, "Leste", 10, 3.1, 11, "azulejo")
parede_x(c, "Fundo", 11.1, 0, 10, m="azulejo")
cheias = {(1, 0): ["chave_garagem"], (3, 0): ["cafe"], (0, 1): [("bandagem", 1)]}
for i in range(6):
    for j in range(2):
        x, y = 1.6 + i * 1.02, 0.15 + j * 0.8
        if (i, j) in cheias:
            recip(c, "GavetaFria", 1, (x, y, 10.45), pi, (0.95, 0.7, 1.1), "metal", cheias[(i, j)])
        else:
            bloco(c, "Gaveta", (x, y, 10.45), (0.95, 0.7, 1.1), "metal")
            bloco(c, "GavetaPuxador", (x, y + 0.5, 9.88), (0.2, 0.03, 0.03), "metal_escuro")
bloco(c, "GavetasTopo", (4.15, 1.72, 10.45), (6.2, 0.3, 1.1), "metal_escuro")
for x in (3, 7):
    bloco(c, "MesaInox", (x, 0.78, 6.4), (2.0, 0.07, 0.8), "metal")
    bloco(c, "MesaPe", (x, 0, 6.4), (0.4, 0.78, 0.4), "metal_escuro")
bloco(c, "Corpo", (7, 0.85, 6.4), (1.7, 0.26, 0.5), "lencol")
bloco(c, "Mancha", (6.4, 0.001, 5.4), (1.2, 0.006, 1.0), "sangue_seco")
recip(c, "Bancada", 1, (9.6, 0, 8.2), -pi / 2, (1.4, 0.9, 0.6), "metal", [("bandagem", 1), "garrafa_vazia"])
doc(c, "legista", 2, (9.6, 0.902, 8.0), 0.4)
doc(c, "legista_nota", 1, (3.4, 0.852, 6.4), 0.4)
lampada(c, 3, 7, circuito="necroterio")
lampada(c, 7, 7, circuito="necroterio")
lampada(c, 9.85, 6.5, 1, energia=0.5, alcance=7, y=2.35)
interruptor(c, 5.9, 3.12, "necroterio")
frio = sub("BoxShape3D", f"size = {v3(9.6, 2.6, 7.6)}")
z = no("Frio", "Area3D", c, lugar((5, 1.3, 7.1)), f"script = {script('sobrevivencia/zona_temperatura')}", "graus = 3.0")
no("Forma", "CollisionShape3D", z, f"shape = {frio}")

# --------------------------------------------------------------- garagem
c = comodo("Garagem")
piso_teto(c, 12, 28, 3, 13, "concreto")
parede_z(c, "Oeste", 12, 3.1, 13, "concreto")
parede_z(c, "Leste", 28, 3.1, 13, "concreto")
parede_x(c, "Fundo", 13.1, 12, 28, m="concreto")
bloco(c, "PortaoEmperrado", (24, 0, 12.96), (3.6, 2.4, 0.08), "metal_escuro")
# Ambulância depenada, só cenário.
for px, pz in ((13.9, 8.2), (15.9, 8.2), (13.9, 11.4), (15.9, 11.4)):
    bloco(c, "Roda", (px, 0, pz), (0.24, 0.66, 0.66), "borracha")
bloco(c, "Ambulancia", (14.9, 0.4, 10.2), (1.95, 1.8, 4.0), "plastico")
bloco(c, "AmbulanciaCapo", (14.9, 0.4, 7.7), (1.95, 0.75, 1.2), "plastico")
bloco(c, "AmbulanciaFaixa", (14.9, 1.1, 10.2), (1.97, 0.22, 4.02), "lataria")
recip(c, "CaixaFerramentas", 2, (22.6, 0, 12.3), pi, (1.0, 0.7, 0.6), "lataria", ["tala", "garrafa_vazia"])
mesa(c, 19.4, 12.4, (2.2, 0.85, 0.8))
solto(c, "cano", (19.4, 0.852, 12.35), 0.15)
solto(c, "galao_gasolina", (17.4, 0, 12.2), 0.3)
solto(c, "mochila_media", (12.7, 0, 5.0), 0.2)
doc(c, "mecanico", 0, (20.0, 0.852, 12.4), -0.3)
bloco(c, "GeradorBase", (26.6, 0, 6.5), (1.3, 0.25, 2.2), "metal_escuro")
bloco(c, "GeradorMotor", (26.6, 0.25, 6.3), (1.0, 0.95, 1.5), "lataria")
bloco(c, "GeradorPainel", (26.6, 0.25, 7.3), (0.9, 1.2, 0.35), "metal")
bloco(c, "GeradorCano", (26.9, 1.2, 5.8), (0.14, 1.6, 0.14), "metal_escuro")
no("Gerador", "Node3D", c, lugar((26.05, 1.0, 6.8)), f"script = {script('interacao/gerador')}", unico=True)
lampada(c, 16.5, 7.5, energia=1.1, alcance=7)
lampada(c, 24, 7.5, energia=1.1, alcance=7)
lampada(c, 27.85, 8.6, 1, energia=0.7, alcance=7, y=2.3)
lampada(c, 20, 12.9, 1, energia=0.6, alcance=6, y=2.3)
vidro(c, 17.6, 6.2, (1.6, 1.6))

# --------------------------------------------------------------- recepção
c = comodo("Recepcao")
piso_teto(c, 30, 44, 3, 13)
parede_z(c, "Oeste", 30, 3.1, 13)
parede_z(c, "Leste", 44.1, 3.1, 13)
parede_x(c, "Frente", 13.1, 30, 44, [37], vao=3.0)
bloco(c, "Balcao", (32.6, 0, 7), (0.8, 1.1, 4.2), "madeira")
for z in (6, 8, 10):
    for x in (41, 41.8, 42.6):
        bloco(c, "Cadeira", (x, 0.38, z), (0.6, 0.06, 0.5), "tinta_porta")
        bloco(c, "CadeiraEncosto", (x, 0.44, z + 0.24), (0.6, 0.45, 0.05), "tinta_porta")
    bloco(c, "CadeiraPe", (41.8, 0, z), (2.0, 0.38, 0.1), "metal_escuro")
recip(c, "Gaveteiro", 1, (31.0, 0, 8.3), pi / 2, (0.6, 0.8, 0.5), "metal", [("barra_cereal", 1), "bandagem"])
recip(c, "Maquina", 0, (43.6, 0, 4.4), -pi / 2, (1.0, 1.9, 0.75), "lataria", [("agua_limpa", 1), ("barra_cereal", 2)])
doc(c, "recepcao", 0, (32.6, 1.102, 6.4), 1.2)
bloco(c, "Mancha", (37.5, 0.001, 10.6), (2.2, 0.006, 1.2), "sangue_seco")
no("Portao", "Node3D", c, lugar((37, 0, 13.0)), f"script = {script('interacao/portao_eletrico')}", f"tamanho = {v3(3.0, 2.15, 0.08)}", f"material = {mat('metal')}")
lampada(c, 34, 8, energia=1.0, alcance=7)
lampada(c, 40, 8, energia=1.0, alcance=7)
lampada(c, 37, 12.85, 1, energia=0.6, alcance=6.5, y=2.45)

# --------------------------------------------------------------- lado de fora
c = comodo("Exterior")
bloco(c, "Chao", (37, -0.1, 24), (40, 0.1, 21.6), "asfalto")
bloco(c, "Calcada", (37, -0.1, 14.2), (14, 0.16, 2), "concreto")
for pos, tam in (((37, 0, 34.6), (40, 1.1, 0.4)), ((17.2, 0, 24), (0.4, 2.6, 21.6)), ((56.8, 0, 24), (0.4, 2.6, 21.6)),
                 ((23.6, 0, 13.4), (12.6, 3.4, 0.4)), ((50.5, 0, 13.4), (12.6, 3.4, 0.4))):
    bloco(c, "Muro", pos, tam, "concreto")
for i, (x, z, l, a, p) in enumerate([(14, 52, 13, 17, 10), (30, 60, 15, 28, 12), (45, 54, 10, 13, 9), (58, 62, 16, 22, 12), (76, 50, 12, 15, 12), (-4, 58, 14, 21, 12)]):
    bloco(c, "PredioLonge", (x, -4, z), (l, a, p), "predio_longe")
for x, z in ((29, 20), (45, 25)):
    for dx in (-0.8, 0.8):
        for dz in (-1.3, 1.3):
            bloco(c, "Roda", (x + dx, 0, z + dz), (0.2, 0.6, 0.6), "borracha")
    bloco(c, "Carro", (x, 0.35, z), (1.7, 0.6, 4.1), "lataria" if x < 40 else "metal_escuro")
    bloco(c, "CarroTeto", (x, 0.95, z + 0.2), (1.5, 0.5, 2.0), "metal_escuro")
saida = sub("BoxShape3D", f"size = {v3(8, 3, 2)}")
z = no("Saida", "Area3D", c, lugar((37, 1.5, 18)), "collision_layer = 0", "collision_mask = 2", unico=True)
no("Forma", "CollisionShape3D", z, f"shape = {saida}")

# ---------------------------------------------------------------- sistemas
no("RedeEletrica", "Node", ".", f"script = {script('mundo/construcao/rede_eletrica')}")
ambiente = recurso("res://sons/ambiente.wav", "AudioStream")
no("SomAmbiente", "AudioStreamPlayer", ".", f"stream = {ambiente}", "volume_db = -10.0", "autoplay = true", 'bus = &"Mundo"')
no("PoseDeitado", "Marker3D", ".", f"position = {v3(0.72, 0.92, -5.4)}", f"rotation = {v3(0.6, -pi / 2, 0)}")

OBJ = [("bilhete", 2, "documento_lido", ""), ("remedios", 1, "", "0"), ("comida", 1, "", "1, 2"), ("arma", 1, "", "4"),
       ("chave", 0, "chave_garagem", ""), ("gerador", 2, "gerador_ligado", ""), ("escapar", 2, "saiu_do_hospital", "")]
objs = [sub("Resource", f"script = {script('historia/dados_objetivo')}", f'id = &"{i}"', f"condicao = {k}",
            f'alvo = &"{a}"' if a else "", f"categorias = Array[int]([{cat}])" if cat else "") for i, k, a, cat in OBJ]

jog = recurso("res://jogador/jogador.tscn", "PackedScene")
inter = recurso("res://interface/interface_jogo.tscn", "PackedScene")
fim = f'''[node name="Jogador" parent="." instance={jog}]
position = {v3(2.9, 0.02, -4.4)}
rotation = {v3(0, -2.75, 0)}

[node name="InterfaceJogo" parent="." node_paths=PackedStringArray("jogador") instance={inter}]
jogador = NodePath("../Jogador")

[node name="Objetivos" type="Node" parent="." node_paths=PackedStringArray("jogador")]
script = {script("historia/objetivos")}
lista = Array[{script("historia/dados_objetivo")}]([{", ".join(objs)}])
jogador = NodePath("../Jogador")

[node name="Abertura" type="Node" parent="." node_paths=PackedStringArray("jogador", "interface", "monitor", "pose_deitado")]
script = {script("mundo/hospital/abertura")}
jogador = NodePath("../Jogador")
interface = NodePath("../InterfaceJogo")
monitor = NodePath("../Quarto/Monitor")
pose_deitado = NodePath("../PoseDeitado")
'''
AMB = '''[sub_resource type="ProceduralSkyMaterial" id="ceu"]
sky_top_color = Color(0.2, 0.25, 0.3, 1)
sky_horizon_color = Color(0.5, 0.48, 0.44, 1)
ground_bottom_color = Color(0.1, 0.1, 0.1, 1)
ground_horizon_color = Color(0.42, 0.4, 0.37, 1)

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("ceu")
radiance_size = 1

[sub_resource type="Environment" id="amb"]
background_mode = 2
sky = SubResource("sky")
ambient_light_source = 2
ambient_light_color = Color(0.5, 0.56, 0.62, 1)
ambient_light_energy = 0.5
reflected_light_source = 1
tonemap_mode = 3
fog_enabled = true
fog_light_color = Color(0.42, 0.43, 0.42, 1)
fog_density = 0.012
fog_sky_affect = 0.3'''
raiz = script("mundo/hospital/hospital")
cab = ["[gd_scene format=3]", "\n".join(f'[ext_resource type="{t}" path="{p}" id="{i}"]' for p, (i, t) in ext.items())]
corpo = [AMB, *subs, f'[node name="Hospital" type="Node3D"]\nscript = {raiz}',
         '[node name="Ambiente" type="WorldEnvironment" parent="."]\nenvironment = SubResource("amb")',
         '[node name="Sol" type="DirectionalLight3D" parent="."]\nrotation = Vector3(-0.75, 0.5, 0)\nlight_color = Color(1, 0.9, 0.76, 1)\n'
         'light_energy = 2.2\nshadow_enabled = true\ndirectional_shadow_mode = 1\ndirectional_shadow_max_distance = 45.0', *nos, fim]
texto = "\n\n".join(cab + corpo)
(RAIZ / "mundo/hospital/hospital.tscn").write_text("\n".join(l for l in texto.split("\n")))
print(len(nos), "nós")
