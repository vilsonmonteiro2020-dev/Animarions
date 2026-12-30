#!/usr/bin/env python3
"""Modela e pinta as armas, munições, peças, materiais e as ferramentas da bancada, em um segundo atlas.

Pistola, rifle, taco, machado, facão, despertador, torno e caixa de ferramentas partem de modelos da
Poly Haven (CC0); revólver, escopeta e o resto são feitos aqui. O cano aponta para +X e o alto é +Y.
As malhas "parte_*" ficam na posição que têm na arma montada, para mexer uma a uma.

Uso, na pasta do jogo (precisa de numpy, Pillow e node):
    python3 ferramentas/gerar_armas.py PASTA_DOS_MODELOS PASTA_DO_MESHOPTIMIZER 2560
"""
from modelagem import *

pecas, vidros, partes = {}, {}, {}


# ------------------------------------------------------------ sólidos que só as armas usam
def triangular(c):
    """Recorta orelhas: serve para contornos com reentrâncias."""
    i, t = list(range(len(c))), []
    cruz = lambda a, b, d: (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
    while len(i) > 3:
        for k in range(len(i)):
            a, b, d = i[k - 1], i[k], i[(k + 1) % len(i)]
            if cruz(c[a], c[b], c[d]) <= 1e-12:
                continue
            if any(cruz(c[a], c[b], c[q]) >= 0 and cruz(c[b], c[d], c[q]) >= 0 and cruz(c[d], c[a], c[q]) >= 0 for q in i if q not in (a, b, d)):
                continue
            t.append((a, b, d)); i.pop(k)
            break
        else:
            raise ValueError("contorno cruzado")
    return np.array(t + [tuple(i)])


def curva(pontos, passos=5, fechada=True):
    """Suaviza um contorno (Catmull-Rom). Ponto com terceiro valor 1 fica como quina."""
    P = [np.array(p[:2], float) for p in pontos]; q = [len(p) > 2 for p in pontos]; n, s = len(P), []
    for k in range(n if fechada else n - 1):
        a, b, c, d = P[k - 1], P[k], P[(k + 1) % n], P[(k + 2) % n]
        if q[k]: a = b
        if q[(k + 1) % n]: d = c
        for t in np.arange(passos) / passos if not (q[k] and q[(k + 1) % n]) else (0,):
            s.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(s)


def placa(m, contorno, grossura, quadro, chanfro=.002, z=0.0, passos=2, escala=None):
    """Contorno no plano XY com espessura em Z e bordas arredondadas."""
    c = np.array(contorno, float)
    if np.sum(c[:, 0] * np.roll(c[:, 1], -1) - np.roll(c[:, 0], -1) * c[:, 1]) < 0:
        c = c[::-1]
    n = len(c); h = grossura / 2; chanfro = min(chanfro, h * .98)
    a, b = c - np.roll(c, 1, 0), np.roll(c, -1, 0) - c
    na, nb = np.stack([a[:, 1], -a[:, 0]], 1), np.stack([b[:, 1], -b[:, 0]], 1)
    na /= np.maximum(np.linalg.norm(na, axis=1, keepdims=True), 1e-9); nb /= np.maximum(np.linalg.norm(nb, axis=1, keepdims=True), 1e-9)
    fora = na + nb; fora /= np.maximum((fora * nb).sum(1, keepdims=True), .5)
    lado = fora / np.maximum(np.linalg.norm(fora, axis=1, keepdims=True), 1e-9)
    meio, tam = (c.min(0) + c.max(0)) / 2, escala or np.ptp(c, axis=0).max()
    uv = lambda p: no_quadro(np.clip((p - meio) / tam * (1, -1) + .5, 0, 1), quadro)
    aneis = [(chanfro * (1 - np.sin(g)), np.cos(g), h - chanfro * (1 - np.cos(g)), np.sin(g)) for g in np.linspace(0, np.pi / 2, passos + 1)]
    # Cada anel: recuo do contorno, peso da normal em Z, altura e peso da normal lateral.
    camadas = [(rec, z + s * alt, s * nz, nl) for s in (1, -1) for rec, nz, alt, nl in (aneis if s == 1 else aneis[::-1])]
    P = [np.column_stack([c - fora * rec, np.full(n, zz)]) for rec, zz, _, _ in camadas]
    N = [np.column_stack([lado * nl, np.full(n, nz)]) for _, _, nz, nl in camadas]
    U = [uv(c - fora * rec) for rec, _, _, _ in camadas]
    i = np.arange(n); k = (i + 1) % n; T = []
    for a_ in range(len(camadas) - 1):
        o, q = a_ * n, (a_ + 1) * n
        T += [np.stack([o + i, q + i, o + k], 1), np.stack([o + k, q + i, q + k], 1)]
    m.por(np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(T))
    t = triangular(c)  # o contorno recuado pode se cruzar em quina fechada; o original, não
    m.por(P[0], np.tile([0, 0, 1.], (n, 1)), U[0], t)
    m.por(P[-1], np.tile([0, 0, -1.], (n, 1)), U[-1], t[:, ::-1])
    return m


def cano(m, perfil, quadro, n=16, centro=(0, 0, 0), tampas=None):
    """Torno deitado ao longo de X."""
    r = deitar(torno(Malha(), [(r_, x) for r_, x in perfil], quadro, n, tampas=tampas))
    p, no, u, t = r.tudo()
    return m.por(p + centro, no, u, t)


def soma(*ms):
    r = Malha()
    for m in ms:
        r.por(*m.tudo())
    return r


def mover(m, d, giro=None):
    p, n, u, t = m.tudo()
    if giro is not None:
        p, n = p @ giro.T, n @ giro.T
    return Malha().por(p + np.array(d, float), n, u, t)


def gz(a):
    return np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])


