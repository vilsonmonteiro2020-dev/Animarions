class_name Arremessado
extends Node3D
## Objeto no ar. A garrafa quebra e faz barulho, o molotov pega fogo e o despertador toca.

const GRAVIDADE: float = 12.0
const ESPERA: float = 1.2
const TOCA: float = 8.0
const INTERVALO_DO_TOQUE: float = 0.8

var _pilha: PilhaItem
var _dados: DadosArremesso
var _rapidez: Vector3
var _giro: Vector3
var _quem: Jogador
var _malha: MeshInstance3D
var _parado: bool = false
var _tempo: float = 0.0
var _toque: float = 0.0


static func jogar(quem: Jogador, pilha: PilhaItem, de: Vector3, rapidez: Vector3) -> Arremessado:
	var novo: Arremessado = Arremessado.new()
	novo._pilha = pilha
	novo._dados = pilha.item.arma as DadosArremesso
	novo._rapidez = rapidez
	novo._quem = quem
	novo._giro = Vector3(randf_range(-11.0, -7.0), randf_range(-2.0, 2.0), 0.0)
	quem.get_parent().add_child(novo)
	novo.global_position = de
	return novo


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_malha = VisualItem.criar(_pilha.item)
	_malha.position.y = -_pilha.item.tamanho.y * 0.5
	add_child(_malha)


func _physics_process(delta: float) -> void:
	_tempo += delta
	if _parado:
		_tocar(delta)
		return
	_rapidez.y -= GRAVIDADE * delta
	var ate: Vector3 = global_position + _rapidez * delta
	var alvo: Alvo = _no_caminho(ate)
	if alvo != null:
		alvo.levar_golpe(_dados.dano, _dados, _quem.global_position, Alvo.Parte.TRONCO, _quem)
		if _dados.tipo != DadosArremesso.Tipo.DESPERTADOR:
			_quebrar(global_position, Vector3.UP)
			return
		_rapidez *= -0.2
		return
	var batida: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(global_position, ate, Balistica.MUNDO))
	if batida.is_empty():
		global_position = ate
		rotate_object_local(Vector3.RIGHT, _giro.x * delta)
		rotate_object_local(Vector3.UP, _giro.y * delta)
		if global_position.y < Jogador.LIMITE_QUEDA:
			queue_free()
		return
	var normal: Vector3 = batida[&"normal"]
	var ponto: Vector3 = batida[&"position"]
	if _dados.tipo != DadosArremesso.Tipo.DESPERTADOR:
		_quebrar(ponto, normal)
		return
	Sons.tocar_em(&"impacto", ponto, -8.0)
	global_position = ponto + normal * 0.03
	_rapidez = _rapidez.bounce(normal) * 0.32
	if _rapidez.length() < 0.9 and normal.y > 0.5:
		_parado = true
		_tempo = 0.0
		rotation = Vector3(0.0, rotation.y, 0.0)
		_malha.position = Vector3.ZERO
		global_position = ponto


func _no_caminho(ate: Vector3) -> Alvo:
	var rumo: Vector3 = ate - global_position
	for no: Node in get_tree().get_nodes_in_group(&"alvo"):
		var alvo: Alvo = no
		if alvo.morto() or alvo.global_position.distance_to(global_position) > 2.6 or not alvo.is_visible_in_tree():
			continue
		var acerto: Balistica.Acerto = Balistica.no_corpo(alvo, global_position, rumo.normalized())
		if acerto != null and acerto.distancia < rumo.length() + 0.05:
			return alvo
	return null


func _quebrar(ponto: Vector3, normal: Vector3) -> void:
	Sons.tocar_em(&"garrafa_quebra", ponto, 0.0)
	Barulho.fazer(ponto, _dados.barulho, null)
	EfeitosTiro.de(self).estilhacar(ponto, normal)
	if _dados.tipo == DadosArremesso.Tipo.MOLOTOV:
		Fogo.acender(get_parent(), ponto + normal * 0.05)
	queue_free()


func _tocar(delta: float) -> void:
	if _tempo < ESPERA:
		return
	if _tempo > ESPERA + TOCA:
		# Acabou a corda: dá para pegar de volta.
		ItemNoChao.largar(_pilha, get_parent(), global_position)
		queue_free()
		return
	_malha.rotation.z = sin(_tempo * 70.0) * 0.05
	_toque -= delta
	if _toque <= 0.0:
		_toque = INTERVALO_DO_TOQUE
		Sons.tocar_em(&"despertador", global_position, 2.0)
		Barulho.fazer(global_position, _dados.barulho, null)
