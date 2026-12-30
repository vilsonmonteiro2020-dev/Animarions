class_name DadosProtecao
extends Resource
## Material do traje. Cada peça de roupa aponta para um destes.

@export var nome: StringName = &"PROTECAO_PANO"
## Chance de segurar uma mordida com a peça nova, de 0 a 1.
@export_range(0.0, 1.0) var resistencia: float = 0.1
## Quanto cada peça aumenta o barulho dos passos.
@export var barulho: float = 0.0
## Durabilidade perdida em cada mordida, de 100.
@export var desgaste: float = 20.0
