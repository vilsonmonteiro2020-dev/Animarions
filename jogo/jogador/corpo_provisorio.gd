class_name CorpoProvisorio
extends Node3D
## Personagem provisório, montado com formas simples e animado por cálculo.
##
## Será trocado por um modelo com esqueleto e animações (veja ASSETS_NEEDED.md).
## O modelo novo só precisa ter as funções iniciar() e definir_visivel().

const COXA: float = 0.44
const CANELA: float = 0.44
const ALTURA_QUADRIL: float = 0.9
const VELOCIDADE_GIRO: float = 12.0

const COR_PELE: Color = Color(0.72, 0.53, 0.43)
const COR_ROUPA: Color = Color(0.52, 0.63, 0.66)
const COR_CABELO: Color = Color(0.13, 0.1, 0.08)

var _jogador: Jogador
var _fase: float = 0.0
var _agachamento: float = 0.0
var _guarda: float = 0.0
var _intensidade: float = 0.0
var _visivel: bool = true
var _malhas: Array[MeshInstance3D] = []

var _quadril: Node3D
var _tronco: Node3D
var _cabeca: Node3D
var _coxas: Array[Node3D] = []
var _canelas: Array[Node3D] = []
var _pes: Array[Node3D] = []
var _bracos: Array[Node3D] = []
var _antebracos: Array[Node3D] = []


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
	_montar()


func _process(delta: float) -> void:
	_girar(delta)
	var suave: float = 1.0 - exp(-10.0 * delta)
	_agachamento = lerpf(_agachamento, 1.0 if _jogador.agachado else 0.0, suave)
	_guarda = lerpf(_guarda, 1.0 if _jogador.mirando else 0.0, suave)
	_animar_pernas(delta, suave)
	_animar_tronco()


func _girar(delta: float) -> void:
	var camera: CameraJogador = _jogador.camera
	var alvo: float = rotation.y
	if camera.em_primeira_pessoa() or _jogador.mirando:
		alvo = camera.guinada
	elif _jogador.velocidade_no_chao() > 0.3:
		alvo = atan2(-_jogador.velocity.x, -_jogador.velocity.z)
	rotation.y = lerp_angle(rotation.y, alvo, 1.0 - exp(-VELOCIDADE_GIRO * delta))


func _animar_pernas(delta: float, suave: float) -> void:
	var velocidade: float = _jogador.velocidade_no_chao()
	var no_ar: bool = not _jogador.is_on_floor()
	_intensidade = lerpf(_intensidade, 0.0 if no_ar else minf(velocidade / 1.2, 1.0), suave)
	# Passada mais longa ao correr; a fase segue a distância, então o pé não patina.
	var passada: float = clampf(0.75 + velocidade * 0.28, 0.7, 2.2)
	_fase = fmod(_fase + velocidade * delta / passada, 1.0)

	var altura: float = lerpf(ALTURA_QUADRIL, 0.5, _agachamento)
	altura -= 0.03 * _intensidade * (0.5 + 0.5 * cos(_fase * TAU * 2.0))
	_quadril.position.y = altura

	var direcao: Vector3 = global_basis.inverse() * Vector3(
		_jogador.velocity.x, 0.0, _jogador.velocity.z)
	direcao = direcao.normalized()
	for lado: int in 2:
		var fase_pe: float = fmod(_fase + 0.5 * lado, 1.0)
		var avanco: float
		var elevacao: float = 0.0
		if fase_pe < 0.5:
			avanco = lerpf(0.5, -0.5, fase_pe * 2.0)
		else:
			var voo: float = (fase_pe - 0.5) * 2.0
			avanco = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, voo))
			elevacao = sin(voo * PI) * (0.08 + 0.045 * velocidade)
		var alvo: Vector3 = direcao * avanco * passada * 0.5 * _intensidade
		alvo.y = -altura + 0.07 + elevacao * _intensidade
		if no_ar:
			alvo = Vector3(0.0, -0.7, -0.15 + 0.3 * lado)
		# Agachado, um pé fica à frente do outro.
		alvo.z += _agachamento * (0.16 if lado == 0 else -0.16) * (1.0 - _intensidade)
		_dobrar_perna(lado, alvo)


