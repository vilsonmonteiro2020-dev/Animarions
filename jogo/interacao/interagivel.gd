@abstract
class_name Interagivel
extends Node3D
## Base de tudo que o botão "interagir" aciona.

## Ponto que o jogador precisa olhar, relativo ao objeto.
@export var foco: Vector3 = Vector3.ZERO


func _enter_tree() -> void:
	add_to_group(&"interagivel")


func ponto_foco() -> Vector3:
	return global_transform * foco


## Chave do texto mostrado na tela. Vazio = nada a fazer aqui agora.
@abstract func texto_acao(jogador: Jogador) -> StringName


@abstract func interagir(jogador: Jogador) -> void
