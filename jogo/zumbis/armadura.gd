class_name Armadura
extends RefCounted
## Capacete e colete presos aos ossos do zumbi blindado.

const PASTA: String = "res://zumbis/modelos/"
## Onde fica o centro da base de cada peça, em metros a partir do osso.
const CAPACETE: Vector3 = Vector3(0.0, -0.077, -0.012)
const COLETE: Vector3 = Vector3(0.0, -0.30, -0.078)
## A casca acompanha o crânio: mais estreita que comprida.
const TAMANHO_CAPACETE: Vector3 = Vector3(0.82, 0.95, 0.97)
## Preto de tropa, verde-oliva e areia.
const TONS: Array[Color] = [Color(0.20, 0.21, 0.22), Color(0.30, 0.32, 0.20), Color(0.46, 0.39, 0.28)]

static var _feitas: int = 0

var _pecas: Array[Node3D] = []


func _init(ossos: EsqueletoHumano) -> void:
	_feitas += 1
	_prender(ossos, "capacete", "cabeca", CAPACETE, TAMANHO_CAPACETE)
	_prender(ossos, "colete_tatico", "peito", COLETE, Vector3.ONE)


func mostrar(ligado: bool) -> void:
	for peca: Node3D in _pecas:
		peca.visible = ligado


func _prender(ossos: EsqueletoHumano, nome: String, osso: String, lugar: Vector3, escala: Vector3) -> void:
	var preso: BoneAttachment3D = BoneAttachment3D.new()
	ossos.esqueleto.add_child(preso)
	preso.bone_name = osso
	var modelo: Node3D = (load(PASTA + nome + ".glb") as PackedScene).instantiate()
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no
		var tinta: ShaderMaterial = (load(PASTA + nome + ".tres") as ShaderMaterial).duplicate() as ShaderMaterial
		tinta.set_shader_parameter(&"tom", TONS[_feitas % TONS.size()])
		tinta.set_shader_parameter(&"semente", Vector2(0.37, 0.61) * _feitas)
		malha.material_override = tinta
		malha.visibility_range_end = CorpoZumbi.SOME
		malha.lod_bias = 2.0
	preso.add_child(modelo)
	var repouso: Transform3D = ossos.esqueleto.get_bone_global_rest(ossos.osso(osso))
	modelo.transform = repouso.affine_inverse() * Transform3D(
		Basis.from_scale(escala), repouso.origin + lugar)
	_pecas.append(preso)