def gx(a):
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def gy(a):
    return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])


def lados(a, b, r, passos=8):
    return np.stack([a + r * np.cos(np.linspace(0, np.pi, passos)), b + r * np.sin(np.linspace(0, np.pi, passos))], 1)


# ------------------------------------------------------------ texturas
r_rifle = textura("bolt_action_rifle_7_62", 0, 0, 1024)
r_pistola = textura("service_pistol", 1024, 0, 1024)
r_taco = textura("baseball_bat", 0, 1024)
r_machado = textura("wooden_axe_03", 512, 1024)
r_facao = textura("machete", 1024, 1024)
r_relogio = textura("alarm_clock_01", 1536, 1024)
r_torno = textura("bench_vice_01", 0, 2048)
r_caixa = textura("metal_toolbox", 512, 2048)
linha = [(x, y) for y in (1536, 1792) for x in range(0, 2048, 256)] + [(x, y) for y in (2048, 2304) for x in range(1024, 2048, 256)]
vez = iter(linha)


def quadro(img, **k):
    return colar(*next(vez), img.resize((256, 256), Image.LANCZOS), **k)


def liso(cor, forca=.3, sem=1, **k):
    return quadro(gasto(Image.new("RGB", (256, 256), cor), forca, sem), **k)


# Aço oxidado de arma: quase preto, azulado, com o metal claro aparecendo nas marcas de uso.
a = np.array([.115, .122, .135]) * (.80 + .25 * nuvem(256, 256, 26, 61) + .10 * nuvem(256, 256, 4, 62))[..., None]
gasta = np.clip((nuvem(256, 256, 40, 63) * .6 + nuvem(256, 256, 7, 64) * .4 - .66) * 2.4, 0, .55)[..., None]
q_aco = quadro(gasto(Image.fromarray(((a * (1 - gasta) + np.array([.30, .30, .30]) * gasta) * 255).astype("u1")), .16, 65), rug=.36, metal=.85, forca=.8)
Y, X = np.mgrid[0:256, 0:256]
veio = np.sin(Y * .30 + 9 * nuvem(256, 256, 120, 26) + 2.2 * nuvem(256, 256, 24, 27)) * .22 + .45 + .35 * nuvem(40, 256, 5, 25)[:, :1]
nog = np.array([.33, .185, .095]) * (.60 + .55 * veio + .16 * nuvem(256, 256, 3, 28))[..., None]
q_nogueira = quadro(gasto(Image.fromarray((np.clip(nog, 0, 1) * 255).astype("u1")), .22, 66), rug=.46, forca=1.2)
q_polimero = liso((34, 35, 37), .22, 67, rug=.72)
q_latao = liso((184, 146, 76), .25, 68, rug=.30, metal=.9)
q_chumbo = liso((150, 96, 66), .2, 69, rug=.35, metal=.8)
q_cartucho = liso((150, 30, 26), .2, 70, rug=.5)
im, no = material("fabric_leather_01", 256, tinta=(.10, .07, .05))
q_couro = quadro(gasto(im, .3, 71), rug=.62, normal=no)
im, no = material("rough_linen", 256, tinta=(.46, .44, .40))
q_pano = quadro(gasto(im, .45, 72), rug=.96, normal=no)


