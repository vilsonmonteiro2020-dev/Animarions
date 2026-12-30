class_name Sangue
extends Node3D
## Sangue líquido: gotas que voam, caem com peso, batem no cenário e viram manchas que escorrem.
##
## Uso: Sangue.de(no).jorrar(...). Cada área cria o seu, e ele some junto com ela.
## Tudo é desenhado em lotes, para caber no celular.

const FOLHA: Texture2D = preload("res://sangue/sangue.png")
const FORMA_POCA: Shader = preload("res://sangue/poca.gdshader")
const FORMA_GOTA: Shader = preload("res://sangue/gota.gdshader")
## Conforme a qualidade: gotas ao mesmo tempo e quadras de chão com manchas.
const GOTAS: Array[int] = [44, 84, 130]
const QUADRAS: Array[int] = [5, 8, 14]
const MANCHAS_POR_QUADRA: int = 36
## Lado de cada quadra (m). Quadras pequenas recebem as luzes certas.
const LADO: float = 5.0
const SOME: float = 26.0
const GRAVIDADE: float = 9.8
const SEGUNDOS_PARA_SECAR: float = 150.0
const SEGUNDOS_NA_CHUVA: float = 45.0
const FOLHAS_RESPINGO: Array[int] = [0, 1, 2]
const FOLHA_PINGO: int = 3
const FOLHAS_POCA: Array[int] = [4, 5]
const FOLHAS_ESCORRIDO: Array[int] = [6, 7]


class Gota:
	var lugar: Vector3
	var checado: Vector3
	var rapidez: Vector3
	var raio: float
	var idade: float = 0.0
	## Só parte das gotas mancha: o resto é volume no ar.
	var mancha: bool = true


class Mancha:
	var quadra: MultiMeshInstance3D
	var indice: int
	var base: Transform3D
	var folha: int
	var tamanho: float
	var espalhou: float = 0.0
	var demora: float = 0.4
	var seca: float = 0.0
	var opaca: float = 1.0
	var na_chuva: bool = false


var gotas: Array[Gota] = []
var manchas: Array[Mancha] = []

var _maximo_gotas: int = 64
var _maximo_quadras: int = 8
var _voando: MultiMesh
var _quadras: Dictionary[Vector3i, MultiMeshInstance3D] = {}
var _material: ShaderMaterial = ShaderMaterial.new()
var _nevoa: CPUParticles3D
var _vez: int = 0
var _secando: int = 0
var _espera_som: float = 0.0


## O sangue da área onde o nó está; cria na primeira vez.
static func de(no: Node) -> Sangue:
	for outro: Node in no.get_tree().get_nodes_in_group(&"sangue"):
		if not outro.is_queued_for_deletion():
			return outro as Sangue
	var novo: Sangue = Sangue.new()
	var jogador: Node = no.get_tree().get_first_node_in_group(&"jogador")
	(jogador.get_parent() if jogador != null else no.get_parent()).add_child(novo)
	return novo


static func ligado() -> bool:
	return Configuracoes.obter_bool(&"sangue")


func _ready() -> void:
	add_to_group(&"sangue")
	top_level = true
	var qualidade: int = clampi(Configuracoes.obter(&"qualidade") as int, 0, 2)
	_maximo_gotas = GOTAS[qualidade]
	_maximo_quadras = QUADRAS[qualidade]
	_material.shader = FORMA_POCA
	_material.set_shader_parameter(&"folha", FOLHA)
	var bola: SphereMesh = SphereMesh.new()
	bola.radius = 1.0
	bola.height = 2.0
	bola.radial_segments = 8
	bola.rings = 4
	_voando = MultiMesh.new()
	_voando.transform_format = MultiMesh.TRANSFORM_3D
	_voando.mesh = bola
	_voando.instance_count = _maximo_gotas
	_voando.visible_instance_count = 0
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = _voando
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = FORMA_GOTA
	no.material_override = tinta
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(no)
	_nevoa = _criar_nevoa()
	add_child(_nevoa)


# --- Pedidos ---------------------------------------------------------------

