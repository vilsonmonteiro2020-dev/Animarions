@tool
class_name Escada
extends StaticBody3D
## Escada que sobe na direção -Z. A origem fica no centro do pé da escada.
##
## Os degraus são só visuais: a colisão é uma rampa, para subir sem travar.

@export var largura: float = 1.6:
	set(valor):
		largura = maxf(valor, 0.1)
		_reconstruir()
@export var altura: float = 2.0:
	set(valor):
		altura = maxf(valor, 0.1)
		_reconstruir()
@export var comprimento: float = 3.4:
	set(valor):
		comprimento = maxf(valor, 0.1)
		_reconstruir()
@export_range(1, 40) var degraus: int = 11:
	set(valor):
		degraus = valor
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


func _reconstruir() -> void:
	if _malha == null:
		return
	_malha.mesh = _criar_malha()
	_malha.material_override = material
	var meia: float = largura * 0.5
	var rampa: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	rampa.points = PackedVector3Array([
		Vector3(-meia, 0, 0), Vector3(meia, 0, 0),
		Vector3(-meia, 0, -comprimento), Vector3(meia, 0, -comprimento),
		Vector3(-meia, altura, -comprimento), Vector3(meia, altura, -comprimento)])
	_colisao.shape = rampa


func _criar_malha() -> ArrayMesh:
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var espelho: float = altura / degraus
	var piso: float = comprimento / degraus
	for i: int in degraus:
		var topo: float = espelho * (i + 1)
		var z: float = -piso * i
		PecaMalha.face(construtor, Vector3(0, topo - espelho * 0.5, z), Vector3.RIGHT, Vector3.UP, largura, espelho)
		PecaMalha.face(construtor, Vector3(0, topo, z - piso * 0.5), Vector3.RIGHT, Vector3.FORWARD, largura, piso)
		PecaMalha.face(construtor, Vector3(largura * 0.5, topo * 0.5, z - piso * 0.5), Vector3.FORWARD, Vector3.UP, piso, topo)
		PecaMalha.face(construtor, Vector3(-largura * 0.5, topo * 0.5, z - piso * 0.5), Vector3.BACK, Vector3.UP, piso, topo)
	PecaMalha.face(construtor, Vector3(0, altura * 0.5, -comprimento), Vector3.LEFT, Vector3.UP, largura, altura)
	construtor.generate_tangents()
	return construtor.commit()
