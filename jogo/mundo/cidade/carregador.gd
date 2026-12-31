class_name Carregador
extends Node3D
## Monta os quarteirões em volta do jogador e desmonta os que ficaram para trás.
##
## Trabalha um pouco por quadro. Portas, armários, camas e itens só existem perto do jogador;
## o que foi aberto, pego ou deixado aberto fica anotado em "memoria".

## Até quantos quarteirões de distância se vê a cidade, por qualidade.
const ALCANCE: Array[int] = [2, 3, 3]
## O jogador precisa sair isto do quarteirão do centro para outro virar o centro (m).
const FOLGA: float = 6.0
## Tempo gasto por quadro montando coisas (ms).
const TEMPO_POR_QUADRO: float = 3.0
const PERTO: float = 45.0
## Há móveis em todo prédio: só os dos lugares mais próximos existem de verdade.
const PERTO_DENTRO: float = 24.0
const PERTO_DA_JANELA: float = 12.0
const DEMORA_A_SUMIR: float = 9.0
const INTERVALO: float = 0.25
## As barreiras ficam a esta distância do fim do mapa (m).
const FIM: float = 20.0
## Abaixo do fundo do mar há um último chão (m).
const FUNDO_DO_MAR: float = -14.0
## Fim da chave que guarda as tábuas de uma porta ou janela.
const TABUAS: String = "_t"
const TABELA: String = "res://mundo/cidade/saque/%s.tres"


class Peca:
	var chave: String
	var casa: Vector2i
	var dados: Dictionary
	var onde: Transform3D
	var no: Node3D


var jogador: Jogador
## Chave da peça → pilhas do armário, true para porta aberta ou item já pego.
var memoria: Dictionary[String, Variant] = {}
var centro: Vector2i = Vector2i(-99, -99)
var blocos: Dictionary[Vector2i, BlocoCidade] = {}

var _pecas: Dictionary[Vector2i, Array] = {}
var _espera: float = 0.0
var _fila: Array[Peca] = []


func iniciar(quem: Jogador) -> void:
	jogador = quem
	BlocoCidade.memoria = memoria
	if BlocoCidade.arvoredo == null:
		BlocoCidade.arvoredo = Arvoredo.new()
	var chao: StaticBody3D = StaticBody3D.new()
	chao.collision_mask = 0
	chao.set_meta(&"piso", Passos.Piso.CONCRETO)
	var meio: Vector2 = PlantaCidade.AREA.get_center()
	var tudo: Vector2 = PlantaCidade.AREA.size
	_bloquear(chao, Vector3(meio.x, FUNDO_DO_MAR, meio.y), Vector3(tudo.x + 40.0, 2.0, tudo.y + 40.0))
	# Paredes invisíveis no fim do mapa.
	for lado: float in [-0.5, 0.5]:
		_bloquear(chao, Vector3(meio.x + lado * (tudo.x - FIM * 2.0), 30.0, meio.y), Vector3(2.0, 140.0, tudo.y))
		_bloquear(chao, Vector3(meio.x, 30.0, meio.y + lado * (tudo.y - FIM * 2.0)), Vector3(tudo.x, 140.0, 2.0))
	add_child(chao)
	add_child(VistaCidade.new())
	Configuracoes.mudou.connect(_arrumar)
	montar_agora()


func _bloquear(corpo: StaticBody3D, centro: Vector3, tamanho: Vector3) -> void:
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	forma.position = centro
	corpo.add_child(forma)


## Monta tudo em volta de uma vez: no começo e depois de um salto grande.
func montar_agora() -> void:
	centro = PlantaCidade.casa_de(jogador.global_position)
	_arrumar()
	for casa: Vector2i in blocos:
		while blocos[casa].pendente():
			blocos[casa].passo()
	_procurar_pecas()
	while not _fila.is_empty():
		_criar_peca(_fila.pop_front())


func _process(delta: float) -> void:
	if jogador == null:
		return
	_seguir()
	var limite: int = Time.get_ticks_usec() + int(TEMPO_POR_QUADRO * 1000.0)
	while Time.get_ticks_usec() < limite:
		var bloco: BlocoCidade = _mais_urgente()
		if bloco == null:
			break
		bloco.passo()
	_espera -= delta
	if _espera <= 0.0:
		_espera = INTERVALO
		_procurar_pecas()
	elif not _fila.is_empty():
		_criar_peca(_fila.pop_front())


