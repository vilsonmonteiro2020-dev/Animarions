class_name CorpoSolto
extends Node3D
## Um corpo sem vida, solto na física: onze partes com peso, presas por juntas que dobram como as de gente.
##
## Empresta o esqueleto de um CorpoArticulado, cai, para e devolve o esqueleto na pose final. Só bate no
## cenário: ninguém tropeça nele. Poucos caem ao mesmo tempo; os outros usam a queda calculada.

signal parou

const LIMITE: Array[int] = [2, 4, 7]
const PARADO: float = 0.35
const TEMPO_MAXIMO: float = 6.0
const MAIS_RAPIDO: float = 15.0
## Osso, osso do fim, osso de que depende, grossura (m) e peso (kg).
const PARTES: Array[Array] = [
	["quadril", "coluna2", "", 0.125, 13.0],
	["peito", "pescoco", "quadril", 0.135, 24.0],
	["cabeca", "", "peito", 0.10, 5.0],
	["braco_L", "antebraco_L", "peito", 0.05, 2.6],
	["braco_R", "antebraco_R", "peito", 0.05, 2.6],
	["antebraco_L", "mao_L", "braco_L", 0.042, 2.0],
	["antebraco_R", "mao_R", "braco_R", 0.042, 2.0],
	["coxa_L", "canela_L", "quadril", 0.075, 8.5],
	["coxa_R", "canela_R", "quadril", 0.075, 8.5],
	["canela_L", "pe_L", "coxa_L", 0.055, 4.5],
	["canela_R", "pe_R", "coxa_R", 0.055, 4.5],
]
## Quanto cada junta abre para os lados e torce (graus). Cotovelo e joelho são dobradiças.
const JUNTAS: Dictionary[String, Vector2] = {
	"peito": Vector2(28.0, 22.0), "cabeca": Vector2(38.0, 40.0), "braco": Vector2(78.0, 45.0), "coxa": Vector2(58.0, 25.0)}
const DOBRADICAS: Dictionary[String, Vector2] = {"antebraco": Vector2(-135.0, 3.0), "canela": Vector2(-3.0, 135.0)}

static var _quantos: int = 0

var _ossos: EsqueletoHumano
var _dono: Alvo
var _corpos: Dictionary[String, RigidBody3D] = {}
## Do meio da parte até a junta do osso, com o osso em repouso e no tamanho do mundo.
var _ate_junta: Dictionary[String, Vector3] = {}
## Giros que continuam como estavam na hora da morte: pescoço e ombros, em relação ao osso de que saem.
var _fixos: Dictionary[String, Basis] = {}
var _tempo: float = 0.0
var _quieto: float = 0.0
var _contado: bool = false
var _bateu: bool = false


static func cabe() -> bool:
	return _quantos < LIMITE[clampi(Configuracoes.obter_int(&"qualidade"), 0, LIMITE.size() - 1)]


## rapidez é a do corpo todo. O golpe empurra mais a parte de que passou perto.
func comecar(dono: Alvo, ossos: EsqueletoHumano, rapidez: Vector3, golpe: Vector3, empurra: Vector3) -> void:
	_dono = dono
	_ossos = ossos
	top_level = true
	_quantos += 1
	_contado = true
	global_transform = Transform3D.IDENTITY
	var do_esqueleto: Transform3D = _ossos.esqueleto.global_transform
	var tamanho: float = do_esqueleto.basis.get_scale().x
	# O modelo inteiro pode estar deitado ou virado: os giros dos ossos são dados dentro dele.
	var vira: Basis = do_esqueleto.basis.orthonormalized()
	var repousado: Transform3D = Transform3D(vira, do_esqueleto.origin)
	for parte: Array in PARTES:
		_criar(parte, repousado, tamanho)
	# As juntas aprendem o zero com o corpo reto; só depois ele vai para a pose em que morreu.
	for parte: Array in PARTES:
		if parte[2] != "":
			_prender(parte, repousado, tamanho)
	for nome: String in ["pescoco", "ombro_L", "ombro_R"]:
		_fixos[nome] = _ossos.giro_de("peito").inverse() * _ossos.giro_de(nome)
	var perto: String = "peito"
	var menor: float = INF
	for nome: String in _corpos:
		var corpo: RigidBody3D = _corpos[nome]
		var giro: Basis = vira * _ossos.giro_de(nome)
		var junta: Vector3 = do_esqueleto * _ossos.esqueleto.get_bone_global_pose(_ossos.osso(nome)).origin
		corpo.global_transform = Transform3D(giro, junta - giro * _ate_junta[nome])
		corpo.reset_physics_interpolation()
		corpo.linear_velocity = rapidez + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15))
		corpo.angular_velocity = Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
		if golpe != Vector3.INF and corpo.global_position.distance_to(golpe) < menor:
			menor = corpo.global_position.distance_to(golpe)
			perto = nome
	_corpos[perto].linear_velocity += empurra
	if perto != "peito":
		_corpos["peito"].linear_velocity += empurra * 0.45
	# Sem força nas pernas, os joelhos cedem; quase sempre um antes do outro, e o corpo torce para esse lado.
	var fraco: int = randi() % 2
	for lado: int in 2:
		var cede: float = randf_range(-4.0, -2.0) if lado == fraco else randf_range(-1.5, 0.5)
		_corpos["canela_" + EsqueletoHumano.LADOS[lado]].angular_velocity += vira * Vector3(cede, 0.0, 0.0)
	var pende: float = randf_range(0.4, 1.8) * (1.0 if fraco == 0 else -1.0)
	_corpos["peito"].angular_velocity += vira * Vector3(randf_range(-0.8, 0.8), pende * randf_range(-0.6, 1.0), pende)
	for corpo: RigidBody3D in _corpos.values():
		corpo.freeze = false


