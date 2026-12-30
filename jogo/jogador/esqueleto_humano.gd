class_name EsqueletoHumano
extends RefCounted
## Pose de um corpo humano, osso por osso, com direções no espaço do personagem.
##
## Os ossos do modelo nascem alinhados com os eixos do personagem (frente = -Z). Por isso dá
## para dizer "o braço aponta para baixo" sem conhecer os eixos de cada osso.

const LADOS: Array[String] = ["L", "R"]
## Quanto cada junta do dedo dobra com o punho fechado, em radianos.
const DOBRA_DEDO: Array[float] = [1.40, 1.75, 1.05]
## Fechamento dos dedos em volta de um cabo; 1 é o punho.
const FECHO_CABO: float = 0.80
const GROSSURA_DEDO: float = 0.016
const LIMITE_POLEGAR: Array[float] = [0.75, 0.95, 1.1]
const CENA: String = "res://jogador/personagem/personagem.glb"

var esqueleto: Skeleton3D
## Altura do tornozelo e do quadril com o corpo em pé.
var tornozelo: float
var quadril_solo: float
var _coxa: float
var _canela: float
var _giros: Array[Basis] = []
var _polegar_solto: Array[Array] = []
var _polegar_no_cabo: Array[Array] = []
var _polegar_no_punho: Array[Array] = []


func _init(alvo: Skeleton3D) -> void:
	esqueleto = alvo
	PulsoMacio.por(alvo)
	_giros.resize(alvo.get_bone_count())
	_giros.fill(Basis.IDENTITY)
	_coxa = repouso("coxa_L").distance_to(repouso("canela_L"))
	_canela = repouso("canela_L").distance_to(repouso("pe_L"))
	tornozelo = repouso("pe_L").y
	quadril_solo = (_coxa + _canela) * 0.985 + tornozelo + repouso("quadril").y - repouso("coxa_L").y
	for lado: int in 2:
		_polegar_solto.append(_soltar_polegar(lado))
		_polegar_no_cabo.append(_fechar_polegar(lado, FECHO_CABO))
		_polegar_no_punho.append(_fechar_polegar(lado, 1.0))


## Põe em cada malha o material de mesmo nome. Devolve as malhas pelo nome.
static func vestir(modelo: Node) -> Dictionary[String, MeshInstance3D]:
	var malhas: Dictionary[String, MeshInstance3D] = {}
	var materiais: Dictionary[String, String] = {"cabeca": "pele", "bracos": "pele", "relogio": "botas"}
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no as MeshInstance3D
		var nome: String = String(malha.name).trim_prefix("malha_")
		malha.material_override = load("res://jogador/personagem/%s.tres" % materiais.get(nome, nome)) as Material
		malhas[nome] = malha
	return malhas


func osso(nome: String) -> int:
	return esqueleto.find_bone(nome)


## Posição da junta com o corpo em repouso.
func repouso(nome: String) -> Vector3:
	return esqueleto.get_bone_global_rest(osso(nome)).origin


## Vira um osso para um giro dado no espaço do personagem. O osso pai precisa vir antes.
func girar(nome: String, giro: Basis) -> void:
	var indice: int = osso(nome)
	var pai: int = esqueleto.get_bone_parent(indice)
	var giro_pai: Basis = Basis.IDENTITY if pai < 0 else _giros[pai]
	_giros[indice] = giro
	esqueleto.set_bone_pose_rotation(indice, (giro_pai.inverse() * giro).get_rotation_quaternion())


func giro_de(nome: String) -> Basis:
	return _giros[osso(nome)]


