"""Monta o elenco e define cada plano (câmera + animação) em função do tempo."""
import bpy, math, random
from mathutils import Vector, Euler, Matrix
import mundo as M
from tempo import wt, starts, ends, TOTAL

R = {}  # registro de objetos


def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def eout(x):
    x = max(0.0, min(1.0, x))
    return 1 - (1 - x) ** 3


def ein(x):
    x = max(0.0, min(1.0, x))
    return x ** 3


def lerp(a, b, f):
    if isinstance(a, (tuple, list, Vector)):
        return Vector([a[i] + (b[i] - a[i]) * f for i in range(len(a))])
    return a + (b - a) * f


# ------------------------------------------------------------------ elenco
SHIRTS = ['#e74c3c', '#f39c12', '#3a7bd5', '#8e5bd6', '#2ecc71', '#f1c40f', '#1abc9c', '#e67e22', '#ff6f91', '#5dade2']
PANTS = ['#2c3e50', '#34495e', '#3b2a20', '#1f2d4a', '#5a3a22']
HAIRC = ['#2b1a10', '#5a3a1e', '#111111', '#d9a441', '#7a4a26']


def build_all():
    M.setup_render()
    M.build_sky()
    M.build_clouds()
    M.build_town()
    R['hero'] = M.Char('heroi', '#16161a', '#16161a', suit=True)
    R['vovo'] = M.Char('vovo', '#2f7fb0', '#6b4a2e', hair='short', hair_col='#dddddd', cap='#1f2d4a', glasses=True,
                       stache=True)
    R['mae'] = M.Char('mae', '#ef5a7a', '#2a3350', hair='long', hair_col='#6b3a1e')
    rnd = random.Random(5)
    povo = []
    for i in range(12):
        kw = dict(hair=rnd.choice(['short', 'short', 'bun', 'long']), hair_col=rnd.choice(HAIRC))
        if i in (0, 3, 7):
            kw['hat'] = '#e7c77c'
        if i == 5:
            kw = dict(hair='bun', hair_col='#e6e6e6', glasses=True)
        if i == 9:
            kw = dict(hair='short', hair_col='#cccccc', stache=True, hat='#e7c77c')
        povo.append(M.Char(f'povo{i}', SHIRTS[i % len(SHIRTS)], rnd.choice(PANTS), **kw))
    R['povo'] = povo
    kids = []
    for i in range(4):
        kids.append(M.Char(f'crianca{i}', SHIRTS[(i * 3 + 2) % len(SHIRTS)], rnd.choice(PANTS), hair=rnd.choice(['short', 'bun']),
                           hair_col=rnd.choice(HAIRC), scale=0.72))
    R['kids'] = kids
    R['chars'] = [R['hero'], R['vovo'], R['mae']] + povo + kids
    # objetos
    R['hats'] = [M.build_hat(f'chapeu{i}') for i in range(8)]
    R['bikes'] = [M.build_bike(f'bici{i}', c) for i, c in enumerate(['#d63a3a', '#2f7fd8', '#2eb85c', '#f0a020', '#9b59b6'])]
    R['cows'] = [M.build_cow(f'vaca{i}') for i in range(2)]
    R['fish'] = [M.build_fish(f'peixe{i}', c) for i, c in
                 enumerate(['#ff8c1a', '#ffb02e', '#ff6a3d', '#4fc3f7', '#ff8c1a', '#ffd23f', '#ff6a3d', '#ffb02e'])]
    R['bell'], R['bell_rings'], R['bell_glow'] = M.build_bell('sino', 0.32)
    R['bell2'], R['bell2_rings'], R['bell2_glow'] = M.build_bell('sino_torre', 0.95)
    rope_m = M.mat('#d9ae72', rough=0.9, name='corda')
    R['ropes'] = [M.curve_line(f'corda{i}', [(0, 0, 0), (0, 0, 0.3), (0, 0, 0.6), (0, 0, 1)], 0.035, rope_m) for i in range(18)]
    R['waist_ring'] = M.torus('cinto_corda', 0.55, 0.045, (0, 0, 0), rope_m)
    R['speed'], R['speed_lines'] = M.build_speedlines('vento')
    R['near_clouds'] = [M.cloud(f'nperto{i}', (0, 0, -500), s, 100 + i) for i, s in enumerate([1.0, 1.3, 0.8, 1.1, 0.9, 1.2])]
    rain_m = M.mat('#c8e6ff', emit=1.2, alpha=0.6, name='chuva')
    R['rain'] = [M.cyl(f'gota{i}', 0.02, 0.6, (0, 0, -500), rain_m, seg=6) for i in range(0)]
    # câmera
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    M.link(cam)
    bpy.context.scene.camera = cam
    cam.data.clip_end = 20000
    cam.data.clip_start = 0.05
    R['cam'] = cam
    # registrar estados padrão de tudo que se move
    dyn = [cam, R['bell'], R['bell2'], R['waist_ring'], R['speed'], M.SKY['sundisk'], M.SKY['sun']]
    for c in R['chars']:
        dyn += [c.root, c.hips, c.torso, c.neck] + c.legs + c.arms
    dyn += R['hats'] + R['bikes'] + R['cows'] + R['fish'] + R['near_clouds'] + R['ropes'] + R['bell_rings'] + R['bell2_rings']
    dyn += [R['bell_glow'], R['bell2_glow']]
    for f in R['fish']:
        dyn.append(bpy.data.objects[f['rabo']])
    for c in R['cows']:
        dyn.append(bpy.data.objects[c['cab']])
    for hp, mp in M.TOWN['ponteiros']:
        dyn += [hp, mp]
    seen = set()
    R['dyn'] = []
    for o in dyn:
        if o.name in seen:
            continue
        seen.add(o.name)
        o.rotation_mode = 'XYZ'
        R['dyn'].append((o, o.location.copy(), o.rotation_euler.copy(), o.scale.copy()))
    # props começam escondidos
    R['hideable'] = R['hats'] + R['bikes'] + R['cows'] + R['fish'] + R['near_clouds'] + R['ropes'] + [
        R['bell'], R['bell2'], R['waist_ring'], R['speed']] + R['bell_rings'] + R['bell2_rings'] + [R['bell_glow'], R['bell2_glow']]
    R['char_roots'] = [c.root for c in R['chars']]


