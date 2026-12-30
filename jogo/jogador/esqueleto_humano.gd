class_name EsqueletoHumano
extends RefCounted
## Pose de um corpo humano, osso por osso, com direções no espaço do personagem.
##
## Os ossos do modelo nascem alinhados com os eixos do personagem (frente = -Z). Por isso dá
## para dizer "o braço aponta para baixo" sem conhecer os eixos de cada osso.

const LADOS: Array[String] = ["L", "R"]
const CENA: String = "res://jogador/personagem/personagem.glb"

var esqueleto: Skeleton3D
## Altura do tornozelo e do quadril com o corpo em pé.
var tornozelo: float
var quadril_solo: float
var _coxa: float
var _canela: float
var _giros: Array[Basis] = []


func _init(alvo: Skeleton3D) -> void:
	esqueleto = alvo
	_giros.resize(alvo.get_bone_count())
	_giros.fill(Basis.IDENTITY)
	_coxa = repouso("coxa_L").distance_to(repouso("canela_L"))
	_canela = repouso("canela_L").distance_to(repouso("pe_L"))
	tornozelo = repouso("pe_L").y
	quadril_solo = (_coxa + _canela) * 0.985 + tornozelo + repouso("quadril").y - repouso("coxa_L").y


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
	var l: String = LADOS[lado]
	var nos_dos_dedos: Vector3 = (repouso("dedo51_" + l) - repouso("dedo21_" + l)).normalized()
	var sinal: float = 1.0 if lado == 0 else -1.0
	for dedo: int in range(2, 6):
		for junta: int in range(1, 4):
			var angulo: float = quanto * ([1.25, 1.6, 1.0][junta - 1] as float) + 0.03 * dedo * (1.0 - quanto)
			esqueleto.set_bone_pose_rotation(osso("dedo%d%d_%s" % [dedo, junta, l]),
				Quaternion(nos_dos_dedos, angulo * sinal))
	# O polegar deita na direção dos outros dedos e depois cruza por cima deles.
	var polegar: Vector3 = repouso("dedo12_" + l) - repouso("dedo11_" + l)
	var dedos: Vector3 = repouso("dedo31_" + l) - repouso("mao_" + l)
	var cruzar: Vector3 = polegar.cross(dedos).normalized()
	esqueleto.set_bone_pose_rotation(osso("dedo11_" + l),
		Quaternion(nos_dos_dedos, 0.75 * quanto * sinal) * Quaternion(cruzar, 0.45 * quanto))
	esqueleto.set_bone_pose_rotation(osso("dedo12_" + l), Quaternion(cruzar, 0.8 * quanto))
	esqueleto.set_bone_pose_rotation(osso("dedo13_" + l), Quaternion(cruzar, 0.9 * quanto))
