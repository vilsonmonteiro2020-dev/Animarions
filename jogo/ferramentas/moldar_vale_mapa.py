"""O mapa da tela: vista de satélite escura, vias acesas e terras em cores. Parte de moldar_vale.py, que o executa."""
from shapely.ops import substring
GROSSO, FINO = 3, 1.5  # desenha a 3 pontos por metro e reduz à metade: as beiradas saem lisas
ZF = (int(LARGO * FINO), int(FUNDO * FINO))
sobe = lambda a: np.asarray(Image.fromarray(a.astype('f4')).resize(ZF, Image.BILINEAR))
f_, a_, b_ = sobe(folhas)[..., None], sobe(arado)[..., None], sobe(barro)[..., None]
base = np.full((ZF[1], ZF[0], 3), (66, 66, 38), 'f4')
base = base * (1 - f_) + np.array((30, 38, 18)) * f_
# Sombra do relevo, com o sol a noroeste.
dz_, dx_ = np.gradient(relevo, PASSO); luz_ = np.clip(1 + (dx_ + dz_) * 2.6, 0.45, 1.6)
luz_ = np.asarray(Image.fromarray(luz_.astype('f4')).resize(ZF, Image.BICUBIC))[..., None]
# Areia, e o mar escurecendo com a fundura.
h_ = sobe(alto1)[..., None]; onda_ = sobe(ruido(5, 91))[..., None]
base = base + (np.array((168, 150, 112)) - base) * np.clip((-0.35 - h_) / 0.5, 0, 1)
funda_ = np.clip((MAR - h_) / 6.5, 0, 1); no_mar = np.clip((MAR - h_) / 0.25, 0, 1)
luz_ = luz_ * (1 - no_mar) + (1 + onda_ * 0.10) * no_mar
base = base * (1 - no_mar) + (np.array((62, 98, 96)) * (1 - funda_) ** 1.5 + np.array((20, 40, 52)) * (1 - (1 - funda_) ** 1.5)) * no_mar
espuma = np.clip(1 - np.abs(MAR + 0.05 - h_) / 0.16, 0, 1); base = base + (np.array((206, 206, 194)) - base) * espuma * 0.75
folha = Image.fromarray(np.clip(base * luz_, 0, 255).astype('u1')).resize((LARGO * GROSSO, FUNDO * GROSSO), Image.BILINEAR)


def no_papel(c, ox=0, oz=0):
    return [((x - X0) * GROSSO - ox, (z - Z0) * GROSSO - oz) for x, z in c]


def imprimir(g, cor, forca=1.0):
    """Tinta com transparência, dentro da caixa da própria forma."""
    for p in partes(g.intersection(MUNDO)):
        ox, oz = int((p.bounds[0] - X0) * GROSSO), int((p.bounds[1] - Z0) * GROSSO)
        mascara = Image.new('L', (int((p.bounds[2] - p.bounds[0]) * GROSSO) + 3, int((p.bounds[3] - p.bounds[1]) * GROSSO) + 3), 0)
        m = ImageDraw.Draw(mascara); m.polygon(no_papel(p.exterior.coords, ox, oz), fill=int(255 * forca))
        for i in p.interiors:
            m.polygon(no_papel(i.coords, ox, oz), fill=0)
        folha.paste(cor, (ox, oz), mascara)


def acender(linha, cor, grosso):
    for p in getattr(linha, 'geoms', [linha]):
        if p.geom_type in ('LineString', 'LinearRing') and len(p.coords) > 1:
            ImageDraw.Draw(folha).line(no_papel(p.coords), fill=cor, width=grosso, joint='curve')


acaso = random.Random(9)
TOM = {'milho': (96, 84, 38), 'trigo': (128, 106, 54), 'pasto': (74, 80, 40), 'feno': (110, 98, 52), 'pomar': (70, 68, 40)}
for tipo, g, _ in campos:
    imprimir(g, TOM[tipo]); a, b, c, e = g.bounds
    if tipo != 'pasto':
        for z in np.arange(b, e, 3.0):
            acender(LineString([(a, z), (c, z)]).intersection(g), tuple(int(v * 0.78) for v in TOM[tipo]), 4)
imprimir(cidade.buffer(-8).intersection(box(-300, -200, 300, 178)), (74, 70, 50)); imprimir(largos, (112, 108, 98)); imprimir(pisado, (112, 92, 62), 0.8); imprimir(calcada, (92, 88, 78)); imprimir(rua, (40, 38, 34)); imprimir(pista, (128, 125, 114)); imprimir(lastro, (74, 64, 54))
for v in VILAS.values():
    imprimir(v.buffer(-6).difference(unary_union([rua, calcada, construido, lastro])), (92, 86, 58), 0.35)
for l in TRILHOS.values():
    acender(l.intersection(MUNDO), (20, 17, 14), 6); acender(l.intersection(MUNDO), (176, 160, 132), 2)
for nome, x, z, giro, nivel, g in construidos:
    if nome in ('acampamento', 'barracas', 'moinho', 'castelo'):
        continue
    s = random.Random(round(x * 7 + z * 131)); claro = s.uniform(0.85, 1.2)
    telhado = {'celeiro': (150, 52, 36), 'silo': (170, 172, 168), 'galpao': (138, 78, 52), 'hangar': (122, 74, 54), 'quartel': (96, 88, 60), 'barraca_militar': (84, 92, 54), 'vagao': (130, 48, 34), 'trapiche': (120, 104, 82), 'farol': (226, 222, 210), 'estacao': (150, 74, 50), 'capela': (156, 84, 56)}.get(nome) or (s.choice([(156, 88, 60), (142, 80, 56), (120, 104, 84)]) if nome.startswith(('casa', 'sob', 'cab')) else s.choice([(118, 112, 100), (104, 100, 92), (128, 116, 98)]))
    imprimir(translate(g, 2.2, 1.8), (12, 11, 9), 0.6); imprimir(g, tuple(int(v * claro) for v in telhado))
    a, b, c, e = g.bounds; imprimir(g.intersection(box(a, b, c, (b + e) / 2) if c - a > e - b else box(a, b, (a + c) / 2, e)), tuple(int(v * claro * 1.18) for v in telhado))
