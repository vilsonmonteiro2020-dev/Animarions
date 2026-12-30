class_name PlantaCidade
extends RefCounted
## O mapa da cidade: Manhattan da 5ª à 9ª Avenida e da rua 40 à 52, com ruas e prédios nos lugares reais.
##
## O mundo é plano. x cresce para o leste, z para o sul, e o zero é a 7ª Avenida com a rua 45.
## Os dados vêm prontos de mundo/cidade/manhattan.res, dividido em quadras de 64 m.

const LADO: float = 64.0
const COLUNAS: int = 20
const LINHAS: int = 16
const AREA: Rect2 = Rect2(-640.0, -576.0, 1280.0, 1024.0)
## Altura da calçada e do piso dos prédios.
const DEGRAU: float = 0.06
const PISO: float = 0.1
const DADOS: String = "res://mundo/cidade/manhattan.res"
## Perto disto de um lugar especial, é o nome dele que aparece (m).
const VIZINHO: float = 30.0

## Bairros: t Times Square, b Bryant Park, h Hell's Kitchen, d teatros, r Rockefeller, n centro.
## Lugares: l hospital, m mercado, g posto, p delegacia, o oficina, s escola.
const NOMES: Dictionary[String, StringName] = {
	"t": &"LUGAR_TIMES_SQUARE", "b": &"LUGAR_BRYANT_PARK", "h": &"LUGAR_HELLS_KITCHEN", "d": &"LUGAR_TEATROS",
	"r": &"LUGAR_ROCKEFELLER", "n": &"LUGAR_MIDTOWN", "l": &"LUGAR_HOSPITAL", "m": &"LUGAR_MERCADO", "g": &"LUGAR_POSTO",
	"p": &"LUGAR_DELEGACIA", "o": &"LUGAR_OFICINA", "s": &"LUGAR_ESCOLA",
}
## Chance de haver um morto em cada cômodo marcado, por construção.
const NA_TOCA: Dictionary[String, float] = {"moradia": 0.4, "mercado": 0.7, "posto": 0.5, "delegacia": 0.8, "oficina": 0.6, "escola": 0.75}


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
	## Placas de esquina: [Transform3D, avenida, rua].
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
	return montar(casa).zona if dentro(casa) else "n"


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
		q.predios.append([predio[0], Transform3D(Basis(Vector3.UP, predio[3]), Vector3(predio[1], PISO, predio[2]) - canto)])
	for nome: String in ficha["enfeites"]:
		var lugares: Array = []
		for v: Array in ficha["enfeites"][nome]:
			lugares.append(Transform3D(Basis(Vector3.UP, v[3]), Vector3(v[0], v[1], v[2]) - canto))
		q.enfeites[nome] = lugares
	for v: Array in ficha["veiculos"]:
		q.veiculos.append([StringName(v[0]), Transform3D(Basis(Vector3.UP, v[4]), Vector3(v[1], v[2], v[3]) - canto), v[5], int(v[6])])
	for v: Array in ficha["arvores"]:
		q.arvores.append(Vector3(v[0] - canto.x, v[1], v[2] - canto.z))
	for v: Array in ficha["moitas"]:
		q.moitas.append(Vector3(v[0] - canto.x, v[1], v[2] - canto.z))
	for v: Array in ficha["zumbis"]:
		q.zumbis.append(Vector3(v[0], v[1], v[2]) - canto)
	for v: Array in ficha["placas"]:
		q.placas.append([Transform3D(Basis(Vector3.UP, v[2]), Vector3(v[0], 0.0, v[1]) - canto), v[3], v[4]])
	_prontos[casa] = q
	return q


## Retângulo de um prédio, no mundo, em x e z.
static func sombra_de(retangulo: Rect2, onde: Transform3D) -> Rect2:
	var a: Vector3 = onde * Vector3(retangulo.position.x, 0.0, retangulo.position.y)
	var b: Vector3 = onde * Vector3(retangulo.end.x, 0.0, retangulo.end.y)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))


