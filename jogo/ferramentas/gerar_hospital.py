"""Monta mundo/hospital/hospital.tscn a partir da planta abaixo.

ATENÇÃO: rodar de novo apaga qualquer mudança feita à mão no editor.
Uso: python3 ferramentas/gerar_hospital.py

Planta (metros; x para leste, z para sul). O corredor vai de z=0 a z=3.
  norte: quarto | quarto 2 | enfermaria | farmácia | cozinha
  sul:   necrotério | garagem | recepção -> saída
"""
from math import cos, pi, sin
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
def mat(m):
    pasta = "clima" if m == "chao_molhado" else "materiais"
    return recurso(f"res://mundo/{pasta}/{m}.tres", "Material")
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


X, Y, Z = 1, 2, 3  # eixos de cilindro


def bloco(c, nome, pos, tam, m, chanfro=.012, eixo=0, solido=True, estrutural=False, rot=None, perfil=None, afina=0):
    """perfil = contorno visto de lado, em pontos (z, y); tam só vale para a colisão e a largura."""
    onde = lugar(pos) if rot is None else f"position = {v3(*pos)}\nrotation = {v3(*rot)}"
    pontos = ", ".join(f"{f(a)}, {f(b)}" for a, b in perfil or ())
    no(nome, "StaticBody3D", c, onde, "collision_mask = 0", "" if solido else "collision_layer = 0",
       f"script = {script('mundo/construcao/bloco')}", f"tamanho = {v3(*tam)}", f"material = {mat(m)}",
       f"forma = {4 if perfil else eixo}" if perfil or eixo else "",
       f"chanfro = {f(chanfro)}" if chanfro and not (estrutural or eixo or perfil) else "",
       f"contorno = PackedVector2Array({pontos})" if perfil else "", f"afina = {f(afina)}" if afina else "",
       "" if solido else "solido = false",
       f"estrutural = true\ndesloca_textura = {v3(*pos)}" if estrutural else "")


def enfeite(c, nome, pos, tam, m, **k): bloco(c, nome, pos, tam, m, solido=False, **k)


PORTAS = {}  # cômodo -> portas que dão para ele
def comodo(nome, area=None):
    portas = PORTAS.get(nome, ())
    lista = ", ".join(f'NodePath("../{p}")' for p in portas)
    return no(nome, "Node3D", ".", f"script = {script('mundo/construcao/comodo')}",
              f"area = Rect2({', '.join(map(f, area))})" if area else "", f"portas = Array[NodePath]([{lista}])" if portas else "")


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
    for lado in (-.58, .58):
        enfeite(c, "Batente", (x + lado, 0, z), (0.09, 2.2, 0.27), "metal_escuro")
    enfeite(c, "BatenteTopo", (x, 2.12, z), (1.25, 0.09, 0.27), "metal_escuro")


def lampada(c, x, z, tipo=0, circuito="", energia=1.7, alcance=6.5, y=2.74):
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
            bloco(c, nome, ((ini + fim) / 2, 0, z), (fim - ini, H, E), m, estrutural=True)
        if d is not None:
            bloco(c, nome + "Verga", (d, 2.15, z), (vao, H - 2.15, E), m, estrutural=True)
            ini = d + vao / 2


def parede_z(c, nome, x, z0, z1, m="parede_reboco"):
    bloco(c, nome, (x, 0, (z0 + z1) / 2), (E, H, z1 - z0), m, estrutural=True)


def piso_teto(c, x0, x1, z0, z1, piso="piso_hospital", teto="forro"):
    cx, cz, lx, lz = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    bloco(c, "Piso", (cx, -0.1, cz), (lx, 0.1, lz), piso, estrutural=True)
    bloco(c, "Teto", (cx, H, cz), (lx, 0.2, lz), teto, estrutural=True)


def cama(c, x, z, dormir=True, cabeca=-1):
    """Cama ao longo de x, com a cabeceira do lado indicado."""
    bloco(c, "CamaBase", (x, 0.35, z), (2.0, 0.12, 0.95), "metal")
    bloco(c, "Colchao", (x, 0.47, z), (1.95, 0.14, 0.9), "lencol", chanfro=.045)
    bloco(c, "Travesseiro", (x + cabeca * 0.72, 0.6, z), (0.36, 0.12, 0.6), "lencol", chanfro=.05)
    enfeite(c, "Coberta", (x - cabeca * 0.55, 0.585, z), (0.75, 0.05, 0.96), "lencol", chanfro=.022)
    for lado, alto in ((cabeca, 1.0), (-cabeca, 0.7)):
        px = x + lado * 1.0
        bloco(c, "CamaPe", (px, 0.42, z), (0.035, alto - 0.5, 0.82), "plastico")
        enfeite(c, "CamaTubo", (px, alto - 0.045, z), (0.045, 0.045, 0.95), "cromado", eixo=Z)
        for dz in (-.45, .45):
            enfeite(c, "CamaTubo", (px, 0.09, z + dz), (0.045, alto - 0.1, 0.045), "cromado", eixo=Y)
            enfeite(c, "CamaRoda", (px, 0, z + dz), (0.035, 0.1, 0.1), "borracha", eixo=X)
    for dz in (-.5, .5):  # grades laterais
        enfeite(c, "Grade", (x + cabeca * 0.35, 0.76, z + dz), (0.85, 0.03, 0.03), "cromado", eixo=X)
        for dx in (0, .35, .7):
            enfeite(c, "Grade", (x + cabeca * dx, 0.42, z + dz), (0.022, 0.35, 0.022), "cromado", eixo=Y)
    if dormir:
        no("Cama", "Node3D", c, lugar((x, 0.65, z)), f"script = {script('interacao/cama')}")


