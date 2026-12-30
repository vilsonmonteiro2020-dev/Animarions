class_name EfeitosTiro
extends Node3D
## O que o tiro deixa no mundo: clarão, furo na parede, faísca, poeira e a cápsula que pula no chão.

const FUROS: int = 24
const CAPSULAS: int = 10
const GRAVIDADE: float = 9.8


class Capsula:
	var lugar: Vector3
	var rapidez: Vector3
	var giro: Vector3
	var idade: float = 0.0
	var parada: bool = false


var _furos: MultiMesh
var _proximo_furo: int = 0
var _usados: int = 0
var _latao: MultiMesh
var _capsulas: Array[Capsula] = []
var _poeira: CPUParticles3D
var _faisca: CPUParticles3D
var _cacos: CPUParticles3D
var _clarao: OmniLight3D
var _apaga: float = 0.0


static func de(no: Node) -> EfeitosTiro:
	for outro: Node in no.get_tree().get_nodes_in_group(&"efeitos_tiro"):
		if not outro.is_queued_for_deletion():
			return outro as EfeitosTiro
	var novo: EfeitosTiro = EfeitosTiro.new()
	no.get_parent().add_child(novo)
	return novo


func _ready() -> void:
	add_to_group(&"efeitos_tiro")
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var disco: CylinderMesh = CylinderMesh.new()
	disco.top_radius = 0.012
	disco.bottom_radius = 0.012
	disco.height = 0.002
	disco.radial_segments = 7
	disco.rings = 1
	disco.cap_bottom = false
	var preto: StandardMaterial3D = StandardMaterial3D.new()
	preto.albedo_color = Color(0.03, 0.028, 0.025)
	preto.roughness = 1.0
	disco.material = preto
	_furos = _lote(disco, FUROS)
	var capsula: MeshInstance3D = VisualItem.criar_malha(&"parte_capsula")
	_latao = _lote(capsula.mesh, CAPSULAS, VisualItem.MATERIAL_ARMA)
	capsula.free()
	_poeira = nuvem(10, 0.7, Color(0.55, 0.52, 0.47, 0.5), 0.035, 0.9, -1.2)
	_faisca = nuvem(8, 0.22, Color(1.0, 0.75, 0.35), 0.008, 3.6, -9.0)
	_cacos = nuvem(18, 0.7, Color(0.62, 0.74, 0.66, 0.9), 0.012, 3.2, -9.0)
	for soltas: CPUParticles3D in [_poeira, _faisca, _cacos] as Array[CPUParticles3D]:
		add_child(soltas)
	_clarao = OmniLight3D.new()
	_clarao.light_color = Color(1.0, 0.78, 0.45)
	_clarao.omni_range = 7.0
	_clarao.visible = false
	add_child(_clarao)


## Luz curta na ponta do cano. Com silenciador quase não aparece.
func clarear(ponto: Vector3, forca: float) -> void:
	_clarao.global_position = ponto
	_clarao.light_energy = 3.2 * forca
	_clarao.visible = true
	_apaga = 0.05


func bater(ponto: Vector3, normal: Vector3, onde: Node3D) -> void:
	var metal: bool = onde != null and (onde.get_parent() is Veiculo or onde is VeiculoVivo)
	if onde is VeiculoVivo:
		(onde as VeiculoVivo).levar_tiro()
	elif metal:
		(onde.get_parent() as Veiculo).disparar()
	if onde is StaticBody3D and onde is not Terreno:
		var y: Vector3 = normal
		var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
		_furos.set_instance_transform(_proximo_furo, Transform3D(Basis(x, y, x.cross(y)), ponto + normal * 0.001))
		_proximo_furo = (_proximo_furo + 1) % FUROS
		_usados = mini(_usados + 1, FUROS)
		_furos.visible_instance_count = _usados
	for particulas: CPUParticles3D in ([_faisca] if metal else [_poeira, _faisca]) as Array[CPUParticles3D]:
		particulas.global_position = ponto + normal * 0.02
		particulas.direction = normal
		particulas.restart()
	Sons.tocar_em(&"impacto", ponto, -6.0)


