class_name PlantaCidade
extends RefCounted
## O mapa da cidade: o que há em cada quarteirão de 64 m. Tudo sai daqui, sempre igual.
##
## O mundo é plano. As ruas correm pelas bordas dos quarteirões, metade em cada um.

const LADO: float = 64.0
const QUANTOS: int = 16
const MEIO: float = LADO * QUANTOS * 0.5
## Meia rua e calçada, contadas da borda do quarteirão.
const MEIA_RUA: float = 5.0
const CALCADA: float = 2.5
const LOTE: float = MEIA_RUA + CALCADA
## Altura da calçada, dos quintais e do chão das casas.
const DEGRAU: float = 0.06
const PISO: float = 0.1
## Linhas das duas estradas que cruzam o mapa.
const ESTRADA_X: int = 8
const ESTRADA_Z: int = 8

## f floresta, k cabana, h casas, c lojas, a apartamentos, q praça, m mercado, g posto, p delegacia, o oficina, s escola, l hospital.
const MAPA: Array[String] = [
	"ffffffffffffffff",
	"ffffffkfffffffff",
	"ffkffffffffffkff",
	"ffffhhhhhfffffff",
	"fffhhhshhhffffff",
	"fffhhhhhhhfffkff",
	"fffhhhhhcccfffff",
	"ffffhhccacccogff",
	"ffffhpcaqacmffff",
	"ffffhhccacclffff",
	"fffffhhccccfffff",
	"ffkffhhhhhfffkff",
	"ffffffhhhhffffff",
	"fffkffffffffffff",
	"ffffffffffkfffff",
	"ffffffffffffffff",
]
const NOMES: Dictionary[String, StringName] = {
	"f": &"LUGAR_FLORESTA", "k": &"LUGAR_CABANA", "h": &"LUGAR_BAIRRO", "c": &"LUGAR_CENTRO", "a": &"LUGAR_CENTRO",
	"q": &"LUGAR_PRACA", "m": &"LUGAR_MERCADO", "g": &"LUGAR_POSTO", "p": &"LUGAR_DELEGACIA", "o": &"LUGAR_OFICINA",
	"s": &"LUGAR_ESCOLA", "l": &"LUGAR_HOSPITAL",
}
## Zumbis na rua e chance de haver um em cada cômodo marcado.
const ZUMBIS: Dictionary[String, Vector2] = {
	"f": Vector2(0.45, 0.0), "k": Vector2(1.0, 0.0), "h": Vector2(1.6, 0.35), "c": Vector2(3.6, 0.3), "a": Vector2(3.0, 0.4), "q": Vector2(6.0, 0.0),
	"m": Vector2(3.0, 0.7), "g": Vector2(2.0, 0.5), "p": Vector2(3.0, 0.8), "o": Vector2(1.5, 0.6), "s": Vector2(3.0, 0.75), "l": Vector2(7.0, 0.0),
}
const CARROS: Array[StringName] = [&"carro_enferrujado", &"carro_popular", &"seda", &"carro_enferrujado", &"picape_velha"]
const LOJAS: Array[String] = ["mercearia", "farmacia", "roupas", "lanchonete"]


class Quarteirao:
	var casa: Vector2i
	var zona: String
	## Norte, sul, oeste e leste: há rua nesse lado?
	var ruas: Array[bool] = []
	## Cada prédio: [nome, Transform3D local ao quarteirão].
	var predios: Array[Array] = []
	## Móveis de rua: nome → lugares.
	var enfeites: Dictionary[String, Array] = {}
	## [modelo, Transform3D, tem_alarme, luzes]
	var veiculos: Array[Array] = []
	## x, z e tamanho.
	var arvores: PackedVector3Array = []
	var moitas: PackedVector3Array = []
	## Cercas e muretas: centro, tamanho, material.
	var muros: Array[Array] = []
	## Pisos especiais dentro do lote: retângulo e material.
	var pisos: Array[Array] = []
	var zumbis: PackedVector3Array = []