## Há chão, paredes e caminho montados ali?
func pronto_em(ponto: Vector3) -> bool:
	var casa: Vector2i = PlantaCidade.casa_de(ponto)
	return blocos.has(casa) and blocos[casa].perto and not blocos[casa].pendente()


func _seguir() -> void:
	var aqui: Vector3 = jogador.global_position
	var casa: Vector2i = PlantaCidade.casa_de(aqui)
	if casa == centro or not PlantaCidade.dentro(casa):
		return
	if maxi(absi(casa.x - centro.x), absi(casa.y - centro.y)) > 1:
		montar_agora()
		return
	# As ruas passam na divisa: só troca quem já saiu um pouco do quarteirão, para não ficar indo e vindo.
	var antes: Vector3 = PlantaCidade.origem(centro)
	var area: Rect2 = Rect2(antes.x, antes.z, PlantaCidade.LADO, PlantaCidade.LADO).grow(FOLGA)
	if not area.has_point(Vector2(aqui.x, aqui.z)):
		centro = casa
		_arrumar()


func _arrumar() -> void:
	var alcance: int = ALCANCE[clampi(Configuracoes.obter_int(&"qualidade"), 0, ALCANCE.size() - 1)]
	for casa: Vector2i in blocos.keys():
		if maxi(absi(casa.x - centro.x), absi(casa.y - centro.y)) > alcance:
			_soltar_pecas(casa)
			blocos[casa].queue_free()
			blocos.erase(casa)
	for z: int in range(-alcance, alcance + 1):
		for x: int in range(-alcance, alcance + 1):
			var casa: Vector2i = centro + Vector2i(x, z)
			if not PlantaCidade.dentro(casa):
				continue
			if not blocos.has(casa):
				blocos[casa] = BlocoCidade.new(casa)
				add_child(blocos[casa])
			var perto: bool = maxi(absi(x), absi(z)) <= 1
			if not perto:
				_soltar_pecas(casa)
			blocos[casa].aproximar(perto)


func _mais_urgente() -> BlocoCidade:
	var melhor: BlocoCidade = null
	var menor: int = 99
	for casa: Vector2i in blocos:
		if blocos[casa].pendente():
			var longe: int = maxi(absi(casa.x - centro.x), absi(casa.y - centro.y))
			if longe < menor:
				menor = longe
				melhor = blocos[casa]
	return melhor


# --- Telhados ----------------------------------------------------------------

## Só telhado de casa conta. A capota do carro segura a chuva, mas não deixa o dia escuro como um quarto.
func coberto(ponto: Vector3) -> bool:
	for teto: Array in _telhados(ponto, 1.0):
		if (teto[0] as Rect2).has_point(Vector2(ponto.x, ponto.z)) and ponto.y < float(teto[1]):
			return true
	return false


## Onde a chuva não entra: [retângulo em x e z, altura], do mais perto ao mais longe.
func telhados_perto(ponto: Vector3, raio: float) -> Array[Array]:
	var lista: Array[Array] = _telhados(ponto, raio)
	if jogador != null and jogador.dirigindo != null:
		# A capota também segura a chuva. Um quadrado cabe em qualquer giro do carro.
		var carro: VeiculoVivo = jogador.dirigindo
		var meio: Vector2 = Vector2(carro.global_position.x, carro.global_position.z)
		lista.append([Rect2(meio - Vector2.ONE * 1.15, Vector2.ONE * 2.3), carro.global_position.y + carro.dados.tamanho.y, 0.0])
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return lista


func _telhados(ponto: Vector3, raio: float) -> Array[Array]:
	var lista: Array[Array] = []
	var aqui: Vector2 = Vector2(ponto.x, ponto.z)
	var casa: Vector2i = PlantaCidade.casa_de(ponto)
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			var qual: Vector2i = casa + Vector2i(x, z)
			if not PlantaCidade.dentro(qual):
				continue
			for predio: Array in PlantaCidade.montar(qual).predios:
				var onde: Transform3D = PlantaCidade.no_mundo(predio[1], qual)
				if Vector2(onde.origin.x, onde.origin.z).distance_to(aqui) > raio + 40.0:
					continue
				var dados: DadosPredio = BlocoCidade.dados_de(predio[0])
				for area: Rect2 in dados.cobertos:
					var no_chao: Rect2 = PlantaCidade.sombra_de(area, onde)
					var distancia: float = aqui.distance_to(aqui.clamp(no_chao.position, no_chao.end))
					if distancia < raio:
						lista.append([no_chao, dados.teto + onde.origin.y, distancia])
	return lista


