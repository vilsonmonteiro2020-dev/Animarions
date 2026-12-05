"""Paródia do Round 6 com bonecos de blocos: monta a cena no Blender (bpy) e renderiza os quadros.

uso: python3 cena3d.py [--frames 1.0,5.2,...] [--de N --ate M] [--res 720]
Os quadros saem em frames/00000.png (pula os que já existem, dá pra continuar de onde parou).
"""
import math, os, random, sys
import bpy
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from timeline import SHOTS, FPS, TOTAL, wt, starts, ends

FONT = os.path.join(HERE, '..', 'cinetico', 'fonts', 'poppins', 'files', 'poppins-latin-800-normal.woff')
TEX = os.path.join(HERE, 'texturas')
os.makedirs(TEX, exist_ok=True)

# ------------------------------------------------------------------ texturas 2D
def make_textures():
    img = Image.new('RGB', (600, 800), (238, 226, 190))
    d = ImageDraw.Draw(img)
    for k in range(40):
        x, y = random.Random(k).randint(0, 600), random.Random(k + 99).randint(0, 800)
        d.ellipse([x, y, x + 30, y + 30], fill=(228, 212, 170))
    f1, f2 = ImageFont.truetype(FONT, 86), ImageFont.truetype(FONT, 44)
    d.text((300, 230), 'PROIBIDO', font=f1, fill=(150, 20, 20), anchor='mm')
    d.text((300, 340), 'RIR', font=ImageFont.truetype(FONT, 150), fill=(150, 20, 20), anchor='mm')
    d.text((300, 470), 'EM CAMPO', font=f1, fill=(150, 20, 20), anchor='mm')
    d.line([(90, 560), (510, 560)], fill=(120, 100, 70), width=4)
    d.text((300, 620), 'quem ri, se mexe.', font=f2, fill=(60, 50, 40), anchor='mm')
    d.rectangle([4, 4, 595, 795], outline=(200, 180, 140), width=8)
    img.save(os.path.join(TEX, 'papel.png'))

    img = Image.new('RGB', (900, 560), (205, 170, 120))
    d = ImageDraw.Draw(img)
    d.rectangle([20, 20, 880, 540], outline=(90, 60, 30), width=10)
    d.text((450, 150), 'CONVITE', font=ImageFont.truetype(FONT, 90), fill=(60, 35, 15), anchor='mm')
    d.text((450, 260), 'JOGADOR', font=ImageFont.truetype(FONT, 60), fill=(60, 35, 15), anchor='mm')
    d.text((450, 400), '457', font=ImageFont.truetype(FONT, 190), fill=(170, 25, 30), anchor='mm')
    img.save(os.path.join(TEX, 'convite.png'))


# ------------------------------------------------------------------ materiais e blocos
_mats = {}


def mat(rgb, rough=0.55, emit=0.0, name=None):
    key = (tuple(round(c, 3) for c in rgb), rough, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name or f'm{len(_mats)}')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*rgb, 1)
    b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = (*rgb, 1)
        b.inputs['Emission Strength'].default_value = emit
    _mats[key] = m
    return m