## Jato de um golpe. forca: 0.3 é um soco, 1 é um corte fundo.
func jorrar(ponto: Vector3, rumo: Vector3, forca: float) -> void:
	if not ligado():
		return
	var direcao: Vector3 = rumo.normalized()
	var fios: int = 3 + roundi(4.0 * forca)
	for fio: int in fios:
		# As gotas de um mesmo fio saem quase juntas e parecem um cordão de líquido.
		var saida: Vector3 = (direcao + Vector3(randf_range(-0.55, 0.55), randf_range(-0.15, 0.75),
			randf_range(-0.55, 0.55))).normalized() * randf_range(1.2, 3.4) * lerpf(0.7, 1.15, forca)
		var quantas: int = 4 + roundi(5.0 * forca)
		for i: int in quantas:
			var parte: float = float(i) / quantas
			var gota: Gota = _soltar(ponto + saida * parte * 0.02,
				saida * lerpf(1.0, 0.62, parte) + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12)),
				lerpf(0.0062, 0.0018, sqrt(parte)) * randf_range(0.6, 1.35) * lerpf(0.8, 1.1, forca))
			gota.mancha = i % 3 == 0
	_nevoa.global_position = ponto
	_nevoa.direction = direcao
	_nevoa.restart()


## Uma gota que se solta e cai.
func pingar(ponto: Vector3, raio: float = 0.006, impulso: Vector3 = Vector3.ZERO) -> void:
	if ligado():
		_soltar(ponto, impulso + Vector3(randf_range(-0.08, 0.08), -0.2, randf_range(-0.08, 0.08)), raio)


## Poça que cresce devagar no chão, embaixo do ponto.
func empocar(ponto: Vector3, largura: float, segundos: float) -> void:
	if not ligado():
		return
	var chao: Dictionary = _raio(ponto + Vector3.UP * 0.3, ponto + Vector3.DOWN * 1.8)
	if chao.is_empty() or (chao[&"normal"] as Vector3).y < 0.6:
		return
	var mancha: Mancha = _manchar(chao[&"position"] as Vector3, chao[&"normal"] as Vector3,
		FOLHAS_POCA.pick_random() as int, largura)
	mancha.demora = segundos


# --- Gotas -----------------------------------------------------------------

func _soltar(ponto: Vector3, rapidez: Vector3, raio: float) -> Gota:
	var gota: Gota = Gota.new()
	gota.lugar = ponto
	gota.checado = ponto
	gota.rapidez = rapidez
	gota.raio = raio
	if gotas.size() >= _maximo_gotas:
		gotas.pop_front()
	gotas.append(gota)
	return gota


func _physics_process(delta: float) -> void:
	_espera_som -= delta
	_mover_gotas(delta)
	_espalhar(delta)
	_secar(delta)


func _mover_gotas(delta: float) -> void:
	if gotas.is_empty() and _voando.visible_instance_count == 0:
		return
	_vez += 1
	var resta: Array[Gota] = []
	for i: int in gotas.size():
		var gota: Gota = gotas[i]
		gota.idade += delta
		gota.rapidez.y -= GRAVIDADE * delta
		gota.rapidez *= 1.0 - 0.5 * delta
		gota.lugar += gota.rapidez * delta
		# Cada gota procura o cenário um quadro sim, dois não.
		if (_vez + i) % 3 == 0 or gota.idade > 1.5:
			var batida: Dictionary = _raio(gota.checado, gota.lugar + gota.rapidez * delta)
			gota.checado = gota.lugar
			if not batida.is_empty():
				if gota.mancha:
					_bater(gota, batida[&"position"] as Vector3, batida[&"normal"] as Vector3)
				continue
		if gota.idade < 2.0:
			resta.append(gota)
	gotas = resta
	_voando.visible_instance_count = gotas.size()
	for i: int in gotas.size():
		var gota: Gota = gotas[i]
		var pressa: float = gota.rapidez.length()
		# Esticada pelo movimento e mais fina, para manter o mesmo volume.
		var estica: float = clampf(1.0 + pressa * 1.1, 1.0, 4.4)
		var fina: float = 1.0 / sqrt(estica)
		var y: Vector3 = gota.rapidez / maxf(pressa, 0.001)
		var x: Vector3 = (Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).cross(y).normalized()
		_voando.set_instance_transform(i, Transform3D(
			Basis(x * gota.raio * fina, y * gota.raio * estica, x.cross(y) * gota.raio * fina), gota.lugar))


