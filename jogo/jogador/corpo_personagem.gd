class_name CorpoPersonagem
extends Node3D
## Corpo do protagonista em terceira pessoa: modelo com esqueleto, animado por cálculo.
##
## A malha e as texturas saem de ferramentas/gerar_personagem.py.

const VELOCIDADE_GIRO: float = 12.0
const LARGURA_PASSO: float = 0.1

var _jogador: Jogador
var _ossos: EsqueletoHumano
var _fase: float = 0.0
var _agachamento: float = 0.0
var _guarda: float = 0.0
var _intensidade: float = 0.0
var _ar: float = 0.0
var _olhar: float = 0.0
var _piscada: float = 3.0
var _visivel: bool = true
var _malhas: Array[MeshInstance3D] = []

var _coxa: float
var _canela: float
var _tornozelo: float
var _quadril_solo: float


func iniciar(jogador: Jogador, guinada: float) -> void:
	_jogador = jogador
	rotation.y = guinada


## Em primeira pessoa o corpo some, mas a sombra continua no chão.
func definir_visivel(visivel: bool) -> void:
	if visivel == _visivel:
		return
	_visivel = visivel
	for malha: MeshInstance3D in _malhas:
		malha.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if visivel
			else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var modelo: Node = (load(EsqueletoHumano.CENA) as PackedScene).instantiate()
	add_child(modelo)
	var malhas: Dictionary[String, MeshInstance3D] = EsqueletoHumano.vestir(modelo)
	_malhas.assign(malhas.values())
	# Olhos e relógio são pequenos demais para a sombra fazer diferença.
	for nome: String in ["olhos", "relogio"]:
		malhas[nome].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_coxa = _ossos.repouso("coxa_L").distance_to(_ossos.repouso("canela_L"))
	_canela = _ossos.repouso("canela_L").distance_to(_ossos.repouso("pe_L"))
	_tornozelo = _ossos.repouso("pe_L").y
	_quadril_solo = (_coxa + _canela) * 0.985 + _tornozelo + (
		_ossos.repouso("quadril").y - _ossos.repouso("coxa_L").y)


func _process(delta: float) -> void:
	_girar(delta)
	var suave: float = 1.0 - exp(-10.0 * delta)
	_agachamento = lerpf(_agachamento, 1.0 if _jogador.agachado else 0.0, suave)
	_guarda = lerpf(_guarda, 1.0 if _jogador.mirando else 0.0, suave)
	_ar = lerpf(_ar, 0.0 if _jogador.is_on_floor() else 1.0, suave)
	_andar(delta, suave)
	_animar_tronco(suave)
	_animar_pernas()
	_animar_bracos()
	_piscar(delta)


func _girar(delta: float) -> void:
	var camera: CameraJogador = _jogador.camera
	var alvo: float = rotation.y
	if camera.em_primeira_pessoa() or _jogador.mirando:
		alvo = camera.guinada
	elif _jogador.velocidade_no_chao() > 0.3:
		alvo = atan2(-_jogador.velocity.x, -_jogador.velocity.z)
	rotation.y = lerp_angle(rotation.y, alvo, 1.0 - exp(-VELOCIDADE_GIRO * delta))


func _andar(delta: float, suave: float) -> void:
	var velocidade: float = _jogador.velocidade_no_chao()
	_intensidade = lerpf(_intensidade, minf(velocidade / 1.2, 1.0), suave)
	# Passada mais longa ao correr; a fase segue a distância, então o pé não patina.
	_fase = fmod(_fase + velocidade * delta / _passada(), 1.0)


func _passada() -> float:
	return clampf(0.75 + _jogador.velocidade_no_chao() * 0.28, 0.7, 2.2)


## 0 parado ou andando devagar, 1 correndo.
func _esforco() -> float:
	return clampf((_jogador.velocidade_no_chao() - 1.0) / 4.4, 0.0, 1.0) * _intensidade