def pia(c, x, z, giro):
    bloco(c, "Pia", (x, 0.66, z), (0.6, 0.19, 0.45), "plastico", chanfro=.05)
    bloco(c, "PiaColuna", (x, 0, z), (0.22, 0.68, 0.24), "plastico", chanfro=.05)
    enfeite(c, "PiaFundo", (x, 0.848, z + .02), (0.42, 0.006, 0.27), "metal_escuro")
    enfeite(c, "Torneira", (x, 0.85, z - .13), (0.035, 0.2, 0.035), "cromado", eixo=Y)
    enfeite(c, "Torneira", (x, 1.02, z - .06), (0.03, 0.03, 0.17), "cromado", eixo=Z)
    no("PiaUso", "Node3D", c, lugar((x, 0.95, z), giro), f"script = {script('interacao/pia')}")


def mesa(c, x, z, tam=(1.4, 0.76, 0.7), m="madeira"):
    bloco(c, "MesaTampo", (x, tam[1] - 0.05, z), (tam[0], 0.05, tam[2]), m)
    for dx in (-1, 1):
        bloco(c, "MesaPe", (x + dx * (tam[0] / 2 - 0.05), 0, z), (0.06, tam[1] - 0.05, tam[2] - 0.08), "metal_escuro")


def vidro(c, x, z, tam):
    no("VidroQuebrado", "Area3D", c, lugar((x, 0, z)), f"script = {script('sobrevivencia/vidro_quebrado')}",
       f"tamanho = Vector2({f(tam[0])}, {f(tam[1])})")


def placa(c, chave, pos, giro=0, tam=0.005):
    fundo = pos[2] - (.012 if giro == 0 else -.012)
    if giro in (0, pi):
        enfeite(c, "PlacaFundo", (pos[0], pos[1] - .11, fundo), (1.5, .22, .015), "tinta_porta", chanfro=.005)
    no("Placa", "Label3D", c, lugar(pos, giro), f"pixel_size = {tam}", f'text = "{chave}"', "font_size = 40",
       "outline_size = 6", "shaded = true", "modulate = Color(0.85, 0.88, 0.85, 1)")


def veiculo(c, modelo, x, z, giro=0, luzes=0, alarme=False, barro=.6, coberto=False):
    """Carro ou moto de verdade. giro 0 = frente para -z. luzes: 1 faróis, 2 giroflex, 3 pisca-alerta."""
    no("Veiculo_" + modelo, "Node3D", c, lugar((x, 0, z), giro), f"script = {script('veiculos/veiculo')}", f'modelo = &"{modelo}"',
       "tem_alarme = true" if alarme else "", f"luzes = {luzes}" if luzes else "", f"barro = {f(barro)}", "coberto = true" if coberto else "")


def esconderijo(c, x, z, giro=0, sob_a_cama=False):
    no("SobACama" if sob_a_cama else "ArmarioVestiario", "Node3D", c, lugar((x, 0, z), giro),
       f"script = {script('interacao/esconderijo')}", "tipo = 1" if sob_a_cama else "")


def zumbi(x, z, tipo="lento", aparencia="", estado=0, giro=0):
    """estado: 0 parado, 1 vagando, 8 comendo. Olha para -z quando giro = 0."""
    no("Nascimento", "Marker3D", "Horda", lugar((x, .05, z), giro), f"script = {script('zumbis/nascimento')}",
       f'tipo = {recurso(f"res://zumbis/{tipo}.tres", "Resource")}', f'aparencia = &"{aparencia}"' if aparencia else "", f"estado = {estado}" if estado else "")


def poste(c, x, z, lado):
    bloco(c, "Poste", (x, 0, z), (.16, 6.2, .16), "metal_escuro", eixo=Y)
    enfeite(c, "PosteBraco", (x + lado * .75, 6.05, z), (1.6, .09, .09), "metal_escuro", eixo=X)
    enfeite(c, "PosteCabeca", (x + lado * 1.5, 5.97, z), (.6, .13, .26), "metal", chanfro=.04)
    enfeite(c, "PosteLente", (x + lado * 1.5, 5.95, z), (.42, .03, .18), "lente_farol", chanfro=.01)


def cortina(c, x, z0, z1):
    n = max(int((z1 - z0) / .11), 2)
    for i in range(n):
        enfeite(c, "Cortina", (x + (.022 if i % 2 else -.022), .42, z0 + (i + .5) * (z1 - z0) / n), (.028, 1.62, .115), "lencol", chanfro=.012, rot=(0, .5 if i % 2 else -.5, 0))
    enfeite(c, "Trilho", (x, 2.06, (z0 + z1) / 2), (.03, .03, max(z1 - z0, 1.9)), "cromado", eixo=Z)


for nome, portas in (("Quarto", "Porta"), ("Quarto2", "Porta2"), ("Enfermaria", "Porta3"), ("Farmacia", "Porta4"),
                     ("Cozinha", "Porta5"), ("Necroterio", "Porta6"), ("Garagem", "Porta7")):
    PORTAS[nome] = ["Corredor/" + portas]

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
    lampada(c, x, 1.5, energia=1.57)
for x, z in ((9.5, .25), (16, 2.75), (26, .25), (38.5, .25)):
    lampada(c, x, z, 1, energia=0.96, alcance=5, y=2.35)
lampada(c, 6.5, 1.5, 2, energia=1.4)
for x, n in ((7.5, "QUARTO2"), (18, "ENFERMARIA"), (27.5, "FARMACIA"), (34, "COZINHA")):
    placa(c, "PLACA_" + n, (x, 2.36, 0.11))
for x, n in ((5, "NECROTERIO"), (20, "GARAGEM"), (36, "RECEPCAO")):
    placa(c, "PLACA_" + n, (x, 2.36, 2.89), pi)
# Corrimão contra batidas de maca, entre as portas, e canos no teto.
for z, vaos in ((.13, [4.5, 7.5, 18, 27.5, 34, 43.9]), (2.87, [5, 20, 32.6])):
    ini = 0.1
    for d in vaos:
        fim = d - .75
        enfeite(c, "Corrimao", ((ini + fim) / 2, .84, z), (fim - ini, .14, .05), "madeira", chanfro=.018)
        ini = d + .75
