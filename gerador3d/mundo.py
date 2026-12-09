"""Constrói o mundo 3D (cidade, céu, personagens em bloco, objetos) dentro do Blender (bpy)."""
import bpy, bmesh, math, random, os
from mathutils import Vector, Euler, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, 'fontes', 'montserrat-900.ttf')


# ------------------------------------------------------------------ util
def lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


_MATS = {}


def mat(hexcol, rough=0.55, metal=0.0, emit=0.0, coat=0.0, name=None, alpha=1.0):
    key = name or (hexcol, rough, metal, emit, coat, alpha)
    if key in _MATS:
        return _MATS[key]
    m = bpy.data.materials.new(str(name or hexcol))
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(hexcol)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if emit:
        b.inputs['Emission Color'].default_value = lin(hexcol)
        b.inputs['Emission Strength'].default_value = emit
    if coat:
        b.inputs['Coat Weight'].default_value = coat
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha
    _MATS[key] = m
    return m


def link(ob, coll=None):
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def empty(name, loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    link(e)
    if parent:
        e.parent = parent
    return e


def mesh_from_bm(name, bm, m=None, parent=None, loc=(0, 0, 0), smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    if m:
        me.materials.append(m)
    link(ob)
    ob.location = loc
    if parent:
        ob.parent = parent
    return ob


def box(name, size, loc=(0, 0, 0), m=None, parent=None, bevel=0.06, seg=3, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    ob = mesh_from_bm(name, bm, m, parent, loc)
    ob.rotation_euler = rot
    if bevel:
        md = ob.modifiers.new('bev', 'BEVEL')
        md.width = bevel
        md.segments = seg
        md.limit_method = 'NONE'
        for p in ob.data.polygons:
            p.use_smooth = True
        ob.data.shade_smooth() if hasattr(ob.data, 'shade_smooth') else None
    return ob


def sphere(name, r, loc=(0, 0, 0), m=None, parent=None, scale=(1, 1, 1), seg=24):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    ob = mesh_from_bm(name, bm, m, parent, loc, smooth=True)
    ob.scale = scale
    return ob


def cyl(name, r, depth, loc=(0, 0, 0), m=None, parent=None, rot=(0, 0, 0), seg=32, r2=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    ob = mesh_from_bm(name, bm, m, parent, loc, smooth=True)
    ob.rotation_euler = rot
    if bevel:
        md = ob.modifiers.new('bev', 'BEVEL')
        md.width = bevel
        md.segments = 2
        md.limit_method = 'ANGLE'
        md.angle_limit = math.radians(50)
    return ob


def torus(name, R, r, loc=(0, 0, 0), m=None, parent=None, rot=(0, 0, 0), seg=40):
    bm = bmesh.new()
    verts = []
    ms = 12
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = []
        for j in range(ms):
            b = 2 * math.pi * j / ms
            ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
        verts.append(ring)
    for i in range(seg):
        for j in range(ms):
            bm.faces.new((verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % ms], verts[i][(j + 1) % ms]))
    ob = mesh_from_bm(name, bm, m, parent, loc, smooth=True)
    ob.rotation_euler = rot
    return ob


def curve_line(name, pts, depth, m, parent=None, closed=False):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = depth
    cu.bevel_resolution = 3
    cu.resolution_u = 12
    sp = cu.splines.new('BEZIER')
    sp.bezier_points.add(len(pts) - 1)
    for bp, p in zip(sp.bezier_points, pts):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = 'AUTO'
    sp.use_cyclic_u = closed
    ob = bpy.data.objects.new(name, cu)
    cu.materials.append(m)
    link(ob)
    if parent:
        ob.parent = parent
    return ob


def set_curve(ob, pts):
    bps = ob.data.splines[0].bezier_points
    for bp, p in zip(bps, pts):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = 'AUTO'


def text_obj(name, body, size, m, loc=(0, 0, 0), rot=(math.pi / 2, 0, 0), extrude=0.02, parent=None):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = body
    cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    cu.size = size
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.extrude = extrude
    cu.space_line = 0.95
    ob = bpy.data.objects.new(name, cu)
    cu.materials.append(m)
    link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    if parent:
        ob.parent = parent
    return ob


def look_at(ob, target, roll=0.0):
    d = Vector(target) - ob.location
    q = d.to_track_quat('-Z', 'Y')
    ob.rotation_mode = 'QUATERNION'
    if roll:
        q = q @ Quaternion((0, 0, 1), roll)
    ob.rotation_quaternion = q


def hide(ob, h=True):
    ob.hide_render = h
    for c in ob.children_recursive:
        c.hide_render = h


# ------------------------------------------------------------------ render setup
def setup_render(res=(720, 1280), spp=8):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    c = sc.cycles
    c.device = 'CPU'
    c.samples = spp
    c.use_adaptive_sampling = False
    c.use_denoising = True
    c.denoiser = 'OPENIMAGEDENOISE'
    c.max_bounces = 4
    c.diffuse_bounces = 2
    c.glossy_bounces = 2
    c.transmission_bounces = 2
    c.transparent_max_bounces = 4
    c.volume_bounces = 0
    c.caustics_reflective = c.caustics_refractive = False
    c.blur_glossy = 1.0
    c.sample_clamp_indirect = 4.0
    sc.render.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.film_transparent = False
    try:
        sc.view_settings.view_transform = 'AgX'
        sc.view_settings.look = 'AgX - Punchy'
    except Exception:
        pass
    sc.view_settings.exposure = 0.25


# ------------------------------------------------------------------ céu
SKY = {}


def build_sky():
    sc = bpy.context.scene
    w = bpy.data.worlds.new('ceu')
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    N, L = nt.nodes, nt.links
    for n in list(N):
        N.remove(n)
    out = N.new('ShaderNodeOutputWorld')
    tc = N.new('ShaderNodeTexCoord')
    sep = N.new('ShaderNodeSeparateXYZ')
    L.new(tc.outputs['Generated'], sep.inputs[0])
    # gradiente: horizonte -> zênite
    mr = N.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = -0.05
    mr.inputs['From Max'].default_value = 0.65
    L.new(sep.outputs['Z'], mr.inputs['Value'])
    mix = N.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    L.new(mr.outputs['Result'], mix.inputs['Factor'])
    bg_cam = N.new('ShaderNodeBackground')
    L.new(mix.outputs['Result'], bg_cam.inputs['Color'])
    bg_amb = N.new('ShaderNodeBackground')
    lp = N.new('ShaderNodeLightPath')
    ms = N.new('ShaderNodeMixShader')
    L.new(lp.outputs['Is Camera Ray'], ms.inputs['Fac'])
    L.new(bg_amb.outputs[0], ms.inputs[1])
    L.new(bg_cam.outputs[0], ms.inputs[2])
    L.new(ms.outputs[0], out.inputs['Surface'])
    SKY.update(hor=mix.inputs['A'], zen=mix.inputs['B'], amb=bg_amb.inputs['Color'], amb_s=bg_amb.inputs['Strength'],
               cam_s=bg_cam.inputs['Strength'])
    # sol
    sd = bpy.data.lights.new('sol', 'SUN')
    sd.energy = 4.2
    sd.angle = math.radians(3)
    sun = bpy.data.objects.new('sol', sd)
    link(sun)
    sun.rotation_euler = Euler((math.radians(42), 0, math.radians(-35)))
    SKY['sun'] = sun
    # disco do sol visível (para o plano do pôr do sol)
    SKY['sundisk'] = sphere('sol_disco', 18, (120, 600, 60), mat('#ffb347', emit=2.2, name='sol_disco'))
    SKY['moon'] = sphere('lua', 10, (-80, 400, 140), mat('#f4f1d8', emit=3.0, name='lua'))
    sky_mode('dia')


PALETAS = {
    # horizonte, zênite, ambiente, força amb, sol(cor), força sol, elevação sol
    'dia': ('#bfe4ff', '#2a7de6', '#8fbfff', 0.65, '#fff4e2', 5.0, 48),
    'manha': ('#ffe0b0', '#4a98ea', '#b0cbff', 0.6, '#ffe2bc', 4.4, 26),
    'tarde': ('#ff9a4a', '#7a5fc4', '#ffb27a', 0.7, '#ffae5c', 3.6, 12),
    'por': ('#ff6a2a', '#4a2f8a', '#ff9466', 0.6, '#ff8a3c', 3.0, 6),
    'noite': ('#1f3570', '#060b22', '#22345e', 0.35, '#7d95ff', 0.35, 40),
}


def mixhex(a, b, f):
    A, B = lin(a), lin(b)
    return tuple(A[i] * (1 - f) + B[i] * f for i in range(3)) + (1.0,)


def sky_mode(a, b=None, f=0.0):
    pa = PALETAS[a]
    pb = PALETAS[b or a]
    SKY['hor'].default_value = mixhex(pa[0], pb[0], f)
    SKY['zen'].default_value = mixhex(pa[1], pb[1], f)
    SKY['amb'].default_value = mixhex(pa[2], pb[2], f)
    SKY['amb_s'].default_value = pa[3] * (1 - f) + pb[3] * f
    if 'haze' in SKY:
        h = mixhex(pa[0], pb[0], f)
        SKY['haze'].default_value = tuple(v * (0.35 if (b or a) == 'noite' else 0.8) for v in h[:3]) + (1.0,)
    sun = SKY['sun']
    sun.data.color = mixhex(pa[4], pb[4], f)[:3]
    sun.data.energy = pa[5] * (1 - f) + pb[5] * f
    elev = pa[6] * (1 - f) + pb[6] * f
    sun.rotation_euler = Euler((math.radians(90 - elev), 0, math.radians(-35 if (b or a) != 'por' else 160)))
    night = (a == 'noite') and (b in (None, 'noite'))
    hide(SKY['moon'], not night)
    for l in LAMPS:
        l.hide_render = not night
    for g in LAMP_GLOW:
        g.hide_render = not night


# ------------------------------------------------------------------ nuvens
CLOUDS = []


def cloud(name, loc, s=1.0, seed=0):
    rnd = random.Random(seed)
    root = empty(name, loc)
    m = mat('#ffffff', rough=0.9, emit=0.35, name='nuvem')
    parts = [(0, 0, 0, 3.2), (3.0, 0.3, -0.4, 2.4), (-3.0, -0.2, -0.5, 2.3), (1.4, 0.8, 1.4, 2.2), (-1.5, 0.6, 1.1, 2.0),
             (5.2, 0, -1.0, 1.6), (-5.0, 0, -1.0, 1.5)]
    for i, (x, y, z, r) in enumerate(parts):
        r *= rnd.uniform(0.85, 1.15)
        sphere(f'{name}_{i}', r, (x, y, z), m, root, seg=16)
    root.scale = (s, s * 0.8, s * 0.75)
    CLOUDS.append(root)
    return root


def build_clouds():
    rnd = random.Random(7)
    for i in range(26):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(140, 260)
        cloud(f'nuvem{i}', (math.cos(a) * d, math.sin(a) * d, rnd.uniform(45, 95)), rnd.uniform(2.2, 3.8), i)


# ------------------------------------------------------------------ cidade
LAMPS, LAMP_GLOW = [], []
TOWN = {}

WALL = ['#f3e6cf', '#f6efe2', '#efd9b8', '#f2e2d0']
ROOF = ['#e8572e', '#e0662f', '#d94b2b']


def gable_roof(name, w, d, h, m, loc, parent=None, over=0.35):
    bm = bmesh.new()
    W, D = w / 2 + over, d / 2 + over
    v = [bm.verts.new(p) for p in [(-W, -D, 0), (W, -D, 0), (W, D, 0), (-W, D, 0), (-W, 0, h), (W, 0, h)]]
    bm.faces.new((v[0], v[1], v[5], v[4]))
    bm.faces.new((v[3], v[4], v[5], v[2]))
    bm.faces.new((v[0], v[4], v[3]))
    bm.faces.new((v[1], v[2], v[5]))
    bm.faces.new((v[0], v[3], v[2], v[1]))
    ob = mesh_from_bm(name, bm, m, parent, loc)
    sol = ob.modifiers.new('sol', 'SOLIDIFY')
    sol.thickness = 0.18
    return ob


def house(name, x, y, rot, w=6, d=5, h=4.5, seed=0, detail=True):
    rnd = random.Random(seed)
    root = empty(name, (x, y, 0))
    root.rotation_euler = (0, 0, rot)
    wall = mat(rnd.choice(WALL), rough=0.8)
    box(name + '_parede', (w, d, h), (0, 0, h / 2), wall, root, bevel=0.06)
    gable_roof(name + '_telhado', w, d, h * 0.45, mat(rnd.choice(ROOF), rough=0.6), (0, 0, h), root)
    if detail:
        door = mat(rnd.choice(['#1aa39a', '#2a6fd1', '#8a4b2a']), rough=0.5)
        box(name + '_porta', (1.1, 0.12, 2.0), (rnd.uniform(-1.2, 1.2), -d / 2 - 0.02, 1.0), door, root, bevel=0.04)
        frame = mat('#2f6fd8', rough=0.5)
        glass = mat('#1d2a44', rough=0.15)
        shut = mat(rnd.choice(['#f5c518', '#2d9c5a', '#2f6fd8']), rough=0.6)
        for wx in (-w / 2 + 1.2, w / 2 - 1.2):
            for wz in ((h * 0.72,) if h < 5 else (h * 0.35, h * 0.75)):
                box(name + '_jan', (0.95, 0.1, 1.0), (wx, -d / 2 - 0.03, wz), frame, root, bevel=0.03)
                box(name + '_vid', (0.75, 0.1, 0.8), (wx, -d / 2 - 0.06, wz), glass, root, bevel=0.0)
                for sx in (-0.62, 0.62):
                    box(name + '_ven', (0.3, 0.08, 1.05), (wx + sx, -d / 2 - 0.05, wz), shut, root, bevel=0.02)
    return root


def lamp_post(name, x, y):
    root = empty(name, (x, y, 0))
    blk = mat('#1b1b1f', rough=0.4)
    cyl(name + '_poste', 0.09, 4.2, (0, 0, 2.1), blk, root)
    box(name + '_cab', (0.45, 0.45, 0.6), (0, 0, 4.45), blk, root, bevel=0.04)
    g = box(name + '_luz', (0.34, 0.47, 0.4), (0, 0, 4.42), mat('#ffd98a', emit=12.0, name='lampada'), root, bevel=0.02)
    LAMP_GLOW.append(g)
    ld = bpy.data.lights.new(name + '_l', 'POINT')
    ld.energy = 220
    ld.color = (1.0, 0.78, 0.45)
    ld.shadow_soft_size = 0.3
    lo = bpy.data.objects.new(name + '_l', ld)
    link(lo)
    lo.parent = root
    lo.location = (0, 0, 4.0)
    LAMPS.append(lo)
    return root


def tree(name, x, y, s=1.0):
    root = empty(name, (x, y, 0))
    cyl(name + '_tronco', 0.25, 2.4, (0, 0, 1.2), mat('#7a4a26', rough=0.9), root)
    g = mat('#3fae46', rough=0.8)
    box(name + '_copa1', (2.6, 2.6, 2.2), (0, 0, 3.2), g, root, bevel=0.5)
    box(name + '_copa2', (1.8, 1.8, 1.6), (0, 0, 4.5), mat('#4cc254', rough=0.8), root, bevel=0.4)
    root.scale = (s, s, s)
    return root


def clock_face(name, loc, r, parent):
    root = empty(name, loc, parent)
    root.rotation_euler = (math.pi / 2, 0, 0)
    cyl(name + '_aro', r * 1.08, 0.12, (0, 0, -0.02), mat('#1b1b1f', rough=0.4), root)
    cyl(name + '_mostra', r, 0.14, (0, 0, 0), mat('#fbfbf6', rough=0.4), root)
    blk = mat('#1b1b1f', rough=0.4)
    for i in range(12):
        a = i * math.pi / 6
        box(name + f'_m{i}', (0.06, r * 0.16, 0.06), (math.sin(a) * r * 0.82, math.cos(a) * r * 0.82, 0.08), blk, root, bevel=0,
            rot=(0, 0, -a))
    hp = empty(name + '_ph', (0, 0, 0.1), root)
    box(name + '_h', (0.09, r * 0.5, 0.05), (0, r * 0.22, 0), blk, hp, bevel=0)
    mp = empty(name + '_pm', (0, 0, 0.14), root)
    box(name + '_min', (0.06, r * 0.75, 0.05), (0, r * 0.35, 0), blk, mp, bevel=0)
    hp.rotation_euler = (0, 0, -math.radians(300))
    mp.rotation_euler = (0, 0, 0)
    TOWN.setdefault('ponteiros', []).append((hp, mp))
    return root


def build_town():
    rnd = random.Random(3)
    # chão
    gm = bpy.data.materials.new('grama')
    gm.use_nodes = True
    nt = gm.node_tree
    b = nt.nodes['Principled BSDF']
    nz = nt.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = 0.08
    cr = nt.nodes.new('ShaderNodeValToRGB')
    cr.color_ramp.elements[0].color = lin('#4fb043')
    cr.color_ramp.elements[1].color = lin('#6cc84e')
    nt.links.new(nz.outputs['Fac'], cr.inputs['Fac'])
    tc = nt.nodes.new('ShaderNodeTexCoord')
    vl = nt.nodes.new('ShaderNodeVectorMath')
    vl.operation = 'LENGTH'
    nt.links.new(tc.outputs['Object'], vl.inputs[0])
    mr = nt.nodes.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = 220
    mr.inputs['From Max'].default_value = 2600
    nt.links.new(vl.outputs['Value'], mr.inputs['Value'])
    mx = nt.nodes.new('ShaderNodeMix')
    mx.data_type = 'RGBA'
    nt.links.new(mr.outputs['Result'], mx.inputs['Factor'])
    nt.links.new(cr.outputs['Color'], mx.inputs['A'])
    mx.inputs['B'].default_value = lin('#bfe4ff')
    nt.links.new(mx.outputs['Result'], b.inputs['Base Color'])
    em = nt.nodes.new('ShaderNodeMath')
    em.operation = 'MULTIPLY'
    em.inputs[1].default_value = 0.9
    nt.links.new(mr.outputs['Result'], em.inputs[0])
    nt.links.new(mx.outputs['Result'], b.inputs['Emission Color'])
    nt.links.new(em.outputs[0], b.inputs['Emission Strength'])
    SKY['haze'] = mx.inputs['B']
    b.inputs['Roughness'].default_value = 0.9
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=7000)
    mesh_from_bm('chao', bm, gm)
    # praça (pedras)
    pm = bpy.data.materials.new('pedra')
    pm.use_nodes = True
    nt = pm.node_tree
    b = nt.nodes['Principled BSDF']
    br = nt.nodes.new('ShaderNodeTexBrick')
    br.inputs['Scale'].default_value = 0.9
    br.inputs['Color1'].default_value = lin('#ddd0b8')
    br.inputs['Color2'].default_value = lin('#c9bca4')
    br.inputs['Mortar'].default_value = lin('#a89a82')
    br.inputs['Mortar Size'].default_value = 0.025
    tc = nt.nodes.new('ShaderNodeTexCoord')
    nt.links.new(tc.outputs['Object'], br.inputs['Vector'])
    nt.links.new(br.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.85
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=19)
    mesh_from_bm('praca', bm, pm, loc=(0, 2, 0.015))
    # casas ao redor da praça
    k = 0
    for i, x in enumerate(range(-17, 18, 7)):
        house(f'casaN{k}', x, 27 if abs(x) > 6 else 40, 0, seed=k, h=rnd.choice([4.5, 5.5, 6.5]))
        k += 1
    for y in range(-12, 26, 7):
        house(f'casaL{k}', -25, y, math.pi / 2, seed=k, h=rnd.choice([4.5, 5.5, 6.5]))
        k += 1
        house(f'casaR{k}', 25, y, -math.pi / 2, seed=k, h=rnd.choice([4.5, 5.5, 6.5]))
        k += 1
    for x in range(-17, 18, 7):
        house(f'casaS{k}', x, -24, math.pi, seed=k, h=rnd.choice([4.5, 5.5]))
        k += 1
    # cidade distante (vista aérea)
    for gx in range(-130, 131, 13):
        for gy in range(-130, 131, 13):
            if abs(gx) < 34 and abs(gy) < 48:
                continue
            if rnd.random() < 0.35:
                continue
            house(f'longe{k}', gx + rnd.uniform(-2, 2), gy + rnd.uniform(-2, 2), rnd.choice([0, math.pi / 2, math.pi]),
                  seed=k, detail=False, h=rnd.choice([4, 5]))
            k += 1
    # prefeitura com torre do relógio
    pref = empty('prefeitura', (0, 30, 0))
    TOWN['pref'] = pref
    cream = mat('#f3e6cf', rough=0.8)
    box('pref_corpo', (16, 8, 8), (0, 0, 4), cream, pref, bevel=0.08)
    gable_roof('pref_tel', 16, 8, 2.5, mat('#e8572e', rough=0.6), (0, 0, 8), pref)
    box('pref_torre', (5, 5, 18), (0, -0.5, 9), cream, pref, bevel=0.08)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=4.0, radius2=0.0, depth=4.0)
    tel = mesh_from_bm('pref_pico', bm, mat('#e8572e', rough=0.6), pref, (0, -0.5, 20))
    tel.rotation_euler = (0, 0, math.pi / 4)
    box('pref_cornija', (5.6, 5.6, 0.5), (0, -0.5, 18.1), mat('#d9c8a8', rough=0.7), pref, bevel=0.05)
    clock_face('relogio', (0, -3.06, 15.0), 1.7, pref)
    # nicho do sino (abaixo do relógio)
    box('pref_nicho', (2.4, 0.4, 3.0), (0, -3.0, 10.6), mat('#24406e', rough=0.6), pref, bevel=0.05)
    box('pref_nicho_mold', (2.9, 0.3, 3.5), (0, -2.9, 10.6), mat('#d6b06a', rough=0.5), pref, bevel=0.06)
    box('pref_varanda', (5.4, 1.4, 0.3), (0, -3.6, 7.75), mat('#d9c8a8', rough=0.7), pref, bevel=0.05)
    for x in (-2.55, -1.3, 0, 1.3, 2.55):
        cyl('pref_balaust', 0.07, 0.9, (x, -4.2, 8.35), mat('#f6efe2', rough=0.7), pref, seg=10)
    box('pref_corrimao', (5.4, 0.14, 0.12), (0, -4.2, 8.82), mat('#f6efe2', rough=0.7), pref, bevel=0.03)
    box('pref_porta', (3.0, 0.3, 4.0), (0, -4.1, 2.0), mat('#7a4a26', rough=0.6), pref, bevel=0.06)
    for x in (-5.5, -3.2, 3.2, 5.5):
        box('pref_jan', (1.4, 0.2, 2.2), (x, -4.05, 5.2), mat('#2f6fd8', rough=0.5), pref, bevel=0.04)
        box('pref_jvid', (1.0, 0.2, 1.8), (x, -4.12, 5.2), mat('#1d2a44', rough=0.2), pref, bevel=0)
    # postes de luz
    for (x, y) in [(-9, -6), (9, -6), (-9, 12), (9, 12), (-14, 22), (14, 22)]:
        lamp_post(f'poste{x}_{y}', x, y)
    # árvores
    for (x, y, s) in [(-20, -18, 1.1), (20, -18, 1.0), (-20, 33, 1.2), (20, 33, 1.0), (-32, 5, 1.3), (32, 8, 1.2)]:
        tree(f'arvore{x}_{y}', x, y, s)
    # lago
    cyl('lago', 26, 0.1, (-70, 60, 0.04), mat('#2a8ae0', rough=0.08), seg=48)
    # estacas na praça (onde amarram as cordas)
    TOWN['estacas'] = []
    wood = mat('#8a5a32', rough=0.8)
    for i, (x, y) in enumerate([(-6, -2), (-2, 4), (3, -3), (6, 5), (-5, 9), (2, 11), (8, -1), (-8, 3), (0, -6), (5, 9)]):
        e = cyl(f'estaca{i}', 0.16, 1.1, (x, y, 0.55), wood, seg=12)
        TOWN['estacas'].append(e)
    # placa
    pl = empty('placa', (-4, -9, 0))
    TOWN['placa'] = pl
    for x in (-1.6, 1.6):
        cyl('placa_pe', 0.13, 2.2, (x, 0.05, 1.1), mat('#6b3f22', rough=0.8), pl, seg=12)
    box('placa_tab', (4.6, 0.22, 2.4), (0, 0, 2.6), mat('#c8935a', rough=0.75), pl, bevel=0.06)
    box('placa_mold', (4.9, 0.18, 2.7), (0, 0.06, 2.6), mat('#7a4a26', rough=0.75), pl, bevel=0.06)
    text_obj('placa_txt', 'SEGUREM A CORDA\nATÉ O SINO TOCAR', 0.43, mat('#d9481f', rough=0.6), (0, -0.13, 2.6),
             extrude=0.01, parent=pl)


# ------------------------------------------------------------------ personagens
SKIN = '#f2c79a'
DARK = '#1c1614'


class Char:
    def __init__(self, name, shirt, pants, hair='hero', hair_col='#e8641c', suit=False, cap=None, glasses=False,
                 hat=None, stache=False, scale=1.0, loc=(0, 0, 0), arms_col=None):
        self.name = name
        self.root = empty(name, loc)
        self.root.rotation_mode = 'XYZ'
        self.hips = empty(name + '_quadril', (0, 0, 0.9), self.root)
        sk = mat(SKIN, rough=0.5, name='pele')
        pm = mat(pants, rough=0.6)
        shm = mat(shirt, rough=0.6)
        self.legs = []
        for side, x in (('L', -0.23), ('R', 0.23)):
            p = empty(f'{name}_perna{side}', (x, 0, 0), self.hips)
            box(f'{name}_perna{side}_m', (0.455, 0.46, 0.9), (0, 0, -0.45), pm, p, bevel=0.025, seg=2)
            if suit:
                box(f'{name}_sapato{side}', (0.46, 0.48, 0.1), (0, -0.01, -0.86), mat('#0d0d0f', rough=0.3), p, bevel=0.02)
            self.legs.append(p)
        self.torso = empty(name + '_torso', (0, 0, 0), self.hips)
        box(name + '_tronco', (0.92, 0.46, 0.92), (0, 0, 0.46), shm, self.torso, bevel=0.03, seg=2)
        if suit:
            wm = mat('#f4f4f4', rough=0.5)
            bm = bmesh.new()
            v = [bm.verts.new(p) for p in [(-0.2, 0, 0.92), (0.2, 0, 0.92), (0, 0, 0.5)]]
            bm.faces.new(v)
            mesh_from_bm(name + '_camisa', bm, wm, self.torso, (0, -0.233, 0))
            box(name + '_gravata', (0.075, 0.02, 0.62), (0, -0.242, 0.58), mat('#0d0d0f', rough=0.4), self.torso, bevel=0.01)
            box(name + '_no', (0.1, 0.03, 0.08), (0, -0.242, 0.88), mat('#0d0d0f', rough=0.4), self.torso, bevel=0.015)
        self.arms = []
        acol = mat(arms_col or shirt, rough=0.6)
        for side, x in (('L', -0.69), ('R', 0.69)):
            p = empty(f'{name}_braco{side}', (x, 0, 0.82), self.torso)
            box(f'{name}_braco{side}_m', (0.455, 0.46, 0.69), (0, 0, -0.245), acol, p, bevel=0.025, seg=2)
            box(f'{name}_mao{side}', (0.45, 0.455, 0.24), (0, 0, -0.705), sk, p, bevel=0.025, seg=2)
            self.arms.append(p)
        self.neck = empty(name + '_pescoco', (0, 0, 0.92), self.torso)
        self.head = box(name + '_cabeca', (0.56, 0.54, 0.56), (0, 0, 0.29), sk, self.neck, bevel=0.07, seg=3)
        # decorações num grupo escalado (rosto/cabelo/acessórios feitos para cabeça 0.62)
        self.deco = empty(name + '_deco', (0, 0, 0), self.head)
        self.deco.scale = (0.87, 0.87, 0.87)
        self.faces = {}
        self._build_face()
        hm = mat(hair_col, rough=0.55)
        H = self.deco
        if hair == 'hero':
            self._hero_hair(name, hm, H)
        elif hair == 'long':
            box(name + '_cab1', (0.74, 0.7, 0.2), (0, 0.02, 0.33), hm, H, bevel=0.09)
            box(name + '_cab2', (0.76, 0.3, 0.95), (0, 0.24, -0.1), hm, H, bevel=0.1)
            box(name + '_franja', (0.7, 0.14, 0.16), (0, -0.28, 0.25), hm, H, bevel=0.06)
        elif hair == 'short':
            box(name + '_cab1', (0.7, 0.66, 0.18), (0, 0.02, 0.33), hm, H, bevel=0.08)
            box(name + '_cab2', (0.7, 0.2, 0.4), (0, 0.24, 0.12), hm, H, bevel=0.08)
        elif hair == 'bun':
            box(name + '_cab1', (0.72, 0.68, 0.2), (0, 0.02, 0.33), hm, H, bevel=0.09)
            sphere(name + '_coque', 0.17, (0, 0.18, 0.48), hm, H)
        if cap:
            cm = mat(cap, rough=0.6)
            sphere(name + '_bone', 0.36, (0, 0.02, 0.3), cm, H, scale=(1.0, 1.0, 0.55))
            box(name + '_aba', (0.6, 0.34, 0.05), (0, -0.4, 0.26), cm, H, bevel=0.02)
            box(name + '_cabb', (0.72, 0.2, 0.25), (0, 0.24, 0.1), mat('#ececec', rough=0.7), H, bevel=0.07)
        if hat:
            hmn = mat(hat, rough=0.8)
            cyl(name + '_chap_aba', 0.55, 0.05, (0, 0, 0.33), hmn, H)
            cyl(name + '_chap_copa', 0.33, 0.3, (0, 0, 0.48), hmn, H, r2=0.3)
            cyl(name + '_chap_fita', 0.335, 0.08, (0, 0, 0.38), mat('#2a2a2a'), H)
        if glasses:
            gm = mat('#f2f2f2', rough=0.3)
            box(name + '_oculos', (0.62, 0.06, 0.18), (0, -0.33, 0.04), gm, H, bevel=0.03)
            for x in (-0.14, 0.14):
                box(name + '_lente', (0.2, 0.04, 0.12), (x, -0.365, 0.04), mat('#2b3440', rough=0.15), H, bevel=0.02)
        if stache:
            box(name + '_bigode', (0.28, 0.05, 0.07), (0, -0.325, -0.1), mat('#d8d8d8' if cap else '#3a2414'), H, bevel=0.02)
        self.glasses = glasses
        self.root.scale = (scale, scale, scale)
        self.set_face('normal')

    def _build_face(self):
        n, H = self.name, self.deco
        dk = mat(DARK, rough=0.4, name='olho')
        wh = mat('#ffffff', rough=0.3, name='branco')
        red = mat('#c0392b', rough=0.5, name='lingua')
        y = -0.322
        f = {}
        # normal: olhos pontos + sorriso
        g = empty(n + '_f_normal', (0, 0, 0), H)
        for x in (-0.13, 0.13):
            sphere(n + '_on', 0.05, (x, y, 0.04), dk, g, scale=(1, 0.35, 1.45), seg=16)
            sphere(n + '_onb', 0.016, (x + 0.015, y - 0.02, 0.07), wh, g, seg=8)
        self._arc(n + '_boca_n', g, 0.0, -0.11, 0.1, 200, 340, dk, y)
        f['normal'] = g
        # feliz: olhos ^^ + boca D
        g = empty(n + '_f_feliz', (0, 0, 0), H)
        for x in (-0.13, 0.13):
            self._arc(n + '_ofel', g, x, 0.0, 0.06, 20, 160, dk, y)
        self._halfdisc(n + '_bocaD', g, 0, -0.08, 0.12, dk, red, y)
        f['feliz'] = g
        # sorriso: olhos pontos + boca D
        g = empty(n + '_f_sorri', (0, 0, 0), H)
        for x in (-0.13, 0.13):
            sphere(n + '_os', 0.05, (x, y, 0.04), dk, g, scale=(1, 0.35, 1.45), seg=16)
            sphere(n + '_osb', 0.016, (x + 0.015, y - 0.02, 0.07), wh, g, seg=8)
        self._halfdisc(n + '_bocaS', g, 0, -0.08, 0.11, dk, red, y)
        f['sorri'] = g
        # susto: olhos arregalados + boca O
        g = empty(n + '_f_susto', (0, 0, 0), H)
        for x in (-0.13, 0.13):
            sphere(n + '_ob', 0.085, (x, y + 0.01, 0.05), wh, g, scale=(1, 0.3, 1.15), seg=20)
            sphere(n + '_op', 0.03, (x, y - 0.02, 0.05), dk, g, scale=(1, 0.4, 1), seg=12)
        sphere(n + '_bocaO', 0.06, (0, y, -0.13), dk, g, scale=(1, 0.3, 1.3), seg=16)
        f['susto'] = g
        # preocupado: pontos + boca reta pra baixo
        g = empty(n + '_f_preoc', (0, 0, 0), H)
        for x in (-0.13, 0.13):
            sphere(n + '_opr', 0.05, (x, y, 0.03), dk, g, scale=(1, 0.35, 1.3), seg=16)
            sphere(n + '_oprb', 0.016, (x + 0.015, y - 0.02, 0.06), wh, g, seg=8)
            box(n + '_sob', (0.11, 0.02, 0.025), (x, y - 0.005, 0.15), dk, g, bevel=0, rot=(0, 0.35 if x < 0 else -0.35, 0))
        self._arc(n + '_bocaP', g, 0.0, -0.17, 0.08, 20, 160, dk, y)
        f['preoc'] = g
        # piscada
        g = empty(n + '_f_pisca', (0, 0, 0), H)
        sphere(n + '_opi', 0.05, (-0.13, y, 0.04), dk, g, scale=(1, 0.35, 1.45), seg=16)
        self._arc(n + '_opi2', g, 0.13, 0.0, 0.06, 20, 160, dk, y)
        self._halfdisc(n + '_bocaW', g, 0, -0.08, 0.11, dk, red, y)
        f['pisca'] = g
        self.faces = f

    def _hero_hair(self, n, hm, H):
        """cabelo de cachos (salsichas arredondadas) como no original."""
        hd = mat('#c8551a', rough=0.6, name='cabelo_sombra')
        box(n + '_cabbase', (0.74, 0.72, 0.2), (0, 0.04, 0.3), hm, H, bevel=0.09, seg=4)
        for i, (x, z, ln) in enumerate(((-0.27, 0.40, 0.70), (-0.09, 0.44, 0.76), (0.09, 0.45, 0.76), (0.27, 0.41, 0.70))):
            box(n + f'_cacho{i}', (0.2, ln, 0.19), (x, 0.03, z), hm, H, bevel=0.094, seg=5, rot=(0.06 * (i - 1.5), 0, 0))
        for i, x in enumerate((-0.27, -0.09, 0.09, 0.27)):  # franja: cachos caindo na testa
            box(n + f'_franja{i}', (0.19, 0.18, 0.22), (x, -0.33, 0.25 - 0.02 * (i % 2)), hm, H, bevel=0.088, seg=5,
                rot=(0.35, 0, 0))
        for sx in (-1, 1):  # laterais descendo até a bochecha
            for j, (y, z, ln) in enumerate(((-0.17, 0.08, 0.42), (0.04, 0.05, 0.5), (0.24, 0.06, 0.5))):
                box(n + f'_lado{sx}{j}', (0.17, 0.2, ln), (sx * 0.38, y, z), hm if j != 1 else hd, H, bevel=0.08, seg=5,
                    rot=(0, sx * 0.08, 0))
        box(n + '_nuca', (0.74, 0.18, 0.5), (0, 0.34, 0.08), hm, H, bevel=0.08, seg=4)
        for i, x in enumerate((-0.22, 0.0, 0.22)):
            box(n + f'_nuca{i}', (0.2, 0.18, 0.24), (x, 0.36, -0.2), hd, H, bevel=0.085, seg=5)

    def _arc(self, name, parent, cx, cz, r, a0, a1, m, y):
        pts = []
        for i in range(9):
            a = math.radians(a0 + (a1 - a0) * i / 8)
            pts.append((cx + r * math.cos(a), y - 0.005, cz + r * math.sin(a)))
        return curve_line(name, pts, 0.017, m, parent)

    def _halfdisc(self, name, parent, cx, cz, r, m, m2, y):
        bm = bmesh.new()
        c = bm.verts.new((0, 0, 0))
        vs = [bm.verts.new((r * math.cos(math.radians(a)), 0, r * 0.85 * math.sin(math.radians(a)))) for a in range(180, 361, 15)]
        for a, b in zip(vs, vs[1:]):
            bm.faces.new((c, b, a))
        ob = mesh_from_bm(name, bm, m, parent, (cx, y - 0.004, cz))
        sphere(name + '_lng', r * 0.45, (cx, y - 0.006, cz - r * 0.55), m2, parent, scale=(1, 0.2, 0.55), seg=12)
        return ob

    def set_face(self, k):
        for name, g in self.faces.items():
            for c in g.children_recursive:
                c.hide_render = (name != k)
        self.face = k

    def pose(self, legL=0, legR=0, armL=(0, 0, 0), armR=(0, 0, 0), head=(0, 0, 0), torso=(0, 0, 0)):
        self.legs[0].rotation_euler = (legL, 0, 0) if not isinstance(legL, tuple) else legL
        self.legs[1].rotation_euler = (legR, 0, 0) if not isinstance(legR, tuple) else legR
        self.arms[0].rotation_euler = armL
        self.arms[1].rotation_euler = armR
        self.neck.rotation_euler = head
        self.torso.rotation_euler = torso

    # ---- poses prontas (rotação X positiva = pra trás; braço Y = abrir lateral)
    def idle(self, t, k=1.0):
        s = math.sin(t * 2.2) * 0.09 * k
        g = math.sin(t * 2.2 + 0.8) * 0.12 * k
        self.pose(armL=(g, s - 0.05 * k, 0), armR=(-g, -s + 0.05 * k, 0),
                  head=(math.sin(t * 1.7) * 0.06 * k, math.sin(t * 1.3) * 0.07 * k, math.sin(t * 0.9) * 0.14 * k),
                  torso=(0, math.sin(t * 1.1) * 0.035 * k, math.sin(t * 0.7) * 0.06 * k))

    def walk(self, t, speed=1.0, amp=0.6):
        p = math.sin(t * 7.5 * speed) * amp
        self.pose(legL=p, legR=-p, armL=(-p * 0.9, 0, 0), armR=(p * 0.9, 0, 0), head=(0, 0, 0))
        self.hips.location.z = 0.9 + abs(math.cos(t * 7.5 * speed)) * 0.06

    def float_pose(self, t, k=1.0, arms_up=0.9):
        a = math.sin(t * 2.4) * 0.38 * k
        b = math.sin(t * 2.4 + 1.2) * 0.38 * k
        self.pose(legL=0.25 + a * 0.6, legR=-0.15 - b * 0.6,
                  armL=(0, -arms_up - a * 0.4, 0), armR=(0, arms_up + b * 0.4, 0),
                  head=(math.sin(t * 1.3) * 0.08, 0, math.sin(t * 0.8) * 0.12))

    def wave(self, t, side=1):
        a = math.sin(t * 9) * 0.35
        if side:
            self.arms[1].rotation_euler = (0, 2.6 + a, 0)
        else:
            self.arms[0].rotation_euler = (0, -2.6 - a, 0)

    def arms_up(self, t, k=1.0):
        a = math.sin(t * 10) * 0.18 * k
        self.arms[0].rotation_euler = (0, -2.7 + a, 0)
        self.arms[1].rotation_euler = (0, 2.7 - a, 0)

    def hold_front(self):
        self.arms[0].rotation_euler = (-1.25, 0, 0.25)
        self.arms[1].rotation_euler = (-1.25, 0, -0.25)


def hand_pos(ch, side=1):
    """posição mundial da mão (para prender objetos)."""
    bpy.context.view_layer.update()
    a = ch.arms[side]
    return a.matrix_world @ Vector((0, 0, -0.72))


def waist_pos(ch):
    bpy.context.view_layer.update()
    return ch.torso.matrix_world @ Vector((0, 0, 0.12))


# ------------------------------------------------------------------ objetos
def build_bell(name, s=1.0):
    root = empty(name)
    gold = mat('#f2b52b', rough=0.22, metal=1.0, name='ouro')
    prof = [(0.0, 0.95), (0.18, 0.93), (0.3, 0.85), (0.36, 0.7), (0.38, 0.5), (0.42, 0.3), (0.52, 0.12), (0.62, 0.02), (0.6, 0.0),
            (0.5, 0.06)]
    bm = bmesh.new()
    seg = 40
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in prof])
    for i in range(seg):
        A, B = rings[i], rings[(i + 1) % seg]
        for j in range(len(prof) - 1):
            bm.faces.new((A[j], B[j], B[j + 1], A[j + 1]))
    ob = mesh_from_bm(name + '_corpo', bm, gold, root, smooth=True)
    bmesh_fix = ob.modifiers.new('sub', 'SUBSURF')
    bmesh_fix.levels = bmesh_fix.render_levels = 1
    torus(name + '_alca', 0.14, 0.045, (0, 0, 1.02), gold, root, rot=(math.pi / 2, 0, 0))
    sphere(name + '_badalo', 0.11, (0, 0, -0.02), gold, root)
    # brilho (anéis de onda)
    rings_ob = []
    for i in range(3):
        r = torus(name + f'_onda{i}', 1.0, 0.018, (0, 0, 0.45), mat('#ffe08a', emit=5.0, name='onda'), root,
                  rot=(math.pi / 2, 0, 0))
        r.hide_render = True
        rings_ob.append(r)
    ld = bpy.data.lights.new(name + '_luz', 'POINT')
    ld.energy = 60 * s * s
    ld.color = (1.0, 0.82, 0.45)
    ld.shadow_soft_size = 0.2
    glow = bpy.data.objects.new(name + '_aura', ld)
    link(glow)
    glow.parent = root
    glow.location = (0, -0.9, 0.5)
    glow.hide_render = True
    root.scale = (s, s, s)
    return root, rings_ob, glow