## Cacos de vidro.
func estilhacar(ponto: Vector3, normal: Vector3) -> void:
	_cacos.global_position = ponto + normal * 0.05
	_cacos.direction = normal
	_cacos.restart()


func capsula(jogador: Jogador, dados: DadosArmaFogo) -> void:
	# O revólver guarda as cápsulas no tambor.
	if dados.familia == DadosArmaFogo.Familia.REVOLVER:
		return
	var giro: Basis = Basis(Vector3.UP, jogador.camera.guinada)
	var nova: Capsula = Capsula.new()
	nova.lugar = jogador.global_position + Vector3.UP * (jogador.altura_dos_olhos() - 0.12) + giro * Vector3(0.14, 0.0, -0.36)
	nova.rapidez = giro * Vector3(randf_range(1.1, 1.8), randf_range(1.6, 2.4), randf_range(0.0, 0.7))
	nova.giro = Vector3(randf(), randf(), randf()) * 25.0
	if _capsulas.size() >= CAPSULAS:
		_capsulas.pop_front()
	_capsulas.append(nova)


func _process(delta: float) -> void:
	if _clarao.visible:
		_apaga -= delta
		_clarao.visible = _apaga > 0.0
	for i: int in _capsulas.size():
		var c: Capsula = _capsulas[i]
		c.idade += delta
		if not c.parada:
			_voar(c, delta)
		_latao.set_instance_transform(i, Transform3D(Basis.from_euler(c.giro * minf(c.idade, 3.0)), c.lugar))
	_latao.visible_instance_count = _capsulas.size()


func _voar(c: Capsula, delta: float) -> void:
	c.rapidez.y -= GRAVIDADE * delta
	var ate: Vector3 = c.lugar + c.rapidez * delta
	var batida: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.lugar, ate, 1))
	if batida.is_empty():
		c.lugar = ate
		c.parada = c.idade > 4.0
		return
	c.lugar = (batida[&"position"] as Vector3) + (batida[&"normal"] as Vector3) * 0.006
	c.rapidez = c.rapidez.bounce(batida[&"normal"] as Vector3) * 0.35
	if c.idade < 1.5:
		Sons.tocar_em(&"capsula", c.lugar, -16.0)
	if c.rapidez.length() < 0.5:
		c.parada = true
		c.giro = Vector3(0.0, c.giro.y, 0.0)


func _lote(malha: Mesh, quantos: int, material: Material = null) -> MultiMesh:
	var lote: MultiMesh = MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.mesh = malha
	lote.instance_count = quantos
	lote.visible_instance_count = 0
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = lote
	no.material_override = material
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	return lote


## Partículas simples e macias. Também servem para a fumaça do fogo.
static func nuvem(quantas: int, vida: float, cor: Color, tamanho: float, rapidez: float, peso: float) -> CPUParticles3D:
	var nova: CPUParticles3D = CPUParticles3D.new()
	nova.emitting = false
	nova.one_shot = true
	nova.explosiveness = 1.0
	nova.amount = quantas
	nova.lifetime = vida
	nova.spread = 40.0
	nova.initial_velocity_min = rapidez * 0.4
	nova.initial_velocity_max = rapidez
	nova.gravity = Vector3(0.0, peso, 0.0)
	nova.scale_amount_min = 0.5
	var forma: QuadMesh = QuadMesh.new()
	forma.size = Vector2.ONE * tamanho * 2.0
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tinta.vertex_color_use_as_albedo = true
	tinta.albedo_texture = _bolinha()
	forma.material = tinta
	nova.mesh = forma
	var rampa: Gradient = Gradient.new()
	rampa.colors = [cor, Color(cor, 0.0)]
	nova.color_ramp = rampa
	nova.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nova


## Mancha redonda e macia, para poeira, fumaça e fogo.
static func _bolinha() -> GradientTexture2D:
	var degrade: Gradient = Gradient.new()
	degrade.colors = [Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)]
	var textura: GradientTexture2D = GradientTexture2D.new()
	textura.gradient = degrade
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 32
	textura.height = 32
	return textura