## Base que olha por uma direção, com um eixo de dobra. Serve para comparar duas poses.
static func quadro(direcao: Vector3, dobra: Vector3) -> Basis:
	var y: Vector3 = -direcao.normalized()
	var x: Vector3 = (dobra - y * dobra.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Aponta um osso para uma direção, partindo da direção que ele tem em repouso.
func apontar(nome: String, seguinte: String, direcao: Vector3, dobra: Vector3, dobra_repouso: Vector3) -> void:
	var antes: Vector3 = repouso(seguinte) - repouso(nome)
	girar(nome, quadro(direcao, dobra) * quadro(antes, dobra_repouso).inverse())


## Calcula coxa e joelho para o tornozelo alcançar o alvo, em metros a partir dos pés.
## abre vira o joelho e a ponta do pé para fora (radianos).
func dobrar_perna(lado: int, alvo: Vector3, sola: float, abre: float) -> void:
	var l: String = LADOS[lado]
	var junta: Vector3 = esqueleto.get_bone_pose_position(osso("quadril")) + giro_de("quadril") * (
		repouso("coxa_" + l) - repouso("quadril"))
	var ate: Vector3 = alvo - junta
	var distancia: float = clampf(ate.length(), 0.2, (_coxa + _canela) * 0.998)
	var direcao: Vector3 = ate.normalized()
	var fora: float = -abre if lado == 1 else abre
	var dobra: Vector3 = Basis(Vector3.UP, fora) * Vector3.RIGHT
	dobra = (dobra - direcao * dobra.dot(direcao)).normalized()
	var angulo: float = acos(clampf((_coxa * _coxa + distancia * distancia - _canela * _canela)
		/ (2.0 * _coxa * distancia), -1.0, 1.0))
	var coxa: Vector3 = direcao.rotated(dobra, angulo)
	var canela: Vector3 = direcao * distancia - coxa * _coxa
	apontar("coxa_" + l, "canela_" + l, coxa, dobra, Vector3.RIGHT)
	apontar("canela_" + l, "pe_" + l, canela, dobra, Vector3.RIGHT)
	var pe: Basis = Basis(Vector3.UP, fora)
	girar("pe_" + l, pe * Basis(Vector3.RIGHT, sola))
	# Com o calcanhar no ar, os dedos continuam no chão.
	girar("dedos_" + l, pe * Basis(Vector3.RIGHT, sola * (0.25 if sola < 0.0 else 1.0)))


## Fecha os dedos: 0 é a mão relaxada do modelo, 1 é o punho fechado.
func fechar_mao(lado: int, quanto: float) -> void:
	dobrar_dedos(lado, [quanto, quanto, quanto, quanto], quanto)


## Fecha cada dedo por conta própria: indicador, médio, anelar e mínimo; o polegar à parte.
func dobrar_dedos(lado: int, dedos_fechados: Array[float], polegar_fechado: float) -> void:
	var l: String = LADOS[lado]
	for dedo: int in range(2, 6):
		for junta: int in 3:
			esqueleto.set_bone_pose_rotation(osso("dedo%d%d_%s" % [dedo, junta + 1, l]),
				giro_do_dedo(lado, dedo, junta, dedos_fechados[dedo - 2]))
	# O polegar tem dois jeitos de fechar: em volta de um cabo ou por cima do punho.
	var aperto: float = clampf(inverse_lerp(FECHO_CABO, 1.0, dedos_fechados[0]), 0.0, 1.0)
	for junta: int in 3:
		var no_cabo: Quaternion = _polegar_no_cabo[lado][junta]
		var no_punho: Quaternion = _polegar_no_punho[lado][junta]
		var solto: Quaternion = _polegar_solto[lado][junta]
		esqueleto.set_bone_pose_rotation(osso("dedo1%d_%s" % [junta + 1, l]),
			solto.slerp(no_cabo.slerp(no_punho, aperto), clampf(polegar_fechado, 0.0, 1.0)))


## Lugar de um cabo dentro da mão fechada, no espaço do modelo em repouso.
## X corre do mínimo para o indicador; Y aponta dos dedos para a palma.
func lugar_do_cabo(lado: int) -> Transform3D:
	var centros: Array[Vector3] = []
	for dedo: int in range(2, 6):
		var juntas: Array[Vector3] = _juntas_do_dedo(lado, dedo, FECHO_CABO)
		centros.append((juntas[0] + juntas[1] + juntas[2] + juntas[3]) * 0.25)
	var x: Vector3 = (centros[0] - centros[3]).normalized()
	var meio: Vector3 = (centros[0] + centros[1] + centros[2] + centros[3]) * 0.25
	var l: String = LADOS[lado]
	var y: Vector3 = repouso("mao_" + l) - meio
	y = (y - x * y.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), meio)


func giro_do_dedo(lado: int, dedo: int, junta: int, quanto: float) -> Quaternion:
	var l: String = LADOS[lado]
	var nos_dos_dedos: Vector3 = (repouso("dedo51_" + l) - repouso("dedo21_" + l)).normalized()
	# Dobradiça perpendicular ao dedo: os nós são inclinados, e sem isto ele torceria em vez de fechar.
	var reto: Vector3 = (repouso("dedo%d3_%s" % [dedo, l]) - repouso("dedo%d1_%s" % [dedo, l])).normalized()
	var dobradica: Vector3 = (nos_dos_dedos - reto * nos_dos_dedos.dot(reto)).normalized()
	var angulo: float = quanto * DOBRA_DEDO[junta] + 0.03 * dedo * (1.0 - quanto)
	return Quaternion(dobradica, angulo * (1.0 if lado == 0 else -1.0))


## As três juntas e a ponta de um dedo dobrado, com a mão em repouso.
func _juntas_do_dedo(lado: int, dedo: int, quanto: float) -> Array[Vector3]:
	var giros: Array[Quaternion] = []
	for junta: int in 3:
		giros.append(giro_do_dedo(lado, dedo, junta, quanto))
	return seguir(lado, dedo, giros)


func seguir(lado: int, dedo: int, giros: Array[Quaternion]) -> Array[Vector3]:
	var l: String = LADOS[lado]
	var r: Array[Vector3] = []
	for junta: int in 3:
		r.append(repouso("dedo%d%d_%s" % [dedo, junta + 1, l]))
	# O esqueleto não guarda a ponta: ela fica um pouco adiante da última junta.
	r.append(r[2] + (r[2] - r[1]) * 0.9)
	var saida: Array[Vector3] = [r[0]]
	var giro: Quaternion = Quaternion.IDENTITY
	for junta: int in 3:
		giro = giro * giros[junta]
		saida.append(saida[junta] + giro * (r[junta + 1] - r[junta]))
	return saida