def build_hat(name, col='#e7c77c'):
    root = empty(name)
    m = mat(col, rough=0.8)
    cyl(name + '_aba', 0.55, 0.05, (0, 0, 0), m, root)
    cyl(name + '_copa', 0.33, 0.3, (0, 0, 0.15), m, root, r2=0.3)
    cyl(name + '_fita', 0.335, 0.08, (0, 0, 0.06), mat('#c0392b'), root)
    return root


def build_bike(name, col='#d63a3a'):
    root = empty(name)
    blk = mat('#1b1b1f', rough=0.5)
    fr = mat(col, rough=0.35, coat=0.6)
    for x in (-0.65, 0.65):
        torus(name + '_roda', 0.42, 0.045, (x, 0, 0.42), blk, root, rot=(math.pi / 2, 0, 0))
        cyl(name + '_eixo', 0.05, 0.1, (x, 0, 0.42), mat('#bbbbbb', metal=1, rough=0.3), root, rot=(math.pi / 2, 0, 0))
    def bar(a, b, r=0.035):
        a, b = Vector(a), Vector(b)
        d = b - a
        ob = cyl(name + '_barra', r, d.length, (a + b) / 2, fr, root, seg=10)
        ob.rotation_mode = 'QUATERNION'
        ob.rotation_quaternion = d.to_track_quat('Z', 'Y')
    bar((-0.65, 0, 0.42), (0.0, 0, 0.45))
    bar((0.0, 0, 0.45), (0.55, 0, 0.95))
    bar((-0.65, 0, 0.42), (-0.2, 0, 0.92))
    bar((-0.2, 0, 0.92), (0.0, 0, 0.45))
    bar((-0.2, 0, 0.92), (0.5, 0, 0.92))
    bar((0.65, 0, 0.42), (0.55, 0, 1.1))
    box(name + '_banco', (0.3, 0.14, 0.07), (-0.22, 0, 0.98), blk, root, bevel=0.03)
    box(name + '_guidao', (0.08, 0.55, 0.06), (0.55, 0, 1.12), blk, root, bevel=0.02)
    return root