# --- Peças vivas -------------------------------------------------------------

func _pecas_de(casa: Vector2i) -> Array:
	if _pecas.has(casa):
		return _pecas[casa]
	var lista: Array[Peca] = []
	var planta: PlantaCidade.Quarteirao = PlantaCidade.montar(casa)
	for qual: int in planta.predios.size():
		var onde: Transform3D = PlantaCidade.no_mundo(planta.predios[qual][1], casa)
		var pecas: Array[Dictionary] = BlocoCidade.dados_de(planta.predios[qual][0]).pecas
		for indice: int in pecas.size():
			if pecas[indice]["tipo"] == &"letreiro":
				continue
			var peca: Peca = Peca.new()
			peca.chave = "%d_%d_%d_%d" % [casa.x, casa.y, qual, indice]
			peca.dados = pecas[indice]
			peca.onde = onde * Transform3D(Basis(Vector3.UP, pecas[indice]["giro"]), pecas[indice]["onde"])
			lista.append(peca)
		var janelas: Array[Dictionary] = BlocoCidade.dados_de(planta.predios[qual][0]).janelas
		for indice: int in janelas.size():
			var peca: Peca = Peca.new()
			peca.chave = BlocoCidade.chave_da_janela(casa, qual, indice)
			peca.casa = casa
			peca.dados = janelas[indice].merged({"tipo": &"janela", "pregada": janelas[indice]["tipo"] == &"tapada", "predio": qual}, true)
			peca.onde = onde * Transform3D(Basis(Vector3.UP, janelas[indice]["giro"]), janelas[indice]["onde"])
			lista.append(peca)
	_pecas[casa] = lista
	return lista


func _procurar_pecas() -> void:
	var aqui: Vector3 = jogador.global_position
	_fila = []
	for casa: Vector2i in blocos:
		if not blocos[casa].perto or blocos[casa].pendente():
			continue
		for peca: Peca in _pecas_de(casa):
			var longe: float = peca.onde.origin.distance_to(aqui)
			var limite: float = PERTO if peca.dados["tipo"] in [&"porta", &"veiculo", &"lampada"] else PERTO_DA_JANELA if peca.dados["tipo"] == &"janela" else PERTO_DENTRO
			if peca.no == null and longe < limite and not (peca.dados["tipo"] == &"solto" and memoria.has(peca.chave)):
				_fila.append(peca)
			elif peca.no != null and longe > limite + DEMORA_A_SUMIR:
				_soltar(peca)
	_fila.sort_custom(func(a: Peca, b: Peca) -> bool:
		return a.onde.origin.distance_squared_to(aqui) < b.onde.origin.distance_squared_to(aqui))


func _soltar_pecas(casa: Vector2i) -> void:
	for peca: Peca in _pecas.get(casa, []):
		if peca.no != null:
			_soltar(peca)


func _soltar(peca: Peca) -> void:
	if is_instance_valid(peca.no):
		_anotar(peca)
		peca.no.queue_free()
	peca.no = null


func _anotar(peca: Peca) -> void:
	if peca.no is BombaGasolina:
		memoria[peca.chave] = (peca.no as BombaGasolina).resta
	if peca.no is Porta:
		if (peca.no as Porta).aberta:
			memoria[peca.chave] = true
		else:
			memoria.erase(peca.chave)


## A memória inteira, com as portas de agora, em números e textos.
func retrato() -> Dictionary:
	for casa: Vector2i in _pecas:
		for peca: Peca in _pecas[casa]:
			if peca.no != null and is_instance_valid(peca.no):
				_anotar(peca)
	var copia: Dictionary = {}
	for chave: String in memoria:
		var valor: Variant = memoria[chave]
		if valor is Array:
			var pilhas: Array[PilhaItem] = []
			pilhas.assign(valor as Array)
			copia[chave] = PilhaItem.guardar_varias(pilhas)
		else:
			copia[chave] = valor
	return copia