## Calcula os ângulos de coxa e joelho para o pé alcançar o alvo (relativo ao quadril).
func _dobrar_perna(lado: int, alvo: Vector3) -> void:
	var distancia: float = clampf(alvo.length(), 0.15, COXA + CANELA - 0.005)
	var para_baixo: Vector3 = alvo.normalized()
	var eixo_x: Vector3 = para_baixo.cross(Vector3.FORWARD).normalized()
	var base: Basis = Basis(eixo_x, -para_baixo, eixo_x.cross(-para_baixo))
	var angulo_coxa: float = acos(clampf(
		(COXA * COXA + distancia * distancia - CANELA * CANELA) / (2.0 * COXA * distancia), -1.0, 1.0))
	var angulo_joelho: float = PI - acos(clampf(
		(COXA * COXA + CANELA * CANELA - distancia * distancia) / (2.0 * COXA * CANELA), -1.0, 1.0))
	_coxas[lado].basis = base * Basis(Vector3.RIGHT, angulo_coxa)
	_canelas[lado].rotation.x = -angulo_joelho
	# Mantém a sola quase paralela ao chão.
	_pes[lado].basis = (_coxas[lado].basis * _canelas[lado].basis).inverse()


func _animar_tronco() -> void:
	var ritmo: float = sin(_fase * TAU)
	var respiracao: float = sin(Time.get_ticks_msec() * 0.0016) * 0.012
	var esforco: float = clampf(_jogador.velocidade_no_chao() / 5.4, 0.0, 1.0) * _intensidade
	_tronco.rotation = Vector3(
		-0.06 - 0.16 * esforco - 0.5 * _agachamento + respiracao, 0.07 * ritmo * _intensidade, 0.0)
	_cabeca.rotation.x = (-_tronco.rotation.x
		+ clampf(_jogador.camera.inclinacao, -0.7, 0.7) * 0.6)
	for lado: int in 2:
		var sinal: float = 1.0 if lado == 0 else -1.0
		var balanco: float = ritmo * sinal * lerpf(0.25, 0.85, esforco) * _intensidade
		var solto: Vector3 = Vector3(balanco + 0.45 * _agachamento, 0.0, -0.12 * sinal)
		var guarda: Vector3 = Vector3(0.65, 0.3 * sinal, 0.0)
		_bracos[lado].rotation = solto.lerp(guarda, _guarda)
		_antebracos[lado].rotation.x = lerpf(lerpf(0.2, 1.4, esforco), 1.15, _guarda)


