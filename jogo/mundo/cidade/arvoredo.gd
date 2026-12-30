class_name Arvoredo
extends RefCounted
## Árvores e moitas da cidade: poucas malhas, desenhadas em grupo por quarteirão.

const TIPOS: int = 3
const MOITA: PackedScene = preload("res://mundo/floresta/modelos/arbusto.glb")
const CASCA: Material = preload("res://mundo/cidade/materiais/casca.tres")
const COPA: Texture2D = preload("res://mundo/floresta/fotos/ramo.png")
const FOLHA_MOITA: Texture2D = preload("res://mundo/floresta/fotos/arbusto.png")

var troncos: Array[Mesh] = []
var copas: Array[Mesh] = []
## Para a meia distância: a mesma forma com um quarto dos triângulos.
var copas_simples: Array[Mesh] = []
## Versão de longe: a mesma copa com poucos ramos, maiores.
var de_longe: ArrayMesh
var moita: Mesh
var copa: ShaderMaterial
var folha_moita: ShaderMaterial


func _init() -> void:
	var mata: Mata = Mata.new()
	copa = mata.folha(COPA, Color(1.0, 0.98, 0.9), 0.05)
	folha_moita = mata.folha(FOLHA_MOITA, Color(0.62, 0.68, 0.46), 0.05)
	# Sob o sol forte da cidade, menos brilho nas folhas.
	copa.set_shader_parameter(&"brilho", 0.08)
	copa.set_shader_parameter(&"vivo", 0.72)
	copa.set_shader_parameter(&"vira", false)
	copa.set_shader_parameter(&"relevo", ArvoreFolhosa.RELEVO)
	copa.set_shader_parameter(&"volume", 1.3)
	folha_moita.set_shader_parameter(&"brilho", 0.05)
	for tipo: int in TIPOS:
		var arvore: ArvoreFolhosa = ArvoreFolhosa.new(40 + tipo * 7)
		troncos.append(arvore.tronco())
		copas.append(arvore.copa())
		copas_simples.append(arvore.copa(true))
	de_longe = ArvoreFolhosa.new(47).de_longe(CASCA, copa)
	var cena: Node = MOITA.instantiate()
	moita = (cena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	cena.free()
	mata.free()


## lugares: x, tamanho e z de cada planta.
static func grupo(malha: Mesh, material: Material, lugares: PackedVector3Array, de: int, passo: int) -> MultiMeshInstance3D:
	var quantos: int = ceili(maxf(lugares.size() - de, 0.0) / passo)
	var conjunto: MultiMesh = MultiMesh.new()
	conjunto.transform_format = MultiMesh.TRANSFORM_3D
	conjunto.mesh = malha
	conjunto.instance_count = quantos
	for indice: int in quantos:
		var lugar: Vector3 = lugares[de + indice * passo]
		var base: Basis = Basis(Vector3.UP, fposmod(lugar.x * 7.3 + lugar.z * 3.1, TAU)).scaled(Vector3.ONE * lugar.y)
		conjunto.set_instance_transform(indice, Transform3D(base, Vector3(lugar.x, PlantaCidade.DEGRAU, lugar.z)))
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = conjunto
	no.material_override = material
	return no
