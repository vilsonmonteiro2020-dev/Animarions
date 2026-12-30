class_name Gps
extends Node
## O destino marcado no mapa e o caminho até ele pelas estradas. Quem mostra é a TelaMapa e o MiniMapa.

signal mudou
signal chegou

const INTERVALO: float = 0.12
## Saiu da rota por tantos metros a mais que ao calcular: refaz.
const DESVIO: float = 22.0
const ENTRE_CONTAS: float = 1.5
const CHEGADA: float = 12.0
## De carro nem sempre dá para encostar.
const CHEGADA_DE_CARRO: float = 20.0
## Curva só se avisa em cruzamento, e se dobra mais que isto (graus).
const DOBRA: float = 35.0
## Distância de cada lado do cruzamento em que se mede para onde a estrada vai.
const BRACO: float = 14.0

var jogador: Jogador
var ativo: bool = false
var destino: Vector2 = Vector2.ZERO
## O que ainda falta percorrer, do jogador ao destino. O último trecho pode ser fora da estrada.
var rota: PackedVector2Array = []
## Metros que faltam.
var falta: float = 0.0
## A próxima curva: metros até ela, e o lado (-1 esquerda, 1 direita, 0 nenhuma).
var ate_a_curva: float = 0.0
var lado_da_curva: int = 0

var _inteira: PackedVector2Array = []
var _curvas: Array[Array] = []
var _espera: float = 0.0
var _desde_a_conta: float = 0.0
var _folga: float = 0.0


func _process(delta: float) -> void:
	if not ativo:
		return
	_espera -= delta
	_desde_a_conta += delta
	if _espera <= 0.0:
		_espera = INTERVALO
		_acompanhar()


## Água e fora do mapa não servem de destino: vale a estrada mais próxima.
func marcar(onde: Vector2) -> void:
	var ponto: Vector3 = Vector3(onde.x, 0.0, onde.y)
	if PlantaCidade.solo_em(ponto) in [0, 7]:
		ponto = PlantaCidade.na_rua_mais_perto(ponto)
	destino = Vector2(ponto.x, ponto.z)
	ativo = true
	_calcular()
	mudou.emit()


func apagar() -> void:
	ativo = false
	rota = []
	_inteira = []
	_curvas.clear()
	falta = 0.0
	lado_da_curva = 0
	mudou.emit()


func _aqui() -> Vector2:
	return Vector2(jogador.global_position.x, jogador.global_position.z)


func _calcular() -> void:
	_desde_a_conta = 0.0
	var eu: Vector2 = _aqui()
	_inteira = []
	_curvas.clear()
	var direto: float = eu.distance_to(destino)
	var pela_rua: PackedVector2Array = [eu]
	for ponto: Vector3 in PlantaCidade.rota(jogador.global_position, Vector3(destino.x, 0.0, destino.y)):
		pela_rua.append(Vector2(ponto.x, ponto.z))
	pela_rua.append(destino)
	# Se está logo ali, ou se ir até a estrada já é mais longe que ir direto, não faz sentido dar a volta.
	if direto < 30.0 or eu.distance_to(pela_rua[1]) + destino.distance_to(pela_rua[-2]) > direto:
		_inteira = [eu, destino]
	else:
		for ponto: Vector2 in pela_rua:
			if _inteira.is_empty() or _inteira[-1].distance_to(ponto) > 0.5:
				_inteira.append(ponto)
		_inteira[-1] = destino
	_achar_curvas()
	_folga = 0.0
	_seguir()
	_folga = _longe_da_rota(eu)


func _acompanhar() -> void:
	var eu: Vector2 = _aqui()
	if eu.distance_to(destino) < (CHEGADA if jogador.dirigindo == null else CHEGADA_DE_CARRO):
		apagar()
		chegou.emit()
		return
	if _desde_a_conta > ENTRE_CONTAS and _longe_da_rota(eu) > _folga + DESVIO:
		_calcular()
	else:
		_seguir()


## A distância até a parte de estrada: ainda a caminho dela, andar em qualquer direção não é desvio.
func _longe_da_rota(eu: Vector2) -> float:
	var menor: float = INF
	for vez: int in range(1, _inteira.size()):
		menor = minf(menor, Geometry2D.get_closest_point_to_segment(eu, _inteira[vez - 1], _inteira[vez]).distance_to(eu))
	return menor


## Corta o que já ficou para trás.
func _seguir() -> void:
	var eu: Vector2 = _aqui()
	var melhor: int = 1
	var perto: Vector2 = eu
	var menor: float = INF
	for vez: int in range(1, _inteira.size()):
		var ponto: Vector2 = Geometry2D.get_closest_point_to_segment(eu, _inteira[vez - 1], _inteira[vez])
		if ponto.distance_to(eu) < menor - 0.01:
			menor = ponto.distance_to(eu)
			perto = ponto
			melhor = vez
	rota = [perto]
	rota.append_array(_inteira.slice(melhor))
	falta = eu.distance_to(perto)
	for vez: int in range(1, rota.size()):
		falta += rota[vez - 1].distance_to(rota[vez])
	lado_da_curva = 0
	for curva: Array in _curvas:
		if curva[0] as int >= melhor:
			lado_da_curva = curva[1]
			ate_a_curva = perto.distance_to(_inteira[melhor])
			for vez: int in range(melhor, curva[0] as int):
				ate_a_curva += _inteira[vez].distance_to(_inteira[vez + 1])
			break


func _achar_curvas() -> void:
	for vez: int in range(1, _inteira.size() - 1):
		if not PlantaCidade.e_cruzamento(_inteira[vez]):
			continue
		var antes: Vector2 = _inteira[vez] - _a_metros(vez, -1)
		var depois: Vector2 = _a_metros(vez, 1) - _inteira[vez]
		var dobra: float = rad_to_deg(antes.angle_to(depois))
		if absf(dobra) > DOBRA:
			_curvas.append([vez, 1 if dobra > 0.0 else -1])


func _a_metros(de: int, passo: int) -> Vector2:
	var resta: float = BRACO
	var qual: int = de
	while qual + passo >= 0 and qual + passo < _inteira.size():
		var trecho: float = _inteira[qual].distance_to(_inteira[qual + passo])
		if trecho >= resta:
			return _inteira[qual].move_toward(_inteira[qual + passo], resta)
		resta -= trecho
		qual += passo
	return _inteira[qual]


## "850 m" ou "1,4 km".
static func em_texto(metros: float) -> String:
	if metros < 995.0:
		return "%d m" % (roundi(metros / 10.0) * 10)
	return ("%.1f km" % (metros / 1000.0)).replace(".", ",")
