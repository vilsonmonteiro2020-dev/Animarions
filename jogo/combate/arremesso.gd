class_name Arremesso
extends Node3D
## Jogar garrafa, molotov e despertador. Mirando, mostra a curva até onde vai cair.

const PONTOS: int = 26
const PASSO: float = 0.05
const SOBE: float = 0.22

var _curva: MultiMesh
var _marca: MeshInstance3D

@onready var _jogador: Jogador = get_parent()


func _ready() -> void:
	top_level = true
	# Os pontos da curva são lugares do mundo, não do jogador.
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var bola: SphereMesh = SphereMesh.new()
	bola.radius = 0.014
	bola.height = 0.028
	bola.radial_segments = 6
	bola.rings = 3
	var branco: StandardMaterial3D = StandardMaterial3D.new()
	branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	branco.albedo_color = Color(1.0, 1.0, 1.0, 0.75)
	branco.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bola.material = branco
	_curva = MultiMesh.new()
	_curva.transform_format = MultiMesh.TRANSFORM_3D
	_curva.mesh = bola
	_curva.instance_count = PONTOS
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = _curva
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	_marca = MeshInstance3D.new()
	var anel: TorusMesh = TorusMesh.new()
	anel.inner_radius = 0.13
	anel.outer_radius = 0.16
	anel.rings = 20
	anel.ring_segments = 4
	anel.material = branco
	_marca.mesh = anel
	_marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marca)
	visible = false


func na_mao() -> DadosArremesso:
	return _jogador.inventario.arma() as DadosArremesso


func _process(_delta: float) -> void:
	visible = _jogador.mirando and na_mao() != null and not _jogador.combate.batendo()
	if visible:
		_desenhar_curva()


func _partida() -> Vector3:
	return _jogador.global_position + Vector3.UP * (_jogador.altura_dos_olhos() - 0.05) + (
		Basis(Vector3.UP, _jogador.camera.guinada) * Vector3(0.18, 0.0, -0.25))


func _impulso() -> Vector3:
	var giro: Basis = Basis.from_euler(Vector3(_jogador.camera.inclinacao + SOBE, _jogador.camera.guinada, 0.0))
	return giro * Vector3.FORWARD * na_mao().rapidez


func _desenhar_curva() -> void:
	var lugar: Vector3 = _partida()
	var rapidez: Vector3 = _impulso()
	var quantos: int = 0
	_marca.visible = false
	for i: int in PONTOS:
		rapidez.y -= Arremessado.GRAVIDADE * PASSO
		var ate: Vector3 = lugar + rapidez * PASSO
		var batida: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(lugar, ate, Balistica.MUNDO))
		if not batida.is_empty():
			var y: Vector3 = batida[&"normal"]
			var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			_marca.visible = true
			_marca.global_transform = Transform3D(Basis(x, y, x.cross(y)), (batida[&"position"] as Vector3) + y * 0.01)
			break
		lugar = ate
		if i > 1:
			_curva.set_instance_transform(quantos, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + i * 0.12)), lugar))
			quantos += 1
	_curva.visible_instance_count = quantos


## Combate chama isto no instante em que o braço estica.
func soltar() -> void:
	if na_mao() == null:
		return
	var pilha: PilhaItem = _jogador.inventario.na_mao()
	Arremessado.jogar(_jogador, pilha.copiar(1), _partida(), _impulso())
	_jogador.inventario.soltar_da_mao()
	# Já pega outro igual; se acabou, volta para uma arma de verdade.
	_jogador.pegar_outra(pilha.item)
