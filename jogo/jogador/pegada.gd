class_name Pegada
extends RefCounted
## Como uma mão segura um objeto: a palma encosta, cada dedo dobra junta por junta até tocar a
## superfície e o polegar fecha pelo outro lado. Calculado uma vez, com a mão em repouso.

enum Forma {CILINDRO, CAIXA}

## Da pele da palma aos ossos, e meia grossura de cada parte do dedo (m).
const PALMA: float = 0.0135
const DEDO: Array[float] = [0.0088, 0.0078, 0.0066]
const POLEGAR: Array[float] = [0.0115, 0.0100, 0.0085]
const PASSO: float = 0.05
const LIMITE: Array[float] = [1.50, 1.80, 1.15]

## Do espaço do objeto (centro, X comprido, Y para fora da palma) para a mão em repouso.
var lugar: Transform3D
var dedos: Array[Array] = []
var polegar: Array[Quaternion] = []

var _ossos: EsqueletoHumano
var _lado: int
var _forma: Forma
var _meio: Vector3


## meio: metade das medidas. X corre do mínimo para o indicador, Y sai da palma, Z segue os dedos.
## recuo: quanto o centro fica para trás da base dos dedos, em direção ao pulso.
func _init(ossos: EsqueletoHumano, lado: int, forma: Forma, meio: Vector3, recuo: float = 0.010) -> void:
	_ossos = ossos
	_lado = lado
	_forma = forma
	_meio = meio
	var l: String = EsqueletoHumano.LADOS[lado]
	var base: Vector3 = (ossos.repouso("dedo21_" + l) + ossos.repouso("dedo31_" + l)
		+ ossos.repouso("dedo41_" + l) + ossos.repouso("dedo51_" + l)) * 0.25
	var x: Vector3 = (ossos.repouso("dedo21_" + l) - ossos.repouso("dedo51_" + l)).normalized()
	var frente: Vector3 = base - ossos.repouso("mao_" + l)
	frente = (frente - x * frente.dot(x)).normalized()
	var fora: Vector3 = frente.cross(x)
	if fora.dot(ossos.lugar_do_cabo(lado).origin - base) < 0.0:
		fora = -fora
	# Eixos de mão direita ou esquerda: Z muda de sinal para a base continuar destra.
	lugar = Transform3D(Basis(x, fora, x.cross(fora)), base - frente * recuo + fora * (PALMA + meio.y))
	for dedo: int in range(2, 6):
		dedos.append(_fechar(dedo))
	polegar = _fechar_polegar(frente, fora)


## Leva os dedos do que estiverem fazendo até a pegada.
func aplicar(peso: float) -> void:
	if peso <= 0.0:
		return
	var l: String = EsqueletoHumano.LADOS[_lado]
	for dedo: int in range(1, 6):
		for junta: int in 3:
			var osso: int = _ossos.osso("dedo%d%d_%s" % [dedo, junta + 1, l])
			var ate: Quaternion = polegar[junta] if dedo == 1 else dedos[dedo - 2][junta]
			_ossos.esqueleto.set_bone_pose_rotation(osso,
				_ossos.esqueleto.get_bone_pose_rotation(osso).slerp(ate, minf(peso, 1.0)))


## Onde o objeto está agora, no espaço do esqueleto.
func agora() -> Transform3D:
	var osso: int = _ossos.osso("mao_" + EsqueletoHumano.LADOS[_lado])
	return (_ossos.esqueleto.get_bone_global_pose(osso)
		* _ossos.esqueleto.get_bone_global_rest(osso).affine_inverse() * lugar)


## Distância até a superfície do objeto; negativa dentro dele.
func distancia(ponto: Vector3) -> float:
	var p: Vector3 = (lugar.affine_inverse() * ponto).abs()
	if _forma == Forma.CILINDRO:
		return maxf(Vector2(p.y, p.z).length() - _meio.y, p.x - _meio.x)
	# Quina arredondada, como a de uma caixa de papelão usada.
	var fora: Vector3 = p - _meio + Vector3.ONE * 0.003
	return Vector3(maxf(fora.x, 0.0), maxf(fora.y, 0.0), maxf(fora.z, 0.0)).length() + minf(
		maxf(fora.x, maxf(fora.y, fora.z)), 0.0) - 0.003


func _fechar(dedo: int) -> Array[Quaternion]:
	var giros: Array[Quaternion] = []
	var angulos: Array[float] = [-0.25, 0.0, 0.0]
	for junta: int in 3:
		giros.append(_giro(dedo, junta, angulos[junta]))
	for junta: int in 3:
		while angulos[junta] < LIMITE[junta]:
			var novo: Quaternion = _giro(dedo, junta, angulos[junta] + PASSO)
			var antes: Quaternion = giros[junta]
			giros[junta] = novo
			if _encosta(dedo, junta, giros):
				giros[junta] = antes
				break
			angulos[junta] += PASSO
	return giros


func _giro(dedo: int, junta: int, angulo: float) -> Quaternion:
	return _ossos.giro_do_dedo(_lado, dedo, junta, angulo / EsqueletoHumano.DOBRA_DEDO[junta])


func _encosta(dedo: int, de_junta: int, giros: Array[Quaternion]) -> bool:
	var pontos: Array[Vector3] = _ossos.seguir(_lado, dedo, giros)
	for parte: int in range(de_junta, 3):
		for passo: float in [0.35, 0.7, 1.0]:
			if distancia(pontos[parte].lerp(pontos[parte + 1], passo)) < DEDO[parte]:
				return true
	return false


## Tenta pousar o polegar em vários pontos do lado oposto e fica com o que melhor encosta sem entrar.
func _fechar_polegar(frente: Vector3, fora: Vector3) -> Array[Quaternion]:
	var l: String = EsqueletoHumano.LADOS[_lado]
	var x: Vector3 = lugar.basis.x
	var altura: float = (_ossos.repouso("dedo21_" + l) - lugar.origin).dot(x)
	var melhor: Array[Quaternion] = []
	var menor: float = INF
	for grau: float in [15.0, 40.0, 65.0, 90.0, 115.0]:
		var rumo: Vector3 = -frente * cos(deg_to_rad(grau)) + fora * sin(deg_to_rad(grau))
		var alvo: Vector3 = lugar.origin + x * clampf(altura + 0.004, -_meio.x, _meio.x)
		while distancia(alvo) < POLEGAR[2]:
			alvo += rumo * 0.002
		var giros: Array[Quaternion] = _ossos.levar_polegar(_lado, alvo, 12)
		var pontos: Array[Vector3] = _ossos.seguir(_lado, 1, giros)
		var custo: float = pontos[3].distance_to(alvo)
		for parte: int in 3:
			for passo: float in [0.5, 1.0]:
				custo += 3.0 * maxf(POLEGAR[parte] - distancia(pontos[parte].lerp(pontos[parte + 1], passo)), 0.0)
		if custo < menor:
			menor = custo
			melhor = giros
	return melhor
