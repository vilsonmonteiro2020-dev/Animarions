class_name DadosCidade
extends Resource
## O que há em cada quadra do vale, o relevo, as vias e os lugares. Feito por ferramentas/assar_vale.gd.

## "x_z" → {zona, predios, enfeites, veiculos, arvores, moitas, pedras, lavouras, zumbis, placas}. Lugares no mundo.
@export var quadras: Dictionary = {}
## Um número por metro quadrado: 0 fora, 1 asfalto, 2 calçada, 3 mato, 4 dentro de construção, 5 terra batida.
@export var pisos: PackedByteArray = []
## Altura do chão a cada 4 m, linha por linha.
@export var alturas: PackedFloat32Array = []
## Cruzamentos (x e z) e os trechos de via que os ligam, em pares.
@export var nos: PackedVector2Array = []
@export var trechos: PackedInt32Array = []
## Nome de cada via e a linha do meio dela.
@export var nomes: PackedStringArray = []
@export var linhas: Array = []
## Lugares especiais: [letra, x, z].
@export var lugares: Array = []
