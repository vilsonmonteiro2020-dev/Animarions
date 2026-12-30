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
	var copa: ShaderMaterial = _folha(foto_copa, Color(0.5, 0.52, 0.4), 0.16)
	var limite: float = Terreno.LADO * 0.5 - 6.0
	var troncos: Array[Transform3D] = _semear(400, 3.4, LEITO, limite, Vector2(0.85, 1.35))
	arvores = troncos.size()
	for forma: int in 3:
		var parte: Array[Transform3D] = []
		for indice: int in troncos.size():
			if indice % 3 == forma:
				parte.append(troncos[indice])
		var modelo: Dictionary[StringName, Mesh] = _criar_arvore()
		_plantar(modelo[&"tronco"], casca, parte, 46.0, true)
		_plantar(modelo[&"copa"], copa, parte, 46.0, false)
	_criar_colisao(troncos)
	_espalhar(modelo_samambaia, _folha(foto_samambaia, Color(0.75, 0.8, 0.7), 0.05), 900, 0.9, 3.3, Vector2(2.2, 4.4), 14.0)
	_espalhar(modelo_arbusto, _folha(foto_arbusto, Color(0.6, 0.72, 0.5), 0.05), 260, 1.6, 3.7, Vector2(2.4, 4.6), 14.0)
	_espalhar(modelo_pedra, pedra, 60, 4.0, 4.4, Vector2(0.4, 1.0), 26.0)
	_criar_bruma()
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	_bruma.visible = (Configuracoes.obter_bool(&"neblina")
		and Configuracoes.obter_int(&"qualidade") > Graficos.Qualidade.BAIXA)


func _folha(foto: Texture2D, tom: Color, balanco: float) -> ShaderMaterial:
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


func _criar_arvore() -> Dictionary[StringName, Mesh]:
	var tronco: SurfaceTool = SurfaceTool.new()
	tronco.begin(Mesh.PRIMITIVE_TRIANGLES)
	var copa: SurfaceTool = SurfaceTool.new()
	copa.begin(Mesh.PRIMITIVE_TRIANGLES)
	var altura: float = _sorte.randf_range(13.0, 17.0)
	var tombo: Vector3 = Vector3(_sorte.randf_range(-0.7, 0.7), 0.0, _sorte.randf_range(-0.7, 0.7))
	var espinha: PackedVector3Array = []
	var grossura: PackedFloat32Array = []
	for no: float in [0.0, 0.06, 0.1, 0.25, 0.5, 0.75, 1.0]:
		espinha.append(Vector3(0.0, altura * no - 0.8, 0.0) + tombo * no * no)
		grossura.append(0.33 * (1.0 - no * 0.8) + 0.3 * exp(-maxf(no - 0.05, 0.0) * 40.0))
	_tubo(tronco, espinha, grossura, 9)
	for galho: int in 9:
		var parte: float = _sorte.randf_range(0.38, 0.95)
		var giro: float = galho * 2.4
		var inicio: Vector3 = Vector3(0.0, altura * parte - 0.8, 0.0) + tombo * parte * parte
		var rumo: Vector3 = Vector3(cos(giro), _sorte.randf_range(0.15, 0.6), sin(giro))
		var fim: Vector3 = inicio + rumo * _sorte.randf_range(1.6, 3.0) * (1.25 - parte * 0.5)
		_tubo(tronco, [inicio, fim], [0.085, 0.025], 5)
		_cacho(copa, fim, _sorte.randf_range(2.9, 4.0))
		_cacho(copa, inicio.lerp(fim, 0.35), _sorte.randf_range(2.2, 3.0))
	_cacho(copa, espinha[-1], 3.8)
	tronco.generate_tangents()
	return {&"tronco": tronco.commit(), &"copa": copa.commit()}


func _tubo(construtor: SurfaceTool, eixo: PackedVector3Array, raios: PackedFloat32Array, lados: int) -> void:
	var volta: float = 0.0
	for trecho: int in eixo.size() - 1:
		var rumo: Vector3 = (eixo[trecho + 1] - eixo[trecho]).normalized()
		var lado_x: Vector3 = rumo.cross(Vector3.FORWARD).normalized()
		var lado_z: Vector3 = lado_x.cross(rumo)
		var comprimento: float = eixo[trecho].distance_to(eixo[trecho + 1])
		for lado: int in lados:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var giro: float = TAU * (lado + canto.x) / lados
				var fora: Vector3 = lado_x * cos(giro) + lado_z * sin(giro)
				construtor.set_normal(fora)
				construtor.set_uv(Vector2(2.0 * float(lado + canto.x) / lados, (volta + comprimento * canto.y) * 0.5))
				construtor.add_vertex(eixo[trecho + canto.y] + fora * raios[trecho + canto.y])
		volta += comprimento


## Três folhas cruzadas com a foto dos ramos. A normal aponta para fora, para a luz ficar macia.
func _cacho(construtor: SurfaceTool, centro: Vector3, tamanho: float) -> void:
	for folha: int in 3:
		var base: Basis = Basis.from_euler(Vector3(_sorte.randf_range(-0.9, 0.9), _sorte.randf() * TAU, _sorte.randf() * TAU))
		for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var ponto: Vector3 = base * Vector3((canto.x - 0.5) * tamanho, (canto.y - 0.5) * tamanho, 0.0)
			construtor.set_uv(canto)
			construtor.set_color(Color(0.5 + 0.5 * canto.y, 0.0, 0.0))
			construtor.set_normal((ponto + Vector3.UP * tamanho * 0.4).normalized())
			construtor.add_vertex(centro + ponto)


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