def build_cow(name):
    root = empty(name)
    w = mat('#f7f7f2', rough=0.7)
    k = mat('#1e1e1e', rough=0.7)
    box(name + '_corpo', (1.7, 0.95, 0.9), (0, 0, 1.0), w, root, bevel=0.15)
    for (x, y, z, sx, sz) in [(0.3, -0.48, 1.1, 0.5, 0.4), (-0.4, -0.48, 0.9, 0.4, 0.3), (-0.1, 0.48, 1.15, 0.55, 0.35),
                              (0.5, 0.0, 1.46, 0.45, 0.02)]:
        box(name + '_mancha', (sx, 0.02 if z < 1.4 else 0.5, sz), (x, y, z), k, root, bevel=0.0)
    h = empty(name + '_cab', (1.0, 0, 1.25), root)
    box(name + '_cabeca', (0.6, 0.62, 0.6), (0.1, 0, 0), w, h, bevel=0.12)
    box(name + '_focinho', (0.2, 0.55, 0.34), (0.42, 0, -0.12), mat('#f4a6b3', rough=0.6), h, bevel=0.08)
    for y in (-0.18, 0.18):
        sphere(name + '_olho', 0.05, (0.41, y, 0.1), k, h)
        cyl(name + '_chifre', 0.04, 0.2, (0.0, y * 1.4, 0.36), mat('#efe2c0'), h)
    for (x, y) in [(-0.6, -0.3), (-0.6, 0.3), (0.6, -0.3), (0.6, 0.3)]:
        box(name + '_pata', (0.24, 0.24, 0.6), (x, y, 0.3), w, root, bevel=0.05)
    root['cab'] = h.name
    return root


