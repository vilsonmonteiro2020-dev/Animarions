class_name Arvoredo
extends RefCounted
## Árvores, moitas, pedras e lavouras do mapa: poucas malhas, desenhadas em grupos de 16 m.

## Três folhosas e dois pinheiros. O mapa guarda tamanho + TIPO × tipo.
const TIPOS: int = 5
const PINHEIRO: int = 3
const TIPO: float = 10.0
const GRUPO: float = 16.0
const MOITA: PackedScene = preload("res://mundo/floresta/modelos/arbusto.glb")
const CASCA: Material = preload("res://mundo/cidade/materiais/casca.tres")
const CASCA_PINHO: Material = preload("res://mundo/cidade/materiais/casca_pinho.tres")
const RAMO_PINHO: Texture2D = preload("res://mundo/floresta/fotos/ramo_pinho.png")
const COPA: Texture2D = preload("res://mundo/floresta/fotos/ramo.png")
const MODELO_PEDRA: PackedScene = preload("res://mundo/floresta/modelos/pedra.glb")
const PEDRA: Material = preload("res://mundo/cidade/vale/pedra_da_mata.tres")
## Raio de uma pedra de tamanho 1.
const RAIO_PEDRA: float = 0.62
## Largura e altura de uma touceira: o cartão da foto.
const TOUCEIRA: Dictionary[String, Vector2] = {"milho": Vector2(2.1, 2.4), "trigo": Vector2(2.1, 0.98)}
const FOLHA_MOITA: Texture2D = preload("res://mundo/floresta/fotos/arbusto.png")

var troncos: Array[Mesh] = []
var copas: Array[Mesh] = []
## Para a meia distância: a mesma forma com um quarto dos triângulos.
var copas_simples: Array[Mesh] = []
var moita: Mesh
var pedra: Mesh
var lavouras: Dictionary[String, Mesh] = {}
## Um material por tipo.
var folhagens: Array[ShaderMaterial] = []
var cascas: Array[Material] = []
var folha_moita: ShaderMaterial


func _init() -> void:
	var mata: Mata = Mata.new()
	folha_moita = mata.folha(FOLHA_MOITA, Color(0.62, 0.68, 0.46), 0.05)
	var folhosa: ShaderMaterial = _copa(mata.folha(COPA, Color(1.0, 0.98, 0.9), 0.05))
	var pinheiro: ShaderMaterial = _copa(mata.folha(RAMO_PINHO, Color(1.25, 1.38, 1.2), 0.03))
	folha_moita.set_shader_parameter(&"brilho", 0.05)
	for tipo: int in TIPOS:
		var arvore: ArvoreFolhosa = ArvoreFolhosa.new(40 + tipo * 7) if tipo < PINHEIRO else ArvoreConifera.new(40 + tipo * 7)
		folhagens.append(folhosa if tipo < PINHEIRO else pinheiro)
		cascas.append(CASCA if tipo < PINHEIRO else CASCA_PINHO)
		troncos.append(arvore.tronco())
		copas.append(arvore.copa())
		copas_simples.append(arvore.copa(true))
	moita = _malha_de(MOITA)
	pedra = _malha_de(MODELO_PEDRA)
	for tipo: String in TOUCEIRA:
		lavouras[tipo] = _touceira(tipo)
	mata.free()


## Sob o sol forte, menos brilho nas folhas.
func _copa(tinta: ShaderMaterial) -> ShaderMaterial:
	tinta.set_shader_parameter(&"brilho", 0.08)
	tinta.set_shader_parameter(&"vivo", 0.72)
	tinta.set_shader_parameter(&"vira", false)
	tinta.set_shader_parameter(&"relevo", ArvoreFolhosa.RELEVO)
	tinta.set_shader_parameter(&"volume", 1.3)
	return tinta