func _bater(gota: Gota, ponto: Vector3, normal: Vector3) -> void:
	var devagar: bool = gota.rapidez.length() < 5.0 and gota.raio < 0.0075
	if absf(normal.y) < 0.5:
		_manchar(ponto, normal, FOLHAS_ESCORRIDO.pick_random() as int, minf(gota.raio * randf_range(60.0, 110.0), 0.62)).demora = 4.5
	elif normal.y > 0.0:
		# Onde já há sangue, o pingo engorda a poça em vez de fazer outra mancha por cima.
		for i: int in range(manchas.size() - 1, maxi(manchas.size() - 8, -1), -1):
			var velha: Mancha = manchas[i]
			if velha.base.origin.distance_to(ponto) < velha.tamanho * 0.32 and velha.folha != 6 and velha.folha != 7:
				_engordar(velha, gota.raio)
				_som(ponto)
				return
		_manchar(ponto, normal, FOLHA_PINGO if devagar else FOLHAS_RESPINGO.pick_random() as int,
			gota.raio * (randf_range(7.0, 11.0) if devagar else randf_range(34.0, 60.0))).demora = 0.12
	_som(ponto)


func _som(ponto: Vector3) -> void:
	if _espera_som <= 0.0:
		_espera_som = 0.12
		Sons.tocar_em(&"pingo", ponto, -16.0)


# --- Manchas ---------------------------------------------------------------

func _engordar(mancha: Mancha, raio: float) -> void:
	mancha.tamanho = minf(sqrt(mancha.tamanho * mancha.tamanho + raio * raio * 90.0), 0.75)
	mancha.seca = maxf(mancha.seca - 0.15, 0.0)
	if mancha.folha < 4 and mancha.tamanho > 0.16:
		mancha.folha = FOLHAS_POCA[0]
	_escrever(mancha)


func _manchar(ponto: Vector3, normal: Vector3, folha: int, tamanho: float) -> Mancha:
	var mancha: Mancha = Mancha.new()
	mancha.folha = folha
	mancha.tamanho = tamanho
	# Em pé, o desenho escorre para baixo; no chão, cada mancha gira para um lado.
	var cima: Vector3 = Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var x: Vector3 = cima.cross(normal).normalized()
	var y: Vector3 = normal.cross(x)
	mancha.base = Transform3D(Basis(x, y, normal), ponto + normal * randf_range(0.003, 0.007))
	if absf(normal.y) < 0.5:
		# O corte fica no alto do desenho; ele desce a partir do ponto da batida.
		mancha.base.origin -= y * tamanho * 0.30
	mancha.na_chuva = _na_chuva(ponto)
	var chave: Vector3i = Vector3i((ponto / LADO).floor())
	if not _quadras.has(chave):
		if _quadras.size() >= _maximo_quadras:
			_jogar_fora(_mais_longe(ponto))
		_quadras[chave] = _criar_quadra(chave)
	mancha.quadra = _quadras[chave]
	var vezes: int = mancha.quadra.get_meta(&"vezes")
	mancha.indice = vezes % MANCHAS_POR_QUADRA
	mancha.quadra.set_meta(&"vezes", vezes + 1)
	if vezes >= MANCHAS_POR_QUADRA:
		# Quadra cheia: a mancha mais velha dá o lugar.
		for i: int in manchas.size():
			if manchas[i].quadra == mancha.quadra and manchas[i].indice == mancha.indice:
				manchas.remove_at(i)
				break
	manchas.append(mancha)
	mancha.quadra.multimesh.visible_instance_count = mini(vezes + 1, MANCHAS_POR_QUADRA)
	_escrever(mancha)
	return mancha


func _escrever(mancha: Mancha) -> void:
	var lugar: Transform3D = mancha.base
	lugar.basis = lugar.basis.scaled_local(Vector3(mancha.tamanho, mancha.tamanho, 1.0))
	lugar.origin -= mancha.quadra.position
	mancha.quadra.multimesh.set_instance_transform(mancha.indice, lugar)
	mancha.quadra.multimesh.set_instance_custom_data(mancha.indice,
		Color(mancha.folha, mancha.espalhou, mancha.seca, mancha.opaca))


func _espalhar(delta: float) -> void:
	# As novas ficam no fim da lista.
	for i: int in range(manchas.size() - 1, maxi(manchas.size() - 40, -1), -1):
		var mancha: Mancha = manchas[i]
		if mancha.espalhou >= 1.0:
			continue
		# Corre no começo e vai parando.
		var falta: float = 1.0 - mancha.espalhou
		mancha.espalhou = minf(mancha.espalhou + delta * (0.35 + 1.3 * falta) / mancha.demora, 1.0)
		_escrever(mancha)


