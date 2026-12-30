class_name ChassiVeiculo
extends Node3D
## O que se vê de um veículo que se dirige: lataria, cabine, vidros, volante, rodas que giram e melhorias.
## O modelo é PASTA/<id>.glb, com as peças carroceria, cabine, vidros, volante e roda.

const PASTA: String = "res://veiculos/modelos/"
## Inclinação da coluna de direção.
const COLUNA: float = -0.42
## Quanto o volante gira para cada giro das rodas.
const VOLTAS: float = 4.0
const LONGE: float = 110.0

var dados: DadosVeiculo
var rodas: Array[Node3D] = []
var volante: Node3D

var _lataria: ShaderMaterial
var _cabine: ShaderMaterial
var _borracha: ShaderMaterial
var _vidro: ShaderMaterial
var _pneus: Array[MeshInstance3D] = []
var _grade: Node3D
var _reserva: Node3D
var _giro: float = 0.0


func _init(novos: DadosVeiculo, barro: float) -> void:
	dados = novos
	_lataria = _tinta(String(dados.id), barro)
	_cabine = _tinta("jipe_cabine", 0.12)
	_borracha = _tinta("jipe_roda", minf(barro * 1.2, 1.0))
	_vidro = (load(PASTA + "vidro.tres") as ShaderMaterial).duplicate() as ShaderMaterial
	_vidro.set_shader_parameter(&"barro", barro)
	var pecas: Dictionary[String, Mesh] = {}
	var cena: Node = (load(PASTA + String(dados.id) + ".glb") as PackedScene).instantiate()
	for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		pecas[String(no.name)] = no.mesh
	cena.free()
	_por(self, pecas["carroceria"], _lataria, LONGE)
	_por(self, pecas["cabine"], _cabine, 40.0)
	_por(self, pecas["vidros"], _vidro, 60.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	volante = Node3D.new()
	volante.position = dados.volante
	volante.rotation.x = COLUNA
	add_child(volante)
	_por(volante, pecas["volante"], _cabine, 25.0)
	for onde: Vector3 in dados.rodas:
		var roda: Node3D = Node3D.new()
		roda.position = onde
		add_child(roda)
		var pneu: MeshInstance3D = _por(roda, pecas["roda"], _borracha, LONGE)
		# A calota olha para fora dos dois lados.
		pneu.rotation.y = 0.0 if onde.x > 0.0 else PI
		rodas.append(roda)
		_pneus.append(pneu)
	if dados.estepe != Vector3.ZERO:
		var estepe: MeshInstance3D = _por(self, pecas["roda"], _borracha, LONGE)
		estepe.position = dados.estepe
		estepe.rotation.y = -PI * 0.5


func _tinta(nome: String, barro: float) -> ShaderMaterial:
	var tinta: ShaderMaterial = (load(PASTA + nome + ".tres") as ShaderMaterial).duplicate() as ShaderMaterial
	tinta.set_shader_parameter(&"barro", barro)
	return tinta


func _por(pai: Node3D, malha: Mesh, tinta: Material, some_a: float) -> MeshInstance3D:
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = malha
	no.material_override = tinta
	no.visibility_range_end = some_a
	pai.add_child(no)
	return no


## andou: metros desde o último quadro. esterco: ângulo das rodas da frente. alturas: quanto cada roda desce.
func rodar(andou: float, esterco: float, alturas: PackedFloat32Array) -> void:
	_giro = fmod(_giro - andou / dados.raio, TAU)
	for qual: int in rodas.size():
		var frente: bool = dados.rodas[qual].z < 0.0
		rodas[qual].position.y = dados.rodas[qual].y + alturas[qual]
		rodas[qual].rotation = Vector3(0.0, esterco if frente else 0.0, 0.0)
		var lado: float = 1.0 if dados.rodas[qual].x > 0.0 else -1.0
		_pneus[qual].rotation = Vector3(_giro * lado, 0.0 if lado > 0.0 else PI, 0.0)
	volante.basis = Basis.from_euler(Vector3(COLUNA, 0.0, 0.0)) * Basis(Vector3.BACK, esterco * VOLTAS)


## Pneu vazio fica achatado; sem pneu, só o aro arrasta.
func mostrar_pneu(qual: int, estado: float) -> void:
	_pneus[qual].scale = Vector3.ONE if estado > 0.0 else Vector3(1.1, 0.86, 0.86)


func acender(farol: float, lanterna: float) -> void:
	_lataria.set_shader_parameter(&"farol_aceso", farol)
	_lataria.set_shader_parameter(&"lanterna_acesa", lanterna)


func molhar(quanto: float) -> void:
	for tinta: ShaderMaterial in [_lataria, _borracha, _vidro]:
		tinta.set_shader_parameter(&"molhado", quanto)


## Lataria batida fica mais suja e fosca; vidro trinca.
func estragar(lataria: float, sujeira: float) -> void:
	_lataria.set_shader_parameter(&"barro", clampf(sujeira + (1.0 - lataria) * 0.35, 0.0, 1.0))
	_lataria.set_shader_parameter(&"verniz", lerpf(0.35, 1.0, lataria))
	_vidro.set_shader_parameter(&"trincado", smoothstep(0.75, 0.05, lataria))


func mostrar_melhorias(quais: Dictionary[StringName, bool]) -> void:
	_vidro.set_shader_parameter(&"grade", 1.0 if quais.has(&"vidros") else 0.0)
	if quais.has(&"grade") and _grade == null:
		_grade = _montar_grade()
	if quais.has(&"tanque") and _reserva == null:
		_reserva = _montar_galoes()


## Quebra-mato rente ao carro: um arco preso no para-choque e barras finas na frente dos faróis e do radiador.
func _montar_grade() -> Node3D:
	var pai: MeshInstance3D = MeshInstance3D.new()
	var tubos: SurfaceTool = SurfaceTool.new()
	tubos.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tubo(tubos, [Vector3(-0.66, 0.74, -1.96), Vector3(-0.68, 1.08, -1.87), Vector3(-0.58, 1.215, -1.85),
		Vector3(0.58, 1.215, -1.85), Vector3(0.68, 1.08, -1.87), Vector3(0.66, 0.74, -1.96)], 0.023)
	for y: float in [1.045, 1.13]:
		_tubo(tubos, [Vector3(-0.675, y, -1.868), Vector3(0.675, y, -1.868)], 0.010)
	for lado: float in [-1.0, 1.0]:
		# O guincho fica no meio: as barras de baixo param antes dele.
		for y: float in [0.875, 0.96]:
			_tubo(tubos, [Vector3(0.34 * lado, y, -1.90), Vector3(0.67 * lado, y, -1.90)], 0.010)
		_tubo(tubos, [Vector3(0.34 * lado, 0.78, -1.94), Vector3(0.34 * lado, 1.215, -1.85)], 0.014)
	pai.mesh = tubos.commit()
	var preto: StandardMaterial3D = StandardMaterial3D.new()
	preto.albedo_color = Color(0.07, 0.072, 0.076)
	preto.metallic = 0.35
	preto.roughness = 0.42
	pai.material_override = preto
	pai.visibility_range_end = 70.0
	add_child(pai)
	return pai


## Dois galões presos do lado, atrás das portas.
func _montar_galoes() -> Node3D:
	var pai: Node3D = Node3D.new()
	add_child(pai)
	for lado: float in [-1.0, 1.0]:
		var galao: MeshInstance3D = VisualItem.criar_malha(&"galao_gasolina")
		galao.position = Vector3(lado * (dados.tamanho.x * 0.5 - 0.02), 1.02, 0.52)
		galao.rotation.y = PI * 0.5
		pai.add_child(galao)
	return pai


## Tubo redondo que passa pelos pontos, com as dobras suaves.
func _tubo(tubos: SurfaceTool, pontos: Array[Vector3], raio: float) -> void:
	var caminho: Curve3D = Curve3D.new()
	for qual: int in pontos.size():
		var antes: Vector3 = Vector3.ZERO
		var depois: Vector3 = Vector3.ZERO
		if qual > 0 and qual < pontos.size() - 1:
			# A dobra acompanha a direção dos vizinhos.
			var rumo: Vector3 = (pontos[qual + 1] - pontos[qual - 1]).normalized()
			antes = -rumo * minf(pontos[qual].distance_to(pontos[qual - 1]) * 0.36, 0.12)
			depois = rumo * minf(pontos[qual].distance_to(pontos[qual + 1]) * 0.36, 0.12)
		caminho.add_point(pontos[qual], antes, depois)
	caminho.bake_interval = 0.035
	var linha: PackedVector3Array = caminho.get_baked_points()
	const LADOS: int = 10
	for passo: int in linha.size() - 1:
		for lado: int in LADOS:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var onde: int = passo + canto.x
				var rumo: Vector3 = (linha[mini(onde + 1, linha.size() - 1)] - linha[maxi(onde - 1, 0)]).normalized()
				var fora: Vector3 = Vector3.BACK.slide(rumo).normalized().rotated(rumo, TAU * (lado + canto.y) / LADOS)
				tubos.set_normal(fora)
				tubos.set_uv(Vector2(float(lado + canto.y) / LADOS, onde * 0.035))
				tubos.add_vertex(linha[onde] + fora * raio)