## Atropelado: o corpo inteiro sai voando e girando.
func lancar(rapidez: Vector3, giro: Vector3) -> void:
	var meio: Vector3 = _corpos["peito"].global_position
	_tempo = 0.0
	for corpo: RigidBody3D in _corpos.values():
		corpo.linear_velocity = rapidez + giro.cross(corpo.global_position - meio)
		corpo.angular_velocity = giro


func meio() -> Vector3:
	return _corpos["quadril"].global_position


func _criar(parte: Array, repousado: Transform3D, tamanho: float) -> void:
	var nome: String = parte[0]
	var de: Vector3 = _ossos.repouso(nome) * tamanho
	var ate: Vector3 = de + Vector3(0.0, 0.17, -0.015) * tamanho if parte[1] == "" else _ossos.repouso(parte[1] as String) * tamanho
	var corpo: RigidBody3D = RigidBody3D.new()
	corpo.mass = parte[4]
	corpo.collision_layer = 0
	corpo.collision_mask = 1
	corpo.freeze = true
	corpo.linear_damp = 0.15
	corpo.angular_damp = 2.2
	corpo.continuous_cd = nome in ["quadril", "peito", "cabeca"]
	var atrito: PhysicsMaterial = PhysicsMaterial.new()
	atrito.friction = 0.85
	corpo.physics_material_override = atrito
	var forma: CollisionShape3D = CollisionShape3D.new()
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = (parte[3] as float) * tamanho
	capsula.height = maxf(de.distance_to(ate) + capsula.radius * 0.6, capsula.radius * 2.05)
	forma.shape = capsula
	var eixo: Vector3 = (ate - de).normalized()
	forma.basis = Basis(Quaternion(Vector3.UP, eixo))
	corpo.add_child(forma)
	if nome in ["quadril", "peito"]:
		# Tronco é largo: duas cápsulas lado a lado impedem que role como um tubo.
		forma.position.x = 0.055 * tamanho
		var outra: CollisionShape3D = forma.duplicate() as CollisionShape3D
		outra.position.x *= -1.0
		corpo.add_child(outra)
	add_child(corpo)
	corpo.global_transform = Transform3D(repousado.basis, repousado * ((de + ate) * 0.5))
	_ate_junta[nome] = de - (de + ate) * 0.5
	_corpos[nome] = corpo


func _prender(parte: Array, repousado: Transform3D, tamanho: float) -> void:
	var nome: String = parte[0]
	var tipo: String = nome.get_slice("_", 0)
	var junta: Joint3D
	# A dobradiça gira no Z dela, com o ângulo contado ao contrário; o cone abre em volta do X.
	var eixo: Basis
	if DOBRADICAS.has(tipo):
		var dobradica: HingeJoint3D = HingeJoint3D.new()
		dobradica.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		var limite: Vector2 = DOBRADICAS[tipo]
		dobradica.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(limite.x))
		dobradica.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(limite.y))
		junta = dobradica
		var dobra: Vector3 = Vector3.RIGHT
		if tipo == "antebraco":
			# O cotovelo dobra no plano do braço em repouso.
			var l: String = nome.right(1)
			dobra = (_ossos.repouso("antebraco_" + l) - _ossos.repouso("braco_" + l)).cross(
				_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
		eixo = Basis(Quaternion(Vector3.BACK, dobra))
	else:
		var cone: ConeTwistJoint3D = ConeTwistJoint3D.new()
		var abre: Vector2 = JUNTAS[tipo]
		cone.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(abre.x))
		cone.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(abre.y))
		junta = cone
		eixo = Basis(Quaternion(Vector3.RIGHT, -_ate_junta[nome].normalized()))
	add_child(junta)
	junta.global_transform = repousado * Transform3D(eixo, _ossos.repouso(nome) * tamanho)
	junta.node_a = junta.get_path_to(_corpos[parte[2] as String])
	junta.node_b = junta.get_path_to(_corpos[nome])