## 0 parede, 1 rua, 2 calçada, 3 grama, 4 dentro de prédio.
static func solo_em(ponto: Vector3) -> int:
	var x: int = floori(ponto.x - AREA.position.x)
	var z: int = floori(ponto.z - AREA.position.y)
	if x < 0 or z < 0 or x >= int(AREA.size.x) or z >= int(AREA.size.y):
		return 0
	return dados().pisos[z * int(AREA.size.x) + x]


## Dentro do vão de um prédio, onde ninguém deveria estar: nada de chão num raio de mais de um metro e meio.
static func no_oco(ponto: Vector3) -> bool:
	for vez: int in 9:
		var passo: Vector3 = Vector3.ZERO if vez == 0 else Vector3.RIGHT.rotated(Vector3.UP, vez * TAU / 8.0) * 1.6
		if solo_em(ponto + passo) != 0:
			return false
	return true


## A calçada ou rua mais próxima, com folga para não nascer dentro da parede.
static func chao_mais_perto(ponto: Vector3) -> Vector3:
	for raio: int in range(1, 90):
		for vez: int in 24:
			var ali: Vector3 = ponto + Vector3.RIGHT.rotated(Vector3.UP, vez * TAU / 24.0) * raio
			var livre: bool = true
			for lado: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				livre = livre and solo_em(ali + lado) in [1, 2, 3]
			if livre:
				return Vector3(ali.x, PISO + 0.1, ali.z)
	return ponto


## O que se pisa ali, fora dos prédios.
static func piso_em(ponto: Vector3) -> Passos.Piso:
	return Passos.Piso.MATO if solo_em(ponto) == 3 else Passos.Piso.CONCRETO


# --- Ruas --------------------------------------------------------------------

static func _ruas() -> AStar2D:
	if _malha == null:
		_malha = AStar2D.new()
		var tudo: DadosCidade = dados()
		for no: int in tudo.nos.size():
			_malha.add_point(no, tudo.nos[no])
		for vez: int in range(0, tudo.trechos.size(), 2):
			_malha.connect_points(tudo.trechos[vez], tudo.trechos[vez + 1])
	return _malha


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


static func na_rua_mais_perto(ponto: Vector3) -> Vector3:
	var perto: Vector2 = _trecho_perto(ponto)[2]
	return Vector3(perto.x, 0.0, perto.y)


## Para onde corre a rua mais perto.
static func rumo_da_rua(ponto: Vector3) -> Vector3:
	var trecho: Array = _trecho_perto(ponto)
	var rumo: Vector2 = (dados().nos[trecho[1]] - dados().nos[trecho[0]]).normalized()
	return Vector3(rumo.x, 0.0, rumo.y)


## Caminho a pé pelo meio das ruas, de um ponto a outro.
static func rota(de: Vector3, ate: Vector3) -> PackedVector3Array:
	var a: Array = _trecho_perto(de)
	var b: Array = _trecho_perto(ate)
	var caminho: PackedVector3Array = [Vector3((a[2] as Vector2).x, 0.0, (a[2] as Vector2).y)]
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
			caminho.append(Vector3(ponto.x, 0.0, ponto.y))
	caminho.append(Vector3((b[2] as Vector2).x, 0.0, (b[2] as Vector2).y))
	return caminho


## Um cruzamento qualquer da cidade.
static func esquina(sorte: RandomNumberGenerator) -> Vector3:
	var no: Vector2 = dados().nos[sorte.randi() % dados().nos.size()]
	return Vector3(no.x, 0.0, no.y)


## A avenida e a rua mais próximas, como um nova-iorquino diria: ["7th Avenue", "W 45th Street"].
static func endereco(ponto: Vector3) -> PackedStringArray:
	var aqui: Vector2 = Vector2(ponto.x, ponto.z)
	var perto: PackedStringArray = ["", ""]
	var menor: PackedFloat32Array = [INF, INF]
	for qual: int in dados().nomes.size():
		var linha: PackedVector2Array = dados().linhas[qual]
		var tipo: int = int(dados().nomes[qual].begins_with("W "))
		for passo: int in range(1, linha.size()):
			var longe: float = Geometry2D.get_closest_point_to_segment(aqui, linha[passo - 1], linha[passo]).distance_to(aqui)
			if longe < menor[tipo]:
				menor[tipo] = longe
				perto[tipo] = dados().nomes[qual]
	return perto
