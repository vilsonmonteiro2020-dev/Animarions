"""Modela o 4x4 laranja (veiculos/modelos/jipe_trilha.glb) e assa as texturas dele.

Uso: python modelar_jipe.py PASTA_DE_SAIDA [lado_da_textura] [amostras]   (precisa do pacote bpy)

A frente fica em +Y aqui e vira -Z na Godot. Medidas em metros, chão em z = 0.
Peças que saem separadas: carroceria, vidros, cabine, volante e roda (uma só, repetida cinco vezes).
Sem marca, logotipo nem a grade registrada de nenhum fabricante.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

SAIDA = Path(sys.argv[1])
LADO = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
AMOSTRAS = int(sys.argv[3]) if len(sys.argv) > 3 else 24
EIXO = 1.23          # meia distância entre eixos
RAIO = 0.47          # pneu
BITOLA = 0.80        # centro da roda até o meio do carro

bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
GRUPO = {"nome": "carroceria"}
PECAS: dict[str, list] = {}


# --- Materiais ---------------------------------------------------------------

def material(nome, cor, aspero, metal=0.0, grao=0.0, escala=300.0, quina=0.004, variacao=0.0):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    nos, liga = m.node_tree.nodes, m.node_tree.links
    b = nos["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*cor, 1.0)
    b.inputs["Roughness"].default_value = aspero
    b.inputs["Metallic"].default_value = metal
    chanfro = nos.new("ShaderNodeBevel")
    chanfro.samples = 6
    chanfro.inputs["Radius"].default_value = quina
    normal = chanfro.outputs["Normal"]
    onde = nos.new("ShaderNodeTexCoord").outputs["Object"]
    if grao > 0.0:
        ruido = nos.new("ShaderNodeTexNoise")
        ruido.inputs["Scale"].default_value = escala
        liga.new(onde, ruido.inputs["Vector"])
        relevo = nos.new("ShaderNodeBump")
        relevo.inputs["Strength"].default_value = grao
        relevo.inputs["Distance"].default_value = 0.002
        liga.new(ruido.outputs["Fac"], relevo.inputs["Height"])
        liga.new(normal, relevo.inputs["Normal"])
        normal = relevo.outputs["Normal"]
    liga.new(normal, b.inputs["Normal"])
    if variacao > 0.0:
        nuvem = nos.new("ShaderNodeTexNoise")
        nuvem.inputs["Scale"].default_value = 9.0
        nuvem.inputs["Detail"].default_value = 8.0
        liga.new(onde, nuvem.inputs["Vector"])
        mistura = nos.new("ShaderNodeMix")
        mistura.data_type = "RGBA"
        mistura.inputs["A"].default_value = (*[c * (1.0 - variacao) for c in cor], 1.0)
        mistura.inputs["B"].default_value = (*[min(c * (1.0 + variacao) + 0.01, 1.0) for c in cor], 1.0)
        liga.new(nuvem.outputs["Fac"], mistura.inputs["Factor"])
        liga.new(mistura.outputs["Result"], b.inputs["Base Color"])
    return m


LARANJA = material("laranja", (0.90, 0.36, 0.006), 0.16, 0.0, variacao=0.03, quina=0.006)
PRETO = material("preto_fosco", (0.017, 0.017, 0.018), 0.62, 0.0, 0.35, 420.0, variacao=0.15)
TETO = material("teto", (0.022, 0.022, 0.024), 0.48, 0.0, 0.25, 600.0, quina=0.010, variacao=0.1)
ACO = material("aco_preto", (0.022, 0.023, 0.025), 0.40, 0.35, 0.12, 200.0, variacao=0.15)
SOMBRA = material("sombra", (0.006, 0.006, 0.006), 0.9)
CROMO = material("cromo", (0.62, 0.64, 0.66), 0.14, 1.0)
ESPELHO = material("espelho", (0.15, 0.16, 0.175), 0.10, 1.0)
CINZA = material("cinza", (0.16, 0.165, 0.17), 0.45, 0.6, variacao=0.1)
VERMELHO = material("vermelho", (0.55, 0.012, 0.010), 0.32)
LANTERNA = material("lanterna", (0.62, 0.015, 0.012), 0.12)
FAROL = material("farol", (0.80, 0.84, 0.88), 0.08, 0.2)
AMBAR = material("ambar", (0.90, 0.30, 0.02), 0.15)
BORRACHA = material("borracha", (0.020, 0.019, 0.018), 0.82, 0.0, 0.5, 160.0, 0.003, 0.35)
COURO = material("couro", (0.030, 0.029, 0.030), 0.55, 0.0, 0.55, 260.0, 0.012, 0.2)
TECIDO = material("tecido", (0.075, 0.076, 0.080), 0.90, 0.0, 0.7, 700.0, 0.010, 0.2)
PAINEL = material("painel", (0.028, 0.028, 0.030), 0.66, 0.0, 0.5, 520.0, 0.006, 0.1)
CARPETE = material("carpete", (0.030, 0.029, 0.028), 0.96, 0.0, 0.9, 800.0, variacao=0.3)
TELA = material("tela", (0.012, 0.018, 0.024), 0.08)
MARCADOR = material("marcador", (0.78, 0.78, 0.74), 0.4)
VIDRO = material("vidro", (0.02, 0.03, 0.03), 0.05)


# --- Formas ------------------------------------------------------------------

def guardar(nome, malha, mat, chanfra=0.0, partes=2, liso=35.0):
    o = bpy.data.objects.new(nome, malha)
    cena.collection.objects.link(o)
    malha.materials.append(mat)
    if chanfra > 0.0:
        m = o.modifiers.new("chanfro", "BEVEL")
        m.width = chanfra
        m.segments = partes
        m.limit_method = "ANGLE"
        m.angle_limit = math.radians(38)
        m.harden_normals = False
    o["liso"] = liso
    PECAS.setdefault(GRUPO["nome"], []).append(o)
    return o


def malha(nome, pontos, faces):
    m = bpy.data.meshes.new(nome)
    m.from_pydata([tuple(p) for p in pontos], [], faces)
    m.validate()
    b = bpy.context
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(m)
    bm.free()
    return m


def caixa(nome, centro, lados, mat, chanfra=0.008, giro=None, afina=(1.0, 1.0), partes=2):
    """Caixa. afina encolhe o topo em x e y."""
    x, y, z = [l * 0.5 for l in lados]
    p = [Vector((sx * x * (afina[0] if sz > 0 else 1), sy * y * (afina[1] if sz > 0 else 1), sz * z))
         for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    if giro is not None:
        p = [giro @ v for v in p]
    c = Vector(centro)
    f = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return guardar(nome, malha(nome, [v + c for v in p], f), mat, chanfra, partes)


def gira(eixo, graus):
    return Matrix.Rotation(math.radians(graus), 3, eixo)


def placa(nome, contorno, furos, leva, grossa, mat, chanfra=0.0, partes=1):
    """Chapa recortada: contorno e furos em 2D, leva(u, v, w) devolve o lugar; w vai de 0 a grossa."""
    aneis = [contorno] + list(furos)
    planos = [Vector((u, v, 0.0)) for a in aneis for u, v in a]
    tris = tessellate_polygon([[Vector((u, v, 0.0)) for u, v in a] for a in aneis])
    n = len(planos)
    p = [leva(v.x, v.y, 0.0) for v in planos] + [leva(v.x, v.y, grossa) for v in planos]
    f = [tuple(t) for t in tris] + [tuple(i + n for i in reversed(t)) for t in tris]
    base = 0
    for a in aneis:
        k = len(a)
        for i in range(k):
            j = (i + 1) % k
            f.append((base + i, base + j, base + j + n, base + i + n))
        base += k
    m = malha(nome, p, f)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.dissolve_limit(bm, angle_limit=0.01, verts=bm.verts, edges=bm.edges)
    bm.to_mesh(m)
    bm.free()
    return guardar(nome, m, mat, chanfra, partes)


def redondo(pontos, raio, partes=4):
    """Arredonda os cantos de um contorno 2D."""
    saida = []
    n = len(pontos)
    for i, p in enumerate(pontos):
        a, c, b = Vector(pontos[i - 1]), Vector(p), Vector(pontos[(i + 1) % n])
        r = min(raio, (a - c).length * 0.45, (b - c).length * 0.45)
        de, ate = c + (a - c).normalized() * r, c + (b - c).normalized() * r
        for k in range(partes + 1):
            t = k / partes
            saida.append(tuple(de * (1 - t) ** 2 + c * 2 * t * (1 - t) + ate * t * t))
    return saida


def tubo(nome, caminho, raio, mat, lados=10, curva=0.05, fecha=False, passos=4):
    """Tubo ao longo de pontos 3D, com as curvas arredondadas."""
    pts = [Vector(p) for p in caminho]
    suave = []
    n = len(pts)
    for i, c in enumerate(pts):
        if not fecha and i in (0, n - 1):
            suave.append(c)
            continue
        a, b = pts[i - 1], pts[(i + 1) % n]
        r = min(curva, (a - c).length * 0.45, (b - c).length * 0.45)
        de, ate = c + (a - c).normalized() * r, c + (b - c).normalized() * r
        for k in range(passos + 1):
            t = k / passos
            suave.append(de * (1 - t) ** 2 + c * 2 * t * (1 - t) + ate * t * t)
    n = len(suave)
    verts, faces = [], []
    lado = None
    for i, c in enumerate(suave):
        antes = suave[i - 1] if i > 0 or fecha else c
        depois = suave[(i + 1) % n] if i < n - 1 or fecha else c
        t = (depois - antes).normalized()
        if lado is None:
            lado = t.orthogonal().normalized()
        lado = (lado - t * lado.dot(t)).normalized()
        cima = t.cross(lado)
        for k in range(lados):
            ang = math.tau * k / lados
            verts.append(c + lado * math.cos(ang) * raio + cima * math.sin(ang) * raio)
    for i in range(n if fecha else n - 1):
        j = (i + 1) % n
        for k in range(lados):
            m = (k + 1) % lados
            faces.append((i * lados + k, i * lados + m, j * lados + m, j * lados + k))
    if not fecha:
        faces.append(tuple(range(lados)))
        faces.append(tuple(reversed(range((n - 1) * lados, n * lados))))
    return guardar(nome, malha(nome, verts, faces), mat)


def cilindro(nome, de, ate, raio, mat, lados=16, chanfra=0.0, raio2=None):
    de, ate = Vector(de), Vector(ate)
    t = (ate - de).normalized()
    u = t.orthogonal().normalized()
    w = t.cross(u)
    raio2 = raio if raio2 is None else raio2
    p = []
    for c, r in ((de, raio), (ate, raio2)):
        p += [c + (u * math.cos(math.tau * k / lados) + w * math.sin(math.tau * k / lados)) * r for k in range(lados)]
    f = [(k, (k + 1) % lados, (k + 1) % lados + lados, k + lados) for k in range(lados)]
    f += [tuple(range(lados)), tuple(range(lados, 2 * lados))]
    return guardar(nome, malha(nome, p, f), mat, chanfra, 2)


def torno(nome, perfil, centro, eixo, mat, lados=32, fecha=True):
    """Gira um perfil (distância ao longo do eixo, raio) em volta de um eixo."""
    eixo = Vector(eixo).normalized()
    u = eixo.orthogonal().normalized()
    w = eixo.cross(u)
    c = Vector(centro)
    p, f = [], []
    n = len(perfil)
    for k in range(lados):
        a = math.tau * k / lados
        d = u * math.cos(a) + w * math.sin(a)
        p += [c + eixo * s + d * r for s, r in perfil]
    for k in range(lados):
        m = (k + 1) % lados
        for i in range(n if fecha else n - 1):
            j = (i + 1) % n
            f.append((k * n + i, k * n + j, m * n + j, m * n + i))
    return guardar(nome, malha(nome, p, f), mat)


def pele(nome, secoes, mat, chanfra=0.0, fecha=False, tampa=False):
    """Superfície que passa por várias seções com o mesmo número de pontos."""
    n = len(secoes[0])
    p = [Vector(v) for s in secoes for v in s]
    f = []
    for i in range(len(secoes) - 1):
        for k in range(n if fecha else n - 1):
            m = (k + 1) % n
            f.append((i * n + k, i * n + m, (i + 1) * n + m, (i + 1) * n + k))
    if tampa:
        f.append(tuple(range(n)))
        f.append(tuple(range((len(secoes) - 1) * n, len(secoes) * n)))
    return guardar(nome, malha(nome, p, f), mat, chanfra)


def dois(faz):
    for x in (-1, 1):
        faz(x)


# --- Roda: pneu lameiro e aro preto, com o eixo em X e a face de fora em +X --------------

def roda():
    GRUPO["nome"] = "roda"
    larga = 0.160
    # Flanco cheio, com degrau onde encosta no aro.
    perfil = [(-0.115, 0.232), (-0.140, 0.262), (-0.156, 0.320), (-0.158, 0.372), (-0.150, 0.412), (-0.128, 0.434),
              (-0.06, 0.443), (0.0, 0.445), (0.06, 0.443),
              (0.128, 0.434), (0.150, 0.412), (0.158, 0.372), (0.156, 0.320), (0.140, 0.262), (0.115, 0.232)]
    torno("pneu", perfil, (0, 0, 0), (1, 0, 0), BORRACHA, 44)
    # Dois anéis em relevo no flanco.
    for x in (-1, 1):
        for r in (0.300, 0.392):
            torno("anel", [(x * 0.150, r - 0.004), (x * 0.1625, r - 0.002), (x * 0.1625, r + 0.002), (x * 0.150, r + 0.004)],
                  (0, 0, 0), (1, 0, 0), BORRACHA, 44)

    def gomo(ang, x, lx, ly, vira, alto=RAIO, base=0.432, dobra=0.0):
        """Bloco da banda de rodagem."""
        pts, r = [], gira("X", math.degrees(ang))
        g = gira("Z", vira)
        for z, e in ((base, 1.0), (alto, 0.84)):
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = g @ Vector((sx * lx * 0.5 * e, sy * ly * 0.5 * e, 0))
                fora = max(abs(x + q.x) - 0.10, 0.0)
                pts.append(r @ Vector((x + q.x, q.y, z - fora * dobra)))
        guardar("gomo", malha("gomo", pts, [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]), BORRACHA)

    n = 19
    for i in range(n):
        a = math.tau * i / n
        gomo(a, 0.036, 0.062, 0.088, 24)
        gomo(a + math.pi / n, -0.036, 0.062, 0.088, 24)
        for x in (-1, 1):
            comprido = 0.066 if (i + (x > 0)) % 2 else 0.080
            gomo(a + math.pi / n * (0.5 + 0.35 * x), x * (0.116 if comprido < 0.07 else 0.112), comprido, 0.082, -10 * x, RAIO - 0.004, 0.424, 0.42)
        # Gomos que descem pelo flanco: a cara do pneu de barro.
        for x in (-1, 1):
            r = gira("X", math.degrees(a + math.pi / n * (0.5 + 0.35 * x)))
            p = [r @ Vector((x * px, py, pz)) for px, py, pz in (
                (0.146, -0.030, 0.436), (0.146, 0.030, 0.436), (0.155, 0.022, 0.372), (0.155, -0.022, 0.372),
                (0.166, -0.026, 0.430), (0.166, 0.026, 0.430), (0.168, 0.018, 0.378), (0.168, -0.018, 0.378))]
            guardar("flanco", malha("flanco", p, [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]), BORRACHA)

    # Aro: canal, borda e anel de trava com parafusos.
    torno("canal", [(-0.120, 0.236), (-0.128, 0.226), (-0.06, 0.196), (0.050, 0.196), (0.112, 0.222), (0.128, 0.236),
                    (0.136, 0.232), (0.120, 0.214), (0.052, 0.186), (-0.06, 0.186), (-0.130, 0.216)], (0, 0, 0), (1, 0, 0), ACO, 36)
    torno("trava", [(0.122, 0.246), (0.140, 0.243), (0.142, 0.224), (0.126, 0.216)], (0, 0, 0), (1, 0, 0), ACO, 36)
    for i in range(16):
        a = math.tau * i / 16
        d = Vector((0, math.sin(a), math.cos(a))) * 0.233
        cilindro("trava_parafuso", d + Vector((0.139, 0, 0)), d + Vector((0.147, 0, 0)), 0.0060, CINZA, 6)
    # Disco de freio e pinça.
    cilindro("disco", (-0.03, 0, 0), (-0.018, 0, 0), 0.165, CINZA, 28)
    # Cinco raios duplos, com o fundo escuro entre eles.
    for i in range(5):
        for s in (-1, 1):
            a = math.tau * i / 5 + s * 0.20
            perto, longe = math.tau * i / 5 + s * 0.30, a + s * 0.10
            corte = []
            for ang, raio, frente, meio in ((perto, 0.062, 0.078, 0.019), (a, 0.130, 0.088, 0.016), (longe, 0.205, 0.112, 0.021)):
                d, t = Vector((0, math.sin(ang), math.cos(ang))), Vector((0, math.cos(ang), -math.sin(ang)))
                corte.append([d * raio + t * meio + Vector((frente - 0.030, 0, 0)), d * raio + t * meio * 0.72 + Vector((frente, 0, 0)),
                              d * raio - t * meio * 0.72 + Vector((frente, 0, 0)), d * raio - t * meio + Vector((frente - 0.030, 0, 0))])
            pele("raio", corte, ACO, 0.0, True, True)
        a = math.tau * i / 5
        d, t = Vector((0, math.sin(a), math.cos(a))), Vector((0, math.cos(a), -math.sin(a)))
        # Plaquinha vermelha entre os raios.
        p = [d * r + t * m + Vector((f, 0, 0)) for r, f in ((0.176, 0.104), (0.200, 0.114)) for m in (-0.010, 0.010)]
        q = [v + Vector((0.006, 0, 0)) for v in p]
        guardar("placa", malha("placa", p + q, [(4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]), VERMELHO)
        cilindro("porca", d * 0.057 + Vector((0.074, 0, 0)), d * 0.057 + Vector((0.092, 0, 0)), 0.0115, CROMO, 6)
    torno("cubo", [(0.040, 0.082), (0.074, 0.080), (0.082, 0.070), (0.084, 0.040), (0.112, 0.036), (0.118, 0.028), (0.118, 0.001), (0.040, 0.001)],
          (0, 0, 0), (1, 0, 0), ACO, 24, False)


# --- Carroceria --------------------------------------------------------------

def ombro(z):
    """Meia largura da lateral naquela altura: acima da cintura ela tomba para dentro."""
    return 0.765 - max(z - 1.30, 0.0) * 0.15


def lado(x, w=0.0):
    return lambda u, v, e: Vector((x * (ombro(v) + w - e), u, v))


JANELA_PORTA = [(-0.445, 1.335), (0.395, 1.335), (0.330, 1.45), (0.145, 1.800), (-0.445, 1.800)]
JANELA_TRAS = [(-1.500, 1.345), (-0.640, 1.345), (-0.640, 1.795), (-1.455, 1.795)]
ARCO_TRAS = [(-0.700, 0.70), (-0.800, 0.96), (-0.960, 1.065), (-1.500, 1.065), (-1.640, 0.93), (-1.720, 0.80)]


def carroceria():
    GRUPO["nome"] = "carroceria"

    def flanco(x):
        contorno = [(0.56, 0.70), (0.56, 1.30), (-1.72, 1.30)] + list(reversed(ARCO_TRAS))
        placa("lateral", contorno, [], lado(x), 0.035, LARANJA, 0.007, 2)
        # Emendas da porta, sulcos finos e escuros.
        r = redondo([(-0.505, 0.775), (0.455, 0.775), (0.455, 1.302), (-0.505, 1.302)], 0.07, 5)
        r2 = redondo([(-0.499, 0.781), (0.449, 0.781), (0.449, 1.31), (-0.499, 1.31)], 0.066, 5)
        placa("emenda", r, [list(reversed(r2))], lado(x, 0.0012), 0.004, SOMBRA)
        # Faixa preta e filete ao longo da cintura.
        placa("faixa", [(-1.70, 1.262), (0.555, 1.262), (0.555, 1.285), (-1.70, 1.285)], [], lado(x, 0.0016), 0.004, PRETO)
        placa("filete", [(-1.70, 1.249), (0.555, 1.249), (0.555, 1.254), (-1.70, 1.254)], [], lado(x, 0.0016), 0.004, CINZA)
        # Dobradiças aparentes, maçaneta e fechadura.
        for z in (0.93, 1.18):
            caixa("dobradica", (x * 0.783, 0.475, z), (0.030, 0.115, 0.042), ACO, 0.006)
            cilindro("pino", (x * 0.795, 0.455, z - 0.030), (x * 0.795, 0.455, z + 0.030), 0.012, ACO, 10)
            for y in (0.500, 0.520):
                cilindro("parafuso", (x * 0.796, y, z), (x * 0.802, y, z), 0.006, CINZA, 6)
        caixa("macaneta", (x * 0.792, -0.395, 1.175), (0.026, 0.165, 0.030), PRETO, 0.008)
        caixa("apoio_macaneta", (x * 0.778, -0.330, 1.175), (0.022, 0.040, 0.050), PRETO, 0.006)
        cilindro("fechadura", (x * 0.765, -0.468, 1.175), (x * 0.792, -0.468, 1.175), 0.014, CROMO, 12)
        # Moldura vincada na parte baixa da porta.
        caixa("vinco", (x * 0.766, -0.03, 0.845), (0.010, 0.86, 0.012), LARANJA, 0.004)
        # Estribo: viga com degrau antiderrapante.
        caixa("estribo", (x * 0.800, -0.045, 0.655), (0.150, 1.27, 0.070), ACO, 0.016)
        for i in range(9):
            caixa("frisos", (x * 0.830, -0.45 + i * 0.10, 0.692), (0.060, 0.030, 0.008), PRETO, 0.002)
        tubo("barra_estribo", [(x * 0.76, 0.62, 0.66), (x * 0.885, 0.50, 0.660), (x * 0.885, -0.59, 0.660), (x * 0.76, -0.69, 0.66)], 0.022, ACO, 10)
        # Retrovisor quadrado e farolete redondo no pé do para-brisa.
        tubo("braco_espelho", [(x * 0.76, 0.40, 1.315), (x * 0.84, 0.43, 1.330), (x * 0.90, 0.43, 1.39)], 0.017, PRETO, 8, 0.03)
        caixa("espelho", (x * 0.935, 0.430, 1.455), (0.185, 0.085, 0.165), PRETO, 0.026, partes=3)
        caixa("vidro_espelho", (x * 0.935, 0.387, 1.455), (0.152, 0.006, 0.132), ESPELHO, 0.002)
        tubo("suporte_luz", [(x * 0.735, 0.555, 1.30), (x * 0.800, 0.595, 1.31), (x * 0.800, 0.595, 1.350)], 0.011, ACO, 8, 0.02)
        torno("farolete", [(-0.030, 0.001), (-0.030, 0.030), (0.0, 0.052), (0.030, 0.052), (0.034, 0.046)], (x * 0.800, 0.600, 1.395), (0, 1, 0), ACO, 18, False)
        cilindro("lente_farolete", (x * 0.800, 0.620, 1.395), (x * 0.800, 0.632, 1.395), 0.046, FAROL, 18)
        # Para-lama da frente e de trás: arco preto que sai da lata.
        arco("para_lama_f", x, [(0.590, 0.700), (0.680, 0.905), (0.800, 1.085), (0.930, 1.135), (1.480, 1.120), (1.640, 1.060), (1.735, 0.955)], 0.60, 0.985)
        arco("para_lama_t", x, [(-0.660, 0.700), (-0.755, 0.965), (-0.900, 1.110), (-1.060, 1.135), (-1.480, 1.120), (-1.640, 1.010), (-1.745, 0.850)], 0.74, 0.985)
        # Refletor âmbar na ponta do para-lama.
        caixa("pisca", (x * 0.880, 1.690, 1.018), (0.080, 0.010, 0.026), AMBAR, 0.003, gira("X", -48))
        # Chapa preta de ventilação entre o para-lama e a porta.
        placa("respiro", redondo([(0.500, 1.010), (0.655, 1.085), (0.655, 1.175), (0.500, 1.175)], 0.025, 3), [], lado(x, 0.004), 0.012, PRETO, 0.003)
        # Caixa de roda por dentro, e o vão escuro.
        placa("caixa_f", [(0.56, 0.70), (0.68, 0.92), (0.80, 1.08), (0.93, 1.12), (1.48, 1.105), (1.66, 1.02), (1.70, 0.86), (1.70, 1.17), (0.56, 1.24)], [],
              lambda u, v, e: Vector((x * (0.655 - e), u, v)), 0.03, LARANJA, 0.004)
        placa("forro_f", [(0.56, 0.62), (0.56, 1.12), (1.70, 1.08), (1.70, 0.62)], [], lambda u, v, e: Vector((x * (0.42 - e), u, v)), 0.02, SOMBRA)
        placa("forro_t", [(-0.66, 0.62), (-0.66, 1.08), (-1.72, 1.08), (-1.72, 0.70)], [], lambda u, v, e: Vector((x * (0.53 - e), u, v)), 0.02, SOMBRA)
        caixa("teto_roda_t", (x * 0.64, -1.20, 1.09), (0.24, 1.04, 0.03), SOMBRA, 0.0)
        caixa("teto_roda_f", (x * 0.53, 1.13, 1.125), (0.24, 1.14, 0.03), SOMBRA, 0.0)
        caixa("anteparo_t", (x * 0.64, -0.665, 0.90), (0.24, 0.02, 0.38), SOMBRA, 0.0)
        caixa("anteparo_f", (x * 0.60, 0.585, 0.92), (0.30, 0.02, 0.44), SOMBRA, 0.0)
        # Lanterna traseira em C dentro de uma moldura preta.
        caixa("moldura_lanterna", (x * 0.700, -1.752, 1.115), (0.165, 0.085, 0.235), PRETO, 0.014)
        caixa("lanterna_cima", (x * 0.700, -1.800, 1.197), (0.130, 0.020, 0.036), LANTERNA, 0.006)
        caixa("lanterna_lado", (x * 0.748, -1.800, 1.115), (0.034, 0.020, 0.200), LANTERNA, 0.006)
        caixa("lanterna_baixo", (x * 0.700, -1.800, 1.033), (0.130, 0.020, 0.036), LANTERNA, 0.006)
        caixa("re", (x * 0.682, -1.797, 1.115), (0.074, 0.014, 0.075), FAROL, 0.004)

    dois(flanco)
    capo()
    frente()
    traseira()
    teto()
    para_brisa()
    embaixo()


def arco(nome, x, caminho, dentro, fora):
    """Para-lama: uma aba larga que acompanha o caminho e termina numa borda dobrada."""
    pts = [Vector((a, b)) for a, b in caminho]
    fino = []
    for i, c in enumerate(pts):
        if i in (0, len(pts) - 1):
            fino.append(c)
            continue
        a, b = pts[i - 1], pts[i + 1]
        for t in (0.0, 0.34, 0.67, 1.0):
            r = min(0.09, (a - c).length * 0.45, (b - c).length * 0.45)
            de, ate = c + (a - c).normalized() * r, c + (b - c).normalized() * r
            fino.append(de * (1 - t) ** 2 + c * 2 * t * (1 - t) + ate * t * t)
    meio = Vector((sum(p.x for p in pts) / len(pts), 0.45))
    secoes = []
    for i, c in enumerate(fino):
        t = (fino[min(i + 1, len(fino) - 1)] - fino[max(i - 1, 0)]).normalized()
        n = Vector((-t.y, t.x))
        if n.dot(c - meio) < 0:
            n = -n
        # Nas pontas a aba se estreita, como na lata de verdade.
        f = i / (len(fino) - 1)
        largo = fora - 0.09 * (max(0.0, 1.0 - f / 0.22) ** 1.6 + 0.5 * max(0.0, (f - 0.86) / 0.14) ** 1.6)
        corte = [(dentro, 0.012), (largo - 0.10, 0.012), (largo - 0.022, 0.002), (largo, -0.020), (largo, -0.066),
                 (largo - 0.018, -0.068), (largo - 0.026, -0.032), (dentro, -0.022)]
        secoes.append([Vector((x * a, c.x + n.x * b, c.y + n.y * b)) for a, b in corte])
    pele(nome, secoes, PRETO, 0.0, True, True)
    # Parafusos aparentes na borda.
    for i in range(3, len(fino) - 3, 3):
        c = fino[i]
        t = (fino[i + 1] - fino[i - 1]).normalized()
        n = Vector((-t.y, t.x))
        n = n if n.dot(c - meio) > 0 else -n
        p = Vector((x * (fora - 0.001), c.x - n.x * 0.043, c.y - n.y * 0.043))
        cilindro("parafuso", p, p + Vector((x * 0.006, 0, 0)), 0.008, CINZA, 6)


ALTO_CAPO = [(0.555, 0.735, 1.302), (0.80, 0.712, 1.300), (1.10, 0.682, 1.285), (1.38, 0.652, 1.258), (1.58, 0.632, 1.225),
             (1.68, 0.620, 1.190), (1.725, 0.612, 1.140)]


def topo_do_capo(x, y):
    """Altura do capô naquele ponto."""
    for (y0, l0, z0), (y1, l1, z1) in zip(ALTO_CAPO, ALTO_CAPO[1:]):
        if y0 <= y <= y1:
            t = (y - y0) / (y1 - y0)
            larga, alto = l0 + (l1 - l0) * t, z0 + (z1 - z0) * t
            return alto - 0.020 * min(abs(x) / larga, 1.0) ** 2.2
    return ALTO_CAPO[-1][2]


def capo():
    secoes = []
    for y, l, z in ALTO_CAPO:
        meia = [(0.0, z), (l * 0.30, z - 0.0014), (l * 0.60, z - 0.0065), (l * 0.82, z - 0.013), (l * 0.93, z - 0.024), (l * 0.985, z - 0.052), (l, z - 0.095), (l, 1.02)]
        secoes.append([Vector((-a, y, b)) for a, b in reversed(meia[1:])] + [Vector((a, y, b)) for a, b in meia])
    pele("capo", secoes, LARANJA)

    def adesivo(nome, contorno, mat, sobe, divide=10):
        """Pedaço fino que acompanha a curva do capô."""
        ys = [c[0] for c in contorno]
        de, ate = min(ys), max(ys)
        linhas = []
        for i in range(divide + 1):
            y = de + (ate - de) * i / divide
            for (a, xa0, xa1), (b, xb0, xb1) in zip(contorno, contorno[1:]):
                if a - 1e-6 <= y <= b + 1e-6:
                    t = (y - a) / (b - a)
                    e, d = xa0 + (xb0 - xa0) * t, xa1 + (xb1 - xa1) * t
                    linhas.append([Vector((e + (d - e) * k / 6, y, topo_do_capo(e + (d - e) * k / 6, y) + sobe)) for k in range(7)])
                    break
        pele(nome, linhas, mat)

    # Painel fosco no meio do capô, com filete em volta.
    adesivo("filete_capo", [(0.60, -0.455, 0.455), (1.20, -0.418, 0.418), (1.60, -0.320, 0.320)], CINZA, 0.0010)
    adesivo("painel_capo", [(0.61, -0.445, 0.445), (1.20, -0.408, 0.408), (1.59, -0.310, 0.310)], PRETO, 0.0022)

    def ladinho(x):
        # Saída de ar.
        y, cx = 0.93, x * 0.33
        z = topo_do_capo(cx, y)
        caixa("saida", (cx, y, z + 0.004), (0.150, 0.215, 0.022), ACO, 0.008, gira("X", -2.5))
        for i in range(5):
            caixa("aleta", (cx, y - 0.075 + i * 0.036, z + 0.018), (0.122, 0.022, 0.006), SOMBRA if i % 2 else PRETO, 0.001, gira("X", 18))
        # Trava de borracha do capô.
        caixa("trava_capo", (x * 0.638, 1.42, 1.165), (0.026, 0.040, 0.085), PRETO, 0.006, gira("Y", x * 8))
        caixa("gancho_capo", (x * 0.640, 1.42, 1.105), (0.034, 0.052, 0.022), ACO, 0.004)
        # Dobradiça do capô.
        caixa("dobradica_capo", (x * 0.52, 0.60, 1.302), (0.050, 0.075, 0.012), PRETO, 0.004)
        cilindro("bico", (x * 0.24, 0.645, topo_do_capo(0.24, 0.645)), (x * 0.24, 0.645, topo_do_capo(0.24, 0.645) + 0.014), 0.012, PRETO, 10)

    dois(ladinho)
    # Emenda entre o capô e a lata.
    dois(lambda x: caixa("emenda_capo", (x * 0.704, 0.86, 1.128), (0.006, 0.60, 0.007), SOMBRA, 0.0, gira("Z", x * 5.2)))
    caixa("churrasqueira", (0, 0.545, 1.300), (1.40, 0.075, 0.020), PRETO, 0.006)


def frente():
    # Grade própria: seis fendas largas e deitadas por uma travessa, e não a de nenhuma marca.
    contorno = redondo([(-0.612, 0.800), (0.612, 0.800), (0.612, 1.135), (0.560, 1.185), (-0.560, 1.185), (-0.612, 1.135)], 0.035, 4)
    fendas = []
    for i in range(6):
        cx = -0.2875 + i * 0.115
        fendas.append(redondo([(cx - 0.038, 0.862), (cx + 0.038, 0.862), (cx + 0.038, 1.128), (cx - 0.038, 1.128)], 0.018, 3))
    olhos = [[(x * 0.478 + 0.108 * math.cos(math.tau * k / 24), 1.018 + 0.108 * math.sin(math.tau * k / 24)) for k in range(24)] for x in (-1, 1)]
    placa("grade", contorno, fendas + olhos, lambda u, v, e: Vector((u, 1.758 - e - (v - 0.80) * 0.045, v)), 0.045, PRETO, 0.006, 2)
    # Moldura laranja em volta da grade preta.
    miolo = redondo([(-0.545, 0.820), (0.545, 0.820), (0.596, 0.960), (0.596, 1.085), (0.530, 1.150), (-0.530, 1.150), (-0.596, 1.085), (-0.596, 0.960)], 0.05, 4)
    fora = redondo([(-0.622, 0.790), (0.622, 0.790), (0.622, 1.135), (0.570, 1.196), (-0.570, 1.196), (-0.622, 1.135)], 0.035, 4)
    placa("moldura_grade", fora, [miolo], lambda u, v, e: Vector((u, 1.772 - e - (v - 0.80) * 0.045, v)), 0.050, LARANJA, 0.008, 2)
    caixa("fundo_grade", (0, 1.690, 0.985), (1.18, 0.02, 0.36), SOMBRA, 0.0)
    for i in range(9):
        caixa("colmeia", (0, 1.712, 0.875 + i * 0.030), (0.70, 0.010, 0.006), PRETO, 0.0)
    caixa("travessa", (0, 1.752, 0.992), (0.690, 0.016, 0.018), ACO, 0.004)

    def olho(x):
        c = Vector((x * 0.478, 1.735, 1.018))
        torno("aro_farol", [(-0.030, 0.108), (0.016, 0.112), (0.024, 0.104), (0.014, 0.094), (-0.030, 0.090)], c, (0, 1, 0), ACO, 28)
        torno("halo", [(0.004, 0.092), (0.013, 0.088), (0.013, 0.078), (0.004, 0.074)], c, (0, 1, 0), FAROL, 28)
        torno("refletor", [(-0.040, 0.001), (-0.034, 0.045), (0.000, 0.076)], c, (0, 1, 0), CROMO, 24, False)
        for z in (-0.028, 0.028):
            caixa("projetor", c + Vector((0, -0.004, z)), (0.090, 0.040, 0.038), FAROL, 0.012)
        caixa("ponte_farol", c + Vector((0, 0.002, 0)), (0.150, 0.030, 0.012), ACO, 0.003)
        cilindro("pisca_dianteiro", (x * 0.905, 1.640, 1.052), (x * 0.905, 1.668, 1.046), 0.0, AMBAR, 3) if False else None

    dois(olho)
    # Para-choque de aço em três partes, com chanfros.
    contorno = [(-0.86, 0.800), (-0.80, 0.700), (-0.46, 0.640), (0.46, 0.640), (0.80, 0.700), (0.86, 0.800), (0.80, 0.868), (-0.80, 0.868)]
    placa("para_choque", contorno, [], lambda u, v, e: Vector((u, 2.035 - max(abs(u) - 0.44, 0) * 0.52 - e, v)), 0.055, ACO, 0.012, 2)
    placa("tampo_choque", [(-0.86, 1.775), (0.86, 1.775), (0.82, 1.835), (0.44, 2.020), (-0.44, 2.020), (-0.82, 1.835)], [],
          lambda u, v, e: Vector((u, v, 0.862 - e)), 0.016, ACO, 0.004)
    dois(lambda x: caixa("longarina_choque", (x * 0.36, 1.83, 0.755), (0.09, 0.30, 0.12), ACO, 0.008))
    # Nichos com faróis de neblina.
    def neblina(x):
        y = 2.035 - (0.615 - 0.44) * 0.52
        g = gira("Z", -x * 27)
        caixa("nicho", (x * 0.615, y + 0.004, 0.775), (0.200, 0.020, 0.105), SOMBRA, 0.008, g)
        torno("aro_neblina", [(0.004, 0.044), (0.022, 0.046), (0.024, 0.038), (0.006, 0.036)], (x * 0.615, y, 0.775), g @ Vector((0, 1, 0)), ACO, 18)
        p = Vector((x * 0.615, y, 0.775))
        n = g @ Vector((0, 1, 0))
        cilindro("lente_neblina", p + n * 0.006, p + n * 0.018, 0.037, FAROL, 18)
        # Gancho de reboque.
        tubo("gancho", [(x * 0.360, 2.03, 0.735), (x * 0.360, 2.100, 0.735), (x * 0.360, 2.115, 0.700), (x * 0.360, 2.080, 0.668), (x * 0.360, 2.03, 0.680)], 0.015, VERMELHO, 8, 0.03)
    dois(neblina)
    # Guincho: tambor com cabo, motor, guia de roletes e o gancho com a fita vermelha.
    cilindro("tambor", (-0.105, 1.925, 0.930), (0.105, 1.925, 0.930), 0.046, CINZA, 18)
    for i in range(13):
        torno("cabo", [(-0.0075, 0.046), (0.0, 0.054), (0.0075, 0.046)], (-0.096 + i * 0.016, 1.925, 0.930), (1, 0, 0), CINZA, 14, False)
    dois(lambda x: caixa("cabeca_guincho", (x * 0.180, 1.925, 0.930), (0.150, 0.130, 0.130), ACO, 0.024, partes=3))
    dois(lambda x: cilindro("tampa_guincho", (x * 0.250, 1.925, 0.930), (x * 0.262, 1.925, 0.930), 0.044, CROMO, 18, 0.003))
    dois(lambda x: cilindro("tirante", (x * 0.120, 1.925 + 0.045, 0.985), (-x * 0.02, 1.925 + 0.045, 0.985), 0.008, ACO, 8))
    caixa("guia", (0, 2.040, 0.760), (0.260, 0.018, 0.090), ACO, 0.006)
    caixa("boca_guia", (0, 2.050, 0.760), (0.170, 0.008, 0.034), SOMBRA, 0.003)
    for z in (0.730, 0.790):
        cilindro("rolete", (-0.095, 2.058, z), (0.095, 2.058, z), 0.011, CROMO, 10)
    tubo("gancho_guincho", [(0.0, 2.050, 0.760), (0.0, 2.085, 0.748), (0.0, 2.100, 0.710), (0.022, 2.100, 0.680), (0.0, 2.100, 0.655), (-0.024, 2.100, 0.672)], 0.0095, CROMO, 8, 0.02)
    caixa("fita", (0.004, 2.104, 0.590), (0.030, 0.005, 0.130), VERMELHO, 0.001, gira("Y", 4))
    # Arco de tubo sobre o guincho.
    tubo("arco_frente", [(-0.400, 1.955, 0.862), (-0.385, 1.930, 1.075), (-0.270, 1.915, 1.140), (0.270, 1.915, 1.140), (0.385, 1.930, 1.075), (0.400, 1.955, 0.862)], 0.0245, ACO, 12, 0.09, passos=5)
    tubo("arco_meio", [(-0.225, 1.915, 1.140), (-0.225, 1.955, 0.862)], 0.017, ACO, 10)
    tubo("arco_meio", [(0.225, 1.915, 1.140), (0.225, 1.955, 0.862)], 0.017, ACO, 10)


def traseira():
    # Tampa traseira e moldura.
    placa("tampa", [(-0.765, 0.80), (0.765, 0.80), (0.765, 1.30), (-0.765, 1.30)], [], lambda u, v, e: Vector((u, -1.720 + e, v)), 0.035, LARANJA, 0.007, 2)
    r = redondo([(-0.585, 0.835), (0.585, 0.835), (0.585, 1.302), (-0.585, 1.302)], 0.05, 4)
    r2 = redondo([(-0.579, 0.841), (0.579, 0.841), (0.579, 1.31), (-0.579, 1.31)], 0.046, 4)
    placa("emenda_tampa", r, [list(reversed(r2))], lambda u, v, e: Vector((u, -1.7215 + e, v)), 0.004, SOMBRA)
    placa("faixa_tras", [(-0.60, 1.262), (0.60, 1.262), (0.60, 1.285), (-0.60, 1.285)], [], lambda u, v, e: Vector((u, -1.7218 + e, v)), 0.004, PRETO)
    for z in (0.93, 1.17):
        caixa("dobradica_tampa", (0.440, -1.738, z), (0.420, 0.030, 0.085), ACO, 0.010)
        cilindro("pino_tampa", (0.612, -1.750, z - 0.055), (0.612, -1.750, z + 0.055), 0.016, ACO, 12)
        for x in (0.30, 0.40, 0.50):
            cilindro("parafuso", (x, -1.752, z), (x, -1.760, z), 0.010, CINZA, 6)
    caixa("reforco_tampa", (0.300, -1.735, 1.050), (0.110, 0.024, 0.300), ACO, 0.010)
    caixa("macaneta_tampa", (-0.520, -1.738, 1.180), (0.085, 0.030, 0.040), PRETO, 0.008)
    # Suporte do estepe e a luz de freio alta.
    caixa("suporte_estepe", (0.05, -1.775, 1.100), (0.300, 0.110, 0.300), ACO, 0.020)
    caixa("haste_luz", (0.05, -1.790, 1.480), (0.040, 0.030, 0.440), PRETO, 0.006)
    caixa("luz_alta", (0.05, -1.815, 1.690), (0.200, 0.035, 0.034), LANTERNA, 0.008)
    # Para-choque traseiro.
    contorno = [(-0.86, 0.700), (-0.60, 0.610), (0.60, 0.610), (0.86, 0.700), (0.86, 0.800), (-0.86, 0.800)]
    placa("choque_tras", contorno, [], lambda u, v, e: Vector((u, -1.930 + max(abs(u) - 0.52, 0) * 0.42 + e, v)), 0.055, ACO, 0.012, 2)
    placa("tampo_tras", [(-0.86, -1.735), (0.86, -1.735), (0.86, -1.785), (0.52, -1.925), (-0.52, -1.925), (-0.86, -1.785)], [],
          lambda u, v, e: Vector((u, v, 0.796 - e)), 0.016, ACO, 0.004)
    dois(lambda x: caixa("refletor", (x * 0.700, -1.862, 0.745), (0.110, 0.012, 0.030), LANTERNA, 0.003, gira("Z", x * 22)))
    dois(lambda x: tubo("manilha", [(x * 0.400, -1.920, 0.735), (x * 0.400, -1.985, 0.735), (x * 0.400, -1.998, 0.700), (x * 0.400, -1.970, 0.670), (x * 0.400, -1.920, 0.680)], 0.014, VERMELHO, 8, 0.03))
    caixa("engate", (0, -1.940, 0.585), (0.075, 0.120, 0.070), ACO, 0.008)
    caixa("placa_carro", (-0.640, -1.815, 0.895), (0.250, 0.010, 0.120), CINZA, 0.004)
    # Escapamento.
    tubo("escape", [(0.42, -1.30, 0.60), (0.42, -1.62, 0.60), (0.52, -1.90, 0.565)], 0.032, CROMO, 12, 0.1)
    # Tampa do tanque, do lado do motorista.
    caixa("tanque_tampa", (-0.768, -1.655, 1.170), (0.010, 0.115, 0.125), ACO, 0.012)
    cilindro("bocal", (-0.770, -1.655, 1.170), (-0.782, -1.655, 1.170), 0.038, PRETO, 16, 0.003)


def teto():
    contorno_porta = [(0.530, 1.300), (0.250, 1.850), (-1.555, 1.850), (-1.700, 1.300)]
    def parede(x):
        placa("lado_teto", contorno_porta, [redondo(JANELA_PORTA, 0.045, 4), redondo(JANELA_TRAS, 0.050, 4)], lado(x), 0.040, TETO, 0.007, 2)
        # Vão entre a porta e a coluna.
        placa("emenda_coluna", [(-0.506, 1.302), (-0.499, 1.302), (-0.499, 1.845), (-0.506, 1.845)], [], lado(x, 0.0012), 0.004, SOMBRA)
        # Borracha em volta do vidro.
        for janela in (JANELA_PORTA, JANELA_TRAS):
            fora = redondo(janela, 0.045, 4)
            cx, cy = sum(p[0] for p in fora) / len(fora), sum(p[1] for p in fora) / len(fora)
            dentro = [(cx + (a - cx) * 0.972, cy + (b - cy) * 0.950) for a, b in fora]
            placa("borracha_janela", fora, [list(reversed(dentro))], lado(x, -0.006), 0.022, BORRACHA)
        tubo("calha", [(x * 0.690, 0.27, 1.852), (x * 0.690, -1.54, 1.852)], 0.011, TETO, 8)
    dois(parede)
    # Teto abaulado, em painéis: dois da frente, removíveis, e o de trás.
    secoes = []
    for y, z in ((0.285, 1.838), (0.255, 1.868), (0.10, 1.882), (-0.50, 1.892), (-1.20, 1.886), (-1.52, 1.872), (-1.585, 1.835)):
        meia = [(0.0, z + 0.010), (0.28, z + 0.008), (0.50, z + 0.001), (0.62, z - 0.010), (0.672, z - 0.030), (0.688, z - 0.055)]
        secoes.append([Vector((-a, y, b)) for a, b in reversed(meia[1:])] + [Vector((a, y, b)) for a, b in meia])
    pele("teto", secoes, TETO)
    caixa("emenda_teto", (0, -0.500, 1.900), (1.24, 0.010, 0.006), SOMBRA, 0.0)
    caixa("emenda_teto", (0, -0.110, 1.900), (0.010, 0.780, 0.006), SOMBRA, 0.0)
    for x in (-0.42, -0.14, 0.14, 0.42):
        caixa("nervura", (x, -1.02, 1.895), (0.055, 0.84, 0.014), TETO, 0.006)
    # Quadro do vidro de trás.
    fora = [(-0.760, 1.300), (0.760, 1.300), (0.690, 1.848), (-0.690, 1.848)]
    dentro = redondo([(-0.600, 1.345), (0.600, 1.345), (0.560, 1.785), (-0.560, 1.785)], 0.05, 4)
    placa("quadro_tras", fora, [dentro], lambda u, v, e: Vector((u, -1.715 + (v - 1.30) * 0.255 + e, v)), 0.035, TETO, 0.006, 2)
    caixa("limpador_tras", (-0.05, -1.700, 1.385), (0.360, 0.014, 0.014), PRETO, 0.003, gira("Y", 6))
    tubo("antena", [(0.700, 0.62, 1.26), (0.712, 0.62, 1.32), (0.712, 0.585, 1.98)], 0.0045, PRETO, 6, 0.01)


def no_vidro(u, v, e):
    """Plano do para-brisa: inclinado para trás."""
    return Vector((u, 0.548 - (v - 1.30) * 0.510 - e, v))


def para_brisa():
    fora = [(-0.755, 1.300), (0.755, 1.300), (0.688, 1.862), (-0.688, 1.862)]
    dentro = redondo([(-0.690, 1.352), (0.690, 1.352), (0.632, 1.806), (-0.632, 1.806)], 0.05, 5)
    placa("quadro_frente", fora, [dentro], no_vidro, 0.050, TETO, 0.009, 2)
    dentro2 = [(a * 0.975, 1.579 + (b - 1.579) * 0.945) for a, b in dentro]
    placa("borracha_frente", dentro, [list(reversed(dentro2))], lambda u, v, e: no_vidro(u, v, e + 0.010), 0.020, BORRACHA)
    for x, graus in ((-0.30, 3), (0.26, 3)):
        a = no_vidro(x, 1.352, -0.018)
        b = no_vidro(x + 0.36, 1.392, -0.014)
        tubo("limpador", [a, a.lerp(b, 0.5) + Vector((0, 0.012, 0)), b], 0.006, PRETO, 6, 0.05)
        cilindro("pivo", a - Vector((0, 0, 0.03)), a + Vector((0, 0.01, 0.012)), 0.016, PRETO, 10)
    dois(lambda x: caixa("parafuso_quadro", tuple(no_vidro(x * 0.722, 1.42, -0.004)), (0.030, 0.010, 0.050), ACO, 0.004, gira("X", 27)))


def embaixo():
    dois(lambda x: caixa("longarina", (x * 0.36, 0.0, 0.660), (0.075, 3.50, 0.110), ACO, 0.0))
    for y in (-1.45, -0.75, 0.35, 1.45):
        caixa("travessa_chassi", (0, y, 0.655), (0.70, 0.09, 0.07), ACO, 0.0)
    caixa("assoalho", (0, -0.56, 0.722), (1.46, 2.26, 0.030), SOMBRA, 0.0)
    caixa("motor", (0, 1.12, 0.86), (0.62, 0.90, 0.32), SOMBRA, 0.0)
    caixa("protetor", (0, 0.10, 0.600), (0.62, 0.95, 0.018), ACO, 0.0)
    caixa("tanque", (0, -0.95, 0.60), (0.52, 0.60, 0.12), PRETO, 0.0)
    cilindro("silencioso", (0.42, -1.02, 0.60), (0.42, -1.36, 0.60), 0.075, CINZA, 14)
    cilindro("cardan", (0.02, -1.15, 0.50), (0.02, 1.15, 0.52), 0.028, ACO, 10)
    for y in (-EIXO, EIXO):
        cilindro("eixo", (-0.68, y, RAIO), (0.68, y, RAIO), 0.045, ACO, 12)
        torno("diferencial", [(-0.13, 0.001), (-0.11, 0.085), (0.0, 0.125), (0.11, 0.085), (0.13, 0.001)], (0.02 if y < 0 else -0.22, y, RAIO), (0, 1, 0), ACO, 14, False)
        def mola(x):
            pts = [(x * 0.47 + 0.055 * math.cos(k * 0.785), y + 0.055 * math.sin(k * 0.785), 0.53 + k * 0.0068) for k in range(56)]
            tubo("mola", pts, 0.0085, VERMELHO, 5, 0.0, passos=1)
            cilindro("amortecedor", (x * 0.56, y - 0.12, 0.50), (x * 0.50, y - 0.18, 0.98), 0.026, CROMO, 10)
            cilindro("camisa", (x * 0.56, y - 0.12, 0.49), (x * 0.535, y - 0.145, 0.72), 0.034, VERMELHO, 12)
        dois(mola)
        tubo("barra", [(-0.55, y + 0.17, 0.46), (0.55, y + 0.17, 0.46)], 0.017, ACO, 8)


# --- Vidros --------------------------------------------------------------------

def vidros():
    GRUPO["nome"] = "vidros"
    placa("vidro_frente", redondo([(-0.688, 1.354), (0.688, 1.354), (0.630, 1.804), (-0.630, 1.804)], 0.05, 5), [], lambda u, v, e: no_vidro(u, v, e + 0.018), 0.004, VIDRO)
    placa("vidro_tras", redondo([(-0.598, 1.347), (0.598, 1.347), (0.558, 1.783), (-0.558, 1.783)], 0.05, 4), [], lambda u, v, e: Vector((u, -1.700 + (v - 1.30) * 0.255 + e, v)), 0.004, VIDRO)
    def l(x):
        placa("vidro_porta", redondo(JANELA_PORTA, 0.045, 4), [], lado(x, -0.018), 0.004, VIDRO)
        placa("vidro_quina", redondo(JANELA_TRAS, 0.05, 4), [], lado(x, -0.018), 0.004, VIDRO)
    dois(l)


# --- Cabine ------------------------------------------------------------------

VOLANTE = Vector((-0.365, 0.080, 1.195))
INCLINA = 24.0


def cabine():
    GRUPO["nome"] = "cabine"
    caixa("tapete", (0, -0.53, 0.748), (1.44, 2.14, 0.018), CARPETE, 0.0)
    caixa("tunel", (0, -0.05, 0.800), (0.27, 1.05, 0.120), CARPETE, 0.03, partes=3)
    caixa("parede_fogo", (0, 0.520, 1.010), (1.44, 0.03, 0.52), PAINEL, 0.0)
    # Painel: corpo com quina redonda, faixa laranja e visor.
    corte = [(0.500, 1.285), (0.300, 1.292), (0.225, 1.272), (0.208, 1.235), (0.222, 1.130), (0.300, 1.020), (0.500, 0.960)]
    pele("painel", [[Vector((x, a, b)) for a, b in corte] for x in (-0.735, -0.55, 0.0, 0.55, 0.735)], PAINEL, 0.010, True, True)
    caixa("faixa_painel", (0.245, 0.212, 1.180), (0.860, 0.022, 0.075), LARANJA, 0.008, gira("X", -6))
    caixa("alca_painel", (0.500, 0.190, 1.215), (0.260, 0.022, 0.022), COURO, 0.009)
    caixa("moldura_tela", (0.0, 0.198, 1.200), (0.245, 0.030, 0.135), PAINEL, 0.010, gira("X", -6))
    caixa("tela", (0.0, 0.183, 1.202), (0.205, 0.006, 0.100), TELA, 0.002, gira("X", -6))
    for i in range(3):
        cilindro("botao", (-0.070 + i * 0.070, 0.215, 1.085), (-0.070 + i * 0.070, 0.180, 1.078), 0.021, PRETO, 16, 0.004)
        torno("anel_botao", [(0.0, 0.021), (0.004, 0.024), (0.008, 0.021)], (-0.070 + i * 0.070, 0.200, 1.082), (0, 1, 0), CROMO, 16, False)
    for x in (-0.665, -0.19, 0.19, 0.665):
        torno("saida_ar", [(0.0, 0.001), (0.002, 0.034), (0.016, 0.040), (0.018, 0.032), (0.006, 0.028), (0.004, 0.001)], (x, 0.226, 1.215), (0, -1, 0), PRETO, 18, False)
        for z in (-0.014, 0.0, 0.014):
            caixa("aleta_ar", (x, 0.212, 1.215 + z), (0.056, 0.006, 0.004), CINZA, 0.0)
    # Mostradores atrás do volante.
    caixa("capuz", (VOLANTE.x, 0.262, 1.318), (0.360, 0.150, 0.075), PAINEL, 0.026, partes=3)
    caixa("fundo_mostrador", (VOLANTE.x, 0.196, 1.268), (0.330, 0.020, 0.140), PRETO, 0.012, gira("X", -14))
    for x in (-0.085, 0.085):
        c = Vector((VOLANTE.x + x, 0.184, 1.268))
        n = gira("X", -14) @ Vector((0, -1, 0))
        torno("aro_mostrador", [(0.0, 0.058), (0.008, 0.060), (0.009, 0.054), (0.0, 0.052)], c, n, CROMO, 24)
        cilindro("fundo", c - n * 0.001, c + n * 0.002, 0.053, TELA, 24)
        u = n.cross(Vector((1, 0, 0))).normalized()
        for k in range(11):
            a = math.radians(-130 + 26 * k)
            d = Vector((1, 0, 0)) * math.sin(a) - u * math.cos(a) if u.z < 0 else Vector((1, 0, 0)) * math.sin(a) + u * math.cos(a)
            t = d.cross(n)
            p = [c + n * 0.003 + d * r + t * w for r, w in ((0.040, -0.0014), (0.040, 0.0014), (0.050, 0.0014), (0.050, -0.0014))]
            guardar("risco", malha("risco", p, [(0, 1, 2, 3)]), VERMELHO if k > 8 else MARCADOR)
    caixa("coluna", (VOLANTE.x, 0.200, 1.142), (0.085, 0.210, 0.085), PAINEL, 0.018, gira("X", -INCLINA))
    for x in (-1, 1):
        tubo("haste", [(VOLANTE.x + x * 0.04, 0.135, 1.168), (VOLANTE.x + x * 0.150, 0.125, 1.185)], 0.008, PRETO, 8)
    cilindro("ignicao", (VOLANTE.x + 0.165, 0.228, 1.120), (VOLANTE.x + 0.165, 0.203, 1.117), 0.018, CROMO, 14)
    # Console, câmbio e freio de mão.
    caixa("console", (0, -0.20, 0.905), (0.215, 0.62, 0.180), PAINEL, 0.020, partes=3)
    caixa("descanso_braco", (0, -0.420, 1.030), (0.205, 0.270, 0.070), COURO, 0.022, partes=3)
    for x, y, h in ((-0.030, 0.060, 0.170), (0.055, 0.055, 0.115)):
        torno("coifa", [(0.0, 0.048), (0.018, 0.034), (0.040, 0.014)], (x, y, 0.985), (0, -0.1, 1), COURO, 14, False)
        cilindro("alavanca", (x, y, 0.985), (x, y - 0.025, 0.985 + h), 0.008, CROMO, 8)
        torno("bola", [(-0.026, 0.001), (-0.020, 0.018), (0.0, 0.027), (0.020, 0.020), (0.028, 0.001)], (x, y - 0.026, 0.990 + h), (0, 0, 1), PRETO, 14, False)
    dois(lambda x: cilindro("porta_copo", (x * 0.045, -0.130, 0.990), (x * 0.045, -0.130, 0.998), 0.038, SOMBRA, 16))
    for x in (-0.50, -0.38, -0.25):
        caixa("pedal", (x, 0.420, 0.860), (0.060 if x < -0.3 else 0.045, 0.016, 0.075 if x < -0.3 else 0.130), CINZA, 0.005, gira("X", -28))
    # Bancos.
    def banco(x, y, larga=0.50, encosto=0.60, cabeca=True):
        caixa("trilho", (x, y, 0.795), (larga * 0.75, 0.40, 0.090), PRETO, 0.0)
        caixa("assento", (x, y + 0.010, 0.905), (larga * 0.74, 0.500, 0.130), TECIDO, 0.045, gira("X", 5), partes=3)
        for s in (-1, 1):
            caixa("aba", (x + s * larga * 0.41, y + 0.010, 0.925), (0.095, 0.490, 0.150), COURO, 0.040, gira("X", 5), partes=3)
        g = gira("X", 14)
        c = Vector((x, y - 0.245, 0.930))
        caixa("encosto", c + g @ Vector((0, 0, encosto * 0.5)), (larga * 0.74, 0.110, encosto), TECIDO, 0.045, g, (0.88, 0.9), 3)
        for s in (-1, 1):
            caixa("aba_encosto", c + g @ Vector((s * larga * 0.40, 0.018, encosto * 0.46)), (0.090, 0.135, encosto * 0.86), COURO, 0.040, g, (0.8, 0.85), 3)
        caixa("costa", c + g @ Vector((0, -0.055, encosto * 0.48)), (larga * 0.86, 0.030, encosto * 0.90), PRETO, 0.012, g, (0.86, 1))
        if cabeca:
            for s in (-1, 1):
                a, b = c + g @ Vector((s * 0.055, 0, encosto - 0.02)), c + g @ Vector((s * 0.055, 0, encosto + 0.08))
                cilindro("pino_cabeca", a, b, 0.007, CROMO, 8)
            caixa("apoio_cabeca", c + g @ Vector((0, 0.005, encosto + 0.135)), (0.255, 0.105, 0.165), COURO, 0.045, g, (0.85, 0.85), 3)
    banco(-0.365, -0.300)
    banco(0.365, -0.300)
    banco(0.0, -1.130, 0.92, 0.46, False)
    # Forro das portas.
    def porta(x):
        placa("forro_porta", [(-0.49, 0.78), (0.44, 0.78), (0.44, 1.290), (-0.49, 1.290)], [], lambda u, v, e: Vector((x * (0.728 - e), u, v)), 0.020, PAINEL, 0.006, 2)
        caixa("apoio_porta", (x * 0.680, -0.115, 1.075), (0.070, 0.440, 0.065), COURO, 0.022, partes=3)
        caixa("rede_porta", (x * 0.700, 0.02, 0.890), (0.016, 0.60, 0.120), CARPETE, 0.006)
        tubo("puxador", [(x * 0.708, 0.20, 1.170), (x * 0.672, 0.19, 1.170), (x * 0.672, 0.05, 1.170), (x * 0.708, 0.04, 1.170)], 0.011, CROMO, 8, 0.02)
        placa("forro_tras", [(-1.70, 1.05), (-0.52, 0.76), (-0.52, 1.290), (-1.70, 1.290)], [], lambda u, v, e: Vector((x * (0.727 - e), u, v)), 0.012, PAINEL)
        caixa("paralama_dentro", (x * 0.62, -1.20, 0.93), (0.22, 1.02, 0.36), CARPETE, 0.03)
        # Gaiola de proteção.
        tubo("gaiola", [(x * 0.690, 0.455, 1.30), (x * 0.635, 0.200, 1.800), (x * 0.625, -0.560, 1.815), (x * 0.625, -1.480, 1.790), (x * 0.670, -1.640, 1.300)], 0.027, PRETO, 10, 0.10)
        tubo("gaiola_meio", [(x * 0.690, -0.560, 0.780), (x * 0.690, -0.560, 1.350), (x * 0.625, -0.560, 1.815)], 0.027, PRETO, 10, 0.08)
        caixa("quebra_sol", (x * 0.335, 0.165, 1.795), (0.400, 0.150, 0.014), TECIDO, 0.005, gira("X", 24))
    dois(porta)
    for y, z in ((0.200, 1.805), (-0.560, 1.815), (-1.480, 1.790)):
        tubo("travessa_gaiola", [(-0.620, y, z), (0.620, y, z)], 0.025, PRETO, 10)
    secoes = [[Vector((x, y, 1.848 - 0.03 * (abs(x) / 0.66) ** 3)) for x in (-0.66, -0.4, 0.0, 0.4, 0.66)] for y in (0.24, -0.5, -1.55)]
    pele("forro", secoes, TECIDO)
    caixa("espelho_dentro", (0.0, 0.225, 1.720), (0.230, 0.022, 0.066), PRETO, 0.012, partes=3)
    caixa("vidro_espelho_dentro", (0.0, 0.2125, 1.720), (0.205, 0.004, 0.048), ESPELHO, 0.0)
    cilindro("haste_espelho", (0, 0.230, 1.750), (0, 0.265, 1.800), 0.008, PRETO, 8)


def volante():
    """Volante com o centro na origem e o eixo em Y. A Godot o põe no lugar e o gira."""
    GRUPO["nome"] = "volante"
    n = 36
    pts = [(0.186 * math.sin(math.tau * k / n), 0.0, 0.186 * math.cos(math.tau * k / n)) for k in range(n)]
    tubo("aro_volante", pts, 0.0155, COURO, 12, 0.0, True, 1)
    caixa("miolo", (0, 0.022, -0.006), (0.150, 0.050, 0.120), PAINEL, 0.026, partes=3)
    caixa("tampa_miolo", (0, -0.006, -0.004), (0.110, 0.014, 0.084), COURO, 0.006, partes=3)
    for x in (-1, 1):
        pele("raio", [[(x * 0.060, 0.020, 0.022), (x * 0.060, 0.004, 0.018), (x * 0.060, 0.004, -0.018), (x * 0.060, 0.020, -0.022)],
                      [(x * 0.176, 0.008, 0.016), (x * 0.176, -0.006, 0.013), (x * 0.176, -0.006, -0.013), (x * 0.176, 0.008, -0.016)]], CINZA, 0.0, True, True)
        caixa("botoes", (x * 0.105, 0.000, 0.0), (0.034, 0.012, 0.024), PRETO, 0.004)
    pele("raio_baixo", [[(-0.030, 0.020, -0.050), (0.030, 0.020, -0.050), (0.026, 0.004, -0.050), (-0.026, 0.004, -0.050)],
                        [(-0.020, 0.008, -0.176), (0.020, 0.008, -0.176), (0.016, -0.006, -0.176), (-0.016, -0.006, -0.176)]], CINZA, 0.0, True, True)


# --- Assar e exportar --------------------------------------------------------

def juntar(nome):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    objetos = PECAS[nome]
    dep = bpy.context.evaluated_depsgraph_get()
    for o in objetos:
        nova = bpy.data.meshes.new_from_object(o.evaluated_get(dep))
        o.modifiers.clear()
        o.data = nova
        o.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = nome
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(33))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    o.data.calc_loop_triangles()
    print(nome, len(o.data.loop_triangles), "triângulos", flush=True)
    return o


def desdobrar(objetos, folga):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objetos:
        o.select_set(True)
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = objetos[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=folga, area_weight=0.6, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def assar(objetos, nome, lado_):
    """Cor, oclusão, aspereza, metal e relevo numa folha só para todos estes objetos."""
    import numpy as np
    cena.render.engine = "CYCLES"
    cena.cycles.device = "CPU"
    cena.cycles.samples = AMOSTRAS
    cena.cycles.use_denoising = False
    cena.render.bake.margin = 6
    cena.world = cena.world or bpy.data.worlds.new("mundo")
    cena.world.light_settings.distance = 0.35
    fotos = {}
    passos = {"cor": "EMIT", "ao": "AO", "aspero": "ROUGHNESS", "metal": "EMIT", "normal": "NORMAL"}
    mats = {m for o in objetos for m in o.data.materials}
    for passo, tipo in passos.items():
        foto = bpy.data.images.new(f"{nome}_{passo}", lado_, lado_, float_buffer=False, is_data=passo != "cor")
        for m in mats:
            nos, liga = m.node_tree.nodes, m.node_tree.links
            alvo = nos.get("alvo") or nos.new("ShaderNodeTexImage")
            alvo.name = "alvo"
            alvo.image = foto
            nos.active = alvo
            b = nos["Principled BSDF"]
            saida = next(n for n in nos if n.type == "OUTPUT_MATERIAL")
            for l in list(saida.inputs["Surface"].links):
                liga.remove(l)
            if tipo == "EMIT":
                emite = nos.get("emite") or nos.new("ShaderNodeEmission")
                emite.name = "emite"
                for l in list(emite.inputs["Color"].links):
                    liga.remove(l)
                fonte = b.inputs["Base Color"] if passo == "cor" else b.inputs["Metallic"]
                if fonte.links:
                    liga.new(fonte.links[0].from_socket, emite.inputs["Color"])
                else:
                    v = fonte.default_value
                    emite.inputs["Color"].default_value = tuple(v) if passo == "cor" else (v, v, v, 1.0)
                liga.new(emite.outputs["Emission"], saida.inputs["Surface"])
            else:
                liga.new(b.outputs["BSDF"], saida.inputs["Surface"])
        cena.cycles.samples = {"EMIT": 1, "ROUGHNESS": 1, "NORMAL": 12, "AO": AMOSTRAS}[tipo]
        for i, o in enumerate(objetos):
            for q in bpy.context.selected_objects:
                q.select_set(False)
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type=tipo, use_clear=i == 0, margin=6)
        foto.filepath_raw = str(SAIDA / f"{nome}_{passo}.png")
        foto.file_format = "PNG"
        foto.save()
        print("assado", nome, passo, flush=True)


def exportar(objetos, nome):
    for q in bpy.context.selected_objects:
        q.select_set(False)
    vazio = bpy.data.materials.new("vazio")
    for o in objetos:
        o.select_set(True)
        o.data.materials.clear()
        o.data.materials.append(vazio)
    bpy.ops.export_scene.gltf(filepath=str(SAIDA / f"{nome}.glb"), use_selection=True, export_materials="NONE",
                              export_tangents=False, export_yup=True, export_apply=False, export_animations=False)


if __name__ == "__main__":
    SAIDA.mkdir(parents=True, exist_ok=True)
    carroceria()
    vidros()
    cabine()
    volante()
    roda()
    prontos = {n: juntar(n) for n in PECAS}
    if "--bruto" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=str(SAIDA / "jipe.blend"))
    if "--so-forma" not in sys.argv:
        desdobrar([prontos["carroceria"], prontos["vidros"]], 0.0012)
        desdobrar([prontos["cabine"], prontos["volante"]], 0.0012)
        desdobrar([prontos["roda"]], 0.002)
        so = [a[5:] for a in sys.argv if a.startswith("--so=")]
        # Cada folha é assada sozinha, com o resto do carro fazendo sombra.
        for nome, objetos, lado_ in (("jipe_trilha", [prontos["carroceria"]], LADO), ("jipe_cabine", [prontos["cabine"], prontos["volante"]], LADO // 2),
                                     ("jipe_roda", [prontos["roda"]], LADO // 2)):
            if so and nome not in so:
                continue
            for n, o in prontos.items():
                o.hide_render = n in ("roda", "vidros", "volante") and o not in objetos or (nome == "jipe_roda" and n != "roda")
            assar(objetos, nome, lado_)
    exportar(list(prontos.values()), "jipe_trilha")
