class_name DadosQuadra
extends Resource
## As formas de uma quadra de 64 m, feitas por ferramentas/assar_vale.gd. Medidas a partir do canto dela.

## Relevo, ruas, calçadas e faixas pintadas.
@export var chao: ArrayMesh
## Fios da rede: só de perto.
@export var detalhes: ArrayMesh
## Triângulos em que se pisa.
@export var solo: PackedVector3Array = []
