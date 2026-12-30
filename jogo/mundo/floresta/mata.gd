class_name Mata
extends Node3D
## Planta árvores, samambaias, arbustos, pedras e bruma, em quadras que somem ao longe.

const QUADRA: float = 16.0
const LEITO: float = 4.6
const FORMA_FOLHA: Shader = preload("res://mundo/floresta/folhagem.gdshader")
const FORMA_BRUMA: Shader = preload("res://mundo/floresta/bruma.gdshader")

@export var terreno: Terreno
@export var casca: Material
@export var pedra: Material
@export var modelo_samambaia: PackedScene
@export var modelo_arbusto: PackedScene
@export var modelo_pedra: PackedScene
@export var foto_copa: Texture2D
@export var foto_samambaia: Texture2D
@export var foto_arbusto: Texture2D
@export var manchas: Texture2D
## Lugares que ficam sem árvore: x, z e raio.
@export var clareiras: Array[Vector3] = []

var arvores: int = 0

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
var _eixo: PackedVector2Array = []
var _bruma: Node3D


func montar() -> void:
	_sorte.seed = 21
	_eixo = Estrada.eixo()
	var copa: ShaderMaterial = folha(foto_copa, Color(0.75, 0.7, 0.72), 0.08)
	copa.set_shader_parameter(&"vira", false)
	copa.set_shader_parameter(&"relevo", ArvoreFolhosa.RELEVO)
	copa.set_shader_parameter(&"volume", 1.3)
	copa.set_shader_parameter(&"vivo", 0.72)
	var limite: float = Terreno.LADO * 0.5 - 6.0
	var troncos: Array[Transform3D] = _semear(400, 3.4, LEITO, limite, Vector2(1.15, 1.75))
	arvores = troncos.size()
	for forma: int in 3:
		var parte: Array[Transform3D] = []
		for indice: int in troncos.size():
			if indice % 3 == forma:
				parte.append(troncos[indice])
		var modelo: ArvoreFolhosa = ArvoreFolhosa.new(21 + forma * 5)
		_plantar(modelo.tronco(), casca, parte, 46.0, true)
		_plantar(modelo.copa(), copa, parte, 46.0, false)
	_criar_colisao(troncos)
	_espalhar(modelo_samambaia, folha(foto_samambaia, Color(0.75, 0.8, 0.7), 0.05), 900, 0.9, 3.3, Vector2(2.2, 4.4), 14.0)
	_espalhar(modelo_arbusto, folha(foto_arbusto, Color(0.6, 0.72, 0.5), 0.05), 260, 1.6, 3.7, Vector2(2.4, 4.6), 14.0)
	_espalhar(modelo_pedra, pedra, 60, 4.0, 4.4, Vector2(0.4, 1.0), 26.0)
	_criar_bruma()
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	_bruma.visible = (Configuracoes.obter_bool(&"neblina")
		and Configuracoes.obter_int(&"qualidade") > Graficos.Qualidade.BAIXA)


func folha(foto: Texture2D, tom: Color, balanco: float) -> ShaderMaterial:
	var folha: ShaderMaterial = ShaderMaterial.new()
	folha.shader = FORMA_FOLHA
	folha.set_shader_parameter(&"cor_folha", foto)
	folha.set_shader_parameter(&"tom", tom)
	folha.set_shader_parameter(&"balanco", balanco)
	return folha


## Sorteia lugares com distância mínima entre si, fora da estrada e das clareiras.
func _semear(quantos: int, folga: float, leito: float, limite: float, tamanho: Vector2) -> Array[Transform3D]:
	var lugares: Array[Transform3D] = []
	var usados: Dictionary[Vector2i, bool] = {}
	for tentativa: int in quantos * 4:
		if lugares.size() >= quantos:
			break
		var lugar: Vector2 = Vector2(_sorte.randf_range(-limite, limite), _sorte.randf_range(-limite, limite))
		var casa: Vector2i = Vector2i((lugar / folga).floor())
		if usados.has(casa) or _em_clareira(lugar) or Estrada.distancia(lugar, _eixo) < leito:
			continue
		usados[casa] = true
		var base: Basis = Basis(Vector3.UP, _sorte.randf() * TAU).scaled(
			Vector3.ONE * _sorte.randf_range(tamanho.x, tamanho.y))
		lugares.append(Transform3D(base, Vector3(lugar.x, terreno.altura(lugar) - 0.05, lugar.y)))
	return lugares


