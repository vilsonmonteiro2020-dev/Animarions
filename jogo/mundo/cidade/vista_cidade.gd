class_name VistaCidade
extends Node3D
## O mundo inteiro visto de longe: relevo grosso, casas simples, árvores e roças em cartões, e as serras em volta.
##
## Fica sempre montada. Cada planta some sozinha onde a de verdade já está de pé, então nada precisa ser trocado aqui.

const PASTA: String = "res://mundo/cidade/vistas/"
const TINTAS: Dictionary[StringName, ShaderMaterial] = {
	&"arvores": preload("res://mundo/cidade/vale/arvore_longe.tres"), &"milho": preload("res://mundo/cidade/vale/milho_longe.tres"),
	&"trigo": preload("res://mundo/cidade/vale/trigo_longe.tres"),
}
const CAPIM: ShaderMaterial = preload("res://mundo/cidade/vale/capim.tres")
const SAMAMBAIA: ShaderMaterial = preload("res://mundo/cidade/vale/samambaia.tres")
## Touceiras em volta da câmera, por qualidade.
const TOUCEIRAS: Array[int] = [900, 2000, 3400]
const PE: float = 34.0

var _capim: Array[MultiMeshInstance3D] = []
## Cada prédio visto de longe, com poucas faces.
var _simples: Array[MeshInstance3D] = []


func _init() -> void:
	name = "Vista"
	for arquivo: String in ResourceLoader.list_directory(PASTA):
		if not arquivo.ends_with(".res"):
			continue
		var dados: DadosVista = load(PASTA + arquivo)
		var chao: MeshInstance3D = MeshInstance3D.new()
		chao.mesh = dados.malha
		chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chao)
		for tipo: StringName in TINTAS:
			_plantar(dados.get(tipo), TINTAS[tipo])
	for casa: Vector2i in PlantaCidade.casas():
		for predio: Array in PlantaCidade.montar(casa).predios:
			var simples: MeshInstance3D = MeshInstance3D.new()
			simples.mesh = BlocoCidade.dados_de(predio[0]).longe
			simples.transform = PlantaCidade.no_mundo(predio[1], casa)
			simples.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			simples.visibility_range_begin = BlocoCidade.TROCA[2]
			_simples.append(simples)
			add_child(simples)
	_capim = [_touceiras(CAPIM, _cruz(Vector2(0.62, 0.5))), _touceiras(SAMAMBAIA, _roseta())]


func _ready() -> void:
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, 2)
	TINTAS[&"arvores"].set_shader_parameter(&"perto", BlocoCidade.TROCA_ARVORE[qualidade])
	for casa: MeshInstance3D in _simples:
		casa.visibility_range_begin = BlocoCidade.TROCA[qualidade]
	# O prédio de perto some na mesma distância em que o de longe aparece.
	get_tree().set_group(&"predio_perto", &"visibility_range_end", BlocoCidade.TROCA[qualidade])
	_capim[0].multimesh.visible_instance_count = TOUCEIRAS[qualidade]
	# A samambaia é maior e tem mais folhas: poucas já enchem a mata.
	_capim[1].multimesh.visible_instance_count = TOUCEIRAS[qualidade] / 7