def papelao(cor, texto, sub):
    def f(d):
        d.rectangle([0, 0, 256, 78], fill=cor); d.rectangle([0, 224, 256, 256], fill=cor)
        escreve(d, (128, 40), "MUNIÇÃO", 34, (240, 236, 224))
        escreve(d, (128, 122), texto, 40, (34, 30, 26)); escreve(d, (128, 166), sub, 21, (70, 62, 52))
        for i in range(5):
            d.rectangle([34 + i * 40, 188, 62 + i * 40, 212], fill=(188, 150, 78))
    return rotulo(256, 256, (206, 186, 146), f, .4, len(texto) + 73)


q_m9 = quadro(papelao((44, 60, 92), "9 mm", "15 cartuchos"), rug=.8)
q_m38 = quadro(papelao((110, 40, 32), ".38", "12 cartuchos"), rug=.8)
q_m12 = quadro(papelao((130, 86, 26), "Cal. 12", "8 cartuchos"), rug=.8)
q_m762 = quadro(papelao((52, 66, 40), "7,62", "10 cartuchos"), rug=.8)
q_fita = liso((126, 130, 134), .3, 78, rug=.42, metal=.15)
im, no = material("rusty_metal_02", 256)
q_sucata = quadro(im, rug=.7, metal=.5, normal=no)
tabua = np.array([.58, .43, .27]) * (.62 + .5 * veio + .14 * nuvem(256, 256, 3, 79))[..., None]
q_tabua = quadro(gasto(Image.fromarray((np.clip(tabua, 0, 1) * 255).astype("u1")), .4, 80), rug=.85)
q_ferro = liso((150, 150, 148), .4, 81, rug=.4, metal=.9)


def alcool(d):
    d.rectangle([0, 0, 256, 70], fill=(24, 84, 150)); escreve(d, (128, 36), "ÁLCOOL", 48, "white")
    escreve(d, (128, 112), "limpeza", 30, (40, 60, 90)); escreve(d, (128, 150), "INFLAMÁVEL", 28, (190, 40, 30))
    d.polygon([(128, 172), (164, 236), (92, 236)], fill=(236, 170, 40)); escreve(d, (128, 216), "!", 36, (30, 30, 30))


q_alcool = quadro(rotulo(256, 256, (226, 232, 238), alcool, .25, 82), rug=.55)
q_vidro_marrom = liso((84, 46, 16), .05, 83, rug=.08)
q_vermelho = liso((210, 24, 18), .0, 84, rug=.25)
q_lente = liso((26, 34, 52), .05, 85, rug=.06)
q_verde = liso((58, 66, 44), .3, 86, rug=.7)
q_azul = liso((36, 74, 128), .3, 87, rug=.55)

# ------------------------------------------------------------ pistola: modelo com peças separadas
NP = "service_pistol_"
corpo = forma("service_pistol", r_pistola, 2600, [NP + "pistol_a", NP + "trigger_a", NP + "hammer_a"])
ferrolho = forma("service_pistol", r_pistola, 1500, [NP + "slide_a"])
pente = forma("service_pistol", r_pistola, 900, [NP + "magazine_loaded"])
p = pente.tudo()[0]
c = corpo.tudo()[0]; f_ = ferrolho.tudo()[0]
print("pistola corpo", c.min(0), c.max(0), "ferrolho", f_.min(0), f_.max(0), "pente", p.min(0), p.max(0))
# O modelo traz o pente ao lado da arma; aqui ele entra no cabo.
pente = mover(pente, (.0785, -.004, 0))
partes["pistola_corpo"], partes["pistola_ferrolho"], partes["pistola_pente"] = corpo, ferrolho, pente
pecas["pistola"] = soma(corpo, ferrolho)

# ------------------------------------------------------------ rifle de ferrolho
NR = "bolt_action_rifle_7_62"
corpo = forma(NR, r_rifle, 4200, [NR, NR + "_trigger"])
ferrolho = forma(NR, r_rifle, 1100, [NR + "_bolt_a", NR + "_bolt_b"])
c = corpo.tudo()[0]; f_ = ferrolho.tudo()[0]
print("rifle corpo", c.min(0), c.max(0), "ferrolho", f_.min(0), f_.max(0))
partes["rifle_corpo"], partes["rifle_ferrolho"] = corpo, ferrolho
pecas["rifle"] = soma(corpo, ferrolho)