def img_mat(path):
    m = bpy.data.materials.new(os.path.basename(path))
    m.use_nodes = True
    nt = m.node_tree
    tx = nt.nodes.new('ShaderNodeTexImage')
    tx.image = bpy.data.images.load(path)
    nt.links.new(tx.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
    nt.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.8
    return m


def srgb(h):
    h = h.lstrip('#')
    return tuple(((int(h[k:k + 2], 16) / 255) ** 2.2) for k in (0, 2, 4))


def empty(name, loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    e.parent = parent
    e.location = loc
    return e


_cube = None


def box(name, size, loc, m, parent=None, bevel=0.06, rot=(0, 0, 0)):
    global _cube
    if _cube is None:
        bpy.ops.mesh.primitive_cube_add(size=1)
        _cube = bpy.context.object
        _cube.name = '_base'
        _cube.hide_render = _cube.hide_viewport = True
    o = bpy.data.objects.new(name, _cube.data.copy())
    bpy.context.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = rot
    o.scale = size
    o.data.materials.clear()
    o.data.materials.append(m)
    if bevel:
        md = o.modifiers.new('bv', 'BEVEL')
        md.width = bevel / max(min(size), 0.01)
        md.width = min(md.width, 0.45)
        md.segments = 2
        md.affect = 'EDGES'
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def text3d(body, size, loc, m, parent=None, rot=(math.pi / 2, 0, 0)):
    cu = bpy.data.curves.new('t', 'FONT')
    cu.body = body
    cu.size = size
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.extrude = 0.01
    o = bpy.data.objects.new('txt', cu)
    bpy.context.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(m)
    return o


def plane_img(path, w, h, loc, rot, parent=None):
    bpy.ops.mesh.primitive_plane_add(size=1)
    o = bpy.context.object
    o.scale = (w, h, 1)
    o.parent = parent
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(img_mat(path))
    return o


# ------------------------------------------------------------------ personagens
SKINS = ['#f2c9a0', '#e0ac7e', '#c68a5a', '#8d5a3b', '#f5d5b8']
HAIRS = ['#1c1410', '#3b2416', '#6b3f1d', '#111111', '#a0522d', '#d9b26f']
GREEN = srgb('#1f6f5c')
WHITE = srgb('#f2f2ee')
BLACK = (0.01, 0.01, 0.01)


class Char:
    """boneco de blocos: raiz -> tronco, cabeça (pivô no pescoço), braços (pivô no ombro), pernas (pivô no quadril).
    A frente do boneco é -Y."""

    def __init__(self, name, loc, rotz=0.0, kind='player', number='', skin=None, hair=None, scale=1.0, seed=0):
        rnd = random.Random(seed)
        self.name, self.kind = name, kind
        self.root = empty(name, loc)
        self.root.rotation_euler = (0, 0, rotz)
        self.root.scale = (scale,) * 3
        self.base_loc = loc
        self.base_rot = rotz
        skin = mat(srgb(skin or rnd.choice(SKINS)), 0.5)
        hairc = mat(srgb(hair or rnd.choice(HAIRS)), 0.7)
        R = self.root
        if kind == 'player':
            top, legc, shoe = mat(GREEN, 0.7), mat(GREEN, 0.7), mat(WHITE, 0.6)
        elif kind == 'guard':
            top = legc = mat(srgb('#c4122f'), 0.45)
            shoe = mat(BLACK, 0.4)
        else:  # doll
            top = mat(srgb('#f06aa8'), 0.5)
            legc = skin
            shoe = mat(WHITE, 0.6)
        self.body = empty(name + '_body', (0, 0, 0), R)
        B = self.body
        self.parts = []
        P = self.parts.append
        P(box(name + '_torso', (1.0, 0.5, 1.0), (0, 0, 1.5), top, B))
        if kind == 'player':
            P(box(name + '_shirt', (0.52, 0.04, 0.96), (0, -0.25, 1.5), mat(WHITE, 0.7), B, 0))
            for sx in (-1, 1):
                P(box(name + '_zip', (0.03, 0.03, 0.95), (sx * 0.27, -0.26, 1.5), mat(BLACK), B, 0))
            if number:
                P(text3d(number, 0.27, (0, -0.28, 1.6), mat(BLACK), B))
            P(box(name + '_patch', (0.3, 0.03, 0.14), (0.33, -0.27, 1.82), mat(srgb('#2a6f86'), 0.6), B, 0))
        if kind == 'doll':
            P(box(name + '_skirt', (1.5, 0.9, 0.55), (0, 0, 0.98), top, B, 0.1))
            P(box(name + '_collar', (1.04, 0.54, 0.16), (0, 0, 1.93), mat(srgb('#ffd84a'), 0.5), B))
        if kind == 'guard':
            P(box(name + '_belt', (1.04, 0.54, 0.12), (0, 0, 1.06), mat(BLACK, 0.3), B, 0.02))
        # cabeça
        self.neck = empty(name + '_neck', (0, 0, 2.0), B)
        N = self.neck
        P(box(name + '_head', (0.68, 0.62, 0.62), (0, 0, 0.34), skin, N, 0.12))
        if kind == 'guard':
            P(box(name + '_mask', (0.74, 0.68, 0.7), (0, 0, 0.35), mat(BLACK, 0.25), N, 0.12))
            for a in (0.75, -0.75):
                P(box(name + '_x', (0.06, 0.02, 0.4), (0, -0.345, 0.36), mat(WHITE, 0.3, 0.5), N, 0, (0, a, 0)))
            self.eyes = []
            self.mouth = None
        else:
            if kind != 'doll' or True:
                P(box(name + '_hair', (0.74, 0.66, 0.2), (0, 0.03, 0.66), hairc, N, 0.06))
                P(box(name + '_hairb', (0.74, 0.2, 0.5), (0, 0.24, 0.42), hairc, N, 0.06))
            if kind == 'doll':
                for sx in (-1, 1):
                    P(box(name + '_tail', (0.18, 0.18, 0.4), (sx * 0.44, 0.15, 0.4), hairc, N, 0.06))
            ew = 0.1 if kind == 'doll' else 0.075
            self.eyes = [box(name + '_eye', (ew, 0.03, 0.13 if kind != 'doll' else 0.16), (sx * 0.14, -0.31, 0.38),
                             mat(BLACK, 0.2), N, 0.015) for sx in (-1, 1)]
            for e in self.eyes:
                P(e)
            self.brows = [box(name + '_brow', (0.14, 0.02, 0.03), (sx * 0.14, -0.315, 0.52), hairc, N, 0)
                          for sx in (-1, 1)]
            for e in self.brows:
                P(e)
            self.mouth = box(name + '_mouth', (0.18, 0.03, 0.035), (0, -0.31, 0.18), mat(srgb('#3a1010'), 0.4), N,
                             0.01)
            P(self.mouth)
            if kind == 'doll':
                for sx in (-1, 1):
                    P(box(name + '_cheek', (0.1, 0.02, 0.06), (sx * 0.23, -0.312, 0.24), mat(srgb('#ff8fb0'), 0.6),
                          N, 0.01))
        # braços e pernas
        self.arms, self.legs = [], []
        for sx in (-1, 1):
            a = empty(name + '_sh', (sx * 0.75, 0, 1.95), B)
            P(box(name + '_arm', (0.48, 0.48, 1.0), (0, 0, -0.45), top, a))
            P(box(name + '_hand', (0.46, 0.46, 0.22), (0, 0, -0.95), skin, a, 0.08))
            if kind == 'player':
                P(box(name + '_stripe', (0.02, 0.2, 0.9), (sx * 0.245, 0, -0.42), mat(WHITE), a, 0))
            self.arms.append(a)
            l = empty(name + '_hip', (sx * 0.25, 0, 1.0), B)
            P(box(name + '_leg', (0.48, 0.48, 1.0), (0, 0, -0.5), legc, l))
            P(box(name + '_shoe', (0.5, 0.56, 0.16), (0, -0.04, -0.94), shoe, l, 0.05))
            self.legs.append(l)
        self.eye_base = [tuple(e.location) for e in self.eyes]
        self.burst = None

    # --- poses
    def pose(self, t=0.0, arms=(0, 0), legs=(0, 0), head=(0, 0, 0), lean=0.0, mouth='n', bob=0.0, arm_z=(0, 0),
             look=0.0, loc=None, rotz=None, brow=0.0, blink=False, lift=0.0):
        self.arms[0].rotation_euler = (arms[0], 0, arm_z[0])
        self.arms[1].rotation_euler = (arms[1], 0, arm_z[1])
        self.legs[0].rotation_euler = (legs[0], 0, 0)
        self.legs[1].rotation_euler = (legs[1], 0, 0)
        self.neck.rotation_euler = head
        self.body.rotation_euler = (lean, 0, 0)
        self.body.location = (0, 0, bob + lift)
        if loc is not None:
            self.root.location = loc
        if rotz is not None:
            self.root.rotation_euler = (0, 0, rotz)
        if self.mouth is not None:
            sc = {'n': (0.18, 0.03, 0.035), 'o': (0.11, 0.03, 0.12), 'ri': (0.26, 0.03, 0.12), 'sorri': (0.24, 0.03, 0.05),
                  'reto': (0.16, 0.03, 0.025)}[mouth]
            self.mouth.scale = sc
        for e, (x, y, z) in zip(self.eyes, self.eye_base):
            e.location = (x + look, y, z)
            e.scale = (e.scale[0], e.scale[1], 0.02 if blink else (0.13 if self.kind != 'doll' else 0.16))
        if self.kind != 'guard':
            for k, b in enumerate(self.brows):
                b.location = (b.location[0], b.location[1], 0.52 + brow)
                b.rotation_euler = (0, (0.25 if k == 0 else -0.25) * (1 if brow < 0 else 0), 0)

    def walk(self, t, speed=8.0, amp=0.6):
        s = math.sin(t * speed) * amp
        return dict(arms=(s, -s), legs=(-s, s), bob=abs(math.cos(t * speed)) * 0.06)

    def visible(self, v):
        for o in self.parts:
            o.hide_render = not v

    def make_burst(self, n=36, seed=1):
        rnd = random.Random(seed)
        cols = list({id(o.data.materials[0]): o.data.materials[0] for o in self.parts
                     if o.type == 'MESH' and o.data.materials}.values())
        self.burst = []
        for k in range(n):
            s = rnd.uniform(0.12, 0.3) * self.root.scale[0]
            o = box(self.name + '_b', (s, s, s), (0, 0, -50), rnd.choice(cols), None, 0.02)
            o.hide_render = True
            v = (rnd.uniform(-3, 3), rnd.uniform(-3, 3), rnd.uniform(3, 8))
            self.burst.append((o, v, (rnd.uniform(-9, 9), rnd.uniform(-9, 9)),
                               (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.3, 0.3), rnd.uniform(0.6, 2.4))))

    def explode(self, u):
        """u = segundos desde a eliminação (<0 = ainda inteiro)"""
        if self.burst is None:
            return
        if u < 0:
            self.visible(True)
            for o, *_ in self.burst:
                o.hide_render = True
            return
        self.visible(False)
        sc = self.root.scale[0]
        bx, by, bz = self.root.location
        for o, v, w, p in self.burst:
            z = bz + p[2] * sc + v[2] * u * sc - 9.8 * u * u * sc * 0.6
            o.hide_render = z < bz - 0.2 or u > 2.5
            o.location = (bx + (p[0] + v[0] * u) * sc, by + (p[1] + v[1] * u) * sc, max(bz + 0.05, z))
            o.rotation_euler = (w[0] * u, w[1] * u, 0)


# ------------------------------------------------------------------ cenário
def cloud(x, y, z, s, m, rot=0.0):
    for dx, dz, w, h in ((0, 0, 3, 1.2), (1.2, 0.7, 2, 1.2), (-1.3, 0.4, 1.8, 1.0)):
        box('cl', (w * s, 0.3, h * s), (x + dx * s * math.cos(rot), y + dx * s * math.sin(rot), z + dz * s), m, None,
            0.3, (0, 0, rot))


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_textures()
    sc = bpy.context.scene
    sand, sky, white = mat(srgb('#e2c89a'), 0.9), mat(srgb('#7fc0ef'), 0.8), mat(WHITE, 0.9)
    # campo
    box('chao', (70, 110, 0.4), (0, 5, -0.2), sand, None, 0)
    box('fundo', (70, 1, 34), (0, 45, 17), sky, None, 0)
    for sx in (-1, 1):
        box('lado', (1, 110, 34), (sx * 30, 5, 17), sky, None, 0)
    box('frente', (70, 1, 34), (0, -40, 17), sky, None, 0)
    for k in range(12):
        r = random.Random(k)
        cloud(r.uniform(-25, 25), 44.4, r.uniform(8, 28), r.uniform(1.2, 2.2), white)
        sx = 1 if k % 2 else -1
        cloud(sx * 29.4, r.uniform(-30, 40), r.uniform(8, 28), r.uniform(1.2, 2.2), white, math.pi / 2)
    box('chegada', (60, 0.6, 0.05), (0, 16, 0.02), mat(srgb('#d21f2a'), 0.5), None, 0)
    box('largada', (60, 0.4, 0.05), (0, -3.5, 0.02), white, None, 0)
    # sala do dono (longe do campo)
    RX = 300
    box('s_chao', (16, 16, 0.4), (RX, 0, -0.2), mat(srgb('#5a2e1a'), 0.5), None, 0)
    box('s_fundo', (16, 0.5, 9), (RX, 4, 4.5), mat(srgb('#4a0f18'), 0.7), None, 0)
    for sx in (-1, 1):
        box('s_lado', (0.5, 16, 9), (RX + sx * 8, 0, 4.5), mat(srgb('#3c0c13'), 0.7), None, 0)
    box('s_teto', (16, 16, 0.4), (RX, 0, 9), mat(srgb('#1a0508'), 0.7), None, 0)
    box('s_frente', (16, 0.5, 9), (RX, -9, 4.5), mat(srgb('#3c0c13'), 0.7), None, 0)
    gold = mat(srgb('#d8a52a'), 0.3)
    box('trono_a', (2.4, 1.6, 1.0), (RX, 1.0, 0.5), gold, None, 0.1)
    box('trono_b', (2.4, 0.5, 3.6), (RX, 1.75, 1.8), gold, None, 0.1)
    box('trono_c', (1.6, 0.4, 2.6), (RX, 1.5, 2.3), mat(srgb('#8e1020'), 0.6), None, 0.1)
    for sx in (-1, 1):
        box('trono_d', (0.4, 1.6, 1.4), (RX + sx * 1.3, 1.0, 1.1), gold, None, 0.1)
    box('mesa', (2.6, 1.4, 0.12), (RX, -2.0, 1.0), mat(srgb('#2a140a'), 0.4), None, 0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box('pe', (0.12, 0.12, 1.0), (RX + sx * 1.1, -2.0 + sy * 0.55, 0.5), mat(srgb('#2a140a'), 0.4), None, 0)
    plane_img(os.path.join(TEX, 'convite.png'), 0.9, 0.56, (RX + 0.1, -2.0, 1.07), (0, 0, 0.12))
    # luzes
    bpy.ops.object.light_add(type='SUN', rotation=(math.radians(50), math.radians(10), math.radians(-30)))
    sun = bpy.context.object
    sun.data.energy = 2.6
    sun.data.angle = math.radians(8)
    sun.data.color = (1.0, 0.93, 0.82)
    bpy.ops.object.light_add(type='AREA', location=(RX, -4, 7.5), rotation=(math.radians(25), 0, 0))
    a = bpy.context.object
    a.data.energy = 900
    a.data.size = 4
    a.data.color = (1.0, 0.8, 0.55)
    bpy.ops.object.light_add(type='POINT', location=(RX - 4, 2, 3))
    bpy.context.object.data.energy = 300
    bpy.context.object.data.color = (1.0, 0.3, 0.3)
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (*srgb('#a8d4f5'), 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.55

    C = {}
    # jogadores
    rnd = random.Random(4)
    nums = rnd.sample(range(1, 455), 40)
    k = 0
    for row in range(4):
        for col in range(9):
            x, y = -10 + col * 2.5 + rnd.uniform(-0.3, 0.3), -6.5 - row * 2.6 + rnd.uniform(-0.3, 0.3)
            if row == 0 and col in (2, 4, 6):
                continue
            n = nums[k]
            k += 1
            if row == 0 and col == 5:
                continue
            C[f'p{n}'] = Char(f'p{n}', (x, y, 0), math.pi + rnd.uniform(-0.15, 0.15), number=f'{n:03d}', seed=n)
    C['101'] = Char('j101', (-5.0, -6.5, 0), math.pi, number='101', skin='#e0ac7e', hair='#3b2416', seed=101)
    C['212'] = Char('j212', (2.5, -6.5, 0), math.pi, number='212', skin='#f2c9a0', hair='#a0522d', seed=212)
    C['333'] = Char('j333', (5.0, -6.5, 0), math.pi, number='333', skin='#8d5a3b', hair='#111111', seed=333)
    C['456'] = Char('j456', (0, -6.5, 0), math.pi, number='456', skin='#f0c8a0', hair='#141010', seed=456)
    for n in ('101', '212', '333'):
        C[n].make_burst(seed=int(n))
    # boneca e guardas
    C['doll'] = Char('doll', (0, 24, 0), 0.0, kind='doll', skin='#f6d2b0', hair='#16100c', scale=5.2, seed=7)
    C['doll'].make_burst(n=80, seed=7)
    plane_img(os.path.join(TEX, 'papel.png'), 1.6, 2.1, (0, 25.33, 8.3), (math.pi / 2, 0, math.pi))
    for k, x in enumerate((-9, -6, 6, 9)):
        g = Char(f'g{k}', (x, 19, 0), 0.0, kind='guard', seed=900 + k)
        g.make_burst(seed=900 + k)
        C[f'g{k}'] = g
    # o 456 da sala final, com coroa
    boss = Char('boss', (RX, 1.0, 0.0), 0.0, number='456', skin='#f0c8a0', hair='#141010', seed=456)
    for k, dx in enumerate((-0.25, 0, 0.25)):
        box('coroa', (0.16, 0.16, 0.34 if k == 1 else 0.24), (dx, 0, 0.88 + (0.05 if k == 1 else 0)), gold, boss.neck,
            0.03)
    box('coroa_b', (0.7, 0.66, 0.14), (0, 0, 0.76), gold, boss.neck, 0.03)
    C['boss'] = boss
    # câmera
    cam_t = empty('cam_target', (0, 0, 0))
    bpy.ops.object.camera_add()
    cam = bpy.context.object
    tr = cam.constraints.new('TRACK_TO')
    tr.target = cam_t
    tr.track_axis = 'TRACK_NEGATIVE_Z'
    tr.up_axis = 'UP_Y'
    sc.camera = cam
    C['cam'], C['cam_t'] = cam, cam_t
    # aplica os chanfros uma vez (não recalcular a cada quadro)
    dg = bpy.context.evaluated_depsgraph_get()
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o.modifiers:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
            o.modifiers.clear()
            o.data = me
    return C


# ------------------------------------------------------------------ animação por plano
def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def lerp3(a, b, u):
    return tuple(a[k] + (b[k] - a[k]) * u for k in range(3))


def cl(x):
    return max(0.0, min(1.0, x))


def camera(C, a, b, ta, tb, u, lens=35):
    C['cam'].location = lerp3(a, b, ease(u))
    C['cam_t'].location = lerp3(ta, tb, ease(u))
    C['cam'].data.lens = lens


def players(C, vis):
    for k, c in C.items():
        if k.startswith('p') and isinstance(c, Char):
            c.visible(vis)


def idle(c, t, seed=0):
    """respiração leve de quem está tentando ficar parado"""
    s = math.sin(t * 2.2 + seed)
    c.pose(arms=(0.02 * s, -0.02 * s), bob=0.01 * s, head=(0, 0, 0.03 * math.sin(t * 0.9 + seed)))


def apply(C, t):
    shot = next((s for s in SHOTS if s[1] <= t < s[2]), SHOTS[-1])
    name, t0, t1 = shot
    u = (t - t0) / (t1 - t0)
    # estado padrão
    for k, c in C.items():
        if isinstance(c, Char):
            if c.kind == 'player' and k != 'boss':
                idle(c, t, hash(k) % 7)
    for n, line in (('101', 1), ('212', 2), ('333', 3)):
        C[n].explode(t - wt(line, 'eliminado'))
    final = t >= SHOTS[[s[0] for s in SHOTS].index('piada')][1]
    players(C, not final)
    tm = wt(10, 'mexeu')
    for k in ('g0', 'g1', 'g2', 'g3', 'doll'):
        C[k].explode(t - tm - (0.15 if k == 'doll' else 0.04 * int(k[-1]) if k != 'doll' else 0))
    doll = C['doll']
    doll.pose(head=(0, 0, math.pi), mouth='sorri')
    for k in ('g0', 'g1', 'g2', 'g3'):
        C[k].pose(arms=(0.05, 0.05))
    boss = C['boss']
    boss.pose(legs=(-math.pi / 2, -math.pi / 2), lift=-0.48, arms=(-0.35, -0.35), mouth='sorri', brow=-0.02)
    boss.root.location = (300, 0.95, 0.5)

    j = C['456']
    if name == 'regra':
        camera(C, (7, -22, 7.5), (5, -18.5, 6.2), (0, 8, 4), (0, 10, 5), u, 30)
    elif name == 'j101':
        c = C['101']
        tc = wt(1, 'coçou')
        p = cl((t - tc) / 0.3)
        sc_ = math.sin((t - tc) * 25) * 0.12 * p
        c.pose(arms=(0, -2.7 * p + sc_), arm_z=(0, 0.5 * p), head=(0.1 * p, 0, 0), mouth='o' if t > wt(1, 'eliminado') - 0.4
               else 'n', look=0.03 * math.sin(t * 3))
        camera(C, (-4.6, -3.0, 2.7), (-4.8, -3.5, 2.6), (-5, -6.5, 2.2), (-5, -6.5, 2.3), u, 38)
    elif name == 'j212':
        c = C['212']
        te = wt(2, 'espirrou')
        p = t - te
        h = (-0.35 * cl(p / 0.25) if p < 0.25 else -0.35 + 0.7 * cl((p - 0.25) / 0.08)) if p > 0 else 0
        if p > 0.5:
            h = 0.35 - 0.3 * cl((p - 0.5) / 0.3)
        c.pose(head=(h, 0, 0), lean=h * 0.3, mouth='o' if 0 < p < 0.6 else 'n', blink=0.2 < p < 0.5)
        camera(C, (3.4, -3.2, 2.8), (3.0, -3.7, 2.7), (2.5, -6.5, 2.3), (2.5, -6.5, 2.3), u, 38)
    elif name == 'j333':
        c = C['333']
        tf = wt(3, 'tropeçou')
        p = cl((t - tf) / 0.5)
        c.pose(lean=-1.1 * ease(p), legs=(0.6 * p, -0.4 * p), arms=(-1.2 * p, -1.4 * p), mouth='o' if p > 0 else 'n',
               bob=-0.3 * ease(p))
        camera(C, (7.5, -3.0, 2.4), (7.0, -3.4, 2.3), (5, -6.5, 1.6), (5, -6.5, 1.5), u, 32)
    elif name == 'percebeu':
        te = wt(4, 'estranha')
        look = 0.05 * math.sin((t - te) * 5) if t > te - 0.3 else 0
        j.pose(look=look, brow=-0.03 if t > wt(4, 'coisa') else 0, mouth='reto')
        camera(C, (0.25, -3.9, 2.45), (0.1, -4.5, 2.4), (0, -6.5, 2.35), (0, -6.5, 2.35), u, 40)
    elif name == 'boneca':
        tv = wt(5, 'cabeça')
        p = ease((t - tv) / 0.6)
        doll.pose(head=(0, 0, math.pi * (1 - p)), mouth='sorri', look=0)
        camera(C, (4, 7, 1.2), (2.5, 9, 1.6), (0, 24, 9.5), (0, 24, 10.5), u, 30)
    elif name == 'contou':
        tr = wt(6, 'corria') - 0.1
        if t > tr:
            q = t - tr
            w = j.walk(q, 12, 0.8)
            j.pose(loc=(0, -6.5 + q * 3.2 + q * q * 0.6, 0), rotz=math.pi, lean=0.15, mouth='reto', **w)
        else:
            j.pose(look=0.02 * math.sin(t * 6), mouth='reto', brow=-0.03)
        jy = j.root.location[1]
        C['cam'].location = (1.4 - 0.5 * u, jy + 3.7 - 0.4 * u, 2.9)
        C['cam_t'].location = (0, jy, 2.1)
        C['cam'].data.lens = 34
    elif name == 'papel':
        doll.pose(head=(0, 0, math.pi), mouth='sorri')
        camera(C, (0.6, 34, 8.6), (0.1, 29.5, 8.4), (0, 25.3, 8.4), (0, 25.3, 8.3), u, 35)
    elif name == 'porque':
        tri = wt(8, 'ri')
        for k in ('g0', 'g1', 'g2', 'g3'):
            sh = 0.05 * math.sin(t * 40) if (k == 'g2' and t > tri) else 0
            C[k].pose(head=(0.05, 0, sh), arms=(0.05, 0.05), lean=sh)
        camera(C, (2.0, 12.5, 2.8), (2.6, 14.2, 2.8), (6, 19, 2.4), (7.5, 19, 2.4), u, 32)
    elif name == 'piada':
        tp = wt(9, 'contou')
        talk = math.sin(t * 18) > 0 if t > tp else False
        j.pose(loc=(0, 6.0, 0), rotz=math.pi, mouth='o' if talk else 'sorri',
               arms=(-0.6 + 0.2 * math.sin(t * 5), -0.2), arm_z=(0.3, 0))
        doll.pose(head=(0, 0, 0), mouth='n')
        camera(C, (1.5, 1.6, 3.0), (1.2, 2.4, 2.9), (0, 24, 8), (0, 24, 8), u, 30)
    elif name == 'riram':
        j.pose(loc=(0, 6.0, 0), rotz=math.pi, mouth='reto')
        tr1, tr2 = wt(10, 'riu'), wt(10, 'riram')
        sh = math.sin(t * 30)
        if t > tr1:
            doll.pose(head=(0.12 * sh, 0, 0), mouth='ri', bob=0.03 * sh, blink=True)
        else:
            doll.pose(head=(0, 0, 0), mouth='n')
        for k in ('g0', 'g1', 'g2', 'g3'):
            if t > tr2:
                C[k].pose(lean=0.4 + 0.1 * sh, head=(0.2 * sh, 0, 0), arms=(-0.8, -0.8), arm_z=(0.6, -0.6))
        camera(C, (9, 4, 5.5), (7.5, 6, 6.0), (0, 18, 6), (0, 19, 6), u, 28)
    elif name == 'parado':
        j.pose(loc=(0, 6.0, 0), rotz=math.pi, mouth='sorri', brow=0.0)
        ang = math.radians(-60 + 80 * ease(u))
        r = 4.2
        C['cam'].location = (r * math.sin(ang), 6.0 - r * math.cos(ang) * -1, 2.6)
        C['cam_t'].location = (0, 6.0, 2.2)
        C['cam'].data.lens = 35
    elif name == 'dono':
        camera(C, (300.4, -6.8, 3.0), (300.2, -4.2, 2.6), (300, 1, 2.4), (300, 1, 2.5), u, 32)
    elif name == 'convite':
        camera(C, (300.8, -3.6, 2.6), (300.3, -2.9, 2.0), (300.1, -2.0, 1.07), (300.1, -2.0, 1.07), u, 40)
    elif name == 'cta':
        p = ease((t - t0) / 0.5)
        boss.pose(legs=(-math.pi / 2, -math.pi / 2), lift=-0.48, arms=(-0.35, -2.9 * p), arm_z=(0, 0.75 * p),
                  mouth='reto', brow=-0.02)
        camera(C, (300.3, -4.4, 2.7), (300.15, -3.4, 2.6), (300, 1, 2.45), (300, 1, 2.5), u, 36)
    # 101/212/333 pós-eliminação já tratados; 456 fica no lugar até "contou"
    return name


def setup_render(res=720, samples=10):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 1
    sc.cycles.transmission_bounces = 0
    sc.cycles.volume_bounces = 0
    sc.render.use_persistent_data = True
    sc.render.resolution_x = res
    sc.render.resolution_y = int(res * 16 / 9)
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    sc.view_settings.exposure = -0.35
    sc.render.image_settings.file_format = 'PNG'


def main():
    args = sys.argv[1:]
    res = int(args[args.index('--res') + 1]) if '--res' in args else 720
    C = build()
    setup_render(res)
    out = os.path.join(HERE, 'frames')
    os.makedirs(out, exist_ok=True)
    if '--frames' in args:
        prev = os.path.join(HERE, 'preview')
        os.makedirs(prev, exist_ok=True)
        for s in args[args.index('--frames') + 1].split(','):
            t = float(s)
            apply(C, t)
            bpy.context.scene.render.filepath = os.path.join(prev, f't{t:05.2f}.png')
            bpy.ops.render.render(write_still=True)
        return
    N = int(TOTAL * FPS)
    a = int(args[args.index('--de') + 1]) if '--de' in args else 0
    b = int(args[args.index('--ate') + 1]) if '--ate' in args else N
    import time
    t0 = time.time()
    done = 0
    for f in range(a, min(b, N)):
        fp = os.path.join(out, f'{f:05d}.png')
        if os.path.exists(fp):
            continue
        apply(C, f / FPS)
        bpy.context.scene.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        done += 1
        if done % 24 == 0:
            el = time.time() - t0
            print(f'quadro {f}/{N}  {el / done:.1f}s/quadro', flush=True)


if __name__ == '__main__':
    main()
