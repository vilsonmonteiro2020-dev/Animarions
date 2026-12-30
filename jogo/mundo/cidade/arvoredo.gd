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

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	var mata: Mata = Mata.new()
	copa = mata.folha(COPA, Color(0.5, 0.5, 0.38), 0.12)
	folha_moita = mata.folha(FOLHA_MOITA, Color(0.62, 0.68, 0.46), 0.05)
	# Sob o sol forte da cidade, menos brilho nas folhas.
	copa.set_shader_parameter(&"brilho", 0.05)
	folha_moita.set_shader_parameter(&"brilho", 0.05)
	_sorte.seed = 40
	for tipo: int in TIPOS:
		var casca: SurfaceTool = SurfaceTool.new()
		casca.begin(Mesh.PRIMITIVE_TRIANGLES)
		var alto: float = _sorte.randf_range(4.2, 5.2)
		mata.tubo(casca, [Vector3.DOWN * 0.5, Vector3.UP * 0.4, Vector3.UP * alto], [0.4, 0.27, 0.2], 8)
		for galho: int in 6:
			var giro: float = galho * 2.4
			var ponta: Vector3 = Vector3(cos(giro) * 2.3, alto + _sorte.randf_range(1.8, 4.4), sin(giro) * 2.3)
			mata.tubo(casca, [Vector3.UP * (alto - 0.4 + galho * 0.06), ponta], [0.13, 0.04], 5)
		casca.generate_tangents()
		troncos.append(casca.commit())
		copas.append(_copa(alto + 3.6, 26, 3.0).commit())
	var tronco: SurfaceTool = SurfaceTool.new()
	tronco.begin(Mesh.PRIMITIVE_TRIANGLES)
	mata.tubo(tronco, [Vector3.DOWN * 0.5, Vector3.UP * 8.0], [0.3, 0.12], 4)
	tronco.set_material(CASCA)
	var folhas: SurfaceTool = _copa(8.3, 9, 5.0)
	folhas.set_material(copa)
	de_longe = tronco.commit()
	folhas.commit(de_longe)
	var cena: Node = MOITA.instantiate()
	moita = (cena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	cena.free()
	mata.free()


## Copa redonda de árvore de rua: ramos cruzados em volta de um miolo, com a luz virada para fora.
func _copa(meio: float, ramos: int, tamanho: float) -> SurfaceTool:
	var folhas: SurfaceTool = SurfaceTool.new()
	folhas.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ramo: int in ramos:
		# Pontos bem espalhados numa bola achatada.
		var alto: float = 1.0 - 2.0 * (ramo + 0.5) / ramos
		var volta: float = ramo * 2.39996
		var fora: Vector3 = Vector3(cos(volta) * sqrt(1.0 - alto * alto), alto, sin(volta) * sqrt(1.0 - alto * alto))
		var centro: Vector3 = Vector3(0.0, meio, 0.0) + fora * Vector3(2.9, 2.7, 2.9) * _sorte.randf_range(0.65, 1.0)
		for folha: int in 2:
			var base: Basis = Basis.from_euler(Vector3(_sorte.randf_range(-1.2, 1.2), _sorte.randf() * TAU, _sorte.randf() * TAU))
			for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var ponto: Vector3 = centro + base * Vector3((canto.x - 0.5) * tamanho, (canto.y - 0.5) * tamanho, 0.0)
				folhas.set_uv(canto)
				folhas.set_color(Color(0.5 + 0.5 * canto.y, 0.0, 0.0))
				folhas.set_normal((ponto - Vector3(0.0, meio - 2.0, 0.0)).normalized())
				folhas.add_vertex(ponto)
	return folhas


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