# ------------------------------------------------------------ revólver
EB, ET = .055, .043  # eixo do cano e do tambor
m = Malha()
placa(m, curva([(-.024, .062), (-.027, .046), (-.021, .030), (-.025, .010, 1), (.010, .010, 1), (.0105, .0735, 1), (-.012, .0735, 1)], 3), .021, q_aco, .003)
placa(m, [(.008, .010), (.060, .010), (.068, .018), (.068, .0232), (.008, .0232)], .021, q_aco, .003)   # embaixo do tambor
placa(m, [(.008, .0640), (.068, .0640), (.068, .0735), (.008, .0735)], .015, q_aco, .0025)               # ponte de cima
placa(m, [(.0545, .018), (.070, .020), (.074, .066), (.070, .0735), (.0545, .0735)], .021, q_aco, .003)
cano(m, [(.0105, .066), (.0100, .146), (.0092, .149), (.0055, .149), (.0055, .125), (0, .125)], q_aco, 18, (0, EB, 0))
placa(m, [(.066, .0625), (.148, .0625), (.146, .0690), (.066, .0725)], .0065, q_aco, .0012)              # nervura
placa(m, curva([(.118, .068, 1), (.146, .068, 1), (.143, .0785, 1), (.137, .0785, 1)], 3), .0028, q_aco, .0006)  # massa de mira
placa(m, [(-.012, .072), (.000, .072), (.000, .0775), (-.010, .0775)], .010, q_aco, .001)
cano(m, [(0, .068), (.0060, .068), (.0060, .122), (.0045, .126), (0, .126)], q_aco, 12, (0, .0385, 0))    # haste do extrator
a = np.linspace(0, 1, 15)
g_x, g_y = -.006 + .052 * a, .010 - .031 * np.sin(np.pi * np.clip(a, 0, 1)) ** .62
fita(m, np.stack([g_x, g_y, 0 * a], 1), .0075, .0028, q_aco, (0, 0, 1))
placa(m, curva([(.018, .012, 1), (.024, .012, 1), (.021, -.002), (.0245, -.013), (.021, -.0135), (.0165, -.002)], 3), .005, q_aco, .0015)
placa(m, curva([(-.019, .032, 1), (-.026, .014), (-.040, -.022), (-.056, -.048), (-.050, -.060), (-.026, -.062), (-.018, -.050), (-.013, -.022), (-.004, .004), (-.003, .022, 1)], 5), .030, q_nogueira, .0105, passos=4)
for s_ in (-1, 1):
    placa(m, [(-.0285 + .005 * np.cos(t), -.016 + .005 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 9)[:-1]], .0012, q_latao, .0004, z=s_ * .0152)
partes["revolver_corpo"] = m
m = Malha()
g = np.linspace(0, 2 * np.pi, 49)[:-1]
raio = .0190 - .0034 * np.clip(np.cos(g * 6) - .35, 0, 1) / .65
corpo_t = Malha(); placa(corpo_t, np.stack([raio * np.cos(g), raio * np.sin(g)], 1), .036, q_aco, .0018)
m = mover(corpo_t, (.0325, ET, 0), gy(np.pi / 2))
cheio = Malha(); placa(cheio, np.stack([.0192 * np.cos(g), .0192 * np.sin(g)], 1), .013, q_aco, .0008)
m = soma(m, mover(cheio, (.0185, ET, 0), gy(np.pi / 2)))
for k in range(6):
    an = k * np.pi / 3 + np.pi / 6
    cano(m, [(0, .0108), (.0052, .0108), (.0052, .0125)], q_latao, 10, (0, ET + .0117 * np.sin(an), .0117 * np.cos(an)), tampas=q_latao)
partes["revolver_tambor"] = m
m = Malha()
placa(m, curva([(-.020, .058, 1), (-.010, .060, 1), (-.012, .074), (-.020, .083), (-.030, .084), (-.029, .080), (-.020, .076)], 3), .0065, q_aco, .0016)
partes["revolver_cao"] = m
pecas["revolver"] = soma(*(partes["revolver_" + k] for k in ("corpo", "tambor", "cao")))

