class_name Visibilidade
extends Node
## Não desenha cômodos atrás de portas fechadas. É o que mais alivia o celular.
##
## Cômodos sem portas (corredor e recepção) são ligados por vãos livres: se a câmera vê um, pode ver todos.
## Também diz se dali se vê a rua, para a cidade não ser desenhada à toa, e some com o prédio inteiro
## quando da rua ninguém enxerga o lado de dentro.

## Da rua, o interior só aparece até esta distância do portão (m).
const DE_LONGE: float = 48.0

## Dá para a rua; o +Z dele é o lado de fora.
@export var portao: PortaoEletrico
## O prédio inteiro, em x e z.
@export var area: Rect2 = Rect2(-0.4, -7.4, 45.0, 20.7)
## A partir deste x a câmera pode ter o portão à vista.
@export var x_do_portao_a_vista: float = 28.5

var rua_a_vista: bool = true

var _comodos: Array[Comodo] = []

@onready var _predio: Node3D = get_parent()


func _ready() -> void:
	for irmao: Node in _predio.get_children():
		if irmao is Comodo:
			_comodos.append(irmao)


func _process(_delta: float) -> void:
	atualizar(get_viewport().get_camera_3d())


func dentro(ponto: Vector3) -> bool:
	var local: Vector3 = _predio.to_local(ponto)
	return area.has_point(Vector2(local.x, local.z))


func atualizar(camera: Camera3D) -> void:
	if camera == null:
		return
	var onde: Vector3 = camera.global_position
	var la_dentro: bool = dentro(onde)
	var atual: Comodo = null
	for comodo: Comodo in _comodos:
		if not comodo.portas.is_empty() and comodo.contem(onde):
			atual = comodo
	var ve_corredor: bool = atual == null or atual.alguma_porta_aberta()
	if la_dentro:
		_predio.visible = true
		rua_a_vista = ve_corredor and not portao.fechado() and _predio.to_local(onde).x > x_do_portao_a_vista
	else:
		rua_a_vista = true
		_predio.visible = (not portao.fechado() and portao.to_local(onde).z > 0.0
			and portao.global_position.distance_to(onde) < DE_LONGE)
	if _predio.visible:
		for comodo: Comodo in _comodos:
			if comodo.portas.is_empty():
				comodo.mostrar(ve_corredor)
			else:
				comodo.mostrar(comodo == atual or (ve_corredor and comodo.alguma_porta_aberta()))
	_esconder_zumbis()


## Zumbi em cômodo escondido também não é desenhado.
func _esconder_zumbis() -> void:
	for no: Node in get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		if not zumbi.can_process():
			continue
		if not dentro(zumbi.global_position):
			zumbi.visible = rua_a_vista
			continue
		var mostra: bool = true
		for comodo: Comodo in _comodos:
			if not comodo.portas.is_empty() and comodo.contem(zumbi.global_position):
				mostra = comodo.mostrando()
		zumbi.visible = mostra and _predio.visible