func _montar() -> void:
	var pele: StandardMaterial3D = _material(COR_PELE, 0.65)
	var roupa: StandardMaterial3D = _material(COR_ROUPA, 0.95)
	var cabelo: StandardMaterial3D = _material(COR_CABELO, 0.9)

	_quadril = _no(self, Vector3(0.0, ALTURA_QUADRIL, 0.0))
	_malha(_quadril, _capsula_malha(0.15, 0.34), roupa, Vector3.ZERO, Vector3(1.0, 0.8, 0.75))
	_tronco = _no(_quadril, Vector3(0.0, 0.05, 0.0))
	# A camisola de hospital: larga embaixo, justa nos ombros.
	_malha(_tronco, _cone(0.165, 0.2, 0.5), roupa, Vector3(0.0, 0.2, 0.0), Vector3(1.0, 1.0, 0.68))
	_malha(_tronco, _capsula_malha(0.12, 0.42), roupa, Vector3(0.0, 0.42, 0.0),
		Vector3(1.0, 1.0, 0.72), Vector3(0.0, 0.0, PI * 0.5))
	_malha(_quadril, _cone(0.19, 0.235, 0.3), roupa, Vector3(0.0, -0.1, 0.0), Vector3(1.0, 1.0, 0.8))

	_malha(_tronco, _cone(0.05, 0.06, 0.14), pele, Vector3(0.0, 0.54, 0.0))
	_cabeca = _no(_tronco, Vector3(0.0, 0.6, 0.0))
	_malha(_cabeca, _esfera(0.105), pele, Vector3(0.0, 0.1, -0.01), Vector3(0.86, 1.18, 1.0))
	_malha(_cabeca, _esfera(0.11), cabelo, Vector3(0.0, 0.135, 0.018), Vector3(0.9, 1.05, 0.98))
	_malha(_cabeca, _esfera(0.018), pele, Vector3(0.0, 0.085, -0.115), Vector3(0.8, 1.4, 1.0))

	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var coxa: Node3D = _no(_quadril, Vector3(0.095 * x, 0.0, 0.0))
		_malha(coxa, _cone(0.078, 0.055, COXA), pele, Vector3(0.0, -COXA * 0.5, 0.0))
		var canela: Node3D = _no(coxa, Vector3(0.0, -COXA, 0.0))
		_malha(canela, _esfera(0.056), pele, Vector3.ZERO)
		_malha(canela, _cone(0.056, 0.036, CANELA), pele, Vector3(0.0, -CANELA * 0.5, 0.0))
		var pe: Node3D = _no(canela, Vector3(0.0, -CANELA, 0.0))
		_malha(pe, _capsula_malha(0.042, 0.24), pele, Vector3(0.0, -0.028, -0.06),
			Vector3(1.0, 1.0, 0.9), Vector3(PI * 0.5, 0.0, 0.0))
		_coxas.append(coxa)
		_canelas.append(canela)
		_pes.append(pe)

		var braco: Node3D = _no(_tronco, Vector3(0.2 * x, 0.43, 0.0))
		_malha(braco, _cone(0.075, 0.07, 0.2), roupa, Vector3(0.0, -0.08, 0.0))
		_malha(braco, _cone(0.045, 0.038, 0.28), pele, Vector3(0.0, -0.15, 0.0))
		var antebraco: Node3D = _no(braco, Vector3(0.0, -0.29, 0.0))
		_malha(antebraco, _esfera(0.039), pele, Vector3.ZERO)
		_malha(antebraco, _cone(0.038, 0.027, 0.25), pele, Vector3(0.0, -0.125, 0.0))
		_malha(antebraco, _capsula_malha(0.035, 0.15), pele, Vector3(0.0, -0.3, 0.0),
			Vector3(0.65, 1.0, 1.1))
		_bracos.append(braco)
		_antebracos.append(antebraco)


func _no(pai: Node3D, posicao: Vector3) -> Node3D:
	var novo: Node3D = Node3D.new()
	novo.position = posicao
	pai.add_child(novo)
	return novo


func _malha(pai: Node3D, forma: Mesh, material: Material, posicao: Vector3,
		escala: Vector3 = Vector3.ONE, giro: Vector3 = Vector3.ZERO) -> void:
	var novo: MeshInstance3D = MeshInstance3D.new()
	novo.mesh = forma
	novo.material_override = material
	novo.transform = Transform3D(Basis.from_euler(giro), posicao)
	# A escala vale nos eixos do personagem, não nos da peça girada.
	novo.basis = Basis.from_scale(escala) * novo.basis
	pai.add_child(novo)
	_malhas.append(novo)


func _material(cor: Color, aspereza: float) -> StandardMaterial3D:
	var novo: StandardMaterial3D = StandardMaterial3D.new()
	novo.albedo_color = cor
	novo.roughness = aspereza
	return novo


func _cone(raio_topo: float, raio_base: float, altura: float) -> CylinderMesh:
	var forma: CylinderMesh = CylinderMesh.new()
	forma.top_radius = raio_topo
	forma.bottom_radius = raio_base
	forma.height = altura
	forma.radial_segments = 14
	forma.rings = 1
	return forma


func _capsula_malha(raio: float, altura: float) -> CapsuleMesh:
	var forma: CapsuleMesh = CapsuleMesh.new()
	forma.radius = raio
	forma.height = altura
	forma.radial_segments = 14
	forma.rings = 4
	return forma


func _esfera(raio: float) -> SphereMesh:
	var forma: SphereMesh = SphereMesh.new()
	forma.radius = raio
	forma.height = raio * 2.0
	forma.radial_segments = 16
	forma.rings = 8
	return forma
