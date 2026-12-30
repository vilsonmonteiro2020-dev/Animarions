extends Node
## Tudo que faz barulho avisa aqui, e quem tem ouvidos escuta. Autoload "Barulho".

## alcance em metros, com o caminho livre. Paredes e chuva já descontadas por quem ouve.
signal aconteceu(origem: Vector3, alcance: float, de: Node)

const ABAFA_PAREDE: float = 0.55
const ABAFA_CHUVA: float = 0.7


func fazer(origem: Vector3, alcance: float, de: Node = null) -> void:
	if alcance <= 0.0:
		return
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima != null and clima.chovendo():
		alcance *= lerpf(1.0, ABAFA_CHUVA, clima.fora)
	aconteceu.emit(origem, alcance, de)