## Vem antes de iniciar: os armários já nascem como ficaram.
func restaurar(antes: Dictionary) -> void:
	memoria = {}
	for chave: String in antes:
		memoria[chave] = PilhaItem.refazer_varias(antes[chave] as Array) if antes[chave] is Array else antes[chave]


func _criar_peca(peca: Peca) -> void:
	var d: Dictionary = peca.dados
	var no: Node3D
	match d["tipo"]:
		&"porta":
			var porta: Porta = Porta.new()
			porta.material = _material(d["material"])
			no = porta
		&"recipiente":
			var movel: Recipiente = Recipiente.new()
			movel.tipo = d["forma"]
			movel.tamanho = d["tamanho"]
			movel.nome = d["nome"]
			movel.material = _material(d["material"])
			no = movel
		&"janela":
			no = _criar_janela(peca)
		&"solto":
			no = _criar_solto(peca)
		&"cama":
			var cama: Cama = Cama.new()
			cama.foco = Vector3(0.0, 0.1, 0.0)
			no = cama
		&"documento":
			var papel: Documento = Documento.new()
			papel.dados = DadosDocumento.new()
			papel.dados.id = StringName(d["id"] as String)
			no = papel
		&"pia":
			no = Pia.new()
		&"esconderijo":
			no = Esconderijo.new()
		&"bomba":
			var bomba: BombaGasolina = BombaGasolina.new()
			bomba.resta = memoria.get(peca.chave, _sorte_de(peca.chave).randi_range(1, 4))
			no = bomba
		&"bancada":
			no = Bancada.new()
		&"lampada":
			var lampada: Lampada = Lampada.new()
			lampada.tipo = Lampada.Tipo.EMERGENCIA
			lampada.alcance = d["alcance"]
			no = lampada
		&"veiculo":
			var carro: Veiculo = Veiculo.new()
			carro.modelo = d["modelo"]
			carro.barro = d["barro"]
			carro.coberto = true
			no = carro
	if no == null:
		return
	no.transform = peca.onde
	peca.no = no
	add_child(no)
	if no is Porta or no is Janela:
		_lembrar_tabuas(peca)
	if no is Porta and memoria.has(peca.chave):
		(no as Porta).escancarar()
	elif no is Recipiente:
		_encher(peca)


## As tábuas que o jogador pregou ficam na memória, com o que resta delas.
func _lembrar_tabuas(peca: Peca) -> void:
	var tabuas: Tabuas = (peca.no as Porta).tabuas if peca.no is Porta else (peca.no as Janela).tabuas
	if peca.no is Porta:
		(peca.no as Porta).aceita_tabuas = true
	tabuas.por(memoria.get(peca.chave + TABUAS, 0) as int)
	tabuas.mudou.emit(tabuas.valor())
	tabuas.mudou.connect(func(valor: int) -> void:
		if valor == 0:
			memoria.erase(peca.chave + TABUAS)
		else:
			memoria[peca.chave + TABUAS] = valor)


## O prédio em volta deste ponto: [chave dele, lugar no mundo, DadosPredio]. Vazio na rua.
func predio_em(ponto: Vector3) -> Array:
	var casa: Vector2i = PlantaCidade.casa_de(ponto)
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			var qual: Vector2i = casa + Vector2i(x, z)
			if not PlantaCidade.dentro(qual):
				continue
			var predios: Array[Array] = PlantaCidade.montar(qual).predios
			for indice: int in predios.size():
				var onde: Transform3D = PlantaCidade.no_mundo(predios[indice][1], qual)
				if onde.origin.distance_to(ponto) > 45.0:
					continue
				var dados: DadosPredio = BlocoCidade.dados_de(predios[indice][0])
				for area: Rect2 in dados.cobertos:
					if ponto.y < dados.teto + onde.origin.y and PlantaCidade.sombra_de(area, onde).has_point(Vector2(ponto.x, ponto.z)):
						return ["%d_%d_%d_" % [qual.x, qual.y, indice], onde, dados]
	return []