for p in construidos:
    if p[0] == 'castelo':
        imprimir(p[5].difference(p[5].buffer(-2.2, join_style='mitre')), (150, 146, 136)); imprimir(box(p[1] - 17, p[2] - 15, p[1] - 10, p[2] - 8), (170, 166, 154))
tinta_ = ImageDraw.Draw(folha)
for x, t, z in sorted((v for q in quadras.values() for v in q['arvores']), key=lambda v: v[2]):
    pinho, t = t >= 30, t % 10; r = (1.9 if pinho else 2.7) * t * GROSSO; px, pz = (x - X0) * GROSSO, (z - Z0) * GROSSO; c = acaso.randint(-9, 12)
    tinta_.ellipse((px - r + 5, pz - r + 5, px + r + 5, pz + r + 5), fill=(13, 15, 8)); tinta_.ellipse((px - r, pz - r, px + r, pz + r), fill=(28 + c, 46 + c, 28 + c // 2) if pinho else (40 + c, 54 + c, 24 + c // 2))
    tinta_.ellipse((px - r * .7, pz - r * .8, px + r * .2, pz + r * .1), fill=(42 + c, 62 + c, 38 + c // 2) if pinho else (58 + c, 74 + c, 34 + c // 2))
CORES = {'centro': (196, 48, 28), 'pinheiral': (44, 150, 60), 'gralhas': (36, 140, 130), 'nevoa': (150, 60, 170), 'restinga': (90, 150, 40), 'araucaria': (224, 130, 26), 'sao_jorge': (206, 178, 44), 'ventania': (190, 70, 150),
         'mirante': (90, 80, 200), 'moinho': (214, 96, 40), 'maresia': (52, 120, 200), 'base': (110, 120, 30), 'redes': (40, 130, 190), 'serra': (200, 90, 60), 'estacao': (170, 110, 60), 'castelo': (150, 150, 160), 'farol': (220, 80, 70)}
zonas = {k: g for k, g in zonas.items() if k in CORES}
for k, g in zonas.items():
    imprimir(g.buffer(-3, join_style='mitre'), CORES[k], 0.17 if k in MATAS else 0.26)
for n, l in TERRA.items():
    if n in VICINAIS:
        acender(l, (24, 21, 16), 15); acender(l, (232, 222, 194), 8)
        continue
    # Terra batida: tracejado marrom, para ninguém achar que é asfalto.
    for s in np.arange(0, l.length, 9.0):
        acender(substring(l, s, min(s + 5.5, l.length)), (26, 18, 10), 9)
        acender(substring(l, s, min(s + 5.5, l.length)), (170, 118, 66), 5)
for l in ASFALTO.values():
    acender(l, (24, 21, 16), 11); acender(l, (232, 222, 194), 5)
for l in RODOVIAS.values():
    acender(l.intersection(MUNDO), (24, 19, 12), 18); acender(l.intersection(MUNDO), (244, 176, 74), 10)
for k, g in zonas.items():
    vivo = tuple(min(255, int(v * 0.75 + 105)) for v in CORES[k])
    for p in partes(g.buffer(-3, join_style='mitre')):
        if p.area > 1500:
            for anel in [p.exterior, *p.interiors]:
                acender(anel, (18, 15, 12), 14); acender(anel, vivo, 10)
folha = folha.resize(ZF, Image.LANCZOS)
# Poeira e manchas: a foto nunca é lisa.
dado = np.random.default_rng(9); luz = np.ones((ZF[1], ZF[0]), 'f4')
for celula, forca in ((300, 0.16), (70, 0.10), (9, 0.09), (2, 0.10)):
    grao = Image.fromarray(dado.random((ZF[1] // celula + 2, ZF[0] // celula + 2), 'f4')).resize(ZF, Image.BICUBIC)
    luz += (np.asarray(grao) - 0.5) * 2 * forca
folha = Image.fromarray(np.clip(np.asarray(folha, 'f4') * luz[..., None] * 0.92, 0, 255).astype('u1'))
fonte = ImageFont.truetype('/usr/share/fonts/truetype/crosextra/Carlito-Bold.ttf', 24)
for n, l in {**{k: v for k, v in RODOVIAS.items() if v.length > 150 and k != 'Rua do Quartel'}, **{k: v for k, v in TERRA.items() if v.length > 150}}.items():
    for s in ([0.3, 0.72] if n in RODOVIAS else [0.5]):
        p, q = l.interpolate(s - 0.05, normalized=True), l.interpolate(s + 0.05, normalized=True); p, q = (p, q) if q.x >= p.x else (q, p); m_ = l.interpolate(s, normalized=True)
        t = Image.new('RGBA', (420, 40), (22, 17, 10, 0)); ImageDraw.Draw(t).text((210, 20), n.upper(), fill=(255, 226, 168, 255) if n in RODOVIAS else (250, 244, 226, 255), font=fonte, anchor='mm', stroke_width=3, stroke_fill=(22, 17, 10, 255))
        t = t.rotate(-math.degrees(math.atan2(q.y - p.y, q.x - p.x)), expand=True, resample=Image.BICUBIC)
        folha.paste(t, (int((m_.x - X0) * FINO - t.width / 2), int((m_.y - Z0) * FINO - t.height / 2)), t)
folha.save('interface/icones/vale.jpg', quality=84)
