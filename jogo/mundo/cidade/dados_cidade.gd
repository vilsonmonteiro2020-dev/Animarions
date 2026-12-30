class_name DadosCidade
extends Resource
## O que há em cada quadra, as ruas e os lugares. Feito por ferramentas/assar_manhattan.gd.

## "x_z" → {zona, predios, enfeites, veiculos, arvores, moitas, zumbis, placas}. Lugares no mundo.
@export var quadras: Dictionary = {}
## Um número por metro quadrado: 0 parede, 1 rua, 2 calçada, 3 grama, 4 dentro de prédio.
@export var pisos: PackedByteArray = []
## Cruzamentos (x e z) e os trechos de rua que os ligam, em pares.
@export var nos: PackedVector2Array = []
@export var trechos: PackedInt32Array = []
## Nome de cada rua e a linha do meio dela.
@export var nomes: PackedStringArray = []
@export var linhas: Array = []
## Lugares especiais: [letra, x, z].
@export var lugares: Array = []
@export var credito: String = ""
