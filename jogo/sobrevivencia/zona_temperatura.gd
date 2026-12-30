class_name ZonaTemperatura
extends Area3D
## Lugar mais frio ou mais quente que o normal.

@export var graus: float = 5.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_trocar.bind(true))
	body_exited.connect(_trocar.bind(false))


func _trocar(corpo: Node3D, dentro: bool) -> void:
	if corpo is Jogador:
		(corpo as Jogador).sobrevivencia.temperatura_ambiente = (
			graus if dentro else Sobrevivencia.AMBIENTE_PADRAO)