func _animar_tronco(suave: float) -> void:
	var ritmo: float = sin(_fase * TAU) * _intensidade
	var respiracao: float = sin(Time.get_ticks_msec() * 0.0016)
	var esforco: float = _esforco()
	var altura: float = _quadril_solo - 0.02
	altura = lerpf(altura, 0.56, _agachamento) - 0.05 * esforco
	altura -= 0.022 * _intensidade * (1.0 + cos(_fase * TAU * 2.0))
	# O peso passa para a perna de apoio, que no lado esquerdo é a primeira metade do passo.
	var gingado: float = -0.018 * ritmo * (1.0 - 0.6 * esforco)
	var quadril: int = _ossos.osso("quadril")
	_ossos.esqueleto.set_bone_pose_position(quadril, Vector3(gingado, altura, 0.05 * _agachamento))
	_ossos.girar("quadril", Basis.from_euler(Vector3(
		-0.05 * esforco - 0.3 * _agachamento, -0.10 * cos(_fase * TAU) * _intensidade, 0.035 * ritmo)))

	var curva: float = -0.03 - 0.2 * esforco - 0.62 * _agachamento - 0.06 * _guarda
	var contra: float = 0.12 * cos(_fase * TAU) * _intensidade
	var partes: Array[String] = ["coluna1", "coluna2", "peito"]
	for i: int in 3:
		var peso: float = (i + 1) / 3.0
		_ossos.girar(partes[i], Basis.from_euler(Vector3(
			curva * peso + respiracao * 0.006 * i, contra * peso, 0.035 * ritmo * (1.0 - peso))))

	var camera: CameraJogador = _jogador.camera
	var para_o_lado: float = angle_difference(rotation.y, camera.guinada)
	# Olha para onde a câmera aponta, até onde o pescoço alcança.
	_olhar = lerpf(_olhar, clampf(para_o_lado, -0.9, 0.9) if absf(para_o_lado) < 2.0 else 0.0, suave * 0.5)
	var inclinacao: float = clampf(camera.inclinacao, -0.7, 0.6) * 0.6
	_ossos.girar("pescoco", Basis.from_euler(Vector3(curva * 0.5 + inclinacao * 0.4, _olhar * 0.4, 0.0)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(inclinacao - 0.03, _olhar, 0.0)))


func _animar_pernas() -> void:
	var velocidade: float = _jogador.velocidade_no_chao()
	var direcao: Vector3 = (global_basis.inverse() * Vector3(
		_jogador.velocity.x, 0.0, _jogador.velocity.z)).normalized()
	var esforco: float = _esforco()
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var fase_pe: float = fmod(_fase + 0.5 * lado, 1.0)
		var avanco: float
		var elevacao: float = 0.0
		# Inclinação da sola: positiva levanta a ponta, negativa levanta o calcanhar.
		var sola: float
		if fase_pe < 0.5:
			var apoio: float = fase_pe * 2.0
			avanco = lerpf(0.5, -0.5, apoio)
			sola = 0.3 * (1.0 - smoothstep(0.0, 0.25, apoio)) - 0.6 * smoothstep(0.6, 1.0, apoio)
		else:
			var voo: float = (fase_pe - 0.5) * 2.0
			avanco = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, voo))
			elevacao = sin(voo * PI) * (0.05 + 0.05 * velocidade)
			sola = lerpf(-0.6 - 0.5 * esforco, 0.3, smoothstep(0.0, 0.8, voo))
		# Andando para trás, o pé pisa pela ponta.
		sola *= _intensidade * clampf(-direcao.z, -0.4, 1.0)
		var alvo: Vector3 = direcao * avanco * _passada() * 0.5 * _intensidade
		alvo.x += LARGURA_PASSO * x * (1.0 - 0.45 * _intensidade + 0.5 * _agachamento)
		# Com o calcanhar no ar o tornozelo sobe junto.
		alvo.y = _tornozelo + elevacao * _intensidade + maxf(-sin(sola), 0.0) * 0.13
		# Agachado, um pé fica à frente do outro.
		alvo.z += _agachamento * (0.2 if lado == 1 else -0.16) * (1.0 - _intensidade)
		if lado == 1:
			sola -= 0.75 * _agachamento * (1.0 - _intensidade)
			alvo.y += 0.08 * _agachamento * (1.0 - _intensidade)
		var pulo: Vector3 = Vector3(0.1 * x, 0.32 - 0.12 * lado, -0.18 + 0.36 * lado)
		_dobrar_perna(lado, alvo.lerp(pulo, _ar), lerpf(sola, -0.5, _ar))


