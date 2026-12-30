class_name DadosTempo
extends Resource
## Um tipo de tempo: limpo, nublado, neblina, chuva ou tempestade.

@export var nome: StringName = &"TEMPO_LIMPO"
@export_range(0.0, 1.0) var nuvens: float = 0.2
@export_range(0.0, 1.0) var chuva: float = 0.0
## Densidade da neblina. 0.01 = se vê longe; 0.045 = quase nada.
@export var neblina: float = 0.009
@export var raios: bool = false

@export_group("Efeito no jogo")
## Multiplica até onde os zumbis enxergam.
@export var visao: float = 1.0
## Multiplica até onde os barulhos chegam.
@export var som: float = 1.0
## Graus somados à temperatura da hora.
@export var frio: float = 0.0

@export_group("Sorteio")
@export var peso: float = 1.0
## Quanto dura, em horas de jogo.
@export var horas_minimas: float = 3.0
@export var horas_maximas: float = 6.0
