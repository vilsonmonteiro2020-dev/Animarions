@tool
class_name Bloco
extends StaticBody3D
## Caixa sólida para montar cenários: parede, piso, teto, caixote.
##
## A textura é medida em metros, então não estica quando o tamanho muda.
## A origem fica no centro da base.

@export var tamanho: Vector3 = Vector3.ONE:
	set(valor):
		tamanho = valor.max(Vector3.ONE * 0.01)
		_reconstruir()
@export var material: Material:
	set(valor):
		material = valor
		_reconstruir()

var _malha: MeshInstance3D
var _colisao: CollisionShape3D


func _ready() -> void:
	_malha = MeshInstance3D.new()
	_colisao = CollisionShape3D.new()
	add_child(_malha, false, Node.INTERNAL_MODE_BACK)
	add_child(_colisao, false, Node.INTERNAL_MODE_BACK)
	_reconstruir()


func malha_visual() -> MeshInstance3D:
	return _malha


func _reconstruir() -> void:
	if not is_instance_valid(_malha):
		return
	_malha.mesh = _criar_malha()
	_malha.material_override = material
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	_colisao.shape = forma
	_colisao.position.y = tamanho.y * 0.5


func _criar_malha() -> ArrayMesh:
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var meio: Vector3 = tamanho * 0.5
	var centro: Vector3 = Vector3(0.0, meio.y, 0.0)
	PecaMalha.face(construtor, centro + Vector3(0, 0, meio.z), Vector3.RIGHT, Vector3.UP, tamanho.x, tamanho.y)
	PecaMalha.face(construtor, centro - Vector3(0, 0, meio.z), Vector3.LEFT, Vector3.UP, tamanho.x, tamanho.y)
	PecaMalha.face(construtor, centro + Vector3(meio.x, 0, 0), Vector3.FORWARD, Vector3.UP, tamanho.z, tamanho.y)
	PecaMalha.face(construtor, centro - Vector3(meio.x, 0, 0), Vector3.BACK, Vector3.UP, tamanho.z, tamanho.y)
	PecaMalha.face(construtor, centro + Vector3(0, meio.y, 0), Vector3.RIGHT, Vector3.FORWARD, tamanho.x, tamanho.z)
	PecaMalha.face(construtor, centro - Vector3(0, meio.y, 0), Vector3.RIGHT, Vector3.BACK, tamanho.x, tamanho.z)
	construtor.generate_tangents()
	return construtor.commit()