for z, r, m in ((.35, .11, "metal"), (.52, .06, "metal_escuro"), (2.62, .08, "metal")):
    enfeite(c, "Cano", (21.9, 2.6, z), (43.9, r, r), m, eixo=X)
    for x in range(2, 44, 6):
        enfeite(c, "Abracadeira", (x, 2.58, z), (.04, r + .05, r + .05), "metal_escuro")
# Barricada: só passa quem se agacha.
bloco(c, "Barricada", (23.4, 0, 0.55), (0.9, 2.1, 0.9), "metal_escuro")
bloco(c, "Barricada", (23.4, 0, 2.6), (0.9, 1.9, 0.6), "tinta_porta")
bloco(c, "BarricadaTampo", (23.4, 1.3, 1.65), (0.8, 0.14, 1.35), "madeira", chanfro=.02)
bloco(c, "BarricadaTopo", (23.4, 1.44, 1.65), (0.6, 0.75, 1.3), "metal")
bloco(c, "BarricadaTopo", (23.4, 2.19, 1.5), (0.5, 0.6, 2.8), "lencol", chanfro=.12)
placa(c, "PLACA_ABAIXE", (22.93, 1.75, 1.65), -pi / 2)
bloco(c, "Maca", (10.4, 0.55, 2.4), (1.9, 0.12, 0.65), "lencol", chanfro=.04)
bloco(c, "MacaPe", (10.4, 0.3, 2.4), (1.5, 0.25, 0.4), "metal_escuro")
for dx in (-.75, .75):
    for dz in (-.22, .22):
        enfeite(c, "MacaPerna", (10.4 + dx, .08, 2.4 + dz), (.04, .5, .04), "cromado", eixo=Y)
        enfeite(c, "MacaRoda", (10.4 + dx, 0, 2.4 + dz), (.04, .11, .11), "borracha", eixo=X)
bloco(c, "Mancha", (13.2, 0.001, 1.9), (1.6, 0.006, 0.9), "sangue_seco")
vidro(c, 14.2, 1.1, (1.8, 1.9))
bloco(c, "Cadeira", (31, 0, 2.6), (0.5, 0.45, 0.5), "plastico", chanfro=.05)
bloco(c, "Cadeira", (31.7, 0, 2.6), (0.5, 0.45, 0.5), "plastico", chanfro=.05)
doc(c, "corredor", 0, (10.0, 0.672, 2.4), 0.3)
solto(c, "barra_cereal", (31.0, 0.452, 2.6), 0.4)
esconderijo(c, 2.0, 2.52, pi)

# --------------------------------------------------------------- quarto
c = comodo("Quarto", (0, -7, 6, 7))
piso_teto(c, 0, 6, -7, 0)
parede_z(c, "Oeste", -0.1, -7.1, -0.1)
parede_z(c, "Leste", 6, -7, -0.1)
parede_x(c, "Fundo", -7.1, 0, 12)
cama(c, 1.25, -5.4, cabeca=-1)
bloco(c, "Suporte", (1.75, 0, -6.6), (0.4, 1.15, 0.4), "metal")
no("Monitor", "Node3D", c, lugar((1.75, 1.32, -6.5), -pi / 4), f"script = {script('mundo/hospital/monitor_cardiaco')}")
bloco(c, "SoroHaste", (0.5, 0, -6.4), (0.04, 1.9, 0.04), "cromado", eixo=Y)
bloco(c, "SoroBolsa", (0.5, 1.6, -6.36), (0.14, 0.24, 0.05), "plastico", chanfro=.02)
enfeite(c, "SoroMangueira", (0.5, 0.7, -6.33), (0.012, 0.9, 0.012), "plastico", eixo=Y)
for dx, dz in ((.18, 0), (-.18, 0), (0, .18), (0, -.18)):
    enfeite(c, "SoroPe", (0.5 + dx / 2, 0.03, -6.4 + dz / 2), (abs(dx) + .03, .03, abs(dz) + .03), "metal_escuro")
