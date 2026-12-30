class_name PlantaCidade
extends RefCounted
## O mapa do jogo: a Costa da Bruma, com mar, pinheirais, fazendas, vilas, uma base militar e a cidade de Porto Bruma. Lugar inventado.
##
## x cresce para o leste, z para o sul, e o zero é a Avenida do Porto com a Avenida Central.
## O chão sobe e desce: use altura(). Os dados vêm prontos de mundo/cidade/vale.res, em quadras de 64 m.

const LADO: float = 64.0
const COLUNAS: int = 36
const LINHAS: int = 28
const AREA: Rect2 = Rect2(-1152.0, -1216.0, 2304.0, 1792.0)
## A altura da água, e a altura do fundo a partir da qual já não dá pé.
const MAR: float = -2.2
const NAO_DA_PE: float = -3.2
## O relevo tem um ponto a cada tantos metros.
const PASSO: float = 4.0
## Altura da calçada e do piso dos prédios.
const DEGRAU: float = 0.06
const PISO: float = 0.1
const DADOS: String = "res://mundo/cidade/vale.res"
## Perto disto de um lugar especial, é o nome dele que aparece (m).
const VIZINHO: float = 30.0
## Até onde duas pontas de estrada se ligam, e uma ponta e o meio de outra via (m).
const PONTAS: float = 30.0
const ENCOSTA: float = 3.0

## A mata onde o jogo começa.
const PARTIDA: String = "pinheiral"
## As terras do mapa e, por letra, os lugares especiais.
const NOMES: Dictionary[String, StringName] = {
	"centro": &"LUGAR_CENTRO", "pinheiral": &"LUGAR_PINHEIRAL", "gralhas": &"LUGAR_GRALHAS", "nevoa": &"LUGAR_NEVOA",
	"restinga": &"LUGAR_RESTINGA", "araucaria": &"LUGAR_ARAUCARIA", "sao_jorge": &"LUGAR_SAO_JORGE", "ventania": &"LUGAR_VENTANIA",
	"mirante": &"LUGAR_MIRANTE", "moinho": &"LUGAR_MOINHO", "maresia": &"LUGAR_MARESIA", "base": &"LUGAR_BASE",
	"redes": &"LUGAR_REDES", "serra": &"LUGAR_SERRA", "estacao": &"LUGAR_ESTACAO", "castelo": &"LUGAR_CASTELO",
	"farol": &"LUGAR_FAROL", "praia": &"LUGAR_PRAIA", "mar": &"LUGAR_MAR", "campo": &"LUGAR_CAMPO",
	"l": &"LUGAR_HOSPITAL", "m": &"LUGAR_MERCADO", "g": &"LUGAR_POSTO", "p": &"LUGAR_DELEGACIA", "o": &"LUGAR_OFICINA",
	"s": &"LUGAR_ESCOLA", "i": &"LUGAR_IGREJA", "a": &"LUGAR_ACAMPAMENTO", "c": &"LUGAR_CABANA",
	"q": &"LUGAR_QUARTEL", "h": &"LUGAR_HANGAR", "t": &"LUGAR_TORRE", "e": &"LUGAR_ESTACAO", "k": &"LUGAR_CASTELO", "f": &"LUGAR_FAROL", "d": &"LUGAR_TRAPICHE",
}
const FAZENDAS: Array[String] = ["araucaria", "sao_jorge", "ventania", "mirante", "moinho", "maresia"]
## Chance de haver um morto em cada cômodo marcado, por construção.
const NA_TOCA: Dictionary[String, float] = {"moradia": 0.4, "mercado": 0.7, "posto": 0.5, "delegacia": 0.8, "oficina": 0.6, "escola": 0.75,
	"quartel": 0.7, "hangar": 0.7, "torre_controle": 0.6, "estacao": 0.5, "barraca_militar": 0.35, "castelo": 0.3, "farol": 0.6, "vagao": 0.4}


class Quarteirao:
	var casa: Vector2i
	var zona: String
	## Cada prédio visitável: [nome, Transform3D a partir do canto da quadra].
	var predios: Array[Array] = []
	## Objetos de rua: nome → lugares.
	var enfeites: Dictionary[String, Array] = {}
	## [modelo, Transform3D, tem_alarme, luzes]
	var veiculos: Array[Array] = []
	## x, tamanho e z.
	var arvores: PackedVector3Array = []
	var moitas: PackedVector3Array = []
	var pedras: PackedVector3Array = []
	## Milho e trigo: x, tamanho e z de cada touceira.
	var lavouras: Dictionary[String, PackedVector3Array] = {}
	## Placas de esquina: [Transform3D, um nome, outro nome].
	var placas: Array[Array] = []
	var zumbis: PackedVector3Array = []