func _physics_process(delta: float) -> void:
	_tempo += delta
	var rapido: float = 0.0
	for corpo: RigidBody3D in _corpos.values():
		rapido = maxf(rapido, corpo.linear_velocity.length())
		# Câmera lenta e engasgos do celular mudam o passo da física: nada pode disparar por causa disso.
		corpo.linear_velocity = corpo.linear_velocity.limit_length(MAIS_RAPIDO)
		corpo.angular_velocity = corpo.angular_velocity.limit_length(MAIS_RAPIDO)
	var quadril: RigidBody3D = _corpos["quadril"]
	if not _bateu and _corpos["peito"].linear_velocity.y > -0.8 and _tempo > 0.3 and meio().y < _dono.global_position.y + 0.45:
		_bateu = true
		Sons.tocar_em(&"corpo_cai", meio(), -7.0)
	_quieto = _quieto + delta if rapido < 0.22 else 0.0
	# O dono acompanha: é por ele que se acha o corpo para revistar, e que se guarda o lugar.
	_dono.global_position = Vector3(quadril.global_position.x, _chao_de(quadril.global_position), quadril.global_position.z)
	if _quieto > PARADO or _tempo > TEMPO_MAXIMO or meio().y < -30.0:
		posar(false)
		parou.emit()
		terminar()


func _chao_de(ponto: Vector3) -> float:
	var chao: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(ponto + Vector3.UP * 0.1, ponto + Vector3.DOWN * 1.6, 1))
	return ponto.y - 0.9 if chao.is_empty() else (chao[&"position"] as Vector3).y


## Copia a queda para o esqueleto.
func posar(entre_quadros: bool = true) -> void:
	# Na tela o dono aparece entre um passo da física e outro; as partes também.
	var do_esqueleto: Transform3D = _ossos.esqueleto.get_global_transform_interpolated() if entre_quadros else _ossos.esqueleto.global_transform
	var volta: Basis = do_esqueleto.basis.orthonormalized().inverse()
	var giros: Dictionary[String, Basis] = {}
	for nome: String in _corpos:
		var onde: Transform3D = _corpos[nome].get_global_transform_interpolated() if entre_quadros else _corpos[nome].global_transform
		giros[nome] = volta * onde.basis
		if nome == "quadril":
			_ossos.esqueleto.set_bone_pose_position(_ossos.osso("quadril"),
				do_esqueleto.affine_inverse() * (onde * _ate_junta[nome]))
	_ossos.girar("quadril", giros["quadril"])
	# A coluna reparte a curva entre o quadril e o peito.
	var de: Quaternion = giros["quadril"].get_rotation_quaternion()
	var ate: Quaternion = giros["peito"].get_rotation_quaternion()
	_ossos.girar("coluna1", Basis(de.slerp(ate, 0.34)))
	_ossos.girar("coluna2", Basis(de.slerp(ate, 0.67)))
	_ossos.girar("peito", giros["peito"])
	_ossos.girar("pescoco", Basis((giros["peito"] * _fixos["pescoco"]).get_rotation_quaternion().slerp(giros["cabeca"].get_rotation_quaternion(), 0.5)))
	_ossos.girar("cabeca", giros["cabeca"])
	for l: String in EsqueletoHumano.LADOS:
		_ossos.girar("ombro_" + l, giros["peito"] * _fixos["ombro_" + l])
		for nome: String in ["braco_", "antebraco_", "coxa_", "canela_"]:
			_ossos.girar(nome + l, giros[nome + l])


func terminar() -> void:
	if _contado:
		_contado = false
		_quantos -= 1
	queue_free()


func _exit_tree() -> void:
	if _contado:
		_contado = false
		_quantos -= 1