cortina(c, 2.62, -6.95, -6.6)
recip(c, "Criado", 1, (0.4, 0, -4.3), pi / 2, (0.5, 0.6, 0.45), "madeira", [("agua_limpa", 1)])
solto(c, "pistola", (0.38, 0.602, -4.28), 0.5)                       # ao alcance da mão de quem acorda
recip(c, "Criado", 1, (2.23, 0, -6.72), 0, (0.5, 0.6, 0.45), "madeira", ["pano"])
solto(c, "municao_pistola", (2.23, 0.602, -6.66), 0.4, 14)           # do outro lado da cama
recip(c, "Armario", 0, (3.4, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", ["casaco", ("maca", 1, 90)])
mesa(c, 5.4, -4.2, (0.9, 0.76, 1.4))
doc(c, "ficha_rasgada", 1, (5.35, 0.762, -4.4), 1.3)
enfeite(c, "JanelaVidro", (4.9, 1.0, -6.985), (1.2, 1.1, 0.02), "vidro_escuro")
for dy in (0, 1.1):
    enfeite(c, "JanelaMoldura", (4.9, .95 + dy, -6.96), (1.4, .07, .1), "metal_escuro")
for dx in (-.65, .65):
    enfeite(c, "JanelaMoldura", (4.9 + dx, .95, -6.96), (.07, 1.17, .1), "metal_escuro")
for y, inc in ((1.06, .05), (1.32, -.09), (1.6, .03), (1.84, -.04)):
    enfeite(c, "Tabua", (4.9, y, -6.92), (1.5, .17, .03), "madeira", rot=(0, 0, inc))
pia(c, 0.35, -1.0, 0)
lampada(c, 3, -3.6, 2, energia=1.57, alcance=6)
interruptor(c, 3.7, -0.12, "quarto")

# --------------------------------------------------------------- quarto 2
c = comodo("Quarto2", (6, -7, 6, 7))
piso_teto(c, 6, 12, -7, 0)
parede_z(c, "Leste", 12, -7, -0.1)
cama(c, 10.8, -5.4, cabeca=1)
cama(c, 10.8, -2.4, dormir=False, cabeca=1)
esconderijo(c, 10.8, -2.4, sob_a_cama=True)
bloco(c, "Lencol", (10.7, 0.61, -2.4), (1.6, 0.22, 0.6), "lencol", chanfro=.1)
cortina(c, 9.55, -6.6, -4.9)
bloco(c, "Mancha", (10.2, 0.83, -2.4), (0.5, 0.005, 0.4), "sangue_seco")
recip(c, "Criado", 1, (11.7, 0, -3.9), -pi / 2, (0.5, 0.6, 0.45), "madeira", ["analgesico"])
recip(c, "Mala", 2, (7.0, 0, -6.3), 0, (0.8, 0.35, 0.5), "lataria", [("barra_cereal", 2), "cafe", "cachecol"])
doc(c, "acompanhante", 0, (8.6, 0.002, -4.4), 0.7)
lampada(c, 9, -3.6)
lampada(c, 6.2, -5, 1, energia=0.7, alcance=4.5, y=2.3)

# --------------------------------------------------------------- enfermaria
c = comodo("Enfermaria", (12, -7, 12, 7))
piso_teto(c, 12, 24, -7, 0)
parede_x(c, "Fundo", -7.1, 12, 24)
parede_z(c, "Leste", 24, -7, -0.1)
for x in (13.3, 22.7):
    for z in (-5.9, -3.9, -1.9):
        cama(c, x, z, dormir=False, cabeca=-1 if x < 18 else 1)
        esconderijo(c, x, z, sob_a_cama=True)
bloco(c, "Balcao", (18, 0, -4.4), (3.0, 0.96, 0.6), "tinta_porta")
bloco(c, "BalcaoTampo", (18, 0.96, -4.4), (3.1, 0.04, 0.6), "plastico")
for x in (14.45, 21.55):
    cortina(c, x, -5.4, -4.4)
    cortina(c, x, -3.4, -2.7)
recip(c, "Gaveteiro", 1, (17.1, 0, -5.3), 0, (0.6, 0.8, 0.5), "metal", ["chave_farmacia", ("bandagem", 1)])
recip(c, "Gaveteiro", 1, (18.9, 0, -5.3), 0, (0.6, 0.8, 0.5), "metal", ["tala"])
recip(c, "Armario", 0, (16.4, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("bandagem", 3), "analgesico"])
recip(c, "Armario", 0, (19.6, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", ["mochila_pequena"])
doc(c, "plantao", 1, (18.4, 1.002, -4.4), -0.2)
doc(c, "gravacao_enfermeira", 2, (17.4, 1.002, -4.35), 0.3)
pia(c, 21, -6.75, 0)
lampada(c, 15, -3.6, circuito="enfermaria")
lampada(c, 21, -3.6, circuito="enfermaria")
lampada(c, 18, -6.85, 1, energia=1.05, alcance=6, y=2.35)
interruptor(c, 17.1, -0.12, "enfermaria")

# --------------------------------------------------------------- farmácia
c = comodo("Farmacia", (24, -7, 7, 7))
piso_teto(c, 24, 31, -7, 0)
parede_x(c, "Fundo", -7.1, 24, 31)
parede_z(c, "Leste", 31, -7, -0.1)
for z in (-2.4, -4.6):
    bloco(c, "Prateleira", (27.2, 0, z), (3.6, 0.12, 0.4), "metal")
    bloco(c, "PrateleiraFundo", (27.2, 0.12, z), (3.6, 1.55, 0.03), "metal")
    for y in (.55, 1.1, 1.66):
        enfeite(c, "PrateleiraChapa", (27.2, y, z), (3.6, .035, .4), "metal")
    for dx in (-1.78, -.6, .6, 1.78):
        enfeite(c, "PrateleiraCanto", (27.2 + dx, 0, z), (.04, 1.7, .4), "metal_escuro")
    for i in range(18):
        y, lado = (.12, .585, 1.135)[i % 3], (-.1, .1)[i // 9]
        alt = .12 + (i * 5 % 4) * .06
        enfeite(c, "Remedio", (25.6 + (i % 9) * .39, y, z + lado), (.13 + (i * 3 % 4) * .05, alt, .13), ("plastico", "lataria_azul", "lencol", "lataria_branca", "tinta_porta")[i * 7 % 5], chanfro=.006)
    for i in range(7):
        bloco(c, "Caixas", (25.7 + i * 0.5, 1.7, z), (0.3, 0.12 + (i * 7 % 5) * 0.04, 0.25), ("plastico", "lencol", "lataria")[i % 3])
recip(c, "Armario", 0, (25.2, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("antibiotico", 2), "bandagem"])
recip(c, "Armario", 0, (27.5, 0, -6.72), 0, (0.9, 1.9, 0.5), "metal", [("analgesico", 2), "kit_medico"])
recip(c, "Cofre", 0, (30.6, 0, -5.8), -pi / 2, (0.6, 0.8, 0.5), "metal_escuro", ["soro_raro", "revolver", ("municao_revolver", 12)])
mesa(c, 30.3, -2.6, (0.8, 0.8, 1.6))
doc(c, "farmaceutico", 0, (30.3, 0.802, -2.6), 1.4)
vidro(c, 25.0, -1.2, (1.3, 1.3))
lampada(c, 27.5, -3.5)
lampada(c, 27.5, -6.85, 1, energia=0.96, alcance=6, y=2.35)

# --------------------------------------------------------------- cozinha
c = comodo("Cozinha", (31, -7, 11, 7))
piso_teto(c, 31, 42, -7, 0, "azulejo")
parede_x(c, "Fundo", -7.1, 31, 42, m="azulejo_parede")
parede_z(c, "Leste", 42, -7, -0.1, "azulejo_parede")
bloco(c, "BalcaoCentral", (36.5, 0.1, -3.6), (4.3, 0.75, 0.9), "metal")
bloco(c, "BalcaoTampo", (36.5, 0.85, -3.6), (4.5, 0.05, 1.0), "cromado")
for i in range(5):
    enfeite(c, "BalcaoFresta", (34.8 + i * .85, .16, -3.145), (.012, .62, .012), "borracha", chanfro=0)
    enfeite(c, "BalcaoFresta", (34.8 + i * .85, .16, -4.055), (.012, .62, .012), "borracha", chanfro=0)
bloco(c, "Fogao", (33.0, 0, -6.6), (1.4, 0.9, 0.8), "metal")
enfeite(c, "Forno", (33.0, .2, -6.19), (1.1, .45, .03), "vidro_escuro")
enfeite(c, "FornoPuxador", (33.0, .7, -6.15), (1.0, .03, .03), "cromado", eixo=X)
for dx in (-.35, .35):
    for dz in (-.18, .18):
        enfeite(c, "Boca", (33 + dx, .9, -6.6 + dz), (.24, .025, .24), "borracha", eixo=Y)
    enfeite(c, "Botao", (33 + dx, .78, -6.18), (.06, .06, .04), "borracha", eixo=Z)
enfeite(c, "Panela", (32.65, .925, -6.42), (.26, .16, .26), "cromado", eixo=Y)
bloco(c, "Coifa", (33.0, 1.9, -6.6), (1.4, 0.3, 0.8), "metal")
enfeite(c, "CoifaDuto", (33.0, 2.2, -6.7), (.45, .6, .45), "metal")
pia(c, 35.2, -6.75, 0)
recip(c, "Geladeira", 0, (37.2, 0, -6.6), 0, (1.0, 1.95, 0.75), "plastico", [("sanduiche", 1, 60), ("maca", 2, 100), ("agua_limpa", 2)])
recip(c, "Despensa", 0, (39.0, 0, -6.72), 0, (1.2, 1.9, 0.5), "madeira", [("lata_feijao", 3), ("barra_cereal", 2)])
recip(c, "Gaveteiro", 1, (41.6, 0, -4.5), -pi / 2, (0.9, 0.85, 0.55), "metal", ["garrafa_vidro", "alcool", ("pano", 2), "cafe"])
solto(c, "facao", (38.2, 0.902, -3.5), 0.3)
solto(c, "faca_cozinha", (36.1, 0.902, -3.5), 0.5)
solto(c, "lata_feijao", (37.6, 0.902, -3.7))
doc(c, "cozinheira", 0, (35.2, 0.902, -3.4), 0.2)
bloco(c, "MesaVirada", (40, 0, -1.6), (1.6, 0.8, 0.08), "madeira")
lampada(c, 34, -3.6, circuito="cozinha")
lampada(c, 39, -3.6, circuito="cozinha")
lampada(c, 41.85, -2.5, 1, energia=1.05, alcance=6.5, y=2.35)
interruptor(c, 34.9, -0.12, "cozinha")

# --------------------------------------------------------------- necrotério
c = comodo("Necroterio", (0, 3, 10, 8))
piso_teto(c, 0, 10, 3, 11, "azulejo")
parede_z(c, "Oeste", -0.1, 3.1, 11.1, "azulejo_parede")
parede_z(c, "Leste", 10, 3.1, 11, "azulejo_parede")
parede_x(c, "Fundo", 11.1, 0, 10, m="azulejo_parede")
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
bloco(c, "Corpo", (7, 0.85, 6.4), (1.75, 0.27, 0.52), "lencol", perfil=[(-.33, 0), (-.29, .1), (-.15, .23), (0, .27), (.15, .23), (.29, .1), (.33, 0)], afina=.1)
enfeite(c, "CorpoCabeca", (6.2, 0.88, 6.4), (.26, .23, .23), "lencol", chanfro=.09)
enfeite(c, "CorpoPes", (7.78, 0.88, 6.4), (.18, .27, .3), "lencol", chanfro=.08)
for x in (3, 7):
    enfeite(c, "Foco", (x, 2.05, 6.4), (.5, .1, .5), "metal", eixo=Y)
    enfeite(c, "FocoHaste", (x, 2.15, 6.4), (.04, .65, .04), "cromado", eixo=Y)
bloco(c, "Mancha", (6.4, 0.001, 5.4), (1.2, 0.006, 1.0), "sangue_seco")
recip(c, "Bancada", 1, (9.6, 0, 8.2), -pi / 2, (1.4, 0.9, 0.6), "metal", [("bandagem", 1), "despertador", "garrafa_vidro"])
doc(c, "legista", 2, (9.6, 0.902, 8.0), 0.4)
doc(c, "legista_nota", 1, (3.4, 0.852, 6.4), 0.4)
lampada(c, 3, 7, circuito="necroterio")
lampada(c, 7, 7, circuito="necroterio")
lampada(c, 9.85, 6.5, 1, energia=0.88, alcance=7, y=2.35)
interruptor(c, 5.9, 3.12, "necroterio")
esconderijo(c, 1.2, 3.6)
frio = sub("BoxShape3D", f"size = {v3(9.6, 2.6, 7.6)}")
z = no("Frio", "Area3D", c, lugar((5, 1.3, 7.1)), f"script = {script('sobrevivencia/zona_temperatura')}", "graus = 3.0")
no("Forma", "CollisionShape3D", z, f"shape = {frio}")

# --------------------------------------------------------------- garagem
c = comodo("Garagem", (12, 3, 16, 10))
piso_teto(c, 12, 28, 3, 13, "concreto", "concreto")
parede_z(c, "Oeste", 12, 3.1, 13, "concreto")
parede_z(c, "Leste", 28, 3.1, 13, "concreto")
parede_x(c, "Fundo", 13.1, 12, 28, m="concreto")
bloco(c, "PortaoEmperrado", (24, 0, 12.96), (3.6, 2.4, 0.08), "metal_escuro")
for i in range(11):
    enfeite(c, "PortaoNervura", (24, .12 + i * .21, 12.91), (3.56, .1, .04), "metal", chanfro=.018)
veiculo(c, "ambulancia", 14.9, 9.7, luzes=2, barro=.35, coberto=True)
veiculo(c, "moto_custom", 15.6, 4.1, -pi / 2 + .12, barro=.25, coberto=True)
veiculo(c, "moto_viagem", 25.0, 10.6, .5, barro=.7, coberto=True)
esconderijo(c, 24.4, 3.6)
for x in (16, 20, 24):  # vigas e canaleta da garagem
    enfeite(c, "Viga", (x + 2, 2.58, 8), (.24, .22, 9.8), "metal_escuro")
enfeite(c, "Duto", (20, 2.3, 4.0), (15.8, .34, .34), "metal", eixo=X)
for i in range(4):
    bloco(c, "Pneu", (27.4, i * .2, 11.9), (.62, .2, .62), "borracha", eixo=Y)
for x in (21.6, 26.4):
    bloco(c, "Tambor", (x, 0, 12.4), (.56, .86, .56), "lataria_azul" if x < 25 else "metal_escuro", eixo=Y)
recip(c, "CaixaFerramentas", 2, (22.6, 0, 12.3), pi, (1.0, 0.7, 0.6), "lataria", ["tala", "lanterna", "fita", ("sucata", 4), ("pecas", 3), ("madeira", 2)])
no("Bancada", "Node3D", c, lugar((19.4, 0, 12.6), pi), f"script = {script('bancada/bancada')}")
solto(c, "cano", (18.0, 0, 11.6), 0.5)
solto(c, "machado", (25.2, 0, 12.4), 0.1)
recip(c, "Roupas", 0, (27.7, 0, 9.0), -pi / 2, (0.9, 1.9, 0.5), "metal", ["jaqueta_couro", "luvas_couro", "joelheiras", "mascara_beisebol"])
solto(c, "galao_gasolina", (17.4, 0, 12.2), 0.3)
solto(c, "mochila_media", (12.7, 0, 5.0), 0.2)
doc(c, "mecanico", 0, (22.6, 0.712, 12.25), pi - 0.3)
bloco(c, "GeradorBase", (26.6, 0, 6.5), (1.3, 0.25, 2.2), "metal_escuro")
bloco(c, "GeradorMotor", (26.6, 0.25, 6.3), (1.0, 0.95, 1.5), "lataria")
bloco(c, "GeradorPainel", (26.6, 0.25, 7.3), (0.9, 1.2, 0.35), "metal")
bloco(c, "GeradorCano", (26.9, 1.2, 5.8), (0.14, 1.6, 0.14), "metal_escuro", eixo=Y)
for i in range(6):
    enfeite(c, "GeradorAleta", (26.6, .4, 5.7 + i * .2), (1.06, .6, .05), "metal_escuro")
enfeite(c, "GeradorTanque", (26.6, 1.2, 6.6), (.5, .5, 1.0), "lataria", eixo=Z)
for i in range(3):
    enfeite(c, "GeradorMostrador", (26.35 + i * .25, 1.15, 7.485), (.16, .16, .03), "vidro_escuro", eixo=Z)
no("Gerador", "Node3D", c, lugar((26.05, 1.0, 6.8)), f"script = {script('interacao/gerador')}", unico=True)
lampada(c, 16.5, 7.5, energia=1.93, alcance=7)
lampada(c, 24, 7.5, energia=1.93, alcance=7)
lampada(c, 27.85, 8.6, 1, energia=1.22, alcance=7, y=2.3)
lampada(c, 20, 12.9, 1, energia=1.05, alcance=6, y=2.3)
vidro(c, 17.6, 6.2, (1.6, 1.6))

# --------------------------------------------------------------- recepção
c = comodo("Recepcao")
piso_teto(c, 30, 44, 3, 13)
parede_z(c, "Oeste", 30, 3.1, 13)
parede_z(c, "Leste", 44.1, 3.1, 13)
parede_x(c, "Frente", 13.1, 30, 44, [37], vao=3.0)
bloco(c, "Balcao", (32.6, 0, 7), (0.7, 1.05, 4.1), "madeira")
bloco(c, "BalcaoTampo", (32.6, 1.05, 7), (0.85, 0.05, 4.25), "plastico")
bloco(c, "Tela", (32.45, 1.24, 7.6), (.05, .34, .5), "vidro_escuro")
enfeite(c, "TelaPe", (32.45, 1.1, 7.6), (.12, .15, .16), "borracha")
for z in (6, 8, 10):
    for x in (41, 41.8, 42.6):
        bloco(c, "Cadeira", (x, 0.38, z), (0.56, 0.06, 0.5), "tinta_porta", chanfro=.025)
        bloco(c, "CadeiraEncosto", (x, 0.44, z + 0.24), (0.56, 0.45, 0.05), "tinta_porta", chanfro=.022)
    bloco(c, "CadeiraPe", (41.8, 0, z), (2.0, 0.38, 0.1), "metal_escuro")
recip(c, "Gaveteiro", 1, (31.0, 0, 8.3), pi / 2, (0.6, 0.8, 0.5), "metal", ["pistola", ("municao_pistola", 16), "barra_cereal", "bandagem"])
solto(c, "taco", (31.6, 0, 10.4), 1.3)
recip(c, "Maquina", 0, (43.6, 0, 4.4), -pi / 2, (1.0, 1.9, 0.75), "lataria", [("agua_limpa", 1), ("barra_cereal", 2)])
doc(c, "recepcao", 0, (32.6, 1.102, 6.4), 1.2)
bloco(c, "Mancha", (37.5, 0.001, 10.6), (2.2, 0.006, 1.2), "sangue_seco")
no("Portao", "Node3D", c, lugar((37, 0, 13.0)), f"script = {script('interacao/portao_eletrico')}", f"tamanho = {v3(3.0, 2.15, 0.08)}", f"material = {mat('metal')}")
esconderijo(c, 43.5, 11.8, -pi / 2)
lampada(c, 34, 8, energia=1.75, alcance=7)
lampada(c, 40, 8, energia=1.75, alcance=7)
lampada(c, 37, 12.85, 1, energia=1.05, alcance=6.5, y=2.45)

# --------------------------------------------------------------- lado de fora
c = comodo("Exterior")
bloco(c, "Chao", (37, -0.1, 24), (40, 0.1, 21.6), "chao_molhado", estrutural=True)
bloco(c, "Calcada", (37, -0.1, 14.2), (14, 0.16, 2), "concreto", estrutural=True)
for x, l in ((31.6, 3.2), (42.4, 3.2)):
    bloco(c, "MeioFio", (x, 0, 15.26), (l, .13, .16), "concreto")
for pos, tam in (((37, 0, 34.6), (40, 1.1, 0.4)), ((17.2, 0, 24), (0.4, 2.6, 21.6)), ((56.8, 0, 24), (0.4, 2.6, 21.6)),
                 ((23.6, 0, 13.4), (12.6, 3.4, 0.4)), ((50.5, 0, 13.4), (12.6, 3.4, 0.4))):
    bloco(c, "Muro", pos, tam, "concreto", estrutural=True)
# Marquise da entrada, com colunas e calha.
bloco(c, "Marquise", (37, 2.95, 14.35), (10, .28, 2.5), "concreto", chanfro=.03)
bloco(c, "Fachada", (37, 3.2, 13.3), (14.4, 4.6, .3), "concreto")
for x in (32.5, 41.5):
    bloco(c, "ColunaMarquise", (x, 0, 15.2), (.3, 2.95, .3), "concreto", chanfro=.04)
enfeite(c, "Calha", (37, 2.92, 15.62), (10, .12, .1), "metal_escuro")
enfeite(c, "LetreiroFundo", (37, 4.3, 13.52), (1.5, 1.5, .12), "lataria_branca")
for dx in (-.36, .36):
    enfeite(c, "LetraH", (37 + dx, 4.5, 13.6), (.26, 1.1, .08), "lataria_azul")
enfeite(c, "LetraH", (37, 4.93, 13.6), (.6, .24, .08), "lataria_azul")
for i, (x, z, l, a, p) in enumerate([(14, 52, 13, 17, 10), (30, 60, 15, 28, 12), (45, 54, 10, 13, 9), (58, 62, 16, 22, 12), (76, 50, 12, 15, 12), (-4, 58, 14, 21, 12)]):
    enfeite(c, "PredioLonge", (x, -2, z), (l, a, p), "predio_longe", chanfro=.2)
    enfeite(c, "PredioCaixa", (x + l * .2, a - 2, z), (l * .3, 2.4, p * .3), "concreto")
    enfeite(c, "Antena", (x - l * .3, a - 2, z), (.12, 4.5, .12), "metal_escuro", eixo=Y)
# Carros e motos largados na fuga. A picape ficou de farol aceso, virada para a entrada.
veiculo(c, "seda", 29.4, 20.5, .1)
veiculo(c, "carro_popular", 45, 25.5, pi - .25, alarme=True, barro=.45)
veiculo(c, "viatura", 51.2, 19.8, .15, luzes=2, barro=.4)
recip(c, "Armas", 2, (53.7, 0, 21.0), -pi / 2, (1.1, 0.5, 0.55), "metal_escuro", ["escopeta", ("cartucho_escopeta", 12), "colete_tatico", "gola_kevlar", "mira_ponto"])
veiculo(c, "picape_velha", 33.4, 28.2, -.28, luzes=1, barro=.9)
veiculo(c, "carro_enferrujado", 22.4, 23.6, pi / 2 + .2, barro=.9)
veiculo(c, "moto_policia", 47.6, 17.6, .7, luzes=2, barro=.3)
veiculo(c, "moto_popular", 26.2, 16.8, -.6, barro=.5)
for x, lado in ((23, 1), (51.5, -1)):
    poste(c, x, 27, lado)
bloco(c, "Cacamba", (20.2, .12, 17.2), (2.3, 1.1, 1.3), "tinta_porta", chanfro=.04)
enfeite(c, "CacambaTampa", (20.2, 1.22, 17.2), (2.36, .07, 1.36), "borracha", rot=(.06, 0, .03))
for i in range(5):  # faixa de contenção
    x = 34.6 + i * 1.7
    bloco(c, "Barreira", (x, 0, 31), (1.6, .82, .5), "concreto", perfil=[(-.28, 0), (-.28, .08), (-.12, .34), (-.08, .82), (.08, .82), (.12, .34), (.28, .08), (.28, 0)], afina=0)
for x, z in ((41, 21), (47.5, 21.8)):
    for r, y, m in ((.3, .03, "lataria"), (.22, .2, "plastico"), (.13, .38, "lataria")):
        enfeite(c, "Cone", (x, y, z), (r, .2, r), m, eixo=Y)
    enfeite(c, "ConeBase", (x, 0, z), (.36, .035, .36), "borracha")
for x, z, a in ((19.2, 31.5, 5.2), (55, 32, 4.6)):  # árvores secas
    bloco(c, "Tronco", (x, 0, z), (.26, a * .55, .26), "madeira", eixo=Y)
    for i in range(7):
        g = i * 2.4
        inc = .45 + (i % 3) * .16
        enfeite(c, "Galho", (x, a * (.3 + i * .035), z), (.09 - i * .006, a * (.5 - i * .03), .09 - i * .006), "madeira", eixo=Y, rot=(inc * cos(g), 0, inc * sin(g)))
for z in (31.8, 32.1):
    enfeite(c, "Fio", (37, 6.3, z - 5), (39, .025, .025), "borracha", eixo=X)
saida = sub("BoxShape3D", f"size = {v3(8, 3, 2)}")
z = no("Saida", "Area3D", c, lugar((37, 1.5, 18)), "collision_layer = 0", "collision_mask = 2", unico=True)
no("Forma", "CollisionShape3D", z, f"shape = {saida}")

# ---------------------------------------------------------------- zumbis
no("Horda", "Node3D", ".", f"script = {script('zumbis/horda')}", unico=True)
zumbi(12.9, 2.2, "lento", "mulher", 8, -pi / 2)          # comendo no corredor, de costas para quem vem do quarto
zumbi(21.2, 1.2, "lento", "operario", 1, pi / 2)
zumbi(20.6, -1.6, "lento", "faminto", 0, .6)             # enfermaria
zumbi(8.4, 9.0, "rastejante", "", 0, 2.2)                # necrotério
zumbi(39.4, -4.6, "lento", "colete", 0, 2.6)             # cozinha
zumbi(23.4, 7.6, "lento", "operario", 1, 1.2)            # garagem
zumbi(39.4, 6.2, "blindado", "", 1, 2.8)                 # recepção
zumbi(34.6, 10.8, "lento", "faminto", 0, 3.6)
zumbi(37.4, 10.4, "lento", "mulher", 8, .4)
zumbi(42.6, 1.4, "lento", "colete", 1, pi / 2)
zumbi(31.4, 23.6, "lento", "operario", 0, .5)            # pátio
zumbi(43.2, 21.4, "corredor", "", 1, 1.0)
zumbi(49.4, 23.6, "gritador", "", 0, 2.4)
zumbi(26.6, 20.6, "lento", "faminto", 8, 1.6)
zumbi(39.6, 28.6, "rastejante", "", 0, .2)
zumbi(24.6, 28.4, "corredor", "", 0, 2.0)
zumbi(52.6, 27.4, "blindado", "", 1, 1.8)

# ---------------------------------------------------------------- sistemas
no("Caminhos", "NavigationRegion3D", ".", f'navigation_mesh = {recurso("res://mundo/hospital/caminhos.tres", "NavigationMesh")}')
nos.append(f'''[node name="Visibilidade" type="Node" parent="." node_paths=PackedStringArray("portao", "exterior")]
script = {script("mundo/construcao/visibilidade")}
portao = NodePath("../Recepcao/Portao")
exterior = NodePath("../Exterior")''')
no("LuzPoste", "OmniLight3D", ".", f"position = {v3(24.5, 5.7, 27)}", "light_color = Color(1, 0.72, 0.42, 1)", "light_energy = 5.0",
   "omni_range = 15.0", "omni_attenuation = 1.1", "distance_fade_enabled = true", "distance_fade_begin = 32.0", f"script = {script('mundo/construcao/luz_falhando')}")
no("LuzEntrada", "OmniLight3D", ".", f"position = {v3(37, 2.75, 14.9)}", "light_color = Color(1, 0.8, 0.58, 1)", "light_energy = 1.6",
   "omni_range = 8.0", "distance_fade_enabled = true", "distance_fade_begin = 28.0")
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
AMB = f'''[sub_resource type="ShaderMaterial" id="ceu"]
shader = {recurso("res://mundo/clima/ceu_tempestade.gdshader", "Shader")}
shader_parameter/manchas = {recurso("res://mundo/materiais/manchas_clima.png", "Texture2D")}

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("ceu")
radiance_size = 1

[sub_resource type="Environment" id="amb"]
background_mode = 2
sky = SubResource("sky")
ambient_light_source = 2
ambient_light_color = Color(0.5, 0.58, 0.64, 1)
ambient_light_energy = 0.42
reflected_light_source = 1
tonemap_mode = 3
glow_enabled = true
glow_intensity = 0.7
glow_strength = 1.05
glow_bloom = 0.04
glow_blend_mode = 1
glow_hdr_threshold = 0.95
fog_enabled = true
fog_light_color = Color(0.2, 0.235, 0.235, 1)
fog_density = 0.011
fog_sky_affect = 0.45
fog_height = 0.6
adjustment_enabled = true
adjustment_contrast = 1.03
adjustment_saturation = 0.9'''
clima = f'''[node name="Clima" type="Node3D" parent="." node_paths=PackedStringArray("ambiente", "sol", "exterior", "raio", "portao")]
unique_name_in_owner = true
script = {script("mundo/clima/clima")}
dados = {recurso("res://mundo/clima/tempestade.tres", "Resource")}
ambiente = NodePath("../Ambiente")
sol = NodePath("../Sol")
exterior = NodePath("../Exterior")
raio = NodePath("../Raio")
portao = NodePath("../Recepcao/Portao")
chao = {mat("chao_molhado")}

[node name="Graficos" type="Node" parent="." node_paths=PackedStringArray("ambiente", "sol")]
unique_name_in_owner = true
script = {script("mundo/clima/graficos")}
ambiente = NodePath("../Ambiente")
sol = NodePath("../Sol")'''
raiz = script("mundo/hospital/hospital")
cab = ["[gd_scene format=3]", "\n".join(f'[ext_resource type="{t}" path="{p}" id="{i}"]' for p, (i, t) in ext.items())]
corpo = [AMB, *subs, f'[node name="Hospital" type="Node3D"]\nscript = {raiz}',
         '[node name="Ambiente" type="WorldEnvironment" parent="."]\nenvironment = SubResource("amb")',
         '[node name="Sol" type="DirectionalLight3D" parent="."]\nrotation = Vector3(-0.95, 0.5, 0)\nlight_color = Color(0.72, 0.81, 0.92, 1)\n'
         'light_energy = 1.0\nshadow_enabled = true\nshadow_blur = 2.0\ndirectional_shadow_mode = 0\ndirectional_shadow_max_distance = 32.0',
         '[node name="Raio" type="DirectionalLight3D" parent="."]\nrotation = Vector3(-0.6, -2.2, 0)\nlight_color = Color(0.78, 0.86, 1, 1)\nlight_energy = 0.0\nsky_mode = 1',
         *nos, clima, fim]
texto = "\n\n".join(cab + corpo)
(RAIZ / "mundo/hospital/hospital.tscn").write_text("\n".join(l for l in texto.split("\n")))
print(len(nos), "nós")
