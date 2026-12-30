class_name VaoDaPorta
extends Node
## De dentro do hospital só se vê a fatia da rua que cabe no portão: o resto nem é mandado para a tela.
##
## Prédios continuam desenhados, porque a sombra deles cai na parte que aparece.

const INTERVALO: float = 0.1
## Sobra para os lados: sombras e o passo do jogador entre uma conta e outra (m).
const FOLGA: float = 6.0
const PREDIO: float = 14.0
const SOMBRA_ATE: float = 80.0

var hospital: Hospital
var cidade: Node3D

var _espera: float = 0.0
## Instâncias apagadas agora.
var _fora: Dictionary[int, bool] = {}


func _process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0:
		_espera = INTERVALO
		conferir(get_viewport().get_camera_3d())


func conferir(camera: Camera3D) -> void:
	if camera == null or not hospital.dentro(camera.global_position):
		_devolver()
		return
	if not hospital.visibilidade.rua_a_vista:
		return
	var de: Vector2 = _plano(camera.global_position)
	var portao: Node3D = hospital.portao
	var a: Vector2 = _plano(portao.to_global(Vector3(-1.8, 0.0, 0.0)))
	var b: Vector2 = _plano(portao.to_global(Vector3(1.8, 0.0, 0.0)))
	var frente: Vector2 = _plano(portao.global_basis.z).normalized()
	# Debaixo do vão se vê tudo.
	if (a - de).dot(frente) < 1.2:
		_devolver()
		return
	# Perpendiculares às duas beiras do vão, apontando para fora da fatia.
	var fora_a: Vector2 = (a - de).normalized().orthogonal()
	var fora_b: Vector2 = (b - de).normalized().orthogonal()
	if fora_a.dot(b - de) > 0.0:
		fora_a = -fora_a
	if fora_b.dot(a - de) > 0.0:
		fora_b = -fora_b
	for no: Node in cidade.find_children("*", "GeometryInstance3D", true, false):
		var peca: GeometryInstance3D = no
		if not peca.is_visible_in_tree():
			continue
		var caixa: AABB = peca.global_transform * peca.get_aabb()
		var meio: Vector2 = _plano(caixa.get_center()) - de
		if caixa.size.y > PREDIO and meio.length() < SOMBRA_ATE:
			continue
		var metade: Vector2 = _plano(caixa.size) * 0.5
		var some: bool = (_longe(meio, metade, fora_a) or _longe(meio, metade, fora_b))
		var id: int = peca.get_instance_id()
		if some != _fora.has(id):
			RenderingServer.instance_set_visible(peca.get_instance(), not some)
			if some:
				_fora[id] = true
			else:
				_fora.erase(id)


## A caixa inteira está para lá desta beira?
func _longe(meio: Vector2, metade: Vector2, fora: Vector2) -> bool:
	return meio.dot(fora) - absf(fora.x) * metade.x - absf(fora.y) * metade.y > FOLGA


func _plano(ponto: Vector3) -> Vector2:
	return Vector2(ponto.x, ponto.z)


func _devolver() -> void:
	for id: int in _fora:
		var peca: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if peca != null:
			RenderingServer.instance_set_visible(peca.get_instance(), peca.is_visible_in_tree())
	_fora.clear()