# ------------------------------------------------------------ escopeta de bomba
m = Malha()
placa(m, curva([(-.100, .036, 1), (-.098, .060), (-.088, .070, 1), (.095, .070, 1), (.100, .066, 1), (.100, .016, 1), (.092, .010, 1), (-.070, .010, 1), (-.092, .018)], 4), .037, q_aco, .013, passos=6)
placa(m, [(-.084, .0692), (.092, .0692), (.092, .0710), (-.084, .0710)], .0075, q_polimero, .0004)      # faixa fosca que guia o olho
# Costas da caixa, que ficam na cara de quem mira: tampa, ferrolho redondo, trilhos e trava de polegar.
tras = Malha()
placa(tras, curva([(-.0125, .043, 1), (.0125, .043, 1), (.0125, .057), (.0085, .0645), (0, .0668), (-.0085, .0645), (-.0125, .057)], 4), .006, q_polimero, .0012)
m.por(*mover(tras, (-.0985, 0, 0), gy(np.pi / 2)).tudo())
cano(m, [(0, -.1062), (.0030, -.1060), (.0054, -.1050), (.0066, -.1030), (.0066, -.099)], q_ferro, 18, (0, .0575, 0))
for s_ in (-1, 1):
    placa(m, [(-.1040, .0440), (-.0980, .0440), (-.0980, .0600), (-.1030, .0600)], .0026, q_ferro, .0008, z=s_ * .0095)
placa(m, curva([(-.100, .0475, 1), (-.100, .036, 1), (-.150, .020, 1), (-.150, .0265), (-.140, .0325), (-.118, .0415)], 3), .0135, q_aco, .0025)   # rabicho sobre a madeira
for k in range(6):
    placa(m, [(-.1075 - k * .0022, .0455 - k * .0010), (-.1062 - k * .0022, .0461 - k * .0010), (-.1062 - k * .0022, .0420), (-.1075 - k * .0022, .0420)], .0085, q_ferro, .0004)
placa(m, [(.000, .030), (.062, .030), (.062, .052), (.000, .052)], .0368, q_ferro, .0004)               # janela de ejeção
cano(m, [(.0125, .098), (.0118, .13), (.0112, .505), (.0092, .506), (.0092, .45), (0, .45)], q_aco, 18, (0, .055, 0))
cano(m, [(.0122, .098), (.0122, .405), (.0132, .408), (.0132, .430), (.0100, .438), (0, .438)], q_aco, 16, (0, .028, 0))
placa(m, [(.384, .026), (.404, .026), (.404, .057), (.384, .057)], .012, q_aco, .002)                   # abraçadeira
cano(m, [(0, .494), (.0030, .494), (.0036, .497), (.0030, .500), (0, .500)], q_latao, 10, (0, .0695, 0))
fita(m, np.stack([-.058 + .062 * a, .011 - .034 * np.sin(np.pi * a) ** .62, 0 * a], 1), .010, .0030, q_aco, (0, 0, 1))
placa(m, curva([(-.036, .012, 1), (-.028, .012, 1), (-.032, -.002), (-.028, -.014), (-.032, -.0145), (-.038, -.002)], 3), .006, q_aco, .0018)
placa(m, curva([(-.088, .044, 1), (-.088, .012, 1), (-.120, -.004), (-.168, -.022), (-.250, -.050), (-.395, -.082), (-.408, -.076), (-.412, -.020), (-.408, .034), (-.396, .038), (-.300, .030), (-.200, .022), (-.150, .024), (-.112, .036)], 4), .036, q_nogueira, .014, passos=4)
placa(m, curva([(-.404, -.080), (-.420, -.080), (-.424, -.020), (-.420, .036), (-.404, .036), (-.407, -.020)], 3), .034, q_polimero, .006)
partes["escopeta_corpo"] = m
m = Malha()
perfil = [(.0135, .205), (.0205, .207)]
for k in range(9):
    x_ = .212 + k * .0150
    perfil += [(.0232, x_), (.0232, x_ + .0085), (.0212, x_ + .0100), (.0212, x_ + .0135)]
perfil += [(.0215, .350), (.0135, .353)]
cano(m, perfil, q_nogueira, 20, (0, .030, 0))
for s_ in (-1, 1):
    placa(m, [(.090, .024), (.210, .024), (.210, .031), (.090, .031)], .0022, q_aco, .0004, z=s_ * .0135)
partes["escopeta_bomba"] = m
pecas["escopeta"] = soma(partes["escopeta_corpo"], partes["escopeta_bomba"])

