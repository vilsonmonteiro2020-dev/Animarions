class_name HordaCidade
extends Horda
## Os mortos da cidade inteira. Só quem está perto do jogador tem corpo e pensa de verdade.
##
## Longe, cada um é uma ficha que anda em linha reta pelas ruas, alguns por vez. Barulho alto os atrai,
## e de tempos em tempos um bando atravessa a cidade.

const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")
const CORREDOR: DadosZumbi = preload("res://zumbis/corredor.tres")
const RASTEJANTE: DadosZumbi = preload("res://zumbis/rastejante.tres")
const BLINDADO: DadosZumbi = preload("res://zumbis/blindado.tres")
const GRITADOR: DadosZumbi = preload("res://zumbis/gritador.tres")
## As fichas são divididas em turnos, um por vez a cada meio segundo.
const TURNOS: int = 6
const PASSO_LONGE: float = 0.75
## Só barulho deste tamanho chega a quem está longe (m).
const BARULHO_ALTO: float = 24.0
const LONGE_OUVE: float = 1.8
const TAMANHO_DO_BANDO: Array[int] = [8, 12, 16]
const ENTRE_BANDOS: Vector2 = Vector2(200.0, 380.0)


class Marcha:
	var ficha: Ficha
	var rota: PackedVector3Array
	var desvio: Vector3
	var passo: int = 0
	## Só um curioso: ao chegar, fica por lá.
	var chegou: bool = false


## Ao voltar a um jogo salvo, ninguém fica a menos disto do jogador (m).
const FOLGA_NA_VOLTA: float = 14.0

var carregador: Carregador
## Ficha → por onde está andando.
var marchas: Dictionary[Ficha, Marcha] = {}
## Onde está cada bando em marcha, para o mapa e os testes.
var bandos: Array[Array] = []

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
var _turno: int = 0
var _ate_bando: float = 150.0


## Os mortos do hospital têm lugar marcado; os da rua são sorteados, sempre iguais na mesma partida.
func povoar(quem: Jogador, blocos: Carregador, do_hospital: Array[Node] = [], ja_mortos: Dictionary = {}) -> void:
	carregador = blocos
	_sorte.seed = Partida.semente
	for no: Node in do_hospital:
		var nasce: Nascimento = no
		_fichar(nasce.global_position, nasce.global_rotation.y, nasce.tipo, nasce.aparencia, nasce.estado)
	for casa: Vector2i in PlantaCidade.casas():
		var planta: PlantaCidade.Quarteirao = PlantaCidade.montar(casa)
		for lugar: Vector3 in planta.zumbis:
			_por(PlantaCidade.origem(casa) + lugar, "")
		for predio: Array in planta.predios:
			var nome: String = predio[0]
			var onde: Transform3D = PlantaCidade.no_mundo(predio[1], casa)
			for toca: Vector3 in BlocoCidade.dados_de(nome).tocas:
				if _sorte.randf() < PlantaCidade.NA_TOCA.get(nome, BlocoCidade.dados_de(nome).morto):
					_por(onde * toca, nome)
	for qual: int in ja_mortos:
		if qual < fichas.size():
			fichas[qual].lugar = ja_mortos[qual]
			fichas[qual].estado = Zumbi.Estado.MORTO
			fichas[qual].vida = 0.0
	_sorte.randomize()
	for ficha: Ficha in fichas:
		if ficha.estado != Zumbi.Estado.MORTO and ficha.lugar.distance_to(quem.global_position) < FOLGA_NA_VOLTA and Partida.tem_salvo():
			ficha.lugar = _longe_de(quem.global_position)
			ficha.estado = Zumbi.Estado.PARADO
	Barulho.aconteceu.connect(_ouvir_de_longe)
	montar(quem)


func _physics_process(delta: float) -> void:
	super(delta)
	_ate_bando -= delta
	if _ate_bando <= 0.0:
		_ate_bando = _sorte.randf_range(ENTRE_BANDOS.x, ENTRE_BANDOS.y)
		juntar_bando(PlantaCidade.esquina(_sorte), PlantaCidade.esquina(_sorte))


