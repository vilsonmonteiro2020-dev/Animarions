"""Recorta o pedaço de Manhattan do jogo dos dados abertos da Overture Maps (OpenStreetMap, ODbL).

    python3 ferramentas/preparar_manhattan.py PASTA_DOS_PARQUET

Lê building, building_part, segment, land_use, infrastructure e land em .parquet e grava
ferramentas/dados/manhattan.json.gz, com tudo em metros e girado para as avenidas ficarem retas:
x cresce para a 5ª Avenida, z cresce para o sul, e o zero é a 7ª Avenida com a rua 45.
Precisa de pyarrow e shapely. O resultado é uma base derivada: continua aberta, sob a ODbL.
"""
import gzip, json, math, sys
from pathlib import Path
import pyarrow.parquet as pq
from shapely import wkb
from shapely.geometry import box, MultiPolygon
from shapely.ops import transform

LON, LAT, GIRO = -73.9855, 40.7580, math.radians(29)
KX, KY = 111320 * math.cos(math.radians(40.757)), 111320
# O mapa jogável e a margem que só se vê.
AREA = (-640, -576, 640, 448)
MARGEM = 260
ALTO = 150
LARGURAS = {'5th Avenue': 17, '6th Avenue': 19, '7th Avenue': 20, '8th Avenue': 20, '9th Avenue': 20,
            'Broadway': 11.5, 'West 42nd Street': 18, 'East 42nd Street': 18}
RUAS = {'primary', 'secondary', 'tertiary', 'residential', 'unclassified', 'living_street', 'pedestrian', 'trunk'}

pasta = Path(sys.argv[1])
ler = lambda nome: pq.read_table(pasta / f'{nome}.parquet' if (pasta / f'{nome}.parquet').exists() else pasta / f'{nome}.pq').to_pylist()


def girar(x, y, z=None):
    e, n = (x - LON) * KX, (y - LAT) * KY
    return e * math.cos(GIRO) - n * math.sin(GIRO), -(e * math.sin(GIRO) + n * math.cos(GIRO))


def forma(linha):
    return transform(lambda x, y, z=None: tuple(zip(*[girar(a, b) for a, b in zip(x, y)])) if hasattr(x, '__iter__') else girar(x, y),
                     wkb.loads(linha['geometry']))


def aneis(g):
    partes = g.geoms if isinstance(g, MultiPolygon) else [g]
    r = lambda anel: [[round(a, 2), round(b, 2)] for a, b in anel.coords[:-1]]
    return [[r(p.exterior)] + [r(i) for i in p.interiors if i.length > 8] for p in partes if p.area > 1]


def nome(linha):
    return (linha.get('names') or {}).get('primary')


perto = box(*AREA).buffer(MARGEM, join_style='mitre')
saida = {'credito': '© OpenStreetMap contributors, Overture Maps Foundation (ODbL)', 'area': AREA,
         'predios': [], 'ruas': [], 'areas': [], 'pontos': [], 'escadas': []}

partes = {}
for p in ler('building_part'):
    if not p['is_underground'] and p['height']:
        partes.setdefault(p['building_id'], []).append(p)
for b in ler('building'):
    if b['is_underground'] or b['class'] == 'roof' or (b['level'] or 0) != 0:
        continue
    g = forma(b).buffer(0)
    altura = b['height'] or (b['num_floors'] or 4) * 3.6
    if not g.intersects(perto) and altura < ALTO:
        continue
    lista = partes.get(b['id'], []) if b['has_parts'] else []
    volumes = []
    for p in lista:
        v = forma(p).buffer(0).simplify(0.25)
        if v.area > 4 and p['height'] - (p['min_height'] or 0) > 1:
            volumes.append({'h': round(p['height'], 1), 'y': round(p['min_height'] or 0, 1), 'p': aneis(v)})
    if not volumes:
        volumes = [{'h': round(altura, 1), 'y': round(b['min_height'] or 0, 1), 'p': aneis(g.simplify(0.25))}]
    if g.area < 6:
        continue
    # Só o nome de lugar público interessa; marca nenhuma entra no jogo.
    publico = b['class'] in ('school', 'hospital', 'library', 'fire_station', 'post_office', 'parking')
    saida['predios'].append({'n': nome(b) if publico else None, 'c': b['class'], 'm': b['facade_material'], 't': b['facade_color'],
                             'h': round(altura, 1), 'g': aneis(g.simplify(0.25)), 'v': volumes})
for s in ler('segment'):
    g = forma(s)
    if not g.intersects(perto):
        continue
    if s['class'] == 'steps' and s['subtype'] == 'road':
        meio = g.interpolate(0.5, normalized=True)
        a, b = g.coords[0], g.coords[-1]
        saida['escadas'].append([round(meio.x, 1), round(meio.y, 1), round(math.atan2(b[0] - a[0], b[1] - a[1]), 2), round(g.length, 1)])
    if s['class'] not in RUAS or any('is_tunnel' in f['values'] or 'is_bridge' in f['values'] for f in s['road_flags'] or []):
        continue
    n = nome(s)
    larga = LARGURAS.get(n, 10.4)
    saida['ruas'].append({'n': n, 'c': s['class'], 'l': larga, 'p': [[round(x, 2), round(z, 2)] for x, z, *_ in g.coords]})
for u in ler('land_use'):
    if u['class'] in ('park', 'garden', 'grass', 'pedestrian', 'plaza', 'playground'):
        g = forma(u)
        if g.intersects(perto) and g.geom_type in ('Polygon', 'MultiPolygon') and g.area > 4:
            saida['areas'].append({'c': u['class'], 'n': nome(u), 'p': aneis(g.buffer(0).simplify(0.2))})
for tema in ('infrastructure', 'land'):
    for i in ler(tema):
        if i['class'] in ('tree', 'street_lamp', 'fire_hydrant', 'waste_basket', 'bench', 'post_box', 'bus_stop', 'traffic_signals',
                          'subway_station', 'fountain', 'parking', 'artwork'):
            g = forma(i).centroid
            if box(*AREA).contains(g):
                saida['pontos'].append([i['class'], round(g.x, 1), round(g.y, 1), nome(i)])
destino = Path(__file__).parent / 'dados' / 'manhattan.json.gz'
destino.write_bytes(gzip.compress(json.dumps(saida, separators=(',', ':'), ensure_ascii=False).encode(), 9, mtime=0))
print({k: len(v) for k, v in saida.items() if isinstance(v, list)}, destino.stat().st_size // 1024, 'KB')