func _em_clareira(lugar: Vector2) -> bool:
	for clareira: Vector3 in clareiras:
		if lugar.distance_to(Vector2(clareira.x, clareira.y)) < clareira.z:
			return true
	return false


func _espalhar(modelo: PackedScene, material: Material, quantos: int, folga: float, leito: float,
		tamanho: Vector2, alcance: float) -> void:
	var cena: Node = modelo.instantiate()
	var malhas: Array[Node] = cena.find_children("*", "MeshInstance3D", true, false)
	var lugares: Array[Transform3D] = _semear(quantos, folga, leito, 66.0, tamanho)
	for forma: int in malhas.size():
		var parte: Array[Transform3D] = []
		for indice: int in lugares.size():
			if indice % malhas.size() == forma:
				parte.append(lugares[indice])
		_plantar((malhas[forma] as MeshInstance3D).mesh, material, parte, alcance, false)
	cena.free()


## Um desenho por quadra: o que está atrás da câmera ou longe demais nem é calculado.
func _plantar(malha: Mesh, material: Material, lugares: Array[Transform3D], alcance: float,
		sombra: bool) -> void:
	var quadras: Dictionary[Vector2i, Array] = {}
	for lugar: Transform3D in lugares:
		var casa: Vector2i = Vector2i((Vector2(lugar.origin.x, lugar.origin.z) / QUADRA).floor())
		if not quadras.has(casa):
			quadras[casa] = []
		quadras[casa].append(lugar)
	for casa: Vector2i in quadras:
		var centro: Vector3 = Vector3(casa.x + 0.5, 0.0, casa.y + 0.5) * QUADRA
		var grupo: MultiMesh = MultiMesh.new()
		grupo.transform_format = MultiMesh.TRANSFORM_3D
		grupo.mesh = malha
		grupo.instance_count = quadras[casa].size()
		for indice: int in quadras[casa].size():
			var lugar: Transform3D = quadras[casa][indice]
			lugar.origin -= centro
			grupo.set_instance_transform(indice, lugar)
		var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
		no.multimesh = grupo
		no.material_override = material
		no.position = centro
		no.visibility_range_end = alcance + QUADRA * 0.5
		no.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		# Só troncos e copas aparecem no reflexo das poças.
		no.layers = 1 if alcance == 46.0 else 2
		add_child(no)


func _criar_colisao(troncos: Array[Transform3D]) -> void:
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	add_child(corpo)
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = 0.38
	forma.height = 5.0
	for tronco: Transform3D in troncos:
		var colisao: CollisionShape3D = CollisionShape3D.new()
		colisao.shape = forma
		colisao.position = tronco.origin + Vector3.UP * 2.4
		corpo.add_child(colisao)


func _criar_bruma() -> void:
	_bruma = Node3D.new()
	add_child(_bruma)
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = FORMA_BRUMA
	tinta.set_shader_parameter(&"manchas", manchas)
	var folha: QuadMesh = QuadMesh.new()
	folha.size = Vector2.ONE
	for faixa: int in 26:
		var lugar: Vector2 = Vector2.from_angle(faixa * 2.4) * _sorte.randf_range(12.0, 62.0)
		var no: MeshInstance3D = MeshInstance3D.new()
		no.mesh = folha
		no.material_override = tinta
		no.scale = Vector3(_sorte.randf_range(18.0, 30.0), _sorte.randf_range(4.0, 7.5), 1.0)
		no.position = Vector3(lugar.x, terreno.altura(lugar) + 1.6, lugar.y)
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.extra_cull_margin = 16.0
		no.layers = 2
		_bruma.add_child(no)
