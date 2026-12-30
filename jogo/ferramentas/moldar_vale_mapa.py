"""O mapa da tela: vista de satélite escura, vias acesas e terras em cores. Parte de moldar_vale.py, que o executa."""
GROSSO, FINO = 4, 2  # desenha a 4 pontos por metro e reduz para 2: as beiradas saem lisas
ZF = (LARGO * FINO, FUNDO * FINO)
sobe = lambda a: np.asarray(Image.fromarray(a.astype('f4')).resize(ZF, Image.BILINEAR))
f_, a_, b_ = sobe(folhas)[..., None], sobe(arado)[..., None], sobe(barro)[..., None]
base = np.full((ZF[1], ZF[0], 3), (66, 66, 38), 'f4')
base = base * (1 - f_) + np.array((30, 38, 18)) * f_
# Sombra do relevo, com o sol a noroeste.
dz_, dx_ = np.gradient(relevo, PASSO); luz_ = np.clip(1 + (dx_ + dz_) * 2.6, 0.45, 1.6)
luz_ = np.asarray(Image.fromarray(luz_.astype('f4')).resize(ZF, Image.BICUBIC))[..., None]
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
            acender(LineString([(a, z), (c, z)]).intersection(g), tuple(int(v * 0.78) for v in TOM[tipo]), 5)
imprimir(cidade.buffer(-8), (74, 70, 50)); imprimir(pisado, (112, 92, 62), 0.8); imprimir(calcada, (92, 88, 78)); imprimir(rua, (40, 38, 34))
for nome, x, z, giro, nivel, g in construidos:
    if nome in ('acampamento', 'barracas', 'moinho'):
        continue
    s = random.Random(round(x * 7 + z * 131)); claro = s.uniform(0.85, 1.2)
    telhado = {'celeiro': (150, 52, 36), 'silo': (170, 172, 168), 'galpao': (138, 78, 52), 'capela': (156, 84, 56)}.get(nome) or (s.choice([(156, 88, 60), (142, 80, 56), (120, 104, 84)]) if nome.startswith(('casa', 'sob', 'cab')) else s.choice([(118, 112, 100), (104, 100, 92), (128, 116, 98)]))
    imprimir(translate(g, 2.2, 1.8), (12, 11, 9), 0.6); imprimir(g, tuple(int(v * claro) for v in telhado))
    a, b, c, e = g.bounds; imprimir(g.intersection(box(a, b, c, (b + e) / 2) if c - a > e - b else box(a, b, (a + c) / 2, e)), tuple(int(v * claro * 1.18) for v in telhado))
tinta_ = ImageDraw.Draw(folha)
for x, t, z in sorted((v for q in quadras.values() for v in q['arvores']), key=lambda v: v[2]):
    r = 2.7 * t * GROSSO; px, pz = (x - X0) * GROSSO, (z - Z0) * GROSSO; c = acaso.randint(-9, 12)
    tinta_.ellipse((px - r + 5, pz - r + 5, px + r + 5, pz + r + 5), fill=(13, 15, 8)); tinta_.ellipse((px - r, pz - r, px + r, pz + r), fill=(40 + c, 54 + c, 24 + c // 2))
    tinta_.ellipse((px - r * .7, pz - r * .8, px + r * .2, pz + r * .1), fill=(58 + c, 74 + c, 34 + c // 2))
CORES = {'centro': (196, 48, 28), 'corujas': (44, 150, 60), 'gaviao': (36, 140, 130), 'capao': (90, 150, 40), 'ipes': (150, 60, 170), 'boa_vista': (224, 130, 26), 'santa_rita': (206, 178, 44), 'tres_irmaos': (190, 70, 150),
         'corvo': (90, 80, 200), 'rancho': (214, 96, 40), 'granja': (52, 120, 200), 'laranjeiras': (236, 160, 40)}
for k, g in zonas.items():
    imprimir(g.buffer(-3, join_style='mitre'), CORES[k], 0.17 if k in MATAS else 0.26)
for l in TERRA.values():
    acender(l, (24, 21, 16), 16); acender(l, (206, 188, 146), 7)
for l in ASFALTO.values():
    acender(l, (24, 21, 16), 15); acender(l, (232, 222, 194), 7)
for l in RODOVIAS.values():
    acender(l.intersection(MUNDO), (24, 19, 12), 24); acender(l.intersection(MUNDO), (244, 176, 74), 13)
for k, g in zonas.items():
    vivo = tuple(min(255, int(v * 0.75 + 105)) for v in CORES[k])
    for p in partes(g.buffer(-3, join_style='mitre')):
        if p.area > 1500:
            for anel in [p.exterior, *p.interiors]:
                acender(anel, (18, 15, 12), 18); acender(anel, vivo, 10)
folha = folha.resize(ZF, Image.LANCZOS)
# Poeira e manchas: a foto nunca é lisa.
dado = np.random.default_rng(9); luz = np.ones((ZF[1], ZF[0]), 'f4')
for celula, forca in ((300, 0.16), (70, 0.10), (9, 0.09), (2, 0.10)):
    grao = Image.fromarray(dado.random((ZF[1] // celula + 2, ZF[0] // celula + 2), 'f4')).resize(ZF, Image.BICUBIC)
    luz += (np.asarray(grao) - 0.5) * 2 * forca
folha = Image.fromarray(np.clip(np.asarray(folha, 'f4') * luz[..., None] * 0.92, 0, 255).astype('u1'))
fonte = ImageFont.truetype('/usr/share/fonts/truetype/crosextra/Carlito-Bold.ttf', 24)
for n, l in {**RODOVIAS, **{k: v for k, v in TERRA.items() if v.length > 150}}.items():
    for s in ([0.3, 0.72] if n in RODOVIAS else [0.5]):
        p, q = l.interpolate(s - 0.05, normalized=True), l.interpolate(s + 0.05, normalized=True); p, q = (p, q) if q.x >= p.x else (q, p); m_ = l.interpolate(s, normalized=True)
        t = Image.new('RGBA', (420, 40), (22, 17, 10, 0)); ImageDraw.Draw(t).text((210, 20), n.upper(), fill=(255, 226, 168, 255) if n in RODOVIAS else (250, 244, 226, 255), font=fonte, anchor='mm', stroke_width=3, stroke_fill=(22, 17, 10, 255))
        t = t.rotate(-math.degrees(math.atan2(q.y - p.y, q.x - p.x)), expand=True, resample=Image.BICUBIC)
        folha.paste(t, (int((m_.x - X0) * FINO - t.width / 2), int((m_.y - Z0) * FINO - t.height / 2)), t)
folha.save('interface/icones/vale.jpg', quality=84)