static var _dados: DadosCidade
static var _prontos: Dictionary[Vector2i, Quarteirao] = {}
static var _malha: AStar2D


static func dados() -> DadosCidade:
	if _dados == null:
		_dados = load(DADOS)
	return _dados


static func esquecer() -> void:
	_dados = null
	_malha = null
	_prontos.clear()


static func dentro(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < COLUNAS and casa.y < LINHAS


static func casas() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for z: int in LINHAS:
		for x: int in COLUNAS:
			lista.append(Vector2i(x, z))
	return lista


static func casa_de(ponto: Vector3) -> Vector2i:
	return Vector2i(floori((ponto.x - AREA.position.x) / LADO), floori((ponto.z - AREA.position.y) / LADO))


static func origem(casa: Vector2i) -> Vector3:
	return Vector3(AREA.position.x + casa.x * LADO, 0.0, AREA.position.y + casa.y * LADO)


## Distância até o fim do mapa.
static func ate_a_borda(ponto: Vector3) -> float:
	return minf(minf(ponto.x - AREA.position.x, AREA.end.x - ponto.x), minf(ponto.z - AREA.position.y, AREA.end.y - ponto.z))


static func zona(casa: Vector2i) -> String:
	return montar(casa).zona if dentro(casa) else "campo"


static func nome_do_lugar(ponto: Vector3) -> StringName:
	for lugar: Array in dados().lugares:
		if Vector2(lugar[1], lugar[2]).distance_to(Vector2(ponto.x, ponto.z)) < VIZINHO:
			return NOMES[lugar[0]]
	return NOMES[zona(casa_de(ponto))]


## Os prédios daquela letra, no mundo. A frente de cada um é o +Z dele.
static func procurar(letra: String) -> Array[Transform3D]:
	var lista: Array[Transform3D] = []
	for lugar: Array in dados().lugares:
		if lugar[0] != letra:
			continue
		var casa: Vector2i = casa_de(Vector3(lugar[1], 0.0, lugar[2]))
		for predio: Array in montar(casa).predios:
			var onde: Transform3D = no_mundo(predio[1], casa)
			if Vector2(onde.origin.x - float(lugar[1]), onde.origin.z - float(lugar[2])).length() < 0.1:
				lista.append(onde)
	return lista


static func no_mundo(onde: Transform3D, casa: Vector2i) -> Transform3D:
	return Transform3D(onde.basis, onde.origin + origem(casa))


static func montar(casa: Vector2i) -> Quarteirao:
	if _prontos.has(casa):
		return _prontos[casa]
	var q: Quarteirao = Quarteirao.new()
	q.casa = casa
	var ficha: Dictionary = dados().quadras["%d_%d" % [casa.x, casa.y]]
	var canto: Vector3 = origem(casa)
	q.zona = ficha["zona"]
	for predio: Array in ficha["predios"]:
		q.predios.append([predio[0], Transform3D(Basis(Vector3.UP, predio[3]), Vector3(predio[1], float(predio[4]) + PISO, predio[2]) - canto)])
	for nome: String in ficha["enfeites"]:
		var lugares: Array = []
		for v: Array in ficha["enfeites"][nome]:
			lugares.append(Transform3D(Basis(Vector3.UP, v[3]), Vector3(v[0], v[1], v[2]) - canto))
		q.enfeites[nome] = lugares
	for v: Array in ficha["veiculos"]:
		var onde: Vector3 = Vector3(v[1], v[2], v[3])
		q.veiculos.append([StringName(v[0]), Transform3D(_deitar(onde, v[4]), onde - canto), v[5], int(v[6])])
	q.arvores = _daqui(ficha["arvores"], canto)
	q.moitas = _daqui(ficha["moitas"], canto)
	q.pedras = _daqui(ficha["pedras"], canto)
	q.zumbis = _daqui(ficha["zumbis"], canto)
	for tipo: String in ficha["lavouras"]:
		q.lavouras[tipo] = _daqui(ficha["lavouras"][tipo], canto)
	for v: Array in ficha["placas"]:
		q.placas.append([Transform3D(Basis(Vector3.UP, v[2]), Vector3(v[0], v[3], v[1]) - canto), v[4], v[5]])
	_prontos[casa] = q
	return q


static func _daqui(pontos: PackedVector3Array, canto: Vector3) -> PackedVector3Array:
	var lista: PackedVector3Array = pontos.duplicate()
	for vez: int in lista.size():
		lista[vez] -= canto
	return lista


## Encosta na ladeira quem fica virado para giro.
static func _deitar(onde: Vector3, giro: float) -> Basis:
	var frente: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, giro) * 1.4
	var lado: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, giro) * 0.8
	frente.y = (altura(onde + frente) - altura(onde - frente)) * 0.5
	lado.y = (altura(onde + lado) - altura(onde - lado)) * 0.5
	return Basis.looking_at(frente, lado.cross(frente))