# ------------------------------------------------------------ peças que se instalam
m = Malha()
cano(m, [(.0062, -.010), (.0085, -.010), (.0085, .000), (.0150, .002), (.0160, .005), (.0160, .124), (.0148, .128), (.0060, .128), (.0060, .10), (0, .10)], q_polimero, 20)
for x_ in (.018, .108):
    cano(m, [(.0160, x_), (.0164, x_ + .001), (.0164, x_ + .005), (.0160, x_ + .006)], q_aco, 20)
partes["silenciador"] = m
m = Malha()  # mira de ponto vermelho: trilho, corpo e aro
placa(m, [(-.024, 0), (.024, 0), (.024, .005), (-.024, .005)], .020, q_aco, .0012)
placa(m, curva([(-.022, .005, 1), (.020, .005, 1), (.019, .011, 1), (-.020, .011, 1)], 3), .016, q_polimero, .0015)
cano(m, [(.0118, -.021), (.0142, -.021), (.0146, -.019), (.0146, .017), (.0142, .021), (.0118, .021), (.0112, .010), (.0112, -.010), (.0118, -.021)], q_polimero, 22, (0, .0235, 0))
cano(m, [(0, 0), (.0042, 0), (.0042, .006), (.0036, .007), (0, .007)], q_aco, 12, (0, 0, 0))
p_, n_, u_, t_ = m.tudo(); corte = len(p_) - 0
partes["mira_ponto"] = m
vidros["parte_mira_ponto"] = cano(Malha(), [(0, .012), (.0114, .0125)], q_lente, 18, (0, .0235, 0))
m = Malha()
cano(m, [(0, -.038), (.0100, -.038), (.0108, -.036), (.0108, .014), (.0140, .022), (.0142, .036), (.0122, .037), (.0122, .032), (0, .032)], q_polimero, 18, tampas=q_ferro)
for x_ in (-.028, -.020, -.012):
    cano(m, [(.0108, x_), (.0113, x_ + .001), (.0113, x_ + .003), (.0108, x_ + .004)], q_aco, 18)
placa(m, [(-.012, .009), (.012, .009), (.012, .0155), (-.012, .0155)], .014, q_aco, .001)
partes["lanterna"] = m
m = Malha()  # pente comprido, no lugar e na inclinação do pente da pistola
placa(m, curva([(-.0145, .050, 1), (.0110, .050, 1), (.0140, -.030), (.0140, -.110, 1), (-.0130, -.110, 1), (-.0135, -.030)], 3), .0172, q_aco, .0025)
placa(m, curva([(-.0170, -.108, 1), (.0190, -.108, 1), (.0190, -.117, 1), (-.0170, -.117, 1)], 3), .021, q_polimero, .002)
for k in range(4):
    for s_ in (-1, 1):
        placa(m, [(-.004 + .003 * np.cos(t), -.03 - .018 * k + .003 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 7)[:-1]], .0008, q_latao, .0003, z=s_ * .0086)
partes["carregador_estendido"] = m
m = Malha()  # apoio de mão, preso por baixo
placa(m, [(-.030, -.003), (.030, -.003), (.030, .004), (-.030, .004)], .022, q_polimero, .0015)
placa(m, curva([(.026, -.002, 1), (-.024, -.002, 1), (-.026, -.012), (-.010, -.046), (.004, -.052), (.012, -.046), (.014, -.030), (.022, -.012)], 4), .024, q_polimero, .008, passos=3)
partes["empunhadura"] = m
m = Malha()  # chapa afiada, amarrada no fio da lâmina
placa(m, curva([(-.085, -.010, 1), (-.080, -.016), (.070, -.018), (.088, -.004), (.084, .012, 1), (-.085, .012, 1)], 3), .0034, q_ferro, .0014)
for x_ in (-.062, -.005, .050):
    almofada(m, (x_, -.001, 0), (.018, .034, .0075), .0025, q_fita, div=3, mole=.0004, sem=x_ * 90)
partes["lamina_reforcada"] = m
for k in ("silenciador", "mira_ponto", "lanterna", "carregador_estendido", "empunhadura", "lamina_reforcada"):
    pecas[k] = partes[k]
vidros["mira_ponto"] = vidros["parte_mira_ponto"]

# ------------------------------------------------------------ munição
def caixinha(w, h, f, q):
    m = Malha()
    almofada(m, (0, h / 2, 0), (w, h, f), .0012, q_pano, {"frente": q, "tras": q, "cima": q, "baixo": q, "lado": q}, 1)
    return m


