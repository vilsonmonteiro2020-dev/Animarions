@tool
class_name Bloco
extends StaticBody3D
## Peça sólida para montar cenários: parede, móvel, cano, carroceria.
##
## A textura é medida em metros, então não estica quando o tamanho muda.
## A origem fica no centro da base.

enum Forma { CAIXA, CILINDRO_X, CILINDRO_Y, CILINDRO_Z, PERFIL }

@export var tamanho: Vector3 = Vector3.ONE:
	set(valor):
		tamanho = valor.max(Vector3.ONE * 0.01)
		_reconstruir()
@export var material: Material:
	set(valor):
		material = valor
		_reconstruir()
@export var forma: Forma = Forma.CAIXA:
	set(valor):
		forma = valor
		_reconstruir()
## Quanto as quinas da caixa são quebradas, em metros.
@export var chanfro: float = 0.0:
	set(valor):
		chanfro = valor
		_reconstruir()
## Só para PERFIL: contorno visto de lado, em pontos (z, y).
@export var contorno: PackedVector2Array = []:
	set(valor):
		contorno = valor
		_reconstruir()
## Só para PERFIL: quanto cada lado estreita até o topo, em metros.
@export var afina: float = 0.0
## Soma à posição da textura. Faz paredes vizinhas continuarem o mesmo desenho.
@export var desloca_textura: Vector3 = Vector3.ZERO
## Detalhe sem colisão, como friso e cano fino.
@export var solido: bool = true
## Parede, piso e teto: continuam visíveis mesmo com o cômodo escondido.
@export var estrutural: bool = false

var _malha: MeshInstance3D
var _colisao: CollisionShape3D


func _ready() -> void:
	_malha = MeshInstance3D.new()
	add_child(_malha, false, Node.INTERNAL_MODE_BACK)
	if solido:
		_colisao = CollisionShape3D.new()
		add_child(_colisao, false, Node.INTERNAL_MODE_BACK)
	_reconstruir()


func malha_visual() -> MeshInstance3D:
	return _malha


func _reconstruir() -> void:
	if not is_instance_valid(_malha):
		return
	_malha.mesh = _criar_malha()
	_malha.material_override = material
	if _colisao == null:
		return
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = tamanho
	_colisao.shape = caixa
	_colisao.position.y = tamanho.y * 0.5


func _criar_malha() -> ArrayMesh:
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centro: Vector3 = Vector3(0.0, tamanho.y * 0.5, 0.0)
	match forma:
		Forma.CAIXA:
			PecaMalha.caixa(construtor, centro, tamanho, chanfro, desloca_textura)
		Forma.PERFIL:
			if contorno.size() < 3:
				return null
			PecaMalha.perfil(construtor, contorno, tamanho.x, afina, desloca_textura)
		_:
			var eixo: int = forma - Forma.CILINDRO_X
			var raio: float = tamanho[(eixo + 1) % 3] * 0.5
			PecaMalha.cilindro(construtor, centro, raio, tamanho[eixo], eixo,
				16 if raio > 0.12 else 8, desloca_textura)
	construtor.generate_tangents()
	return construtor.commit()