static var _prontos: Dictionary[Vector2i, Quarteirao] = {}


static func dentro(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < QUANTOS and casa.y < QUANTOS


static func zona(casa: Vector2i) -> String:
	return MAPA[casa.y][casa.x] if dentro(casa) else "f"


static func urbana(casa: Vector2i) -> bool:
	return zona(casa) not in ["f", "k"]


static func casa_de(ponto: Vector3) -> Vector2i:
	return Vector2i(floori((ponto.x + MEIO) / LADO), floori((ponto.z + MEIO) / LADO))


static func origem(casa: Vector2i) -> Vector3:
	return Vector3(casa.x * LADO - MEIO, 0.0, casa.y * LADO - MEIO)


## Rua na borda entre duas casas vizinhas.
static func rua_entre(a: Vector2i, b: Vector2i) -> bool:
	if not dentro(a) or not dentro(b):
		return false
	if urbana(a) or urbana(b):
		return true
	return maxi(a.x, b.x) == ESTRADA_X and a.x != b.x or maxi(a.y, b.y) == ESTRADA_Z and a.y != b.y


static func ruas_de(casa: Vector2i) -> Array[bool]:
	return [rua_entre(casa, casa + Vector2i.UP), rua_entre(casa, casa + Vector2i.DOWN),
		rua_entre(casa, casa + Vector2i.LEFT), rua_entre(casa, casa + Vector2i.RIGHT)]


## Nome do lugar. Nas estradas fora da cidade, "Estrada".
static func nome_do_lugar(ponto: Vector3) -> StringName:
	var casa: Vector2i = casa_de(ponto)
	if not urbana(casa) and (absf(ponto.x + MEIO - ESTRADA_X * LADO) < 9.0 or absf(ponto.z + MEIO - ESTRADA_Z * LADO) < 9.0):
		return &"LUGAR_ESTRADA"
	return NOMES[zona(casa)]


## Todas as casas do mapa com aquela letra.
static func procurar(letra: String) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for z: int in QUANTOS:
		for x: int in QUANTOS:
			if MAPA[z][x] == letra:
				lista.append(Vector2i(x, z))
	return lista


static func montar(casa: Vector2i) -> Quarteirao:
	if _prontos.has(casa):
		return _prontos[casa]
	var q: Quarteirao = Quarteirao.new()
	q.casa = casa
	q.zona = zona(casa)
	q.ruas = ruas_de(casa)
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = hash(casa) + 77
	match q.zona:
		"f":
			_mata(q, sorte, 46)
		"k":
			_por(q, "cabana", Vector2(32.0, 30.0), 0)
			_mata(q, sorte, 34, Vector2(32.0, 30.0), 12.0)
			_enfeitar(q, "mesa_de_praca", Vector3(24.0, 0.0, 36.0), 0.6)
			_enfeitar(q, "caixote_militar", Vector3(37.5, 0.0, 34.0), 0.3)
		"h":
			_bairro(q, sorte)
		"c":
			_centro(q, sorte, false)
		"a":
			_centro(q, sorte, true)
		"q":
			_praca(q, sorte)
		"m":
			q.pisos.append([Rect2(7.5, 7.5, 49.0, 49.0), "asfalto"])
			_por(q, "mercado", Vector2(32.0, 21.0), 0)
			_estacionamento(q, sorte, 47.0)
		"g":
			q.pisos.append([Rect2(7.5, 7.5, 49.0, 49.0), "asfalto"])
			_por(q, "posto", Vector2(32.0, 26.0), 0)
			_carro(q, sorte, &"carro_popular", Vector3(30.2, 0.0, 31.0), 0.05)
			_carro(q, sorte, &"moto_popular", Vector3(41.0, 0.0, 22.0), 1.1)
			for z: float in [44.0, 48.0]:
				_enfeitar(q, "barreira", Vector3(14.0, 0.0, z), PI * 0.5)
		"p":
			q.pisos.append([Rect2(7.5, 38.0, 49.0, 18.5), "asfalto"])
			_por(q, "delegacia", Vector2(32.0, 26.0), 0)
			q.veiculos.append([&"viatura", Transform3D(Basis(Vector3.UP, 0.25), Vector3(20.0, 0.0, 46.0)), true, Veiculo.Luzes.GIROFLEX])
			q.veiculos.append([&"moto_policia", Transform3D(Basis(Vector3.UP, 1.9), Vector3(43.0, 0.0, 42.0)), false, Veiculo.Luzes.APAGADAS])
			for x: float in [26.0, 29.0, 35.0, 38.0]:
				_enfeitar(q, "barreira", Vector3(x, 0.0, 53.0), (x - 32.0) * 0.05)
		"o":
			q.pisos.append([Rect2(7.5, 7.5, 49.0, 49.0), "asfalto"])
			_por(q, "oficina", Vector2(30.0, 24.0), 0)
			for vez: int in 5:
				_carro(q, sorte, [&"carro_enferrujado", &"picape_velha", &"carro_popular", &"seda", &"carro_enferrujado"][vez % 5], Vector3(13.0 + vez * 9.0, 0.0, 49.0 + sorte.randf_range(-1.5, 1.0)), sorte.randf_range(-0.4, 0.4))
			_enfeitar(q, "carro_coberto", Vector3(48.0, 0.0, 26.0), 0.1)
			for vez: int in 6:
				_enfeitar(q, "pneu", Vector3(43.0 + vez % 3 * 0.7, 0.09 + floorf(vez / 3.0) * 0.17, 17.0), vez * 0.6)
		"s":
			_por(q, "escola", Vector2(32.0, 22.0), 0)
			q.pisos.append([Rect2(16.0, 36.0, 32.0, 16.0), "concreto"])
			_carro(q, sorte, &"picape_velha", Vector3(13.0, 0.0, 44.0), 0.12)
			for x: float in [12.0, 52.0]:
				q.arvores.append(Vector3(x, 1.0, 36.0))
			for x: float in [20.0, 44.0]:
				_enfeitar(q, "mesa_de_praca", Vector3(x, 0.0, 34.0), 0.2)
		"l":
			q.pisos.append([Rect2(7.5, 33.0, 49.0, 23.5), "asfalto"])
			_por(q, "hospital", Vector2(32.0, 21.5), 0)
			q.veiculos.append([&"ambulancia", Transform3D(Basis(Vector3.UP, 2.6), Vector3(22.0, 0.0, 39.0)), false, Veiculo.Luzes.GIROFLEX])
			_carro(q, sorte, &"carro_popular", Vector3(47.0, 0.0, 41.0), 1.2)
			_carro(q, sorte, &"seda", Vector3(50.0, 0.0, 50.0), 0.1)
			for x: float in [16.0, 19.0, 42.0]:
				_enfeitar(q, "barreira", Vector3(x, 0.0, 52.5), (x - 30.0) * 0.03)
	if q.zona not in ["f", "k"]:
		_rua(q, sorte)
	elif q.ruas.has(true):
		_beira_da_estrada(q, sorte)
	_semear_zumbis(q, sorte)
	_prontos[casa] = q
	return q


## Frente: 0 = sul (+z), 1 = leste, 2 = norte, 3 = oeste.
static func _por(q: Quarteirao, nome: String, centro: Vector2, frente: int) -> void:
	q.predios.append([nome, Transform3D(Basis(Vector3.UP, frente * PI * 0.5), Vector3(centro.x, PISO, centro.y))])


static func _enfeitar(q: Quarteirao, nome: String, onde: Vector3, giro: float) -> void:
	var lugar: Vector3 = onde
	lugar.y += 0.0 if _na_rua(q, onde) else DEGRAU
	(q.enfeites.get_or_add(nome, []) as Array).append(Transform3D(Basis(Vector3.UP, giro), lugar))


static func _carro(q: Quarteirao, sorte: RandomNumberGenerator, modelo: StringName, onde: Vector3, giro: float) -> void:
	var alarme: bool = sorte.randf() < 0.3 and modelo != &"carro_enferrujado" and not modelo.begins_with("moto")
	var luz: Veiculo.Luzes = Veiculo.Luzes.PISCA_ALERTA if alarme and sorte.randf() < 0.3 else Veiculo.Luzes.APAGADAS
	var lugar: Vector3 = onde
	lugar.y = 0.0 if _na_rua(q, onde) else DEGRAU
	q.veiculos.append([modelo, Transform3D(Basis(Vector3.UP, giro), lugar), alarme, luz])


static func _na_rua(q: Quarteirao, onde: Vector3) -> bool:
	return (q.ruas[0] and onde.z < MEIA_RUA or q.ruas[1] and onde.z > LADO - MEIA_RUA
		or q.ruas[2] and onde.x < MEIA_RUA or q.ruas[3] and onde.x > LADO - MEIA_RUA)


static func _bairro(q: Quarteirao, sorte: RandomNumberGenerator) -> void:
	var tipos: Array[String] = ["casa_a", "casa_b", "sobrado", "casa_a", "casa_b"]
	for lado: int in 2:
		for vez: int in 2:
			var tipo: String = tipos[sorte.randi() % tipos.size()]
			var x: float = 19.5 + vez * 25.0 + sorte.randf_range(-1.5, 1.5)
			var z: float = 18.5 + sorte.randf_range(-1.0, 1.0)
			_por(q, tipo, Vector2(x, z if lado == 0 else LADO - z), 2 if lado == 0 else 0)
			var garagem: float = x + 8.6
			if sorte.randf() < 0.45 and garagem < 54.0:
				_carro(q, sorte, CARROS[sorte.randi() % CARROS.size()], Vector3(garagem, 0.0, 13.0 if lado == 0 else LADO - 13.0), sorte.randf_range(-0.12, 0.12))
			elif sorte.randf() < 0.3 and garagem < 54.0:
				_enfeitar(q, "carro_coberto", Vector3(garagem, 0.0, 14.0 if lado == 0 else LADO - 14.0), 0.0)
			if sorte.randf() < 0.6:
				_enfeitar(q, "lixeira", Vector3(x - 6.5, 0.0, 9.0 if lado == 0 else LADO - 9.0), sorte.randf() * TAU)
	# Cerca de madeira separando os quintais.
	q.muros.append([Vector3(32.0, 0.0, 32.0), Vector3(47.0, 1.7, 0.08), "tabuas"])
	for z: float in [24.0, 40.0]:
		q.muros.append([Vector3(32.0, 0.0, z), Vector3(0.08, 1.7, 15.9), "tabuas"])
	for vez: int in 5:
		q.arvores.append(Vector3(sorte.randf_range(10.0, 54.0), sorte.randf_range(0.55, 0.85), 32.0 + (sorte.randf_range(3.0, 5.5) * (1.0 if vez % 2 == 0 else -1.0))))
	for vez: int in 9:
		q.moitas.append(Vector3(sorte.randf_range(9.0, 55.0), sorte.randf_range(1.6, 3.0), sorte.randf_range(26.5, 37.5)))
	if sorte.randf() < 0.6:
		_enfeitar(q, "mesa_de_praca", Vector3(sorte.randf_range(14.0, 26.0), 0.0, 29.0), sorte.randf() * 0.6)
	if sorte.randf() < 0.7:
		_enfeitar(q, "cadeira_plastica", Vector3(sorte.randf_range(36.0, 50.0), 0.0, 35.0), sorte.randf() * TAU)
	if sorte.randf() < 0.5:
		_enfeitar(q, "botijao", Vector3(12.0, 0.0, 26.0), 0.0)


static func _centro(q: Quarteirao, sorte: RandomNumberGenerator, moradia: bool) -> void:
	q.pisos.append([Rect2(7.5, 7.5, 49.0, 49.0), "concreto"])
	for lado: int in 2:
		var fila: Array[String] = ["", "", ""]
		for vez: int in 3:
			fila[vez] = LOJAS[(sorte.randi() + vez) % LOJAS.size()]
			if vez > 0 and fila[vez] == fila[vez - 1]:
				fila[vez] = LOJAS[(LOJAS.find(fila[vez]) + 1) % LOJAS.size()]
		if moradia:
			fila[0] = "moradia"
			fila[2] = "moradia"
		else:
			fila[1] = "moradia"
		var x: float = 9.0
		for nome: String in fila:
			var largo: float = 14.0 if nome == "moradia" else 12.0
			_por(q, nome, Vector2(x + largo * 0.5, 14.6 if lado == 0 else LADO - 14.6), 2 if lado == 0 else 0)
			x += largo + (2.6 if moradia else 4.0)
	# Pátio dos fundos.
	for vez: int in 6:
		var onde: Vector3 = Vector3(sorte.randf_range(11.0, 53.0), 0.0, sorte.randf_range(26.0, 38.0))
		_enfeitar(q, ["lixeira", "papelao", "papelao", "lixeira", "pneu", "cadeira_plastica"][vez], onde, sorte.randf() * TAU)
	if sorte.randf() < 0.6:
		_carro(q, sorte, CARROS[sorte.randi() % CARROS.size()], Vector3(sorte.randf_range(16.0, 48.0), 0.0, 32.0), PI * 0.5 + sorte.randf_range(-0.3, 0.3))
	_enfeitar(q, "caixa_de_luz", Vector3(9.4, 0.0, 32.0), PI * 0.5)


static func _praca(q: Quarteirao, sorte: RandomNumberGenerator) -> void:
	_por(q, "fonte", Vector2(32.0, 32.0), 0)
	q.pisos.append([Rect2(7.5, 28.5, 49.0, 7.0), "pedra"])
	q.pisos.append([Rect2(28.5, 7.5, 7.0, 21.0), "pedra"])
	q.pisos.append([Rect2(28.5, 35.5, 7.0, 21.0), "pedra"])
	for canto: Vector2 in [Vector2(18.0, 18.0), Vector2(46.0, 18.0), Vector2(18.0, 46.0), Vector2(46.0, 46.0)]:
		for vez: int in 4:
			q.arvores.append(Vector3(canto.x + sorte.randf_range(-7.0, 7.0), sorte.randf_range(0.65, 0.95), canto.y + sorte.randf_range(-7.0, 7.0)))
		_enfeitar(q, "mesa_de_praca", Vector3(canto.x + 5.0, 0.0, canto.y + 5.0), sorte.randf())
		for vez: int in 4:
			q.moitas.append(Vector3(canto.x + sorte.randf_range(-9.0, 9.0), 2.4, canto.y + sorte.randf_range(-9.0, 9.0)))
	for vez: int in 4:
		_enfeitar(q, "barreira", Vector3(26.0 + vez * 4.0, 0.0, 54.0), sorte.randf_range(-0.2, 0.2))
	_enfeitar(q, "caixote_militar", Vector3(25.0, 0.0, 31.0), 0.4)
	_enfeitar(q, "caixote_militar", Vector3(24.8, 0.0, 33.2), 1.3)


static func _estacionamento(q: Quarteirao, sorte: RandomNumberGenerator, z: float) -> void:
	for vaga: int in 7:
		if sorte.randf() < 0.6:
			_carro(q, sorte, CARROS[sorte.randi() % CARROS.size()], Vector3(14.0 + vaga * 6.0, 0.0, z), sorte.randf_range(-0.1, 0.1) + (PI if sorte.randf() < 0.4 else 0.0))
	_carro(q, sorte, &"moto_custom", Vector3(45.0, 0.0, 37.5), 2.0)


## Postes, hidrantes e carros largados nas ruas em volta.
static func _rua(q: Quarteirao, sorte: RandomNumberGenerator) -> void:
	for lado: int in 4:
		var x: float = 18.0 + 28.0 * (lado % 2)
		var borda: float = MEIA_RUA + 0.5
		_enfeitar(q, "hidrante" if sorte.randf() < 0.3 else "lixeira", na_borda(lado, x + 7.0, borda + 0.4), sorte.randf() * TAU)
	for vez: int in 2:
		if sorte.randf() < 0.62:
			var lado: int = sorte.randi() % 4
			var torto: float = sorte.randf_range(-0.2, 0.2) if sorte.randf() < 0.7 else sorte.randf_range(-1.2, 1.2)
			var modelo: StringName = &"moto_popular" if sorte.randf() < 0.15 else CARROS[sorte.randi() % CARROS.size()]
			_carro(q, sorte, modelo, na_borda(lado, sorte.randf_range(14.0, 50.0), 2.9), (PI * 0.5 if lado < 2 else 0.0) + torto)
	for vez: int in 3:
		if sorte.randf() < 0.4:
			_enfeitar(q, ["papelao", "pneu", "barreira"][vez], na_borda(sorte.randi() % 4, sorte.randf_range(9.0, 55.0), sorte.randf_range(1.5, 6.5)), sorte.randf() * TAU)


static func na_borda(lado: int, ao_longo: float, recuo: float) -> Vector3:
	match lado:
		0:
			return Vector3(ao_longo, 0.0, recuo)
		1:
			return Vector3(ao_longo, 0.0, LADO - recuo)
		2:
			return Vector3(recuo, 0.0, ao_longo)
	return Vector3(LADO - recuo, 0.0, ao_longo)


static func _beira_da_estrada(q: Quarteirao, sorte: RandomNumberGenerator) -> void:
	for lado: int in 4:
		if not q.ruas[lado]:
			continue
		var vizinha: Vector2i = q.casa + [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT][lado]
		if urbana(vizinha):
			continue
		if sorte.randf() < 0.55:
			_carro(q, sorte, CARROS[sorte.randi() % CARROS.size()], na_borda(lado, sorte.randf_range(8.0, 56.0), 2.6),
				(PI * 0.5 if lado < 2 else 0.0) + sorte.randf_range(-0.6, 0.6))
		if sorte.randf() < 0.3:
			_enfeitar(q, "barreira", na_borda(lado, sorte.randf_range(8.0, 56.0), 6.4), PI * 0.5 if lado >= 2 else 0.0)
		# Bloqueio no fim do mapa.
		if q.casa.x in [0, QUANTOS - 1] and lado < 2 or q.casa.y in [0, QUANTOS - 1] and lado >= 2:
			var fim: float = 10.0 if q.casa.x == 0 and lado < 2 or q.casa.y == 0 and lado >= 2 else LADO - 10.0
			for vez: int in 4:
				_enfeitar(q, "barreira", na_borda(lado, fim, 0.9 + vez * 1.75), 0.0 if lado >= 2 else PI * 0.5)


static func _mata(q: Quarteirao, sorte: RandomNumberGenerator, quantas: int, clareira: Vector2 = Vector2.INF, raio: float = 0.0) -> void:
	var usados: Dictionary[Vector2i, bool] = {}
	for vez: int in quantas * 3:
		if q.arvores.size() >= quantas:
			break
		var p: Vector2 = Vector2(sorte.randf_range(1.5, LADO - 1.5), sorte.randf_range(1.5, LADO - 1.5))
		var vaga: Vector2i = Vector2i((p / 5.0).floor())
		if usados.has(vaga) or p.distance_to(clareira) < raio or _perto_da_rua(q, p, 8.5):
			continue
		usados[vaga] = true
		q.arvores.append(Vector3(p.x, sorte.randf_range(0.85, 1.3), p.y))
	for vez: int in 26:
		var p: Vector2 = Vector2(sorte.randf_range(1.0, LADO - 1.0), sorte.randf_range(1.0, LADO - 1.0))
		if p.distance_to(clareira) > raio and not _perto_da_rua(q, p, 7.0):
			q.moitas.append(Vector3(p.x, sorte.randf_range(2.2, 4.2), p.y))


static func _perto_da_rua(q: Quarteirao, p: Vector2, folga: float) -> bool:
	return (q.ruas[0] and p.y < folga or q.ruas[1] and p.y > LADO - folga
		or q.ruas[2] and p.x < folga or q.ruas[3] and p.x > LADO - folga)


static func _semear_zumbis(q: Quarteirao, sorte: RandomNumberGenerator) -> void:
	var conta: Vector2 = ZUMBIS[q.zona]
	var quantos: int = int(conta.x) + int(sorte.randf() < fposmod(conta.x, 1.0))
	for vez: int in quantos:
		if q.zona in ["f", "k"]:
			q.zumbis.append(Vector3(sorte.randf_range(4.0, 60.0), DEGRAU, sorte.randf_range(4.0, 12.0)))
		else:
			q.zumbis.append(na_borda(sorte.randi() % 4, sorte.randf_range(8.0, 56.0), sorte.randf_range(0.8, 6.8)))


## Chão coberto do prédio, no mundo: retângulo em x e z.
static func no_mundo(retangulo: Rect2, onde: Transform3D) -> Rect2:
	var a: Vector3 = onde * Vector3(retangulo.position.x, 0.0, retangulo.position.y)
	var b: Vector3 = onde * Vector3(retangulo.end.x, 0.0, retangulo.end.y)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))


