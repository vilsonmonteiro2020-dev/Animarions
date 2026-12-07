"""Renderiza os quadros. Uso:
  python3 render.py previa            -> 1 quadro (meio) de cada plano, em baixa resolução
  python3 render.py quadros A B [N]   -> quadros A..B-1 (pula os já feitos), N = passo
"""
import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
import cenas as C
import mundo as M
from tempo import FPS, NFRAMES

HERE = os.path.dirname(os.path.abspath(__file__))
C.build_all()
sc = bpy.context.scene
mode = sys.argv[1] if len(sys.argv) > 1 else 'previa'
if mode == 'previa':
    out = os.path.join(HERE, 'build', 'previa'); os.makedirs(out, exist_ok=True)
    sc.render.resolution_x, sc.render.resolution_y = 360, 640
    tab = C.shot_table()
    only = sys.argv[2:] 
    for k, (t0, fn, t1) in enumerate(tab):
        if only and fn.__name__ not in only and str(k) not in only:
            continue
        for frac in (0.5,) if not only else (0.1, 0.5, 0.9):
            T = t0 + (t1 - t0) * frac
            C.apply(T)
            sc.render.filepath = os.path.join(out, f'{k:02d}_{fn.__name__}_{int(frac*10)}.png')
            bpy.ops.render.render(write_still=True)
else:
    a, b = int(sys.argv[2]), min(int(sys.argv[3]), NFRAMES)
    step = int(sys.argv[4]) if len(sys.argv) > 4 else 1
    out = os.path.join(HERE, 'build', 'quadros'); os.makedirs(out, exist_ok=True)
    for f in range(a, b, step):
        p = os.path.join(out, f'{f:05d}.png')
        if os.path.exists(p):
            continue
        t = time.time()
        name = C.apply(f / FPS)
        sc.render.filepath = p + '.tmp.png'
        bpy.ops.render.render(write_still=True)
        os.replace(p + '.tmp.png', p)
        print(f'quadro {f} {name} {time.time() - t:.1f}s', flush=True)