## Quem já caiu, e onde: ficha → lugar.
func caidos() -> Dictionary:
	var lista: Dictionary = {}
	for qual: int in fichas.size():
		var ficha: Ficha = fichas[qual]
		if ficha.zumbi != null and ficha.zumbi.morto():
			lista[qual] = ficha.zumbi.global_position
		elif ficha.zumbi == null and ficha.estado == Zumbi.Estado.MORTO:
			lista[qual] = ficha.lugar
	return lista


func _longe_de(ponto: Vector3) -> Vector3:
	for vez: int in 20:
		var esquina: Vector3 = PlantaCidade.esquina(_sorte)
		if esquina.distance_to(ponto) > alcance_de_sumir:
			return esquina + Vector3(_sorte.randf_range(-3.0, 3.0), 0.03, _sorte.randf_range(-3.0, 3.0))
	return ponto + Vector3(alcance_de_sumir, 0.0, 0.0)


func atualizar() -> void:
	super()
	_turno = (_turno + 1) % TURNOS
	var passou: float = INTERVALO * TURNOS
	var ordem: Array[Ficha] = marchas.keys()
	for indice: int in range(_turno, ordem.size(), TURNOS):
		_marchar(marchas[ordem[indice]], passou)
	bandos = bandos.filter(func(bando: Array) -> bool:
		return bando.any(func(ficha: Ficha) -> bool: return marchas.has(ficha)))


## Um bando sai de um lugar da cidade e vai a outro pelas ruas. Devolve quem entrou nele.
func juntar_bando(de: Vector3, ate: Vector3) -> Array[Ficha]:
	var quantos: int = TAMANHO_DO_BANDO[clampi(Configuracoes.obter_int(&"qualidade"), 0, 2)]
	var livres: Array[Ficha] = fichas.filter(func(ficha: Ficha) -> bool:
		return (ficha.zumbi == null and not marchas.has(ficha) and ficha.estado != Zumbi.Estado.MORTO
			and not ficha.tipo.rasteja and ficha.lugar.distance_to(_jogador.global_position) > alcance_de_sumir))
	livres.sort_custom(func(a: Ficha, b: Ficha) -> bool:
		return a.lugar.distance_squared_to(de) < b.lugar.distance_squared_to(de))
	var bando: Array[Ficha] = []
	var rota: PackedVector3Array = PlantaCidade.rota(de, ate)
	for ficha: Ficha in livres.slice(0, quantos):
		var marcha: Marcha = Marcha.new()
		marcha.ficha = ficha
		marcha.rota = rota
		marcha.desvio = Vector3(_sorte.randf_range(-3.4, 3.4), 0.0, _sorte.randf_range(-3.4, 3.4))
		var atras: float = bando.size() * 0.7
		ficha.lugar = rota[0] + marcha.desvio - (rota[1] - rota[0]).normalized() * minf(atras, 6.0)
		marchas[ficha] = marcha
		bando.append(ficha)
	bandos.append(bando)
	return bando


## Mais um zumbi no mundo, por causa de um encontro.
func chamar(lugar: Vector3, tipo: DadosZumbi) -> Ficha:
	return _fichar(lugar, _sorte.randf() * TAU, tipo, &"", Zumbi.Estado.PARADO)


## Os que estão perto dali sabem que há gente dentro e tentam entrar.
func cercar(lugar: Vector3, raio: float) -> void:
	for ficha: Ficha in fichas:
		if ficha.zumbi != null and not ficha.zumbi.morto() and ficha.lugar.distance_to(lugar) < raio:
			marchas.erase(ficha)
			ficha.zumbi.cercar(lugar)