## Procura como o polegar deve dobrar para a ponta pousar por fora do indicador e do médio.
func _fechar_polegar(lado: int, quanto: float) -> Array[Quaternion]:
	var indicador: Array[Vector3] = _juntas_do_dedo(lado, 2, quanto)
	var medio: Array[Vector3] = _juntas_do_dedo(lado, 3, quanto)
	var miolo: Vector3 = (indicador[0] + indicador[1] + indicador[2] + indicador[3]) * 0.25
	var pouso: Vector3 = (indicador[2] + indicador[3]) * 0.3 + (medio[2] + medio[3]) * 0.2
	var fora: Vector3 = ((indicador[2] + indicador[3]) * 0.5 - miolo).normalized()
	var alvo: Vector3 = pouso + fora * GROSSURA_DEDO
	return levar_polegar(lado, alvo, 24)


## Dobra o polegar até a ponta chegar perto do alvo, com a mão em repouso.
func levar_polegar(lado: int, alvo: Vector3, vezes: int) -> Array[Quaternion]:
	var giros: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
	var parte: Array[float] = [0.35, 0.6, 0.5]
	for vez: int in vezes:
		for junta: int in [2, 1, 0]:
			var pontos: Array[Vector3] = seguir(lado, 1, giros)
			var pai: Quaternion = Quaternion.IDENTITY
			for antes: int in junta:
				pai = pai * giros[antes]
			var de: Vector3 = (pai.inverse() * (pontos[3] - pontos[junta])).normalized()
			var para: Vector3 = (pai.inverse() * (alvo - pontos[junta])).normalized()
			var novo: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(de, para), parte[junta]) * giros[junta]
			# Cada junta tem um limite; passar dele quebraria o dedo.
			var angulo: float = novo.get_angle()
			if angulo > LIMITE_POLEGAR[junta]:
				novo = Quaternion.IDENTITY.slerp(novo, LIMITE_POLEGAR[junta] / angulo)
			giros[junta] = novo.normalized()
	return giros


## Procura como um dedo comprido deve abrir e dobrar para a ponta chegar a um lugar, com a mão em repouso.
func levar_dedo(lado: int, dedo: int, alvo: Vector3) -> Array[Quaternion]:
	var l: String = LADOS[lado]
	var reto: Vector3 = (repouso("dedo%d3_%s" % [dedo, l]) - repouso("dedo%d1_%s" % [dedo, l])).normalized()
	var abre: Vector3 = giro_do_dedo(lado, dedo, 0, 1.0).get_axis().cross(reto).normalized()
	# Abertura para o lado, dobra da base e dobra do meio; a ponta acompanha o meio.
	var melhor: Vector3 = Vector3(0.0, 0.3, 0.5)
	var menor: float = _erro_do_dedo(lado, dedo, abre, melhor, alvo)
	var passo: float = 0.32
	while passo > 0.01:
		var achou: bool = false
		for eixo: int in 3:
			for sinal: float in [-1.0, 1.0]:
				var tenta: Vector3 = melhor
				tenta[eixo] += passo * sinal
				tenta = tenta.clamp(Vector3(-0.35, -0.35, 0.0), Vector3(0.35, 1.4, 1.7))
				var erro: float = _erro_do_dedo(lado, dedo, abre, tenta, alvo)
				if erro < menor:
					menor = erro
					melhor = tenta
					achou = true
		if not achou:
			passo *= 0.5
	return _giros_do_dedo(lado, dedo, abre, melhor)


func _giros_do_dedo(lado: int, dedo: int, abre: Vector3, quanto: Vector3) -> Array[Quaternion]:
	return [Quaternion(abre, quanto.x) * giro_do_dedo(lado, dedo, 0, quanto.y / DOBRA_DEDO[0]),
		giro_do_dedo(lado, dedo, 1, quanto.z / DOBRA_DEDO[1]), giro_do_dedo(lado, dedo, 2, quanto.z * 0.6 / DOBRA_DEDO[2])]


func _erro_do_dedo(lado: int, dedo: int, abre: Vector3, quanto: Vector3, alvo: Vector3) -> float:
	return seguir(lado, dedo, _giros_do_dedo(lado, dedo, abre, quanto))[3].distance_to(alvo) + 0.0015 * absf(quanto.x)


## Mão à vontade: o polegar se afasta um pouco dos outros dedos.
func _soltar_polegar(lado: int) -> Array[Quaternion]:
	var l: String = LADOS[lado]
	var polegar: Vector3 = repouso("dedo12_" + l) - repouso("dedo11_" + l)
	var dedos: Vector3 = repouso("dedo31_" + l) - repouso("mao_" + l)
	var abrir: Vector3 = dedos.cross(polegar).normalized()
	return [Quaternion(abrir, 0.16), Quaternion(abrir, 0.14), Quaternion(abrir, 0.10)]
