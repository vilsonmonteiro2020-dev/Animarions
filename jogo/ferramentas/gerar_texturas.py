"""Gera texturas e materiais do cenário (obra própria, CC0).

Uso: python3 ferramentas/gerar_texturas.py   (precisa de numpy e pillow)

Cada superfície tem três imagens que se repetem sem emenda:
  _cor     cor de base (base color)
  _normal  relevo
  _orm     R = sombra dos cantos (AO), G = aspereza, B = metal
"""
from pathlib import Path

import numpy as np
from PIL import Image

SAIDA = Path(__file__).resolve().parent.parent / "mundo" / "materiais"
rng = np.random.default_rng(7)
N = 1024


def ruido(expoente, corte=0.0, esticar=(1, 1)):
    """Ruído de 0 a 1 que se repete sem emenda. esticar alonga em (y, x)."""
    fy = np.fft.fftfreq(N)[:, None] * N * esticar[0]
    fx = np.fft.fftfreq(N)[None, :] * N * esticar[1]
    f = np.hypot(fy, fx)
    f[0, 0] = 1
    filtro = f ** -expoente * (f >= corte)
    filtro[0, 0] = 0
    r = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * filtro).real
    lo, hi = np.percentile(r, [1, 99])
    return np.clip((r - lo) / (hi - lo), 0, 1)