## O que se pisa ali, fora dos prédios.
static func piso_em(ponto: Vector3) -> Passos.Piso:
	var casa: Vector2i = casa_de(ponto)
	var q: Quarteirao = montar(casa)
	var local: Vector3 = ponto - origem(casa)
	var p: Vector2 = Vector2(local.x, local.z)
	if _perto_da_rua(q, p, LOTE if urbana(casa) else MEIA_RUA):
		return Passos.Piso.CONCRETO
	for area: Array in q.pisos:
		if (area[0] as Rect2).has_point(p):
			return Passos.Piso.CONCRETO
	return Passos.Piso.MATO


## Caminho a pé pelas ruas, de um ponto a outro: segue as linhas entre os quarteirões.
static func rota(de: Vector3, ate: Vector3) -> PackedVector3Array:
	var a: Vector3 = na_rua_mais_perto(de)
	var b: Vector3 = na_rua_mais_perto(ate)
	var a_vertical: bool = _na_linha(a.x)
	var b_vertical: bool = _na_linha(b.x)
	var caminho: PackedVector3Array = [a]
	if a_vertical and b_vertical and not is_equal_approx(a.x, b.x):
		var z: float = linha_mais_perto(a.z)
		caminho.append_array([Vector3(a.x, 0.0, z), Vector3(b.x, 0.0, z)])
	elif not a_vertical and not b_vertical and not is_equal_approx(a.z, b.z):
		var x: float = linha_mais_perto(a.x)
		caminho.append_array([Vector3(x, 0.0, a.z), Vector3(x, 0.0, b.z)])
	elif a_vertical and not b_vertical:
		caminho.append(Vector3(a.x, 0.0, b.z))
	elif b_vertical and not a_vertical:
		caminho.append(Vector3(b.x, 0.0, a.z))
	caminho.append(b)
	return caminho


static func linha_mais_perto(valor: float) -> float:
	return roundf(valor / LADO) * LADO


static func _na_linha(valor: float) -> bool:
	return absf(valor - linha_mais_perto(valor)) < 0.01


static func na_rua_mais_perto(ponto: Vector3) -> Vector3:
	var x: float = linha_mais_perto(ponto.x)
	var z: float = linha_mais_perto(ponto.z)
	if absf(ponto.x - x) < absf(ponto.z - z):
		return Vector3(x, 0.0, ponto.z)
	return Vector3(ponto.x, 0.0, z)


## Uma esquina qualquer da cidade.
static func esquina(sorte: RandomNumberGenerator) -> Vector3:
	while true:
		var casa: Vector2i = Vector2i(sorte.randi_range(1, QUANTOS - 2), sorte.randi_range(1, QUANTOS - 2))
		if urbana(casa):
			return origem(casa)
	return Vector3.ZERO