def reset():
    for o, l, r, s in R['dyn']:
        o.location = l
        o.rotation_mode = 'XYZ'
        o.rotation_euler = r
        o.scale = s
    for o in R['hideable']:
        M.hide(o, True)
    for c in R['chars']:
        M.hide(c.root, True)
        c.pose()
        c.hips.location.z = 0.9
    M.hide(M.SKY['sundisk'], True)
    M.sky_mode('dia')
    cam = R['cam']
    cam.data.lens = 30
    clock(10, 10)


def show(*obs):
    for o in obs:
        if isinstance(o, M.Char):
            M.hide(o.root, False)
            o.set_face(o.face if o.face else 'normal')
            o.set_face('normal')
        else:
            M.hide(o, False)


def put(ch, loc, rz=0.0, face='normal'):
    show(ch)
    ch.root.location = loc
    ch.root.rotation_euler = (0, 0, rz)
    ch.set_face(face)


def place_center(ch, center, rot, face=None):
    """posiciona girando em torno do centro do corpo."""
    show(ch)
    s = ch.root.scale[0]
    e = Euler(rot)
    off = e.to_matrix() @ Vector((0, 0, 1.25 * s))
    ch.root.rotation_euler = e
    ch.root.location = Vector(center) - off
    if face:
        ch.set_face(face)


SHOT = {'t': 0.0, 'dur': 1.0, 'k': 0}