def build_fish(name, col='#ff8c1a'):
    root = empty(name)
    m = mat(col, rough=0.35, coat=0.5)
    sphere(name + '_corpo', 0.4, (0, 0, 0), m, root, scale=(1.0, 0.45, 0.62))
    tail = empty(name + '_rabo', (-0.36, 0, 0), root)
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in [(0, 0, 0), (-0.34, 0, 0.26), (-0.34, 0, -0.26)]]
    bm.faces.new(v)
    tob = mesh_from_bm(name + '_cauda', bm, m, tail)
    s = tob.modifiers.new('s', 'SOLIDIFY')
    s.thickness = 0.06
    sphere(name + '_olho', 0.05, (0.26, -0.15, 0.07), mat(DARK), root)
    sphere(name + '_olho2', 0.05, (0.26, 0.15, 0.07), mat(DARK), root)
    root['rabo'] = tail.name
    return root


def build_speedlines(name, n=40):
    root = empty(name)
    m = mat('#ffffff', emit=3.0, alpha=0.7, name='vento')
    rnd = random.Random(11)
    lines = []
    for i in range(n):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(1.6, 5.0)
        ob = cyl(name + f'_{i}', 0.018, rnd.uniform(1.5, 4.0), (math.cos(a) * r, math.sin(a) * r, 0), m, root, seg=6)
        lines.append((ob, rnd.uniform(0, 1)))
    return root, lines


def build_rain_mat():
    return mat('#bfe0ff', emit=1.5, alpha=0.5, name='chuva')