func _plantar(lista: PackedFloat32Array, tinta: ShaderMaterial) -> void:
	if lista.is_empty():
		return
	var cartao: QuadMesh = QuadMesh.new()
	cartao.size = Vector2.ONE
	var grupo: MultiMesh = MultiMesh.new()
	grupo.transform_format = MultiMesh.TRANSFORM_3D
	grupo.mesh = cartao
	grupo.instance_count = lista.size() / 4
	# Por linha da matriz: tamanho na diagonal e lugar na última coluna.
	var numeros: PackedFloat32Array = []
	numeros.resize(lista.size() * 3)
	var limites: AABB = AABB(Vector3(lista[0], lista[1], lista[2]), Vector3.ZERO)
	for vez: int in lista.size() / 4:
		var de: int = vez * 4
		var para: int = vez * 12
		var tamanho: float = fmod(lista[de + 3], Arvoredo.TIPO)
		# O tipo da árvore vai na largura: vale/ao_longe.gdshader o separa.
		numeros[para] = tamanho * (1.0 + int(lista[de + 3] / Arvoredo.TIPO))
		numeros[para + 5] = tamanho
		numeros[para + 10] = tamanho
		for eixo: int in 3:
			numeros[para + 3 + eixo * 4] = lista[de + eixo]
		limites = limites.expand(Vector3(lista[de], lista[de + 1], lista[de + 2]))
	grupo.buffer = numeros
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = grupo
	no.material_override = tinta
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.custom_aabb = limites.grow(18.0)
	add_child(no)


## Dois cartões em cruz.
func _cruz(medida: Vector2) -> Mesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for giro: float in [0.0, PI * 0.5]:
		var lado: Vector3 = Vector3(cos(giro), 0.0, sin(giro)) * medida.x
		_tira(lapis, [Vector3.ZERO, Vector3.UP * medida.y], lado)
	return lapis.commit()


## Folhas que saem do mesmo pé, sobem e se curvam para fora.
func _roseta() -> Mesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for folha: int in 8:
		var giro: float = folha * TAU / 8.0 + 0.25 * (folha % 3)
		var fora: Vector3 = Vector3(cos(giro), 0.0, sin(giro)) * (1.0 + 0.18 * (folha % 2))
		var alto: float = 1.0 + 0.2 * (folha % 3)
		_tira(lapis, [Vector3.ZERO, fora * 0.26 + Vector3.UP * 0.3 * alto, fora * 0.58 + Vector3.UP * 0.42 * alto, fora * 0.9 + Vector3.UP * 0.27 * alto],
			fora.cross(Vector3.UP).normalized() * 0.2)
	return lapis.commit()


## Uma foto de planta ao longo de uma linha, do pé à ponta.
func _tira(lapis: SurfaceTool, linha: Array[Vector3], lado: Vector3) -> void:
	for vez: int in linha.size() - 1:
		var baixo: float = 1.0 - float(vez) / (linha.size() - 1)
		var cima: float = 1.0 - float(vez + 1) / (linha.size() - 1)
		var cantos: Array[Vector3] = [linha[vez] - lado, linha[vez] + lado, linha[vez + 1] + lado, linha[vez + 1] - lado]
		var uvs: Array[Vector2] = [Vector2(0.0, baixo), Vector2(1.0, baixo), Vector2(1.0, cima), Vector2(0.0, cima)]
		for qual: int in [0, 1, 2, 0, 2, 3]:
			lapis.set_uv(uvs[qual])
			lapis.set_normal(Vector3.UP)
			lapis.add_vertex(cantos[qual])


## Espalhadas num quadrado que o material repete em volta da câmera.
func _touceiras(tinta: ShaderMaterial, malha: Mesh) -> MultiMeshInstance3D:
	tinta.set_shader_parameter(&"lado", PE)
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = 5
	var grupo: MultiMesh = MultiMesh.new()
	grupo.transform_format = MultiMesh.TRANSFORM_3D
	grupo.mesh = malha
	grupo.instance_count = TOUCEIRAS[-1]
	for vez: int in grupo.instance_count:
		grupo.set_instance_transform(vez, Transform3D(Basis(Vector3.UP, sorte.randf() * TAU), Vector3(sorte.randf() * PE, 0.0, sorte.randf() * PE)))
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = grupo
	no.material_override = tinta
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.custom_aabb = AABB(Vector3(PlantaCidade.AREA.position.x, -20.0, PlantaCidade.AREA.position.y), Vector3(PlantaCidade.AREA.size.x, 140.0, PlantaCidade.AREA.size.y))
	add_child(no)
	return no