## Algum deles está atrás do jogador agora, ou tentando entrar onde ele está?
func cacando(raio: float) -> bool:
	return fichas.any(func(ficha: Ficha) -> bool:
		return ficha.zumbi != null and (ficha.zumbi.cercando() or (ficha.zumbi.cacando() and ficha.zumbi.presa == null)) and ficha.zumbi.global_position.distance_to(_jogador.global_position) < raio)


## Quantos estão andando num raio, para avisar o jogador e decidir eventos.
func quantos_perto(ponto: Vector3, raio: float) -> int:
	return fichas.reduce(func(soma: int, ficha: Ficha) -> int:
		return soma + int(ficha.estado != Zumbi.Estado.MORTO and ficha.lugar.distance_to(ponto) < raio), 0) as int


func _marchar(marcha: Marcha, passou: float) -> void:
	var ficha: Ficha = marcha.ficha
	if ficha.zumbi != null:
		if ficha.zumbi.morto():
			marchas.erase(ficha)
			return
		var alvo: Vector3 = marcha.rota[marcha.passo] + marcha.desvio
		if Vector2(alvo.x - ficha.lugar.x, alvo.z - ficha.lugar.z).length() < 4.0:
			_proximo_trecho(marcha)
			if marcha.chegou:
				return
			alvo = marcha.rota[marcha.passo] + marcha.desvio
		# Um pedaço de cada vez, para o caminho caber no que está montado.
		ficha.zumbi.rumar(ficha.lugar + (alvo - ficha.lugar).limit_length(26.0))
		return
	var resta: float = PASSO_LONGE * passou
	while resta > 0.0 and not marcha.chegou:
		var ate: Vector3 = marcha.rota[marcha.passo] + marcha.desvio
		var falta: float = ficha.lugar.distance_to(ate)
		ficha.lugar = ficha.lugar.move_toward(ate, resta)
		if falta > 0.1:
			ficha.giro = atan2(ficha.lugar.x - ate.x, ficha.lugar.z - ate.z)
		resta -= falta
		if resta > 0.0:
			_proximo_trecho(marcha)
	ficha.lugar.y = PlantaCidade.altura(ficha.lugar) + 0.05


func _proximo_trecho(marcha: Marcha) -> void:
	marcha.passo += 1
	if marcha.passo >= marcha.rota.size():
		marcha.chegou = true
		marchas.erase(marcha.ficha)


## Tiros, explosões e alarmes chamam até quem ainda não tem corpo.
func _ouvir_de_longe(origem: Vector3, forca: float, _de: Node) -> void:
	if forca < BARULHO_ALTO:
		return
	for ficha: Ficha in fichas:
		if (ficha.zumbi != null or marchas.has(ficha) or ficha.estado != Zumbi.Estado.PARADO
				or ficha.lugar.distance_to(origem) > forca * LONGE_OUVE or PlantaCidade.solo_em(ficha.lugar) == 4):
			continue
		var marcha: Marcha = Marcha.new()
		marcha.ficha = ficha
		marcha.rota = PlantaCidade.rota(ficha.lugar, origem)
		marcha.desvio = Vector3(_sorte.randf_range(-3.0, 3.0), 0.0, _sorte.randf_range(-3.0, 3.0))
		marchas[ficha] = marcha


func _tem_chao(lugar: Vector3) -> bool:
	return carregador.pronto_em(lugar)


func _por(lugar: Vector3, predio: String) -> void:
	var sorte: float = _sorte.randf()
	var tipo: DadosZumbi = LENTO
	if predio == "delegacia" and sorte < 0.3:
		tipo = BLINDADO
	elif sorte < 0.12:
		tipo = CORREDOR
	elif sorte < 0.22:
		tipo = RASTEJANTE
	elif sorte < 0.27:
		tipo = GRITADOR
	elif sorte < 0.3:
		tipo = BLINDADO
	_fichar(lugar + Vector3.UP * 0.03, _sorte.randf() * TAU, tipo, &"",
		Zumbi.Estado.COMENDO if PlantaCidade.solo_em(lugar) != 4 and _sorte.randf() < 0.08 else Zumbi.Estado.PARADO)