## Por onde se entra naquela casa vindo da rua: portas de fora e janelas do térreo. [lugar, força das tábuas].
func entradas(ponto: Vector3) -> Array[Array]:
	var predio: Array = predio_em(ponto)
	var lista: Array[Array] = []
	if predio.is_empty():
		return lista
	var casa: Vector2i = Vector2i(int((predio[0] as String).get_slice("_", 0)), int((predio[0] as String).get_slice("_", 1)))
	for peca: Peca in _pecas_de(casa):
		if not peca.chave.begins_with(predio[0] as String):
			continue
		var da_rua: float = peca.onde.origin.y - PlantaCidade.altura(peca.onde.origin)
		if peca.dados["tipo"] == &"porta" and da_rua < 1.2:
			var meio: Vector3 = peca.onde * Vector3(0.54, 0.5, 0.0)
			# Porta entre dois cômodos não conta.
			if coberto(meio + peca.onde.basis.z * 1.3) and coberto(meio - peca.onde.basis.z * 1.3):
				continue
		elif peca.dados["tipo"] != &"janela" or da_rua > Janela.SOBE_ATE or da_rua < 0.2:
			continue
		var forca: int = absi(memoria.get(peca.chave + TABUAS, 0) as int)
		if peca.dados.get("pregada", false) and not memoria.has(peca.chave):
			forca = maxi(forca, Janela.PREGADA_AGUENTA)
		lista.append([peca.onde.origin, forca, peca.chave])
	return lista


## Volta à força inteira todas as tábuas daquela casa. Devolve quantas entradas consertou.
func consertar_tabuas(ponto: Vector3) -> int:
	var feitas: int = 0
	for entrada: Array in entradas(ponto):
		var chave: String = (entrada[2] as String) + TABUAS
		var valor: int = memoria.get(chave, 0)
		var cheia: int = ceili(float(absi(valor)) / Tabuas.DADOS.resistencia) * Tabuas.DADOS.resistencia
		if valor != 0 and absi(valor) < cheia:
			feitas += 1
			memoria[chave] = cheia * signi(valor)
			for casa: Vector2i in _pecas:
				for peca: Peca in _pecas[casa]:
					if peca.chave + TABUAS == chave and peca.no != null:
						((peca.no as Porta).tabuas if peca.no is Porta else (peca.no as Janela).tabuas).consertar()
	return feitas


## A mesma partida dá sempre os mesmos itens no mesmo lugar.
func _sorte_de(chave: String) -> RandomNumberGenerator:
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = hash([Partida.semente, chave])
	return sorte


func _encher(peca: Peca) -> void:
	var dentro: Inventario = (peca.no as Recipiente).inventario
	if memoria.has(peca.chave):
		dentro.pilhas.assign(memoria[peca.chave] as Array)
	else:
		var tabela: TabelaSaque = load(TABELA % peca.dados["tabela"])
		var sorte: RandomNumberGenerator = _sorte_de(peca.chave)
		if sorte.randf() >= float(peca.dados.get("saqueado", 0.0)):
			for pilha: PilhaItem in tabela.sortear(sorte, Partida.dificuldade.itens):
				dentro.adicionar(pilha)
	dentro.mudou.connect(func() -> void: memoria[peca.chave] = dentro.pilhas.duplicate())


func _criar_janela(peca: Peca) -> Janela:
	var janela: Janela = Janela.new()
	janela.largura = peca.dados["largura"]
	janela.alto = peca.dados["alto"]
	janela.peitoril = peca.dados["peitoril"]
	janela.pregada = peca.dados["pregada"]
	janela.aberta = memoria.has(peca.chave)
	janela.ao_abrir = func() -> void:
		memoria[peca.chave] = true
		var casa: Vector2i = peca.casa
		if blocos.has(casa):
			blocos[casa].abrir_janelas(int(peca.dados["predio"]))
	return janela


func _criar_solto(peca: Peca) -> ItemNoChao:
	var sorte: RandomNumberGenerator = _sorte_de(peca.chave)
	var tabela: TabelaSaque = load(TABELA % peca.dados["tabela"])
	var pilhas: Array[PilhaItem] = tabela.sortear(sorte) if sorte.randf() < float(peca.dados["chance"]) * Partida.dificuldade.itens else ([] as Array[PilhaItem])
	if pilhas.is_empty():
		memoria[peca.chave] = true
		return null
	var item: ItemNoChao = ItemNoChao.new()
	item.pilha = pilhas[0]
	item.pego.connect(func() -> void:
		memoria[peca.chave] = true
		peca.no = null)
	return item


func _material(nome: String) -> Material:
	var daqui: String = BlocoCidade.M % nome
	return load(daqui if ResourceLoader.exists(daqui) else "res://mundo/materiais/%s.tres" % nome)
