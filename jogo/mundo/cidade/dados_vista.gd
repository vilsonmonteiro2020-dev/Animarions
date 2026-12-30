class_name DadosVista
extends Resource
## Um pedaço de 256 m do vale, como se vê de longe. Feito por ferramentas/assar_vale.gd.

@export var malha: ArrayMesh
## Quatro números por planta: x, altura do chão, z e tamanho.
@export var arvores: PackedFloat32Array = []
@export var milho: PackedFloat32Array = []
@export var trigo: PackedFloat32Array = []