def _sm(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def cam(loc, tgt, lens=30, roll=0.0, shake=0.0, T=0.0):
    """Câmera + camada de 'motion' global: entrada deslizando no corte, push-in contínuo,
    soco de zoom no início e balanço de câmera na mão."""
    c = R['cam']
    loc, tgt = Vector(loc), Vector(tgt)
    t, dur, k = SHOT['t'], SHOT['dur'], SHOT['k']
    fwd = tgt - loc
    dist = fwd.length
    fwd.normalize()
    side = fwd.cross(Vector((0, 0, 1)))
    if side.length < 1e-3:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(fwd)
    sgn = 1 if k % 2 == 0 else -1
    # 1) entrada: desliza de lado + leve giro, assentando em ~0.45 s
    e = 1 - _sm(t / 0.45)
    loc = loc + side * (sgn * 0.09 * dist * e) + up * (0.03 * dist * e)
    roll += sgn * 0.06 * e
    # 2) push-in contínuo durante o plano
    loc = loc + fwd * (dist * 0.09 * _sm(t / max(dur, 0.5)))
    # 3) soco de zoom no corte
    lens = lens * (1.0 + 0.10 * math.exp(-t * 9.0))
    # 4) câmera na mão (ruído suave)
    T2 = T + k * 3.1
    hx = math.sin(T2 * 1.7) * 0.6 + math.sin(T2 * 2.9 + 1) * 0.4
    hy = math.sin(T2 * 1.3 + 2) * 0.6 + math.sin(T2 * 3.3) * 0.4
    tgt = tgt + side * (hx * 0.012 * dist) + up * (hy * 0.01 * dist)
    roll += math.sin(T2 * 1.1) * 0.012
    if shake:
        loc += Vector((math.sin(T * 37) * shake, math.cos(T * 29) * shake * 0.5, math.sin(T * 23 + 1) * shake))
    c.location = loc
    M.look_at(c, tgt, roll)
    c.data.lens = lens


def rope(i, a, b, sag=0.3, wiggle=0.0, T=0.0):
    r = R['ropes'][i]
    M.hide(r, False)
    a, b = Vector(a), Vector(b)
    pts = []
    for k in range(4):
        f = k / 3
        p = a.lerp(b, f)
        p.z -= sag * 4 * f * (1 - f)
        if wiggle:
            p.x += math.sin(T * 6 + k * 1.7) * wiggle * f
            p.y += math.cos(T * 5 + k * 1.3) * wiggle * f
        pts.append(p)
    M.set_curve(r, pts)


def clock(h, m):
    for hp, mp in M.TOWN['ponteiros']:
        hp.rotation_euler = (0, 0, -math.radians((h % 12) * 30 + m * 0.5))
        mp.rotation_euler = (0, 0, -math.radians(m * 6))


def prop(o, loc, rot=(0, 0, 0), s=None):
    M.hide(o, False)
    o.location = loc
    o.rotation_euler = rot
    if s is not None:
        o.scale = (s, s, s)


def fish_swim(f, T, k=0):
    bpy.data.objects[f['rabo']].rotation_euler = (0, 0, math.sin(T * 12 + k) * 0.5)


def waist(ch):
    return M.waist_pos(ch)


def stakes():
    return [e.location.copy() for e in M.TOWN['estacas']]


def floaters(T, n=8, h0=3.5, rise=1.0, faces='feliz', with_ropes=True, rope0=0, kids=False):
    """povo flutuando preso às estacas da praça."""
    st = stakes()
    rnd = random.Random(9)
    for i in range(n):
        ch = R['povo'][i]
        base = st[i % len(st)]
        h = (h0 + rnd.uniform(-0.8, 1.2)) * rise
        bob = math.sin(T * 1.6 + i) * 0.25
        c = Vector((base.x + math.sin(T * 0.7 + i) * 0.5, base.y + math.cos(T * 0.6 + i) * 0.4, base.z + 0.5 + h + bob))
        place_center(ch, c, (math.sin(T + i) * 0.15, math.sin(T * 0.8 + i * 2) * 0.2, rnd.uniform(-0.6, 0.6)), faces)
        ch.float_pose(T + i, 0.8)
        if with_ropes:
            rope(rope0 + i, base + Vector((0, 0, 0.55)), waist(ch), sag=0.25 * rise)


# ------------------------------------------------------------------ planos
def S_gancho_a(t, d, T):
    h, cv = R['hero'], R['cows'][0]
    M.sky_mode('dia')
    place_center(h, (0, -3, 4.8 + math.sin(T * 1.8) * 0.25), (math.sin(T * 0.9) * 0.25, math.sin(T * 0.7) * 0.35, 0.15), 'feliz')
    h.float_pose(T, 1.0, 1.3)
    floaters(T, 8, 3.8)
    for i, (x, y, z) in enumerate([(-2.5, -5, 6.5), (2.8, -4.5, 7.5), (-1, 0, 9), (4, 1, 6)]):
        prop(R['hats'][i], (x, y, z + t * 0.5), (math.sin(T + i) * 0.6, T * 0.8 + i, 0))
    prop(R['bikes'][0], (-3.6, -1, 6 + t * 0.3), (0.3 + T * 0.3, 0.2, T * 0.25))
    prop(cv, (4.2, 2, 6.5 + t * 0.35), (0.2, -0.3 + T * 0.15, 0.6), 1.0)
    bpy.data.objects[cv['cab']].rotation_euler = (math.sin(T * 3) * 0.2, 0, 0)
    f = ease(t / d)
    cam(lerp((4.0, -15.5, 1.4), (1.6, -11.5, 2.4), f), lerp((0, 0, 7.0), (0, -2, 5.6), f), 26)


def S_gancho_b(t, d, T):
    h = R['hero']
    M.sky_mode('dia')
    c = Vector((0, -3, 12 + t * 0.6))
    place_center(h, c, (0, math.sin(T * 0.8) * 0.3, 0.1), 'feliz' if t < d * 0.55 else 'sorri')
    h.float_pose(T, 0.7, 1.0)
    if t > d * 0.5:
        h.wave(T, 1)
    floaters(T, 6, 5.5)
    for i, (x, y) in enumerate([(-2.6, 2), (2.4, 4)]):
        prop(R['hats'][i], (x, y, 13 + math.sin(T + i) * 0.5 + t * 0.3), (T * 0.6 + i, 0.4, T * 0.3))
    f = ease(t / d)
    cam(c + lerp(Vector((1.4, -4.6, 0.6)), Vector((0.9, -3.4, 0.3)), f), c + Vector((0, 0, 0.45)), 32)


def S_noite_a(t, d, T):
    M.sky_mode('noite')
    st = stakes()
    # cordas esticadas das estacas até casas e postes
    targets = [(-22, -1, 3.0), (-9, -6, 3.8), (-22, 6, 3.0), (9, -6, 3.8), (-9, 12, 3.8), (22, 2, 3.0), (-14, 22, 3.8),
               (22, 9, 3.0), (0, 24.5, 3.0), (9, 12, 3.8)]
    for i in range(10):
        rope(i, st[i] + Vector((0, 0, 0.5)), targets[i], sag=0.9)
    for i, (x, y, rz) in enumerate([(-7, -3.5, 2.2), (-3, 3, -0.6), (4, -2, 0.9), (-6.5, 8, 3.4)]):
        ch = R['povo'][i]
        put(ch, (x + t * 0.25 * math.cos(rz), y, 0), rz)
        ch.walk(T + i, 0.6, 0.45)
        ch.arms[1].rotation_euler = (-1.2, 0, 0)
    f = ease(t / d)
    cam(lerp((-15, -14, 3.2), (-10, -16, 3.0), f), lerp((-6, 6, 1.5), (0, 6, 1.6), f), 26)


def S_noite_b(t, d, T):
    M.sky_mode('noite')
    cv = R['cows'][0]
    prop(cv, (2.6, -3.6, 0), (0, 0, -2.2))
    bpy.data.objects[cv['cab']].rotation_euler = (0, math.sin(T * 2) * 0.1, math.sin(T * 1.4) * 0.25)
    st = stakes()[2]
    rope(0, st + Vector((0, 0, 0.5)), (2.0, -4.4, 1.2), sag=0.3)
    ch = R['povo'][9]
    put(ch, (4.2, -5.0, 0), 0.6, 'sorri')
    ch.arms[0].rotation_euler = (-1.4, 0, 0)
    ch.arms[0].rotation_euler.x += math.sin(T * 6) * 0.15
    f = ease(t / d)
    cam(lerp((3.0, -11.5, 1.8), (3.0, -10.3, 1.7), f), (3.0, -4, 1.1), 30)


def S_placa(t, d, T):
    M.sky_mode('manha')
    h = R['hero']
    put(h, (-1.1, -10.4, 0), -0.5, 'sorri')
    h.idle(T)
    h.neck.rotation_euler = (0, 0, 0.5 - ease(t / 1.0) * 0.3)
    h.arms[0].rotation_euler = (-0.2, -0.3, 0)
    for i in range(2):
        prop(R['bikes'][i], (-7.8 + i * 0.6, -7.5 + i * 0.4, 0), (0, 0, 0.3 + i * 0.4))
    f = ease(t / d)
    cam(lerp((-1.9, -18.6, 2.3), (-2.1, -17.6, 2.4), f), (-2.45, -9, 2.1), 27)


def S_relogio(t, d, T):
    M.sky_mode('manha')
    clock(6, 0 + t * 2)
    f = ease(t / d)
    cam(lerp((2.5, 14, 11.5), (1.5, 18, 13.2), f), (0, 27, 15), 34)


def S_pe(t, d, T):
    M.sky_mode('manha')
    h = R['hero']
    rise = ein(max(0, t - 0.15) / (d - 0.1)) * 1.6
    put(h, (0, 0, rise), 0.2, 'normal')
    h.legs[0].rotation_euler = (math.sin(T * 9) * 0.25 * min(1, rise * 2), 0, 0)
    h.legs[1].rotation_euler = (-math.sin(T * 9) * 0.25 * min(1, rise * 2), 0, 0)
    for i in range(3):
        ch = R['povo'][i + 2]
        put(ch, (-2.5 + i * 2.6, 4 + i, 0), 0.3 * i)
        ch.idle(T)
    cam((0.9, -3.0, 0.32 + rise * 0.25), (0.0, 0, 0.45 + rise * 0.7), 28)


def S_chapeus(t, d, T):
    M.sky_mode('manha')
    for i, (x, y) in enumerate([(-1.6, 0), (0.2, 0.8), (1.9, -0.2)]):
        ch = R['povo'][i * 2 + 1]
        put(ch, (x, y, 0), [0.3, 0, -0.3][i], 'susto' if t > 0.7 else 'normal')
        ch.idle(T)
        ch.neck.rotation_euler = (min(0.5, t * 0.6), 0, 0)
        hr = max(0, t - 0.35)
        prop(R['hats'][i], (x + math.sin(T * 2 + i) * hr * 0.2, y, 2.42 + hr * 1.1 + hr * hr * 0.25),
             (math.sin(T * 1.5 + i) * hr * 0.4, math.cos(T + i) * hr * 0.3, hr * (1 + i * 0.3)))
    f = ease(t / d)
    cam(lerp((0.4, -6.6, 1.9), (0.3, -6.2, 2.3), f), (0.2, 0, 2.4 + f * 0.6), 30)


def S_bicis(t, d, T):
    M.sky_mode('manha')
    for i, (x, y) in enumerate([(-1.8, 0), (0, 1.2), (1.9, 0.3)]):
        hr = max(0, t - 0.15 - i * 0.2)
        prop(R['bikes'][i], (x, y, hr * 0.9 + hr * hr * 0.3), (hr * 0.4 * (1 if i % 2 else -1), hr * 0.3, 0.2 * i + hr * 0.2))
    ch = R['povo'][4]
    put(ch, (3.2, 1.8, 0), -0.4, 'susto')
    ch.idle(T)
    ch.neck.rotation_euler = (0.4, 0, 0.3)
    f = ease(t / d)
    cam(lerp((0.6, -7.0, 1.2), (0.5, -6.2, 1.7), f), (0.2, 0.5, 1.2 + f * 0.8), 28)


def S_gente(t, d, T):
    M.sky_mode('manha')
    for i in range(6):
        ch = R['povo'][i + 4]
        x = -3.0 + i * 1.25
        y = 1.0 + (i % 2) * 1.6
        rise = ein(max(0, t - 0.1 - i * 0.07) / 1.2) * 1.4 + max(0, t - 1.2) * 0.6
        place_center(ch, (x, y, 1.25 + rise), (math.sin(T + i) * 0.12 * rise, math.sin(T * 1.3 + i) * 0.15 * rise, 0.25 * (i - 2.5) * 0.3),
                     'susto' if i % 2 else 'feliz')
        ch.float_pose(T + i, min(1, rise), 0.4 + rise)
    h = R['hero']
    rise = ein(t / 1.1) * 1.5 + max(0, t - 1.1) * 0.6
    place_center(h, (0.6, -0.8, 1.25 + rise), (0, 0.15 * math.sin(T), 0), 'feliz')
    h.float_pose(T, 1, 1.0 + rise * 0.4)
    f = ease(t / d)
    cam(lerp((0.6, -8.0, 1.2), (0.6, -8.8, 1.6), f), (0.4, 0.5, 2.4 + f * 1.0), 26)


def S_adultos(t, d, T):
    M.sky_mode('dia')
    floaters(T, 10, 4.0)
    h = R['hero']
    place_center(h, (0, -4, 3.6 + math.sin(T) * 0.3), (0, 0.2, 0), 'feliz')
    h.float_pose(T, 1, 1.2)
    rope(12, stakes()[8] + Vector((0, 0, 0.5)), waist(h), 0.2)
    f = ease(t / d)
    a = lerp(-0.4, 0.15, f)
    cam((math.sin(a) * 19, -16 + 2 * f, 10.5 - f), (0, 2, 3.4), 24)


def S_criancas(t, d, T):
    M.sky_mode('dia')
    for i, k in enumerate(R['kids']):
        ang = T * (2.6 + i * 0.4) + i
        c = (-2.2 + i * 1.5, 0.4 * (i % 2), 3.0 + math.sin(T * 1.3 + i) * 0.4 + (i % 2) * 0.8)
        place_center(k, c, (ang if i % 2 == 0 else 0.3, 0 if i % 2 == 0 else ang, 0.2 * i), 'feliz')
        k.pose(legL=-0.9, legR=-0.9, armL=(0, -1.6, 0), armR=(0, 1.6, 0))
    floaters(T, 4, 5.5, with_ropes=False)
    f = ease(t / d)
    cam(lerp((1.5, -7.4, 2.4), (0.8, -6.6, 2.9), f), (0.0, 0.3, 3.4), 26)


def S_vovo_chama(t, d, T):
    M.sky_mode('dia')
    v, h = R['vovo'], R['hero']
    put(v, (0.0, 24.0, 0), 0.0, 'sorri')
    v.idle(T)
    v.wave(T, 1)
    hx = lerp(-4.0, -1.6, eout(t / d))
    place_center(h, (hx, 22.5, 1.9 + math.sin(T * 2) * 0.15), (0, 0.1, -0.5), 'normal')
    h.float_pose(T, 0.6, 0.8)
    rope(0, (-6, 21.5, 0.0), waist(h), 0.5)
    f = ease(t / d)
    cam(lerp((0.6, 17.0, 1.6), (0.4, 18.2, 1.7), f), (-1.0, 23.6, 2.2), 27)


def S_vovo_sino(t, d, T):
    M.sky_mode('dia')
    v, h = R['vovo'], R['hero']
    put(v, (0.7, 24.0, 0), 0.5, 'sorri')
    v.hold_front()
    put(h, (-0.7, 23.4, 0.2 + math.sin(T * 2) * 0.05), -0.6, 'feliz' if t > d * 0.5 else 'susto')
    h.hold_front()
    bp = lerp(M.hand_pos(v, 0) + Vector((-0.1, -0.15, -0.05)), M.hand_pos(h, 1) + Vector((0.1, -0.15, -0.05)), ease((t - 0.3) / 0.8))
    prop(R['bell'], bp - Vector((0, 0, 0.18)), (0, 0, math.sin(T * 3) * 0.15))
    M.hide(R['bell_glow'], t < d * 0.35)
    if t > d * 0.35:
        bell_waves(R['bell'], R['bell_rings'], t, 0.35, 0.7)
    f = ease(t / d)
    cam(lerp((0.2, 20.2, 2.2), (0.15, 20.9, 2.05), f), (0.0, 23.7, 1.85), 34)


def S_regra_a(t, d, T):
    M.sky_mode('dia')
    v, h = R['vovo'], R['hero']
    put(v, (0.8, 24.0, 0), 0.7, 'normal' if int(T * 5) % 2 else 'sorri')
    v.idle(T)
    v.arms[1].rotation_euler = (-1.2 - 0.9 * ease(t / 0.6) + math.sin(T * 4) * 0.12, 0, 0)
    v.neck.rotation_euler = (math.sin(T * 5) * 0.06, 0, 0)
    put(h, (-0.9, 23.2, 0.2), -0.7, 'normal')
    h.idle(T)
    h.arms[1].rotation_euler = (-1.1, 0, -0.2)
    prop(R['bell'], M.hand_pos(h, 1) + Vector((0.05, -0.1, -0.25)), (0, 0, 0))
    f = ease(t / d)
    cam(lerp((-1.6, 18.2, 2.3), (-1.3, 18.9, 2.2), f), (0.0, 23.8, 1.9), 28)


def S_regra_sol(t, d, T):
    f = ease(t / d)
    M.sky_mode('dia', 'tarde', f)
    sd = M.SKY['sundisk']
    M.hide(sd, False)
    sd.location = (40, 260, 70 - 30 * f)
    sd.scale = (1, 1, 1)
    cam((2, -10, 3.5), (12, 60, 20 - 12 * f), 30)


def S_regra_toca(t, d, T):
    M.sky_mode('dia')
    v, h = R['vovo'], R['hero']
    put(v, (1.1, 24.2, 0), 0.6, 'sorri')
    v.idle(T)
    v.pose(armL=(0, -0.3, 0), armR=(-0.4, 0, 0))
    put(h, (-0.5, 22.9, 0.25), -0.25, 'feliz')
    h.idle(T)
    h.arms[1].rotation_euler = (-2.6 + math.sin(T * 18) * 0.25, 0, 0)
    bp = M.hand_pos(h, 1)
    prop(R['bell'], bp + Vector((0, 0, 0.05)), (math.sin(T * 18) * 0.4, 0, 0))
    bell_waves(R['bell'], R['bell_rings'], t, 1.6)
    f = ease(t / d)
    cam(lerp((0.4, 18.4, 2.0), (0.2, 19.4, 2.2), f), (0.0, 23.6, 2.6), 30)


def bell_waves(bell, rings, t, maxr=2.0, speed=1.0):
    for i, r in enumerate(rings):
        ph = (t * speed * 1.4 + i / 3) % 1.0
        M.hide(r, False)
        s = 0.5 + ph * maxr * 4
        r.scale = (s, s, s)
        r.location = (0, 0, 0.45)


def S_amarra(t, d, T):
    M.sky_mode('dia')
    h = R['hero']
    rise = ein(max(0, t - 1.0) / 0.6) * 2.0
    put(h, (-8, 20, 0.15 + rise), 0.3, 'normal' if t < 0.9 else 'feliz')
    h.hold_front()
    if t > 0.9:
        h.arms_up(T, 0.3)
    h.neck.rotation_euler = (0.35 if t < 0.9 else -0.1, 0, 0)
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    rope(0, w + Vector((0.2, -0.1, 0)), w + Vector((0.6, 0.2, -0.9 - rise)), 0.3, 0.05, T)
    prop(R['bell'], w + Vector((0.45, -0.25, -0.15)), (0, 0, 0))
    f = ease(t / d)
    cam(lerp((-7.2, 16.6, 1.9), (-7.2, 17.3, 2.0 + rise * 0.6), f), (-8, 20, 1.6 + rise * 0.8), 30)


def S_telhados(t, d, T):
    M.sky_mode('dia')
    h = R['hero']
    z = 3 + t * 5.5
    c = Vector((-6.5, 21.5, z))
    place_center(h, c, (0.1, 0.1 * math.sin(T), 0.2), 'feliz')
    h.float_pose(T, 0.8, 2.2)
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    rope(0, w, w + Vector((0.6, 0.3, -6)), 1.0, 0.4, T)
    cam(c + Vector((2.2, -6.5, 0.6 - 0.6 * t)), c + Vector((0, 0, 0.6)), 26)


def S_nuvens(t, d, T):
    M.sky_mode('dia')
    h = R['hero']
    c = Vector((0, 0, 80 + t * 4))
    place_center(h, c, (0.05, 0.1 * math.sin(T), 0.0), 'feliz')
    h.float_pose(T, 0.8, 2.0)
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    rope(0, w, w + Vector((0.4, 0.4, -6)), 1.0, 0.4, T)
    for i, nc in enumerate(R['near_clouds']):
        M.hide(nc, False)
        side = -1 if i % 2 == 0 else 1
        nc.location = (side * (6 + (i % 3) * 3.5), 4 + (i % 3) * 7, 80 + (i - 2.5) * 4.5 - t * 9 + 6)
    cam(c + Vector((1.5, -7.5, 1.0)), c + Vector((0, 0, 0.3)), 24)


def S_peixes(t, d, T):
    M.sky_mode('dia')
    h = R['hero']
    c = Vector((0, 0, 95))
    place_center(h, c, (0.05, 0.08 * math.sin(T), 0.4 * math.sin(T * 0.6)), 'susto' if t < 0.5 else 'feliz')
    h.float_pose(T, 0.6, 1.4)
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    rope(0, w, w + Vector((0.4, 0.4, -6)), 1.0, 0.4, T)
    for i, fi in enumerate(R['fish']):
        a = T * (0.9 + (i % 3) * 0.15) + i * (2 * math.pi / len(R['fish']))
        r = 2.2 + (i % 3) * 0.7
        p = c + Vector((math.cos(a) * r, math.sin(a) * r, math.sin(T * 1.7 + i) * 0.8 + (i % 2) * 0.6))
        prop(fi, p, (0, math.sin(T * 2 + i) * 0.2, a + math.pi / 2), 0.9)
        fish_swim(fi, T, i)
    for i, nc in enumerate(R['near_clouds'][:3]):
        M.hide(nc, False)
        nc.location = (-14 + i * 14, 18 + i * 3, 85 - i * 2)
    f = ease(t / d)
    cam(c + lerp(Vector((0.8, -6.8, 0.9)), Vector((0.5, -5.6, 0.6)), f), c + Vector((0, 0, 0.2)), 26)


def hero_sky(T, z=150, face='feliz', rope_len=7, swing=0.5):
    h = R['hero']
    c = Vector((0, 0, z))
    place_center(h, c, (0.05, 0.08 * math.sin(T), 0.3 * math.sin(T * 0.5)), face)
    h.float_pose(T, 0.6, 1.4)
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    end = w + Vector((math.sin(T * 1.7) * swing, math.cos(T * 1.3) * swing, -rope_len))
    rope(0, w, end, rope_len * 0.12, 0.25, T)
    return c, w, end


def S_relax(t, d, T):
    M.sky_mode('dia')
    c, w, e = hero_sky(T, 150, 'feliz')
    for i, nc in enumerate(R['near_clouds']):
        M.hide(nc, False)
        nc.location = (-25 + i * 10, 30 + (i % 2) * 15, 140 - (i % 3) * 8)
    f = ease(t / d)
    a = lerp(-0.5, 0.2, f)
    cam(c + Vector((math.sin(a) * 6, -math.cos(a) * 6, 1.0)), c + Vector((0, 0, 0.3)), 28)


def S_corda_solta(t, d, T):
    M.sky_mode('dia')
    c, w, e = hero_sky(T, 150, 'normal', 7, 0.8)
    f = ease(t / (d * 0.8))
    tgt = lerp(c, e, f)
    cam(lerp(c + Vector((2.2, -4.5, 1.2)), e + Vector((1.8, -3.4, 1.8)), f), tgt, 28)


def S_nada(t, d, T):
    M.sky_mode('dia')
    c, w, e = hero_sky(T, 150, 'susto', 7, 0.6)
    R['hero'].pose(armL=(0, -0.5, 0), armR=(0, 0.5, 0), legL=0.1, legR=-0.1)
    z = eout(t / 0.35)
    cam(c + lerp(Vector((0.4, -4.0, 0.7)), Vector((0.15, -2.2, 0.55)), z), c + Vector((0, 0, 0.6)), 30, shake=0.02, T=T)


def S_moeda(t, d, T):
    M.sky_mode('dia')
    c, w, e = hero_sky(T, 1300, 'preoc', 7, 0.6)
    f = ease(t / d)
    cam(c + Vector((0.2, 0.6, 7.5 + f * 1.5)), Vector((0, 0.4, 0)), 26, roll=0.3 + 0.2 * f)


def S_laranja(t, d, T):
    f = ease(t / d)
    M.sky_mode('dia', 'por', f)
    sd = M.SKY['sundisk']
    M.hide(sd, False)
    c, w, e = hero_sky(T, 150, 'preoc', 7, 0.5)
    sd.location = c + Vector((40, 320, 30 - 45 * f))
    cam(c + Vector((-2.6, -5.4, -0.2)), c + Vector((1.0, 0, 0.9)), 26)


def S_toca(t, d, T):
    M.sky_mode('por')
    sd = M.SKY['sundisk']
    M.hide(sd, False)
    c, w, e = hero_sky(T, 150, 'preoc' if t < 0.4 else 'susto', 7, 0.5)
    h = R['hero']
    h.arms[1].rotation_euler = (-2.7 + math.sin(T * 22) * 0.3, 0.2, 0)
    bp = M.hand_pos(h, 1)
    prop(R['bell'], bp + Vector((0, 0, 0.05)), (math.sin(T * 22) * 0.5, 0, 0))
    bell_waves(R['bell'], R['bell_rings'], t, 3.5, 1.3)
    M.hide(R['bell_glow'], False)
    sd.location = c + Vector((-60, 300, -10))
    cam(c + Vector((1.6, -4.4, 0.2)), c + Vector((0.2, 0, 1.0)), 28, shake=0.04, T=T)


def S_descem(t, d, T):
    M.sky_mode('por')
    st = stakes()
    for i in range(9):
        ch = R['povo'][i]
        base = st[i % len(st)]
        dn = ease((t - i * 0.08) / 1.6)
        h = 4.2 * (1 - dn) + (i % 3) * 0.6 * (1 - dn)
        c = Vector((base.x + 1.0, base.y - 0.6, 1.25 + h))
        place_center(ch, c, (0, 0, 0.4 * (i % 3 - 1)), 'susto' if dn < 0.8 else 'sorri')
        if dn < 0.98:
            ch.float_pose(T + i, 0.8, 1.0)
            ch.arms[0].rotation_euler = (-2.3, 0, 0.2)
            ch.arms[1].rotation_euler = (-2.3, 0, -0.2)
        rope(i, base + Vector((0, 0, 0.55)), waist(ch) + Vector((0, 0, 0.5)), 0.05 + 0.4 * dn)
    f = ease(t / d)
    cam(lerp((10, -17, 9), (8, -15, 6.5), f), (0, 2, 1.8), 26)


def S_menos(t, d, T):
    M.sky_mode('por')
    sd = M.SKY['sundisk']
    M.hide(sd, False)
    c, w, e = hero_sky(T, 150, 'preoc', 7, 0.4)
    sd.location = c + Vector((-20, 320, -5))
    f = eout(t / d)
    cam(c + lerp(Vector((0.4, -6, 0.6)), Vector((1.5, -22, 3.5)), f), c + Vector((0, 0, 0.4)), 30)


def falling(T, t, z0, v=8.0):
    h = R['hero']
    z = z0 - v * t - 4 * t * t
    c = Vector((0, 0, z))
    place_center(h, c, (0.25 + math.sin(T * 5) * 0.12, math.sin(T * 4) * 0.15, T * 0.6), 'susto')
    a = math.sin(T * 14) * 0.25
    h.pose(legL=0.4 + a, legR=-0.3 - a, armL=(0, -2.6 + a, 0), armR=(0, 2.6 - a, 0), head=(-0.2, 0, 0))
    w = waist(h)
    prop(R['waist_ring'], w, (0, 0, 0))
    R['waist_ring'].scale = (1, 0.6, 1)
    rope(0, w, w + Vector((math.sin(T * 5) * 0.6, math.cos(T * 4) * 0.6, 6.5)), -0.4, 0.5, T)
    sp = R['speed']
    M.hide(sp, False)
    sp.location = c
    for ob, ph in R['speed_lines']:
        k = (ph + T * 2.2) % 1.0
        ob.location.z = -12 + k * 24
    prop(R['bell'], M.hand_pos(h, 1), (T * 3, 0, 0))
    return c


def S_volta(t, d, T):
    M.sky_mode('por')
    c = falling(T, max(0, t - 0.6), 150, 4)
    if t < 0.6:
        R['hero'].set_face('susto')
    cam(c + Vector((2.2, -5.2, 1.4 - min(t, 0.6))), c + Vector((0, 0, 0.6)), 28, shake=0.05 if t > 0.6 else 0.0, T=T)


def S_cai(t, d, T):
    M.sky_mode('por')
    c = falling(T, t, 120, 10)
    cam(c + Vector((0.8, -2.0, -6.5)), c + Vector((0, 0, 0.3)), 24, shake=0.06, T=T)


def S_trezentos(t, d, T):
    M.sky_mode('por')
    c = falling(T, t, 60, 14)
    cam(c + Vector((0.3, -0.4, 7)), Vector((0, 2, 0)), 24, roll=0.4, shake=0.05, T=T)


def S_ponta(t, d, T):
    M.sky_mode('por')
    x = lerp(-14, 10, t / d)
    end = Vector((x, -2.0, 0.35 + abs(math.sin(T * 8)) * 0.25))
    rope(0, end, end + Vector((-10, 6, 30)), 0.0, 0.15, T)
    for i in range(5):
        ch = R['povo'][i]
        put(ch, (-6 + i * 3.2, 2 + (i % 2) * 2.5, 0), 0.4 * (i - 2) + math.pi * 0.0, 'susto')
        ch.idle(T)
        ch.neck.rotation_euler = (0.3, 0, 0)
    cam((x - 2.2, -6.8, 0.6), Vector((x, -2, 0.7)), 24)


def S_agarra(t, d, T):
    M.sky_mode('por')
    m = R['mae']
    j = math.sin(min(1.0, t / 0.6) * math.pi) * 0.9
    put(m, (0, -2, j), 0.0, 'preoc' if t < 0.8 else 'sorri')
    m.arms_up(T, 0.2)
    m.pose(legL=-0.4 * (j > 0.1), legR=0.3 * (j > 0.1), armL=(0, -2.75, 0), armR=(0, 2.75, 0))
    hand = (M.hand_pos(m, 0) + M.hand_pos(m, 1)) / 2
    x = lerp(-5, hand.x, ease(t / 0.55))
    end = Vector((x, -2.1, hand.z)) if t < 0.55 else hand + Vector((0, -0.05, 0.05))
    rope(0, end, end + Vector((-8, 6, 30)), 0.0, 0.08, T)
    for i in range(3):
        ch = R['povo'][i]
        put(ch, (-3.5 + i * 3.5, 3.5, 0), 0.3 * (i - 1), 'susto')
        ch.idle(T)
    f = ease(t / d)
    cam(lerp((1.2, -8.4, 1.0), (0.8, -6.8, 1.3), f), (0, -2, 2.2), 28)


def S_puxa(t, d, T):
    M.sky_mode('por', 'tarde', ease(t / d))
    m = R['mae']
    line = [m] + R['povo'][:6]
    for i, ch in enumerate(line):
        x = -0.4 - i * 1.05 - t * 0.6
        put(ch, (x, 4, 0), -math.pi / 2, 'sorri' if i == 0 else ('feliz' if i % 2 else 'normal'))
        ch.walk(T + i * 0.3, 0.5, 0.35)
        ch.torso.rotation_euler = (0, 0.0, 0)
        ch.root.rotation_euler = (0, -0.18, -math.pi / 2)
        ch.arms[0].rotation_euler = (-1.5, 0, 0.1)
        ch.arms[1].rotation_euler = (-1.5, 0, -0.1)
    a = M.hand_pos(line[-1], 0)
    b = M.hand_pos(m, 1)
    rope(0, a + Vector((-0.6, 0, 0)), b + Vector((0.3, 0, 0.1)), 0.05)
    rope(1, b + Vector((0.3, 0, 0.1)), b + Vector((8, 0, 22)), 0.0, 0.05, T)
    cam((-3.0, -4.0, 1.8), (-3.0, 4, 1.7), 26)


def S_colo(t, d, T):
    M.sky_mode('tarde')
    m, h = R['mae'], R['hero']
    put(m, (0, -2, 0), 0, 'sorri')
    m.hold_front()
    m.neck.rotation_euler = (0.25, 0, 0)
    drop = max(0, 1 - t / 0.35)
    place_center(h, M.hand_pos(m, 0).lerp(M.hand_pos(m, 1), 0.5) + Vector((0, -0.45, 0.35 + drop * 6)),
                 (math.pi / 2 - 0.25, 0, math.pi / 2), 'susto' if t < 0.5 else 'feliz')
    h.pose(legL=-0.6, legR=-0.4, armL=(0, -0.6, 0), armR=(-1.6, 0, 0) if t < 0.5 else (0, 2.4 + math.sin(T * 9) * 0.2, 0))
    for i in range(4):
        ch = R['povo'][i]
        put(ch, (-2.5 + i * 1.7, 1.2 + (i % 2), 0), 0.2 * (i - 1.5), 'feliz')
        ch.arms_up(T + i, 0.8 if t > 0.5 else 0)
    cam((0.4, -6.6, 1.9), (0, -2, 1.7), 30, shake=0.04 if t < 0.5 else 0, T=T)


def S_chuva(t, d, T):
    M.sky_mode('tarde', 'dia', ease(t / d) * 0.6)
    rnd = random.Random(21)
    m, h = R['mae'], R['hero']
    put(m, (0, -1, 0), 0, 'feliz')
    m.arms_up(T, 0.8)
    put(h, (1.1, -1.2, 0), -0.2, 'feliz')
    h.arms_up(T + 1, 1.0)
    for i in range(8):
        ch = R['povo'][i]
        put(ch, (-6 + i * 1.7, 2.5 + (i % 3) * 1.4, 0), 0.25 * (i - 4) * 0.4, 'feliz')
        ch.arms_up(T + i, 0.8)
    objs = R['hats'] + R['bikes'][:3] + R['fish']
    for i, o in enumerate(objs):
        ph = (t * 0.55 + i * 0.13) % 1.0
        x = rnd.uniform(-6, 6)
        y = rnd.uniform(-2.5, 6)
        z = 12 - ph * 13
        if z < 0.2:
            z = 0.2
        prop(o, (x, y, z), (T * 1.5 + i, T * 1.1 + i * 2, i))
        if o in R['fish']:
            fish_swim(o, T * 2, i)
    f = ease(t / d)
    cam(lerp((0.8, -11, 2.4), (0.6, -12.5, 3.2), f), (0, 1, 2.8 + f * 0.6), 24)


def show_bell2(glow=0.0, T=0.0):
    b = R['bell2']
    prop(b, (0, 26.55, 9.55), (0, 0, 0))
    b.rotation_euler = (math.sin(T * 1.4) * 0.04, 0, 0)
    M.hide(R['bell2_glow'], glow <= 0)


def S_torre(t, d, T):
    M.sky_mode('dia')
    clock(11, 50 + t * 2)
    show_bell2(0, T)
    v, h = R['vovo'], R['hero']
    put(v, (1.0, 21, 0), math.pi - 0.2, 'sorri')
    v.idle(T)
    put(h, (-0.8, 21.2, 0), math.pi + 0.2, 'sorri')
    h.idle(T)
    for i in range(5):
        ch = R['povo'][i]
        put(ch, (-8 + i * 3.6 + t * 0.4 * (1 if i % 2 else -1), 10 + (i % 3) * 3, 0), math.pi / 2 if i % 2 else -math.pi / 2)
        ch.walk(T + i, 0.6, 0.4)
    f = ease(t / d)
    cam(lerp((0, 8, 3), (0, 12.5, 6.5), f), lerp((0, 27, 9.5), (0, 27, 10.4), f), 30)


def S_sino_close(t, d, T):
    M.sky_mode('dia')
    clock(11, 58 + t * 0.6)
    show_bell2(1, T)
    for i, r in enumerate(R['bell2_rings']):
        ph = (t * 0.5 + i / 3) % 1.0
        M.hide(r, False)
        s = 0.6 + ph * 0.9
        r.scale = (s, s, s)
    f = ease(t / d)
    a = lerp(-0.25, 0.25, f)
    cam((math.sin(a) * 4.5, 26.55 - math.cos(a) * 4.5, 10.0 - f * 0.4), (0, 26.6, 10.0), 34)


def S_cta(t, d, T):
    M.sky_mode('dia')
    clock(12, 0)
    show_bell2(1, T)
    for i, r in enumerate(R['bell2_rings']):
        ph = (t * 0.5 + i / 3) % 1.0
        M.hide(r, False)
        s = 0.6 + ph * 0.9
        r.scale = (s, s, s)
    h = R['hero']
    put(h, (1.55, 26.15, 7.9), -0.35, 'pisca' if t > 0.5 else 'sorri')
    h.idle(T)
    h.wave(T, 1)
    f = ease(t / d)
    cam(lerp((2.6, 19.6, 9.6), (2.2, 20.6, 9.7), f), (0.8, 26.3, 9.6), 30)


# (fala, palavra, ocorrência) -> função
SHOTS = [
    ((0, None), S_gancho_a), ((0, 'E'), S_gancho_b),
    ((1, None), S_noite_a), ((1, 'até'), S_noite_b),
    ((2, None), S_placa),
    ((3, None), S_relogio), ((3, 'o'), S_pe),
    ((4, None), S_chapeus), ((4, 'Depois'), S_bicis), ((4, 'Depois', 1), S_gente),
    ((5, None), S_adultos), ((5, 'e'), S_criancas),
    ((6, None), S_vovo_chama), ((6, 'colocou'), S_vovo_sino),
    ((7, None), S_regra_a), ((7, 'quando'), S_regra_sol), ((7, 'a', 1), S_regra_a), ((7, 'Toca'), S_regra_toca),
    ((8, None), S_amarra), ((8, 'Passei'), S_telhados), ((8, 'pelas'), S_nuvens), ((8, 'e', 1), S_peixes),
    ((9, None), S_relax), ((9, 'A'), S_corda_solta), ((9, 'em'), S_nada),
    ((10, None), S_moeda), ((10, 'E'), S_laranja),
    ((11, None), S_toca), ((11, 'Lá'), S_descem),
    ((12, None), S_menos),
    ((13, None), S_volta), ((13, 'E'), S_cai), ((13, 'Trezentos'), S_trezentos),
    ((14, None), S_ponta), ((14, 'e'), S_agarra),
    ((15, None), S_puxa), ((15, 'Eu'), S_colo), ((15, 'e'), S_chuva),
    ((16, None), S_torre), ((16, 'Daqui'), S_sino_close),
    ((17, None), S_cta),
]


def shot_table():
    out = []
    for (key, fn) in SHOTS:
        i, w = key[0], key[1]
        nth = key[2] if len(key) > 2 else 0
        t0 = 0.0 if (i == 0 and w is None) else (wt(i, w, nth) - 0.08 if w else starts[i] - 0.12)
        out.append([t0, fn])
    for k in range(1, len(out)):
        assert out[k][0] > out[k - 1][0], (out[k][1].__name__, out[k][0], out[k - 1][0])
    for k in range(len(out)):
        out[k].append(out[k + 1][0] if k + 1 < len(out) else TOTAL)
    return out


TABLE = None


def apply(T):
    global TABLE
    if TABLE is None:
        TABLE = shot_table()
    for k, (t0, fn, t1) in enumerate(TABLE):
        if t0 <= T < t1 or (t1 == TOTAL and T >= t0):
            reset()
            SHOT.update(t=T - t0, dur=t1 - t0, k=k)
            fn(T - t0, t1 - t0, T)
            return fn.__name__
