class_name Cacos
extends MultiMeshInstance3D
## Cacos de uma janela que acabou de quebrar: voam girando, caem no chão e ficam lá até a janela sair de perto.

const QUANTOS: int = 46
const GRAVIDADE: float = 9.8
const VIDRO: Material = preload("res://mundo/cidade/materiais/caco.tres")

static var _forma: ArrayMesh

var _lugar: PackedVector3Array = []
var _anda: PackedVector3Array = []
var _eixo: PackedVector3Array = []
var _gira: PackedFloat32Array = []
var _angulo: PackedFloat32Array = []
var _tamanho: PackedVector3Array = []
var _parados: int = 0


## para é o lado (+1 ou -1 em Z) para onde a pancada os leva.
func soltar(largura: float, alto: float, para: float) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _triangulo()
	multimesh.instance_count = QUANTOS
	material_override = VIDRO
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 3.0
	for i: int in QUANTOS:
		_lugar.append(Vector3(randf_range(-0.46, 0.46) * minf(largura, 2.2), randf_range(0.05, 0.95) * alto, 0.0))
		var forca: float = randf_range(0.3, 2.6)
		_anda.append(Vector3(randf_range(-0.7, 0.7), randf_range(-0.4, 1.3), para * forca * (1.0 if randf() < 0.85 else -0.5)))
		_eixo.append(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized())
		_gira.append(randf_range(-14.0, 14.0))
		_angulo.append(randf() * TAU)
		_tamanho.append(Vector3(randf_range(0.015, 0.075), randf_range(0.02, 0.12), 1.0))
	_por()


## Altura do chão, medida da janela, no ponto em que o caco está.
func _chao(ponto: Vector3) -> float:
	var de: Vector3 = to_global(ponto)
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(de + Vector3.UP * 0.1, de + Vector3.DOWN * 5.0, 1)
	var batida: Dictionary = get_world_3d().direct_space_state.intersect_ray(raio)
	return -4.0 if batida.is_empty() else to_local(batida[&"position"] as Vector3).y


func _physics_process(delta: float) -> void:
	for i: int in QUANTOS:
		if _gira[i] == 0.0:
			continue
		_anda[i].y -= GRAVIDADE * delta
		_lugar[i] += _anda[i] * delta
		_angulo[i] += _gira[i] * delta
		# Só pergunta pelo chão quem já está descendo depressa.
		if _anda[i].y < -1.5:
			var piso: float = _chao(_lugar[i])
			if _lugar[i].y + _anda[i].y * delta <= piso + 0.01:
				_lugar[i].y = piso + 0.006
				_eixo[i] = Vector3.RIGHT
				_angulo[i] = PI * 0.5 + randf_range(-0.12, 0.12)
				_gira[i] = 0.0
				_parados += 1
	_por()
	if _parados >= QUANTOS:
		set_physics_process(false)


func _por() -> void:
	for i: int in QUANTOS:
		var giro: Basis = Basis(_eixo[i], _angulo[i])
		if _gira[i] == 0.0:
			giro = Basis(Vector3.UP, i * 2.4) * giro
		multimesh.set_instance_transform(i, Transform3D(giro * Basis.from_scale(_tamanho[i]), _lugar[i]))


## Um triângulo torto; esticado de jeitos diferentes, nunca parece o mesmo.
static func _triangulo() -> ArrayMesh:
	if _forma == null:
		var lapis: SurfaceTool = SurfaceTool.new()
		lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
		lapis.set_normal(Vector3.BACK)
		for ponto: Vector3 in [Vector3(-0.5, -0.35, 0.0), Vector3(0.15, 0.65, 0.0), Vector3(0.5, -0.3, 0.0)]:
			lapis.add_vertex(ponto)
		_forma = lapis.commit()
	return _forma