def bala(r, l, rp, lp, aba=1.0):
    m = Malha()
    cano(m, [(0, 0), (r * aba, 0), (r * aba, .0012), (r * .9, .0018), (r, .0026), (r, l)], q_latao, 12)
    return cano(m, [(rp, l), (rp, l + lp * .45), (rp * .72, l + lp * .8), (rp * .25, l + lp), (0, l + lp)], q_chumbo, 12)


def solta(m, b, lugar, an):
    return m.por(*mover(b, lugar, gy(an)).tudo())


b9, b38, b762 = bala(.0050, .019, .0045, .010), bala(.0050, .029, .0046, .010, 1.12), bala(.0062, .042, .0040, .024)
c12 = Malha()
cano(c12, [(0, 0), (.0115, 0), (.0115, .0015), (.0102, .002), (.0102, .014)], q_latao, 14)
cano(c12, [(.0101, .014), (.0101, .058), (.0085, .060), (0, .0595)], q_cartucho, 14)
for nome, cx, q, b, r in (("municao_pistola", (.086, .034, .052), q_m9, b9, .005), ("municao_revolver", (.094, .038, .052), q_m38, b38, .0055),
                          ("municao_rifle", (.092, .050, .080), q_m762, b762, .0062), ("cartucho_escopeta", (.100, .064, .072), q_m12, c12, .0115)):
    m = caixinha(*cx, q)
    for i, an in enumerate((.35, -.6, 1.25)):
        solta(m, b, (-.03 + .028 * i, r, cx[2] / 2 + .016 + .010 * (i % 2)), an)
    pecas[nome] = m
capsula = Malha(); cano(capsula, [(.0032, .001), (.0032, 0), (.0050, 0), (.0050, .0012), (.0044, .0018), (.0049, .0026), (.0049, .019), (.0042, .019), (.0042, .004), (0, .004)], q_latao, 10)
partes["capsula"] = capsula
partes["cartucho"] = c12
partes["bala"] = b38

# ------------------------------------------------------------ corpo a corpo: cabo para -X, ponta para +X
def comprida(nome, r, alvo, inverte=False, vira=False):
    """Deita ao longo de X. O modelo vem em pé (Y) ou para a frente (Z)."""
    p, n, u, t = forma(nome, r, alvo).tudo()
    e = np.ptp(p, axis=0).argmax()
    R = gz(-np.pi / 2) if e == 1 else gy(np.pi / 2)
    p, n = p @ R.T, n @ R.T
    if inverte:
        p, n = p * (-1, 1, -1), n * (-1, 1, -1)
    if vira:
        p, n = p @ gx(vira).T, n @ gx(vira).T
    print(nome, p.min(0).round(3), p.max(0).round(3))
    return Malha().por(p, n, u, t)


pecas["taco"] = comprida("baseball_bat", r_taco, 1100)
pecas["machado"] = comprida("wooden_axe_03", r_machado, 1600, vira=np.pi / 2)
pecas["facao"] = comprida("machete", r_facao, 1500, vira=np.pi / 2)

# ------------------------------------------------------------ para arremessar
def garrafa(liquido, pano):
    m = Malha()
    if liquido:
        torno(m, [(.004, .006), (.0275, .006), (.0285, .012), (.0285, .105), (0, .105)], q_chumbo)
    torno(m, [(.0312, .040), (.0312, .095)], q_verde if not pano else q_pano, 18)
    if pano:  # tira de pano saindo do gargalo
        almofada(m, (0, .236, 0), (.017, .030, .017), .007, q_pano, div=4, mole=.0015, sem=2)
        fita(m, [(0, .246, 0), (.012, .256, .004), (.026, .250, .008), (.034, .232, .011), (.037, .208, .013)], .022, .003, q_pano, (0, .3, .95))
    v = torno(Malha(), [(0, .003), (.024, 0), (.0305, .006), (.0305, .125), (.0285, .145), (.017, .172), (.0135, .188), (.0130, .218), (.0150, .220), (.0150, .230), (.0125, .232)], q_vidro_marrom, 18)
    return m, v


pecas["garrafa_vidro"], vidros["garrafa_vidro"] = garrafa(False, False)
pecas["molotov"], vidros["molotov"] = garrafa(True, True)
m = forma("alarm_clock_01", r_relogio, 2200)
p, n, u, t = m.tudo(); m = Malha().por(p @ gy(-np.pi / 2).T, n @ gy(-np.pi / 2).T, u, t)
pecas["despertador"] = m

