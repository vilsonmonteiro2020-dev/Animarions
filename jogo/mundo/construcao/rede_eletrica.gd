class_name RedeEletrica
extends Node
## Energia de um prédio, ou da cidade. Vale para tudo o que está dentro do pai deste nó.

signal mudou(ligada: bool)

const GRUPO: StringName = &"rede_eletrica"

var ligada: bool = false:
	set(valor):
		if ligada != valor:
			ligada = valor
			mudou.emit(valor)


func _enter_tree() -> void:
	add_to_group(GRUPO)


## A rede mais próxima que cobre este nó: a do hospital, dentro dele; fora, a da cidade.
static func de(no: Node) -> RedeEletrica:
	var melhor: RedeEletrica = null
	for outra: Node in no.get_tree().get_nodes_in_group(GRUPO):
		if outra.get_parent().is_ancestor_of(no) or outra.get_parent() == no:
			if melhor == null or melhor.get_parent().is_ancestor_of(outra.get_parent()):
				melhor = outra
	return melhor