## Duas manchas por quadro bastam: secar é lento.
func _secar(delta: float) -> void:
	for vez: int in mini(2, manchas.size()):
		_secando = (_secando + 1) % manchas.size()
		var mancha: Mancha = manchas[_secando]
		var tempo: float = delta * manchas.size() * 0.5
		if mancha.na_chuva:
			mancha.opaca = maxf(mancha.opaca - tempo / SEGUNDOS_NA_CHUVA, 0.0)
		elif mancha.seca < 1.0:
			mancha.seca = minf(mancha.seca + tempo / SEGUNDOS_PARA_SECAR, 1.0)
		else:
			continue
		_escrever(mancha)


func _criar_quadra(chave: Vector3i) -> MultiMeshInstance3D:
	var lote: MultiMesh = MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	lote.mesh = QuadMesh.new()
	lote.instance_count = MANCHAS_POR_QUADRA
	lote.visible_instance_count = 0
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = lote
	no.material_override = _material
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.position = (Vector3(chave) + Vector3.ONE * 0.5) * LADO
	no.custom_aabb = AABB(-Vector3.ONE * (LADO * 0.5 + 0.6), Vector3.ONE * (LADO + 1.2))
	no.visibility_range_end = SOME
	no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	no.set_meta(&"vezes", 0)
	add_child(no)
	return no


func _mais_longe(ponto: Vector3) -> Vector3i:
	var escolhida: Vector3i = _quadras.keys()[0]
	var maior: float = -1.0
	for chave: Vector3i in _quadras:
		var distancia: float = _quadras[chave].position.distance_squared_to(ponto)
		if distancia > maior:
			maior = distancia
			escolhida = chave
	return escolhida


func _jogar_fora(chave: Vector3i) -> void:
	var quadra: MultiMeshInstance3D = _quadras[chave]
	manchas = manchas.filter(func(mancha: Mancha) -> bool: return mancha.quadra != quadra)
	_quadras.erase(chave)
	quadra.queue_free()


# --- Internas --------------------------------------------------------------

func _raio(de_onde: Vector3, ate: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de_onde, ate, 1))


## A chuva lava o que está a céu aberto.
func _na_chuva(ponto: Vector3) -> bool:
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima == null or not clima.chovendo():
		return false
	return _raio(ponto + Vector3.UP * 0.1, ponto + Vector3.UP * 12.0).is_empty()


func _criar_nevoa() -> CPUParticles3D:
	var nuvem: GradientTexture2D = GradientTexture2D.new()
	nuvem.fill = GradientTexture2D.FILL_RADIAL
	nuvem.fill_from = Vector2(0.5, 0.5)
	nuvem.fill_to = Vector2(0.5, 0.02)
	nuvem.width = 32
	nuvem.height = 32
	nuvem.gradient = Gradient.new()
	nuvem.gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	nuvem.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.albedo_color = Color(0.16, 0.008, 0.006, 0.38)
	tinta.albedo_texture = nuvem
	tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tinta.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tinta.vertex_color_use_as_albedo = true
	var folha: QuadMesh = QuadMesh.new()
	folha.size = Vector2.ONE * 0.10
	folha.material = tinta
	var some: Gradient = Gradient.new()
	some.set_color(0, Color.WHITE)
	some.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var cresce: Curve = Curve.new()
	cresce.add_point(Vector2(0.0, 0.35))
	cresce.add_point(Vector2(1.0, 1.0))
	var nevoa: CPUParticles3D = CPUParticles3D.new()
	nevoa.mesh = folha
	nevoa.amount = 7
	nevoa.lifetime = 0.34
	nevoa.one_shot = true
	nevoa.explosiveness = 1.0
	nevoa.emitting = false
	nevoa.spread = 40.0
	nevoa.gravity = Vector3(0.0, -2.0, 0.0)
	nevoa.initial_velocity_min = 0.3
	nevoa.initial_velocity_max = 1.1
	nevoa.scale_amount_min = 0.6
	nevoa.scale_amount_max = 1.4
	nevoa.scale_amount_curve = cresce
	nevoa.color_ramp = some
	nevoa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nevoa