# ------------------------------------------------------------ materiais da bancada
m = Malha()
almofada(m, (0, .006, 0), (.16, .003, .11), .001, q_sucata, div=2, giro=gx(.05) @ gz(.04))
almofada(m, (.02, .016, .01), (.13, .003, .07), .001, q_sucata, div=2, giro=gy(.7) @ gx(-.12))
almofada(m, (-.03, .020, -.01), (.018, .018, .13), .002, q_ferro, div=2, giro=gy(.4))
cano(m, [(.008, -.06), (.011, -.06), (.011, .05), (.008, .05)], q_sucata, 12, (.01, .030, .02))
for i in range(5):
    cano(m, [(0, 0), (.007, 0), (.007, .004), (.0035, .004), (.0035, .022), (0, .022)], q_ferro, 6, (-.05 + .021 * i, .028 + .004 * (i % 2), -.03 + .015 * (i % 3)))
pecas["sucata"] = m
m = torno(Malha(), [(.026, 0), (.050, 0), (.050, .048), (.026, .048), (.026, 0)], q_fita, 28)
torno(m, [(.0255, .001), (.0275, .001), (.0275, .047), (.0255, .047), (.0255, .001)], q_tabua, 24)
fita(m, [(.050, .024, 0), (.052, .024, .02), (.050, .024, .042), (.044, .024, .058)], .048, .0008, q_fita, (0, 1, 0))
pecas["fita"] = m
m = Malha()
for i, (w, f__) in enumerate(((.20, .15), (.19, .14), (.185, .135))):
    almofada(m, (.004 * i, .007 + .013 * i, -.003 * i), (w, .013, f__), .006, q_pano, div=7, mole=.0022, sem=i * 3)
pecas["pano"] = m
m = Malha()
for i, (z_, y_, a_) in enumerate(((-.045, .010, .02), (.040, .010, -.05), (-.005, .029, .12))):
    almofada(m, (0, y_, z_), (.46 - .03 * i, .018, .075), .0025, q_tabua, div=2, giro=gy(a_))
pecas["madeira"] = m
m = Malha()  # mola, porcas, engrenagem e parafusos numa latinha
torno(m, [(0, 0), (.045, 0), (.047, .002), (.047, .026), (.0455, .026), (.0455, .003), (0, .003)], q_verde, 22)
for i in range(6):
    an = i * 1.05
    cano(m, [(0, 0), (.006, 0), (.006, .004), (.003, .004), (.003, .024), (0, .024)], q_ferro, 6, (-.012 + .020 * np.cos(an), .012 + .003 * (i % 3), .022 * np.sin(an)))
e = np.linspace(0, 10 * np.pi, 70)
fita(m, np.stack([-.022 + .044 * e / e[-1], .024 + .007 * np.cos(e), .004 + .007 * np.sin(e)], 1), .0016, .0016, q_aco)
gr = np.linspace(0, 2 * np.pi, 61)[:-1]; rr = .017 + .0025 * np.sign(np.sin(gr * 10))
eng = Malha(); placa(eng, np.stack([rr * np.cos(gr), rr * np.sin(gr)], 1), .005, q_latao, .0008)
m.por(*mover(eng, (.012, .029, -.014), gx(np.pi / 2 - .4)).tudo())
pecas["pecas"] = m
m = torno(Malha(), [(0, 0), (.032, 0), (.035, .004), (.035, .118), (.030, .134), (.015, .144)], q_azul, 20)
torno(m, [(.0353, .020), (.0353, .108)], q_alcool, 20)
torno(m, [(.015, .143), (.0165, .144), (.0165, .164), (.014, .167), (0, .167)], q_polimero, 16)
pecas["alcool"] = m

# ------------------------------------------------------------ ferramentas que enfeitam a bancada
partes["torno_bancada"] = forma("bench_vice_01", r_torno, 1300)
partes["caixa_ferramentas"] = forma("metal_toolbox", r_caixa, 1600, pular=("metal_toolbox_handle_latch_l", "metal_toolbox_handle_latch_r", "metal_toolbox_handle"))

# ------------------------------------------------------------ gravação
saida = Gravador()
for nome, m in sorted(pecas.items()):
    saida.malha(nome, [m.tudo()] + ([vidros[nome].tudo()] if nome in vidros else []))
for nome, m in sorted(partes.items()):
    v = "parte_" + nome
    saida.malha(v, [m.tudo()] + ([vidros[v].tudo()] if v in vidros else []), centrar=False)
saida.salvar(SAIDA / "armas.glb")
salvar_texturas("armas")
