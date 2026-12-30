class_name Visibilidade
extends Node
## Não desenha cômodos atrás de portas fechadas. É o que mais alivia o celular.
##
## Cômodos sem portas (corredor, recepção e exterior) são ligados por vãos livres:
## se a câmera vê um, pode ver todos.

## O pátio só aparece de dentro com este portão aberto.
@export var portao: PortaoEletrico
@export var exterior: Comodo

var _comodos: Array[Comodo] = []


func _ready() -> void:
	for irmao: Node in get_parent().get_children():
		if irmao is Comodo:
			_comodos.append(irmao)


func _process(_delta: float) -> void:
	atualizar(get_viewport().get_camera_3d())


func atualizar(camera: Camera3D) -> void:
	if camera == null:
		return
	var onde: Vector3 = camera.global_position
	var atual: Comodo = null
	for comodo: Comodo in _comodos:
		if not comodo.portas.is_empty() and comodo.contem(onde):
			atual = comodo
	var ve_corredor: bool = atual == null or atual.alguma_porta_aberta()
	for comodo: Comodo in _comodos:
		if comodo.portas.is_empty():
			comodo.mostrar(ve_corredor and (comodo != exterior or _ve_patio(onde)))
		else:
			comodo.mostrar(comodo == atual or (ve_corredor and comodo.alguma_porta_aberta()))


func _ve_patio(onde: Vector3) -> bool:
	return (portao == null or portao.aberto
		or onde.z > portao.global_position.z)
