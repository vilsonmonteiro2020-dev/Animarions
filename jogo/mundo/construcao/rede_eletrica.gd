class_name RedeEletrica
extends Node
## Energia de um prédio. Lâmpadas e portões procuram a rede pelo grupo.

signal mudou(ligada: bool)

const GRUPO: StringName = &"rede_eletrica"

var ligada: bool = false:
	set(valor):
		if ligada != valor:
			ligada = valor
			mudou.emit(valor)


func _enter_tree() -> void:
	add_to_group(GRUPO)


static func de(no: Node) -> RedeEletrica:
	return no.get_tree().get_first_node_in_group(GRUPO)