## A que altura fica o chão ali, sem contar ruas e pisos.
static func altura(ponto: Vector3) -> float:
	var altos: PackedFloat32Array = dados().alturas
	var larga: int = int(AREA.size.x / PASSO) + 1
	var x: float = clampf((ponto.x - AREA.position.x) / PASSO, 0.0, larga - 1.001)
	var z: float = clampf((ponto.z - AREA.position.y) / PASSO, 0.0, AREA.size.y / PASSO - 0.001)
	var aqui: int = int(z) * larga + int(x)
	var u: float = x - int(x)
	var v: float = z - int(z)
	# Os mesmos dois triângulos da malha do chão.
	if u + v <= 1.0:
		return altos[aqui] + (altos[aqui + 1] - altos[aqui]) * u + (altos[aqui + larga] - altos[aqui]) * v
	var oposto: float = altos[aqui + larga + 1]
	return oposto + (altos[aqui + larga] - oposto) * (1.0 - u) + (altos[aqui + 1] - oposto) * (1.0 - v)


## Retângulo de um prédio, no mundo, em x e z.
static func sombra_de(retangulo: Rect2, onde: Transform3D) -> Rect2:
	var a: Vector3 = onde * Vector3(retangulo.position.x, 0.0, retangulo.position.y)
	var b: Vector3 = onde * Vector3(retangulo.end.x, 0.0, retangulo.end.y)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))


## 0 fora do mapa, 1 asfalto, 2 calçada, 3 mato, 4 dentro de construção, 5 terra batida, 6 areia, 7 água.
static func solo_em(ponto: Vector3) -> int:
	var x: int = floori(ponto.x - AREA.position.x)
	var z: int = floori(ponto.z - AREA.position.y)
	if x < 0 or z < 0 or x >= int(AREA.size.x) or z >= int(AREA.size.y):
		return 0
	return dados().pisos[z * int(AREA.size.x) + x]


## O chão livre mais próximo, com folga para não nascer dentro da parede.
static func chao_mais_perto(ponto: Vector3) -> Vector3:
	for raio: int in range(1, 90):
		for vez: int in 24:
			var ali: Vector3 = ponto + Vector3.RIGHT.rotated(Vector3.UP, vez * TAU / 24.0) * raio
			var livre: bool = true
			for lado: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				livre = livre and solo_em(ali + lado) in [1, 2, 3, 5, 6]
			if livre:
				return Vector3(ali.x, altura(ali) + 0.2, ali.z)
	# Longe de tudo, no meio do mar: a estrada mais próxima.
	return na_rua_mais_perto(ponto) + Vector3.UP * 0.2


## No meio do milho alto quase ninguém é visto. De 0 a 1.
static func escondido_no_milho(ponto: Vector3) -> float:
	var casa: Vector2i = casa_de(ponto)
	if not dentro(casa):
		return 0.0
	var aqui: Vector3 = ponto - origem(casa)
	var pes: int = 0
	for pe: Vector3 in montar(casa).lavouras.get("milho", PackedVector3Array()):
		if absf(pe.x - aqui.x) < 2.2 and absf(pe.z - aqui.z) < 2.2:
			pes += 1
	return clampf(pes / 6.0, 0.0, 1.0)


## O que se pisa ali, fora dos prédios.
static func piso_em(ponto: Vector3) -> Passos.Piso:
	match solo_em(ponto):
		1, 2:
			return Passos.Piso.CONCRETO
		6:
			return Passos.Piso.LAMA
		7:
			return Passos.Piso.AGUA
	return Passos.Piso.MATO


# --- Ruas --------------------------------------------------------------------

static func _ruas() -> AStar2D:
	if _malha == null:
		_malha = AStar2D.new()
		var tudo: DadosCidade = dados()
		for no: int in tudo.nos.size():
			_malha.add_point(no, tudo.nos[no])
		for vez: int in range(0, tudo.trechos.size(), 2):
			_malha.connect_points(tudo.trechos[vez], tudo.trechos[vez + 1])
		_emendar()
	return _malha