## Calcula coxa e joelho para o tornozelo alcançar o alvo, em metros a partir dos pés.
func _dobrar_perna(lado: int, alvo: Vector3, sola: float) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var quadril: int = _ossos.osso("quadril")
	var junta: Vector3 = _ossos.esqueleto.get_bone_pose_position(quadril) + _ossos.giro_de("quadril") * (
		_ossos.repouso("coxa_" + l) - _ossos.repouso("quadril"))
	var ate: Vector3 = alvo - junta
	var distancia: float = clampf(ate.length(), 0.2, (_coxa + _canela) * 0.998)
	var direcao: Vector3 = ate.normalized()
	var fora: float = (-0.12 if lado == 1 else 0.12) * (1.0 + _agachamento)
	var dobra: Vector3 = Basis(Vector3.UP, fora) * Vector3.RIGHT
	dobra = (dobra - direcao * dobra.dot(direcao)).normalized()
	var angulo: float = acos(clampf((_coxa * _coxa + distancia * distancia - _canela * _canela)
		/ (2.0 * _coxa * distancia), -1.0, 1.0))
	var coxa: Vector3 = direcao.rotated(dobra, angulo)
	var canela: Vector3 = direcao * distancia - coxa * _coxa
	_apontar("coxa_" + l, "canela_" + l, coxa, dobra, Vector3.RIGHT)
	_apontar("canela_" + l, "pe_" + l, canela, dobra, Vector3.RIGHT)
	var pe: Basis = Basis(Vector3.UP, fora)
	_ossos.girar("pe_" + l, pe * Basis(Vector3.RIGHT, sola))
	# Com o calcanhar no ar, os dedos continuam no chão.
	_ossos.girar("dedos_" + l, pe * Basis(Vector3.RIGHT, sola * (0.25 if sola < 0.0 else 1.0)))


## Aponta um osso para uma direção, partindo da direção que ele tem em repouso.
func _apontar(nome: String, seguinte: String, direcao: Vector3, dobra: Vector3, dobra_repouso: Vector3) -> void:
	var antes: Vector3 = _ossos.repouso(seguinte) - _ossos.repouso(nome)
	_ossos.girar(nome, EsqueletoHumano.quadro(direcao, dobra)
		* EsqueletoHumano.quadro(antes, dobra_repouso).inverse())


func _animar_bracos() -> void:
	var esforco: float = _esforco()
	var peito: Basis = _ossos.giro_de("peito")
	for lado: int in 2:
		var l: String = EsqueletoHumano.LADOS[lado]
		var x: float = -1.0 if lado == 0 else 1.0
		# Cada braço acompanha a perna do lado oposto.
		var balanco: float = -cos((_fase + 0.5 * lado) * TAU) * _intensidade * lerpf(0.36, 0.8, esforco)
		var frente: float = lerpf(lerpf(0.04 + balanco - 0.1 * esforco, 0.75, _guarda), 0.5, _ar)
		var abre: float = lerpf(lerpf(0.17, 0.12, esforco), 0.3, maxf(_guarda, _ar))
		var cotovelo: float = lerpf(lerpf(0.28 + 0.25 * maxf(balanco, 0.0), 1.45, esforco), 1.75, _guarda)
		cotovelo += 0.35 * _agachamento * (1.0 - _guarda)
		frente += 0.35 * _agachamento * (1.0 - _guarda)
		var giro: Basis = peito * Basis(Vector3.BACK, abre * x) * Basis(
			Vector3.UP, lerpf(0.12, 0.45, maxf(esforco, _guarda)) * x)
		var dobra: Vector3 = giro * Vector3.RIGHT
		var braco: Vector3 = (giro * Vector3.DOWN).rotated(dobra, frente)
		var antebraco: Vector3 = braco.rotated(dobra, cotovelo)
		var ombro: Vector3 = _ossos.repouso("braco_" + l)
		var dobra_repouso: Vector3 = (_ossos.repouso("antebraco_" + l) - ombro).cross(
			_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
		# O ombro desce um pouco: no modelo os braços estão abertos.
		_ossos.girar("ombro_" + l, peito * Basis(Vector3.BACK, (-0.10 + 0.12 * _guarda) * x))
		_apontar("braco_" + l, "antebraco_" + l, braco, dobra, dobra_repouso)
		_apontar("antebraco_" + l, "mao_" + l, antebraco, dobra, dobra_repouso)
		_ossos.girar("mao_" + l, _ossos.giro_de("antebraco_" + l))
		_ossos.fechar_mao(lado, lerpf(0.22 + 0.4 * esforco, 0.95, _guarda))


func _piscar(delta: float) -> void:
	_piscada -= delta
	if _piscada < -0.16:
		_piscada = randf_range(1.8, 5.5)
	var fechado: float = sin(clampf(-_piscada / 0.16, 0.0, 1.0) * PI)
	for l: String in EsqueletoHumano.LADOS:
		_ossos.esqueleto.set_bone_pose_rotation(_ossos.osso("palpebra_" + l),
			Quaternion(Vector3.RIGHT, -0.02 - 0.45 * fechado))