func _malha_de(modelo: PackedScene) -> Mesh:
	var cena: Node = modelo.instantiate()
	var malha: Mesh = (cena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	cena.free()
	return malha


## Dois cartões em cruz, um deles torto, para as fileiras não parecerem muros.
func _touceira(tipo: String) -> Mesh:
	var medida: Vector2 = TOUCEIRA[tipo]
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for giro: float in [0.12, 1.2]:
		var lado: Vector3 = Vector3(cos(giro), 0.0, sin(giro)) * medida.x * 0.5
		var cantos: Array[Vector3] = [-lado, lado, lado + Vector3.UP * medida.y, -lado + Vector3.UP * medida.y]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for qual: int in [0, 1, 2, 0, 2, 3]:
			# r balança, g é quanto de céu chega: no pé da roça, pouco.
			lapis.set_color(Color(1.0 - uvs[qual].y, lerpf(1.0, 0.42, uvs[qual].y), 0.4 + giro * 0.3))
			lapis.set_uv(uvs[qual])
			lapis.set_normal(Vector3.UP)
			lapis.add_vertex(cantos[qual] + Vector3.DOWN * 0.05)
	var malha: ArrayMesh = lapis.commit()
	malha.surface_set_material(0, load("res://mundo/cidade/vale/%s.tres" % tipo) as Material)
	return malha


## O tipo de uma árvore do mapa. ferramentas/moldar_vale.py dá o mesmo a todas de cada grupo.
static func tipo_de(arvore: Vector3) -> int:
	return int(arvore.y / TIPO)


## Um tipo por grupo, tirado da primeira árvore dele.
static func tipos_dos_grupos(arvores: PackedVector3Array, canto: Vector3) -> Dictionary[Vector2i, int]:
	var tipos: Dictionary[Vector2i, int] = {}
	for arvore: Vector3 in arvores:
		var grupo: Vector2i = Vector2i(floori((canto.x + arvore.x) / GRUPO), floori((canto.z + arvore.z) / GRUPO))
		if not tipos.has(grupo):
			tipos[grupo] = tipo_de(arvore)
	return tipos


## Divide plantas (x, tamanho e z, a partir do canto) em grupos, já com a altura do chão e contadas do meio de cada um.
static func agrupar(lugares: PackedVector3Array, canto: Vector3) -> Dictionary[Vector2i, Array]:
	var grupos: Dictionary[Vector2i, Array] = {}
	for lugar: Vector3 in lugares:
		var no_mundo: Vector3 = canto + Vector3(lugar.x, 0.0, lugar.z)
		var grupo: Vector2i = Vector2i(floori(no_mundo.x / GRUPO), floori(no_mundo.z / GRUPO))
		var base: Basis = Basis(Vector3.UP, fposmod(no_mundo.x * 7.3 + no_mundo.z * 3.1, TAU)).scaled(Vector3.ONE * fmod(lugar.y, TIPO))
		no_mundo.y = PlantaCidade.altura(no_mundo)
		(grupos.get_or_add(grupo, []) as Array).append(Transform3D(base, no_mundo - _meio(grupo)))
	return grupos


static func _meio(grupo: Vector2i) -> Vector3:
	return Vector3((grupo.x + 0.5) * GRUPO, 0.0, (grupo.y + 0.5) * GRUPO)


static func plantar(malha: Mesh, material: Material, grupo: Vector2i, lugares: Array, canto: Vector3) -> MultiMeshInstance3D:
	var conjunto: MultiMesh = MultiMesh.new()
	conjunto.transform_format = MultiMesh.TRANSFORM_3D
	conjunto.mesh = malha
	conjunto.instance_count = lugares.size()
	var alto: float = 0.0
	for vez: int in lugares.size():
		conjunto.set_instance_transform(vez, lugares[vez])
		alto += (lugares[vez] as Transform3D).origin.y / lugares.size()
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = conjunto
	no.material_override = material
	no.position = _meio(grupo) - canto
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A distância de sumir conta do meio da caixa: a mesma para tronco e copa.
	no.custom_aabb = AABB(Vector3(-13.0, alto - 9.0, -13.0), Vector3(26.0, 32.0, 26.0))
	return no
