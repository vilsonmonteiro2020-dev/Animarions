class_name DadosQuadra
extends Resource
## As formas de uma quadra de 64 m, feitas por ferramentas/assar_manhattan.gd. Medidas a partir do canto dela.

## Ruas, calçadas, praças e faixas pintadas.
@export var chao: ArrayMesh
## Toldos, letreiros, marquises e escadas de incêndio: só de perto.
@export var detalhes: ArrayMesh
## Triângulos sólidos: calçadas e paredes dos prédios.
@export var solo: PackedVector3Array = []
@export var paredes: PackedVector3Array = []
