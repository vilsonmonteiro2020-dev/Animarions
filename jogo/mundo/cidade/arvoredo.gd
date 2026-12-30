class_name Arvoredo
extends RefCounted
## Árvores e moitas da cidade: poucas malhas, desenhadas em grupo por quarteirão.

const TIPOS: int = 3
const MOITA: PackedScene = preload("res://mundo/floresta/modelos/arbusto.glb")
const CASCA: Material = preload("res://mundo/cidade/materiais/casca.tres")
const COPA: Texture2D = preload("res://mundo/floresta/fotos/copa.png")
const FOLHA_MOITA: Texture2D = preload("res://mundo/floresta/fotos/arbusto.png")

var troncos: Array[Mesh] = []
var copas: Array[Mesh] = []
## Versão de longe: um tronco fino e meia dúzia de folhas grandes.
var de_longe: ArrayMesh
var moita: Mesh
var copa: ShaderMaterial
var folha_moita: ShaderMaterial


func _init() -> void:
	var mata: Mata = Mata.new()
	copa = mata.folha(COPA, Color(0.5, 0.5, 0.38), 0.12)
	folha_moita = mata.folha(FOLHA_MOITA, Color(0.62, 0.68, 0.46), 0.05)
	# Sob o sol forte da cidade, menos brilho nas folhas.
	copa.set_shader_parameter(&"brilho", 0.05)
	folha_moita.set_shader_parameter(&"brilho", 0.05)
	for tipo: int in TIPOS:
		var modelo: Dictionary[StringName, Mesh] = mata.criar_arvore()
		troncos.append(modelo[&"tronco"])
		copas.append(modelo[&"copa"])
	var tronco: SurfaceTool = SurfaceTool.new()
	tronco.begin(Mesh.PRIMITIVE_TRIANGLES)
	mata.tubo(tronco, [Vector3.DOWN * 0.5, Vector3.UP * 13.0], [0.34, 0.08], 4)
	tronco.set_material(CASCA)
	var folhas: SurfaceTool = SurfaceTool.new()
	folhas.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vez: int in 5:
		var giro: float = vez * 2.4
		mata.cacho(folhas, Vector3(cos(giro) * 1.6, 6.2 + vez * 1.9, sin(giro) * 1.6), 6.4 - vez * 0.55)
	folhas.set_material(copa)
	de_longe = tronco.commit()
	folhas.commit(de_longe)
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
		conjunto.set_instance_transform(indice, Transform3D(base, Vector3(lugar.x, 0.0, lugar.z)))
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = conjunto
	no.material_override = material
	return no
