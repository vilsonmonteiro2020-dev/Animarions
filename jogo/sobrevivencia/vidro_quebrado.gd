class_name VidroQuebrado
extends Area3D
## Cacos no chão. Quem pisa em pé se corta; agachado dá para passar com cuidado.

const DISTANCIA_PARA_CORTAR: float = 0.7
const DANO: float = 6.0

@export var tamanho: Vector2 = Vector2(2.0, 2.0)
@export var cacos: int = 45

var _jogador: Jogador
var _andado: float = 0.0
var _cortou: bool = false


func _ready() -> void:
	add_to_group(&"vidro")
	collision_layer = 0
	collision_mask = 2
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(tamanho.x, 0.4, tamanho.y)
	colisao.shape = forma
	add_child(colisao)
	add_child(_criar_cacos())
	body_entered.connect(_ao_entrar)
	body_exited.connect(_ao_sair)


func cobre(ponto: Vector3) -> bool:
	var local: Vector3 = to_local(ponto)
	return absf(local.x) < tamanho.x * 0.5 and absf(local.z) < tamanho.y * 0.5 and absf(local.y) < 0.5


func _physics_process(delta: float) -> void:
	if _jogador == null or _cortou or _jogador.agachado:
		return
	_andado += _jogador.velocidade_no_chao() * delta
	if _andado >= DISTANCIA_PARA_CORTAR:
		_cortou = true
		Sons.tocar_em(&"vidro", global_position)
		Barulho.fazer(global_position, 12.0, _jogador)
		Entrada.vibrar(60, 0.6)
		_jogador.sobrevivencia.ferir(DANO, &"MORTE_SANGUE")
		_jogador.sobrevivencia.sangrar()


func _ao_entrar(corpo: Node3D) -> void:
	if corpo is Jogador:
		_jogador = corpo
		_andado = 0.0
		_cortou = false


func _ao_sair(corpo: Node3D) -> void:
	if corpo == _jogador:
		_jogador = null


func _criar_cacos() -> MultiMeshInstance3D:
	var caco: PrismMesh = PrismMesh.new()
	caco.size = Vector3(0.09, 0.07, 0.008)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.85, 0.84)
	material.metallic = 0.4
	material.roughness = 0.12
	caco.material = material
	var varios: MultiMesh = MultiMesh.new()
	varios.transform_format = MultiMesh.TRANSFORM_3D
	varios.mesh = caco
	varios.instance_count = cacos
	var sorteio: RandomNumberGenerator = RandomNumberGenerator.new()
	sorteio.seed = hash(global_position)
	for indice: int in cacos:
		var giro: Basis = Basis.from_euler(Vector3(
			PI * 0.5 + sorteio.randf_range(-0.25, 0.25), 0.0, sorteio.randf_range(0.0, TAU)))
		varios.set_instance_transform(indice, Transform3D(
			giro.scaled(Vector3.ONE * sorteio.randf_range(0.5, 1.6)),
			Vector3(sorteio.randf_range(-0.5, 0.5) * tamanho.x, 0.012,
				sorteio.randf_range(-0.5, 0.5) * tamanho.y)))
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = varios
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return no