## Ponta solta que encosta em outra via se liga a ela, e duas pontas vizinhas (as trilhas do acampamento) uma à outra.
static func _emendar() -> void:
	var tudo: DadosCidade = dados()
	var pontas: Array[int] = []
	for no: int in tudo.nos.size():
		if _malha.get_point_connections(no).size() == 1:
			pontas.append(no)
	for ponta: int in pontas:
		var aqui: Vector2 = tudo.nos[ponta]
		for outra: int in pontas:
			if outra != ponta and aqui.distance_to(tudo.nos[outra]) < PONTAS:
				_malha.connect_points(ponta, outra)
		for vez: int in range(0, tudo.trechos.size(), 2):
			var a: int = tudo.trechos[vez]
			var b: int = tudo.trechos[vez + 1]
			if ponta != a and ponta != b and Geometry2D.get_closest_point_to_segment(aqui, tudo.nos[a], tudo.nos[b]).distance_to(aqui) < ENCOSTA:
				_malha.connect_points(ponta, a)
				_malha.connect_points(ponta, b)


## O trecho de rua mais perto: as duas pontas, e o ponto dele mais próximo.
static func _trecho_perto(ponto: Vector3) -> Array:
	var tudo: DadosCidade = dados()
	var aqui: Vector2 = Vector2(ponto.x, ponto.z)
	var melhor: Array = []
	var menor: float = INF
	for vez: int in range(0, tudo.trechos.size(), 2):
		var perto: Vector2 = Geometry2D.get_closest_point_to_segment(aqui, tudo.nos[tudo.trechos[vez]], tudo.nos[tudo.trechos[vez + 1]])
		var longe: float = perto.distance_squared_to(aqui)
		if longe < menor:
			menor = longe
			melhor = [tudo.trechos[vez], tudo.trechos[vez + 1], perto]
	return melhor


static func _no_chao(ponto: Vector2) -> Vector3:
	return Vector3(ponto.x, altura(Vector3(ponto.x, 0.0, ponto.y)), ponto.y)


static func na_rua_mais_perto(ponto: Vector3) -> Vector3:
	return _no_chao(_trecho_perto(ponto)[2])


## Para onde corre a rua mais perto.
static func rumo_da_rua(ponto: Vector3) -> Vector3:
	var trecho: Array = _trecho_perto(ponto)
	var rumo: Vector2 = (dados().nos[trecho[1]] - dados().nos[trecho[0]]).normalized()
	return Vector3(rumo.x, 0.0, rumo.y)


## Caminho a pé pelo meio das vias, de um ponto a outro.
static func rota(de: Vector3, ate: Vector3) -> PackedVector3Array:
	var a: Array = _trecho_perto(de)
	var b: Array = _trecho_perto(ate)
	var caminho: PackedVector3Array = [_no_chao(a[2])]
	var mesmo: bool = a[0] == b[0] and a[1] == b[1]
	if not mesmo:
		var melhor: PackedVector2Array = []
		var menor: float = INF
		for saida: int in [a[0], a[1]]:
			for chegada: int in [b[0], b[1]]:
				var trilha: PackedVector2Array = _ruas().get_point_path(saida, chegada)
				if trilha.is_empty():
					continue
				var soma: float = (a[2] as Vector2).distance_to(trilha[0]) + (b[2] as Vector2).distance_to(trilha[-1])
				for passo: int in range(1, trilha.size()):
					soma += trilha[passo - 1].distance_to(trilha[passo])
				if soma < menor:
					menor = soma
					melhor = trilha
		for ponto: Vector2 in melhor:
			caminho.append(_no_chao(ponto))
	caminho.append(_no_chao(b[2]))
	return caminho


## Ali se encontram três vias ou mais?
static func e_cruzamento(ponto: Vector2) -> bool:
	var no: int = _ruas().get_closest_point(ponto)
	return _ruas().get_point_position(no).distance_to(ponto) < 1.0 and _ruas().get_point_connections(no).size() > 2


## Um cruzamento qualquer do mapa.
static func esquina(sorte: RandomNumberGenerator) -> Vector3:
	return _no_chao(dados().nos[sorte.randi() % dados().nos.size()])


## As duas vias mais próximas: ["Avenida Central", "Rua do Comércio"].
static func endereco(ponto: Vector3) -> PackedStringArray:
	var aqui: Vector2 = Vector2(ponto.x, ponto.z)
	var lista: Array[Array] = []
	for qual: int in dados().nomes.size():
		var linha: PackedVector2Array = dados().linhas[qual]
		var menor: float = INF
		for passo: int in range(1, linha.size()):
			menor = minf(menor, Geometry2D.get_closest_point_to_segment(aqui, linha[passo - 1], linha[passo]).distance_to(aqui))
		lista.append([menor, dados().nomes[qual]])
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return [lista[0][1], lista[1][1]]