def faixa(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def malha(lado_y, lado_x=None, junta=(1.0, 3.0)):
    """Juntas de uma grade de placas e um número por placa."""
    lado_x = lado_x or lado_y
    borda = np.minimum(np.minimum(xx % lado_x, lado_x - xx % lado_x), np.minimum(yy % lado_y, lado_y - yy % lado_y))
    sorte = rng.uniform(-1, 1, (N // lado_y + 1, N // lado_x + 1))[yy // lado_y, xx // lado_x]
    return 1 - faixa(borda, *junta), sorte


def pintar(base, variacao=0.0):
    return np.array(base, float)[None, None, :] * (1 + np.asarray(variacao)[..., None] * np.ones((N, N, 1)))


def misturar(a, b, m):
    return a * (1 - m[..., None]) + b * m[..., None]


IMPORTAR = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://mundo/materiais/{0}"

[params]

compress/mode=2
compress/normal_map={1}
mipmaps/generate=true
detect_3d/compress_to=0
'''


def gravar(nome, imagem, lado):
    Image.fromarray((np.clip(imagem, 0, 1) * 255).astype(np.uint8)).resize((lado, lado), Image.BOX).save(SAIDA / nome, optimize=True)
    arquivo = SAIDA / (nome + ".import")
    if not arquivo.exists():
        arquivo.write_text(IMPORTAR.format(nome, 1 if nome.endswith("_normal.png") else 2))


def salvar(nome, metros, cor, altura, forca, aspero, metal=0.0, lado=1024, extra="", relevo=""):
    """metros = quanto do mundo a imagem cobre. relevo = usar o relevo de outro material."""
    um = np.ones((N, N))
    cor, altura, aspero, metal = cor * np.ones((N, N, 1)), altura * um, aspero * um, metal * um
    dx = (np.roll(altura, -1, 1) - np.roll(altura, 1, 1)) * forca
    dy = (np.roll(altura, -1, 0) - np.roll(altura, 1, 0)) * forca
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    media = sum(np.roll(altura, (a, b), (0, 1)) for a, b in ((5, 0), (-5, 0), (0, 5), (0, -5))) / 4
    sombra = np.clip(1 - (media - altura) * 1.6, 0.35, 1)
    gravar(f"{nome}_cor.png", cor, lado)
    if not relevo:
        gravar(f"{nome}_normal.png", n * 0.5 + 0.5, 512)
    gravar(f"{nome}_orm.png", np.dstack([sombra, aspero, metal]), 512)
    e = 1 / metros
    (SAIDA / f"{nome}.tres").write_text(f'''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://mundo/materiais/{nome}_cor.png" id="1"]
[ext_resource type="Texture2D" path="res://mundo/materiais/{relevo or nome}_normal.png" id="2"]
[ext_resource type="Texture2D" path="res://mundo/materiais/{nome}_orm.png" id="3"]

[resource]
albedo_texture = ExtResource("1")
metallic = {1.0 if metal.max() > 0 else 0.0}
metallic_texture = ExtResource("3")
metallic_texture_channel = 2
roughness_texture = ExtResource("3")
roughness_texture_channel = 1
normal_enabled = true
normal_texture = ExtResource("2")
ao_enabled = true
ao_light_affect = 0.5
ao_texture = ExtResource("3")
ao_texture_channel = 0
uv1_scale = Vector3({e:g}, {e:g}, {e:g})
{extra}''')


yy, xx = np.mgrid[0:N, 0:N]
mancha, mancha2, medio, fino = ruido(1.7, 3), ruido(1.5, 4), ruido(1.2), ruido(0.3)
escorre = ruido(1.3, 0.8, (1, 0.09))  # riscos verticais de água suja
risco = faixa(ruido(0.9, 6, (0.05, 1)), 0.9, 1.0) * 0.6 + faixa(ruido(0.9, 6, (1, 0.05)), 0.93, 1.0) * 0.4

# As paredes cobrem 4 m: a linha de baixo da imagem é o rodapé, e metro() diz a altura.
metro = (N - 1 - yy) / N * 4.0
rente_chao = 1 - faixa(metro + (mancha - 0.5) * 0.35, 0.0, 0.55)
rente_teto = faixa(metro + (mancha2 - 0.5) * 0.5, 2.1, 2.9)


def sujar(cor, aspero, quanto=1.0):
    """Encardido no pé e no alto da parede, com água escorrida."""
    s = np.clip(rente_chao * 0.6 + rente_teto * (0.18 + 0.75 * faixa(escorre, 0.45, 0.95)) + 0.35 * faixa(escorre, 0.72, 1) * faixa(metro, 0.6, 2.4), 0, 1) * quanto
    return cor * (1 - s[..., None] * np.array([0.55, 0.62, 0.72])), aspero + s * 0.12


# ---- parede: tinta clara em cima, barrado verde-água embaixo, friso e descascados
descasca = faixa(mancha * 0.62 + medio * 0.38 + rente_chao * 0.1, 0.80, 0.83)
beira = faixa(mancha * 0.62 + medio * 0.38 + rente_chao * 0.1, 0.775, 0.80) - descasca
barra = 1 - faixa(metro, 1.235, 1.245)
friso = faixa(metro, 1.23, 1.24) * (1 - faixa(metro, 1.30, 1.31))
rodape = 1 - faixa(metro, 0.115, 0.125)
var = (mancha2 - 0.5) * 0.16 + (fino - 0.5) * 0.05
cor = misturar(pintar([0.74, 0.74, 0.67], var), pintar([0.33, 0.48, 0.45], var), barra)
cor = misturar(cor, pintar([0.17, 0.25, 0.24], var), friso)
cor = misturar(cor, pintar([0.44, 0.415, 0.375], (medio - 0.5) * 0.5 + (fino - 0.5) * 0.2), descasca)
cor = misturar(cor, cor * 1.25, beira * 0.5)
cor = misturar(cor, pintar([0.16, 0.17, 0.17], var), rodape)
asp = 0.62 - barra * 0.22 + descasca * 0.35 + (medio - 0.5) * 0.15
cor, asp = sujar(cor, asp)
salvar("parede_reboco", 4, cor, medio * 0.22 + fino * 0.04 - descasca * 0.55 + rodape * 0.5 + friso * 0.2, 1.8, asp)

# ---- azulejo de parede (20 cm), com rejunte escuro e mesma lógica de sujeira
rej, sorte = malha(64, None, (0.8, 2.6))
quebra = (np.abs(sorte) > 0.94) * 1.0
cor = pintar([0.66, 0.71, 0.69], sorte * 0.045 + (fino - 0.5) * 0.03)
cor = misturar(cor, pintar([0.42, 0.40, 0.37], (medio - 0.5) * 0.5), quebra * (1 - rej))
cor = misturar(cor, pintar([0.24, 0.23, 0.21], (medio - 0.5) * 0.4), rej)
asp = 0.2 + rej * 0.65 + quebra * 0.6 + mancha * 0.15
cor, asp = sujar(cor, asp, 0.95)
salvar("azulejo_parede", 4, cor, sorte * 0.03 - rej * 0.5 - quebra * 0.35 + medio * 0.03, 2.2, asp)

# ---- piso cerâmico da cozinha e do necrotério (25 cm)
rej, sorte = malha(64, None, (0.8, 2.6))
sujo = faixa(mancha, 0.5, 1.0)
cor = pintar([0.47, 0.49, 0.47], sorte * 0.07 + (fino - 0.5) * 0.08) * (1 - 0.5 * sujo[..., None] * np.array([0.8, 0.9, 1.0]))
cor = misturar(cor, pintar([0.17, 0.165, 0.15]), rej)
salvar("azulejo", 4, cor, sorte * 0.03 - rej * 0.5 + medio * 0.03, 2.0, 0.24 + sujo * 0.4 + rej * 0.5, lado=512)

# ---- piso vinílico: placas de 50 cm, gastas no meio, algumas trincadas
junta, sorte = malha(128, None, (0.4, 2.0))
sujo = faixa(mancha, 0.45, 0.95)
trinca = (1 - faixa(np.abs(ruido(1.6) - 0.5), 0.0, 0.006)) * (sorte > 0.45)
raspao = faixa(ruido(0.8, 8, (0.12, 1)), 0.88, 1) * 0.5
xadrez = ((xx // 128 + yy // 128) % 2) * 1.0
cor = misturar(pintar([0.52, 0.53, 0.49], sorte * 0.05 + (fino - 0.5) * 0.1), pintar([0.38, 0.44, 0.42], sorte * 0.05 + (fino - 0.5) * 0.1), xadrez)
cor = cor * (1 - 0.6 * sujo[..., None] * np.array([0.8, 0.88, 1.0])) * (1 - 0.65 * np.maximum(junta, trinca)[..., None]) * (1 - 0.3 * raspao[..., None])
salvar("piso_hospital", 4, cor, medio * 0.08 - junta * 0.35 - trinca * 0.5 + sorte * 0.02, 2.0, 0.27 + sujo * 0.45 + raspao * 0.25 + junta * 0.3)

# ---- forro: placas de 60 cm com furinhos e marcas de goteira
placa, sorte = malha(128, None, (1.5, 5.0))
furo = faixa(ruido(0.35, 90), 0.9, 1.0)
gota = faixa(mancha, 0.80, 0.86) * (1 - 0.6 * faixa(mancha, 0.88, 0.97))
cor = pintar([0.62, 0.62, 0.59], sorte * 0.05 + (fino - 0.5) * 0.05 - furo * 0.25)
cor = cor * (1 - gota[..., None] * np.array([0.35, 0.5, 0.68])) * (1 - 0.6 * placa[..., None])
falta = (sorte > 0.955) * (1 - placa)
cor = misturar(cor, pintar([0.05, 0.05, 0.05]), falta)
salvar("forro", 4.8, cor, -furo * 0.25 - placa * 0.5 - falta * 0.6, 1.6, 0.92, lado=512)

# ---- concreto: manchas, poros e trincas finas
furos = faixa(ruido(0.8, 30), 0.93, 1.0)
trinca = 1 - faixa(np.abs(ruido(1.55) - 0.5), 0.0, 0.005)
umido = 0.7 * faixa(mancha, 0.7, 1.0)
cor = pintar([0.50, 0.49, 0.465], (mancha - 0.5) * 0.22 + (fino - 0.5) * 0.12 - furos * 0.35 - trinca * 0.45) * (1 - 0.38 * umido[..., None])
salvar("concreto", 4, cor, medio * 0.4 + fino * 0.08 - furos * 0.4 - trinca * 0.4, 3.0, 0.88 - umido * 0.32)

# ---- asfalto (o brilho de chuva é feito no shader chao_molhado)
racha = 1 - faixa(np.abs(ruido(1.5) - 0.5), 0.0, 0.009)
remendo = faixa(mancha2, 0.66, 0.68)
pedra = ruido(0.15, 60)
cor = pintar([0.17, 0.17, 0.175], (mancha - 0.5) * 0.4 + (pedra - 0.5) * 0.75 - racha * 0.6 - remendo * 0.35)
salvar("asfalto", 4, cor, pedra * 0.5 - racha * 0.9 + remendo * 0.25, 2.6, 0.9)

# ---- madeira: tábuas de 25 cm com nós
T = 128
tabua = yy // T
onda = ruido(2.1, 0, (1, 0.07))
veio = np.sin((yy * 0.28 + onda * 26 + tabua * 40)) * 0.5 + 0.5
fresta = 1 - faixa(np.minimum(yy % T, T - yy % T), 0.8, 5)
sorte = rng.uniform(-1, 1, 8)[tabua]
fibra = ruido(0.7, 10, (1, 0.06))
gasto = faixa(mancha, 0.6, 0.95)
cor = pintar([0.47, 0.335, 0.215], sorte * 0.2 + (veio - 0.5) * 0.28 + (fibra - 0.5) * 0.35)
cor = misturar(cor, pintar([0.38, 0.35, 0.31], (fibra - 0.5) * 0.4), gasto * 0.6) * (1 - 0.8 * fresta[..., None])
salvar("madeira", 2, cor, veio * 0.12 + fibra * 0.25 - fresta * 0.9, 2.6, 0.68 + gasto * 0.2, lado=512)


# ---- metais pintados e chapas: riscos, ferrugem nas falhas da tinta
def chapa(nome, tom, brilho, ferrugem, metalico, metros=2, extra=""):
    oxido = faixa(mancha * 0.55 + medio * 0.3 + escorre * 0.25, 1.0 - ferrugem, 1.05 - ferrugem)
    borda_oxido = faixa(mancha * 0.55 + medio * 0.3 + escorre * 0.25, 0.93 - ferrugem, 1.0 - ferrugem) - oxido
    c = pintar(tom, (mancha2 - 0.5) * 0.18 + (fino - 0.5) * 0.05 + risco * 0.35)
    c = misturar(c, c * 0.72, borda_oxido)
    c = misturar(c, pintar([0.27, 0.125, 0.06], (medio - 0.5) * 0.9 + (fino - 0.5) * 0.5), oxido)
    c = c * (1 - 0.18 * faixa(escorre, 0.55, 1)[..., None])
    a = brilho + oxido * 0.5 + (mancha2 - 0.5) * 0.18 - risco * 0.12
    salvar(nome, metros, c, medio * 0.05 - oxido * 0.12 + oxido * fino * 0.25 - risco * 0.05, 2.0, a, metalico * (1 - oxido), 512, extra,
           "" if nome == "metal" else "metal")  # as chapas só mudam de cor


chapa("metal", [0.60, 0.63, 0.63], 0.36, 0.05, 0.3)
chapa("metal_escuro", [0.27, 0.285, 0.29], 0.42, 0.13, 0.25)
chapa("lataria", [0.34, 0.075, 0.065], 0.24, 0.07, 0.1)
chapa("lataria_azul", [0.10, 0.17, 0.25], 0.24, 0.07, 0.1)
chapa("lataria_branca", [0.66, 0.67, 0.65], 0.26, 0.05, 0.05)
chapa("tinta_porta", [0.23, 0.345, 0.335], 0.46, 0.06, 0.0)
chapa("porta_vermelha", [0.42, 0.10, 0.08], 0.46, 0.07, 0.0)

# ---- tecido: trama, vincos e manchas amareladas
trama = (np.sin(xx * np.pi / 2) * np.sin(yy * np.pi / 2)) * 0.5 + 0.5
vinco = ruido(1.8, 3)
nodoa = 0.7 * faixa(mancha, 0.82, 0.95)
cor = pintar([0.60, 0.615, 0.575], (vinco - 0.5) * 0.3 + (fino - 0.5) * 0.06) * (1 - nodoa[..., None] * np.array([0.22, 0.34, 0.5]))
salvar("lencol", 2, cor, vinco * 2.2 + trama * 0.04, 2.6, 0.95, lado=512)

# ---- plástico e fórmica encardidos
cor = pintar([0.66, 0.665, 0.62], (mancha2 - 0.5) * 0.12 + (fino - 0.5) * 0.04 - risco * 0.2) * (1 - 0.4 * faixa(mancha, 0.6, 1)[..., None] * np.array([0.7, 0.9, 1.1]))
salvar("plastico", 2, cor, medio * 0.05 - risco * 0.06, 1.5, 0.36 + mancha * 0.25, lado=512)

# ---- fachada distante: 8 m, janelas quebradas e fuligem
ax, ay = xx % 256, yy % 256
janela = (faixa(ax, 60, 63) * (1 - faixa(ax, 193, 196))) * (faixa(ay, 60, 63) * (1 - faixa(ay, 200, 203)))
sorte = rng.uniform(0, 1, (4, 4))[yy // 256, xx // 256]
cruz = janela * np.maximum(1 - faixa(np.abs(ax - 128), 3, 5), 1 - faixa(np.abs(ay - 130), 3, 5))
fuligem = faixa(-(ay - 60) / 60.0, 0, 1) * faixa(ax, 50, 80) * (1 - faixa(ax, 176, 206)) * (sorte > 0.6)
cor = pintar([0.235, 0.23, 0.225], (mancha - 0.5) * 0.4 + (fino - 0.5) * 0.1) * (1 - 0.35 * faixa(escorre, 0.5, 1)[..., None]) * (1 - 0.7 * fuligem[..., None])
vidro = np.where(sorte > 0.45, 1.0, 0.35)
cor = misturar(cor, pintar([0.055, 0.065, 0.075]) * vidro[..., None], janela)
cor = misturar(cor, pintar([0.17, 0.17, 0.165]), cruz * (sorte > 0.3))
salvar("predio_longe", 8, cor, -janela * 0.6 + cruz * 0.2, 2.0, 0.9 - janela * 0.6, lado=512)


# ---- lisos, sem imagem
def liso(nome, cor, aspero, metal=0.0, extra=""):
    (SAIDA / f"{nome}.tres").write_text(f'''[gd_resource type="StandardMaterial3D" format=3]

[resource]
albedo_color = Color({cor[0]}, {cor[1]}, {cor[2]}, 1)
metallic = {metal}
roughness = {aspero}
{extra}''')


liso("borracha", (0.035, 0.035, 0.037), 0.82)
liso("vidro_escuro", (0.02, 0.026, 0.03), 0.07, 0.0, "metallic_specular = 0.8\n")
liso("cromado", (0.62, 0.63, 0.64), 0.22, 0.75)
liso("sangue_seco", (0.13, 0.018, 0.014), 0.3)
liso("lente_farol", (0.62, 0.6, 0.52), 0.12)
liso("lente_vermelha", (0.36, 0.02, 0.015), 0.15)

# ---- mapa cinza de poças e nuvens, usado pelos shaders do clima
Image.fromarray((np.dstack([ruido(1.7), ruido(2.0), ruido(0.9, 4)]) * 255).astype(np.uint8)).resize((512, 512), Image.BOX).save(SAIDA / "manchas_clima.png")
arquivo = SAIDA / "manchas_clima.png.import"
if not arquivo.exists():
    arquivo.write_text(IMPORTAR.format("manchas_clima.png", 2))
print("texturas prontas")
