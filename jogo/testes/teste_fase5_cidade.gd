extends TesteBase
## Fase 5: a planta, o carregamento por quarteirões, as portas, os itens e a memória deles.

const CENA: PackedScene = preload("res://mundo/cidade/cidade.tscn")

var _cidade: Cidade
var _blocos: Carregador


func _ready() -> void:
	await _preparar(CENA)
	(_area as Cidade).acampamento.abertura.pular()
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	_cidade = _area as Cidade
	_blocos = _cidade.carregador
	_cidade.eventos.set_physics_process(false)
	_cidade.horda.set_physics_process(false)
	for zumbi: Zumbi in _cidade.horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	_testar_planta()
	await _testar_carregamento()
	await _testar_itens()
	await _testar_interiores()
	await _testar_caminhos()
	await _testar_relevo()
	await _testar_mapa()
	await _testar_partida()
	_terminar()


func _testar_planta() -> void:
	print("Planta")
	_checar(PlantaCidade.AREA.size == Vector2(PlantaCidade.COLUNAS, PlantaCidade.LINHAS) * PlantaCidade.LADO and PlantaCidade.AREA.size.x >= 2300.0, "o mapa tem 2,3 por 1,8 km")
	for letra: String in ["l", "m", "g", "p", "o", "s", "i", "a", "c", "q", "h", "t", "e", "k", "f", "d"]:
		_checar(not PlantaCidade.procurar(letra).is_empty(), "existe no mapa: " + tr(PlantaCidade.NOMES[letra]))
	var predios: int = 0
	var tipos: Dictionary[String, bool] = {}
	var zonas: Dictionary[String, bool] = {}
	for casa: Vector2i in PlantaCidade.casas():
		zonas[PlantaCidade.zona(casa)] = true
		for predio: Array in PlantaCidade.montar(casa).predios:
			predios += 1
			tipos[predio[0]] = true
	_checar(predios > 250 and tipos.size() >= 37, "%d construções abertas de %d tipos" % [predios, tipos.size()])
	for terra: String in PlantaCidade.NOMES:
		_checar(terra.length() == 1 or zonas.has(terra), "a terra %s aparece no mapa" % tr(PlantaCidade.NOMES[terra]))
	for fazenda: String in PlantaCidade.FAZENDAS:
		var tem: Dictionary[String, bool] = {}
		for casa: Vector2i in PlantaCidade.casas():
			for predio: Array in PlantaCidade.montar(casa).predios:
				if PlantaCidade.zona(casa) == fazenda:
					tem[predio[0]] = true
		_checar(tem.has("celeiro") or tem.has("silo"), "%s tem celeiro ou silo" % tr(PlantaCidade.NOMES[fazenda]))
	_checar(PlantaCidade.zona(PlantaCidade.casa_de(PlantaCidade.procurar("a")[0].origin)) == PlantaCidade.PARTIDA, "o jogador acorda dentro da mata")
	_checar(PlantaCidade.endereco(Vector3(1.0, 0.0, 2.0)).has("Avenida Central"), "o zero é o cruzamento do centro")
	_checar(PlantaCidade.dados().trechos.size() >= 300, "%d trechos de estrada e rua" % [PlantaCidade.dados().trechos.size() / 2.0])
	var alto: float = 0.0
	for casa: Vector2i in PlantaCidade.casas():
		alto = maxf(alto, PlantaCidade.altura(PlantaCidade.origem(casa)))
	_checar(alto > 8.0, "há morros: o mais alto passa de %.0f m" % alto)
	for nome: StringName in PlantaCidade.NOMES.values():
		_checar(tr(nome) != String(nome), "o lugar %s tem nome escrito" % nome)


func _testar_carregamento() -> void:
	print("Quarteirões")
	_checar(_jogador.is_on_floor(), "o jogador começa de pé no chão")
	_checar(_blocos.blocos.size() <= 49 and _blocos.blocos.size() >= 25, "%d quadras à volta, não as 1008" % _blocos.blocos.size())
	_checar(_blocos.pronto_em(_jogador.global_position), "o quarteirão da chegada está pronto")
	# Anda três quarteirões em passos, como quem corre.
	var aqui: Vector3 = Vector3(130.0, 0.1, 2.5)
	await _levar(aqui, PI * 0.5)
	await _fisica(5)
	_blocos.set_process(false)
	var pior: float = 0.0
	var demorados: int = 0
	var sem_chao: int = 0
	for passo: int in 220:
		aqui.x -= 0.9
		_jogador.global_position = aqui
		await get_tree().process_frame
		var antes: int = Time.get_ticks_usec()
		_blocos._process(0.016)
		var levou: float = (Time.get_ticks_usec() - antes) / 1000.0
		pior = maxf(pior, levou)
		demorados += int(levou > 30.0)
		sem_chao += int(not _blocos.pronto_em(aqui))
	_blocos.set_process(true)
	_checar(sem_chao == 0, "nunca se pisa num quarteirão por montar")
	# Outros testes disputam a máquina: um passo isolado pode atrasar sem culpa do jogo.
	_checar(demorados <= 4, "montar aos poucos: %d de 220 passos acima de 30 ms, o pior com %.1f" % [demorados, pior])
	_checar(_blocos.blocos.size() == 49, "os que ficaram para trás foram embora")
	_checar(_blocos.blocos.keys().all(func(casa: Vector2i) -> bool: return absi(casa.x - _blocos.centro.x) <= 3), "só há quarteirão por perto")


func _testar_itens() -> void:
	print("Itens")
	await _levar(PlantaCidade.procurar("m")[0] * Vector3(0.0, 0.2, 2.0), 0.0)
	_blocos.montar_agora()
	var armario: Carregador.Peca = null
	var cheios: int = 0
	var total: int = 0
	for casa: Vector2i in _blocos._pecas:
		for peca: Carregador.Peca in _blocos._pecas[casa]:
			if peca.no is Recipiente:
				total += 1
				if not (peca.no as Recipiente).inventario.pilhas.is_empty():
					cheios += 1
					armario = peca
	_checar(total > 10 and cheios > total / 4.0, "%d móveis de guardar por perto, %d com alguma coisa" % [total, cheios])
	var movel: Recipiente = armario.no as Recipiente
	var tinha: int = movel.inventario.pilhas.size()
	_checar(tr("RECIPIENTE_" + String(movel.nome)) != "RECIPIENTE_" + String(movel.nome) or tr(movel.nome) != String(movel.nome), "o móvel tem nome escrito")
	movel.inventario.transferir(movel.inventario.pilhas[0], _jogador.inventario)
	var sobrou: int = movel.inventario.pilhas.size()
	_checar(sobrou < tinha or movel.inventario.pilhas.is_empty(), "dá para pegar o que há dentro")
	var onde: Vector3 = _jogador.global_position
	await _levar(Vector3(300.0, PlantaCidade.altura(Vector3(300.0, 0.0, 80.0)) + 0.2, 80.0), 0.0)
	_blocos.montar_agora()
	_checar(armario.no == null, "longe, o móvel se desmonta")
	await _levar(onde, 0.0)
	_blocos.montar_agora()
	var igual: Recipiente = null
	for casa: Vector2i in _blocos._pecas:
		for peca: Carregador.Peca in _blocos._pecas[casa]:
			if peca.chave == armario.chave:
				igual = peca.no as Recipiente
	_checar(igual != null and igual.inventario.pilhas.size() == sobrou, "na volta, continua como foi deixado")


## Abertos por natureza: não têm porta.
const SEM_PORTA: Array[String] = ["barracas", "acampamento", "torre_vigia", "hangar", "barraca_militar", "castelo", "vagao", "trapiche"]
## Sem teto em todo lugar.
const SEM_TETO: Array[String] = ["barracas", "castelo", "trapiche", "torre_vigia"]


## Em cada tipo de prédio: há piso, porta que abre, algo a pegar e lugar para ficar de pé.
func _testar_interiores() -> void:
	print("Interiores")
	var vistos: Dictionary[String, bool] = {}
	for casa: Vector2i in PlantaCidade.casas():
		for predio: Array in PlantaCidade.montar(casa).predios:
			var nome: String = predio[0]
			var dados: DadosPredio = BlocoCidade.dados_de(nome)
			if vistos.has(nome) or dados.tocas.is_empty():
				continue
			vistos[nome] = true
			_jogador.global_position = PlantaCidade.no_mundo(predio[1], casa) * dados.tocas[0] + Vector3.UP * 0.15
			_jogador.velocity = Vector3.ZERO
			_blocos.montar_agora()
			await _fisica(20)
			var tipos: Dictionary[StringName, int] = {}
			for peca: Dictionary in dados.pecas:
				tipos[peca["tipo"]] = tipos.get(peca["tipo"], 0) + 1
			_checar(_jogador.is_on_floor() and (_blocos.coberto(_jogador.global_position) or nome in SEM_TETO)
				and (tipos.get(&"porta", 0) > 0 or nome in SEM_PORTA) and tipos.get(&"recipiente", 0) > 0,
				"%s: chão, teto, %d portas, %d móveis" % [nome, tipos.get(&"porta", 0), tipos.get(&"recipiente", 0)])
	_checar(vistos.size() >= 10, "%d tipos de construção com interior" % vistos.size())
	var portas: Array[Node] = _blocos.find_children("*", "Porta", false, false)
	if portas.is_empty():
		portas = _blocos.get_children().filter(func(no: Node) -> bool: return no is Porta)
	_checar(not portas.is_empty(), "há portas de verdade por perto")
	var porta: Porta = portas[0]
	porta.interagir(_jogador)
	await _fisica(60)
	_checar(porta.aberta, "a porta abre")


## Os mortos conseguem ir de um quarteirão ao outro e para dentro das casas?
func _testar_caminhos() -> void:
	print("Caminhos")
	await _levar(Vector3(0.0, 0.1, 0.0), 0.0)
	_blocos.montar_agora()
	# O mapa de caminhos se refaz em outra linha de execução, em tempo real.
	for vez: int in 30:
		OS.delay_msec(40)
		await _fisica(2)
	var mapa: RID = _jogador.get_world_3d().navigation_map
	var bons: int = 0
	var destinos: Array[Vector3] = [Vector3(-60.0, 0.1, 5.0), Vector3(60.0, 0.1, 5.0), Vector3(1.0, 0.1, 60.0), Vector3(-1.0, 0.1, -60.0), Vector3(50.0, 0.1, 84.0)]
	for destino: Vector3 in destinos:
		var rota: PackedVector3Array = NavigationServer3D.map_get_path(mapa, Vector3(1.0, 0.1, 1.0), destino, true, 3)
		bons += int(not rota.is_empty() and rota[-1].distance_to(destino) < 1.5)
	_checar(bons == destinos.size(), "há caminho pelas ruas entre quarteirões (%d de %d)" % [bons, destinos.size()])
	# Uma rua residencial, com casas e lojas abertas.
	var moradia: Transform3D = Transform3D.IDENTITY
	var vizinhas: int = 0
	for casa: Vector2i in PlantaCidade.casas():
		if PlantaCidade.montar(casa).predios.size() > vizinhas:
			vizinhas = PlantaCidade.montar(casa).predios.size()
			moradia = PlantaCidade.no_mundo(PlantaCidade.montar(casa).predios[0][1], casa)
	var rua: Vector3 = PlantaCidade.na_rua_mais_perto(moradia * Vector3(0.0, 0.0, 4.0)) + Vector3.UP * 0.1
	await _levar(rua, 0.0)
	_blocos.montar_agora()
	for vez: int in 30:
		OS.delay_msec(40)
		await _fisica(2)
	var dentro: int = 0
	var salas: int = 0
	for casa: Vector2i in _blocos.blocos:
		for predio: Array in PlantaCidade.montar(casa).predios:
			for toca: Vector3 in BlocoCidade.dados_de(predio[0]).tocas:
				var sala: Vector3 = PlantaCidade.no_mundo(predio[1], casa) * toca
				# Mais longe que isto as portas não existem, e a passagem é por elas.
				if sala.distance_to(rua) > 40.0:
					continue
				var rota: PackedVector3Array = NavigationServer3D.map_get_path(mapa, rua, sala, true, 3)
				salas += 1
				if not rota.is_empty() and rota[-1].distance_to(sala) < 1.2:
					dentro += 1
				else:
					print("    fechada: %s em %s" % [predio[0], sala])
	_checar(salas >= 4 and dentro >= salas * 0.9, "chega-se a %d de %d salas" % [dentro, salas])


## Morros, mata, roça e pedras: o chão segura, o tronco barra e o milho esconde.
func _testar_relevo() -> void:
	print("Morros, mata e roça")
	var firmes: int = 0
	var lugares: Array[Vector2] = [Vector2(-655.0, -540.0), Vector2(640.0, -640.0), Vector2(-440.0, -170.0), Vector2(540.0, 640.0), Vector2(-700.0, 160.0)]
	for lugar: Vector2 in lugares:
		var aqui: Vector3 = PlantaCidade.chao_mais_perto(Vector3(lugar.x, 0.0, lugar.y))
		await _levar(aqui, 0.0)
		_blocos.montar_agora()
		await _fisica(40)
		firmes += int(_jogador.is_on_floor() and absf(_jogador.global_position.y - PlantaCidade.altura(_jogador.global_position)) < 0.35)
	_checar(firmes == lugares.size(), "anda-se na altura certa em %d de %d pontos do vale" % [firmes, lugares.size()])
	var casa: Vector2i = PlantaCidade.casa_de(PlantaCidade.procurar("a")[0].origin) + Vector2i(1, 1)
	var arvore: Vector3 = PlantaCidade.origem(casa) + PlantaCidade.montar(casa).arvores[0]
	var chao: float = PlantaCidade.altura(arvore)
	await _levar(Vector3(arvore.x, chao + 0.1, arvore.z + 1.6), 0.0)
	_blocos.montar_agora()
	await _segurar(&"mover_frente", 40)
	_checar(_jogador.global_position.z > arvore.z + 0.4 or absf(_jogador.global_position.x - arvore.x) > 0.4, "ninguém atravessa um tronco")
	await _levar(PlantaCidade.procurar("a")[0].origin + Vector3.UP * 0.1, 0.0)
	var pes: Vector3 = Vector3.INF
	for quadra: Vector2i in PlantaCidade.casas():
		var milho: PackedVector3Array = PlantaCidade.montar(quadra).lavouras.get("milho", PackedVector3Array())
		if milho.size() > 60:
			pes = PlantaCidade.origem(quadra) + milho[milho.size() / 2]
			break
	_checar(PlantaCidade.escondido_no_milho(pes) > 0.6 and PlantaCidade.escondido_no_milho(Vector3.ZERO) == 0.0, "no meio do milho dá para se esconder")
	await _levar(Vector3(pes.x, PlantaCidade.altura(pes) + 0.1, pes.z), 0.0)
	_blocos.montar_agora()
	await _fisica(20)
	_checar(_jogador.furtividade.visibilidade() < 0.75, "e os mortos enxergam menos quem está lá (%.2f)" % _jogador.furtividade.visibilidade())
	_jogador.global_position.y = -40.0
	await _fisica(3)
	_checar(_jogador.global_position.y > PlantaCidade.altura(_jogador.global_position), "quem cai para fora do mundo volta")


func _testar_mapa() -> void:
	print("Mapa e lugares")
	await _levar(PlantaCidade.procurar("s")[0] * Vector3(0.0, 0.1, 5.0), 0.0)
	_blocos.montar_agora()
	await _fisica(5)
	_checar(_cidade.mapa.vistos.has(PlantaCidade.casa_de(_jogador.global_position)), "o mapa anota por onde se passou")
	_checar(_interface.hud._lugar.text == "LUGAR_ESCOLA", "o nome do lugar aparece na chegada")
	_controles.oferecer(&"mapa", true)
	_checar(_controles.botao_da_acao(&"mapa") != null and _interface.tem_mapa(), "há botão de mapa na tela")
	Input.action_press(&"mapa")
	await _quadros(2)
	Input.action_release(&"mapa")
	await _quadros(3)
	_checar(_cidade.mapa.visible and get_tree().paused, "o mapa abre e para o jogo")
	var mapa: TelaMapa = _cidade.mapa
	mapa.ver(Vector2(20.0, 30.0), 2.0)
	var dedo: Vector2 = mapa._folha.size * Vector2(0.3, 0.6)
	var embaixo: Vector2 = mapa._no_mundo(dedo)
	mapa.aproximar(1.4, dedo)
	_checar(mapa.escala > 2.7 and mapa._no_mundo(dedo).distance_to(embaixo) < 0.5, "aproximar mantém parado o lugar debaixo do dedo")
	for passo: Array in [[true, 0, dedo], [true, 1, dedo + Vector2(100.0, 0.0)]]:
		var toque: InputEventScreenTouch = InputEventScreenTouch.new()
		toque.pressed = passo[0]
		toque.index = passo[1]
		toque.position = passo[2]
		mapa._mexer(toque)
	var arrasto: InputEventScreenDrag = InputEventScreenDrag.new()
	arrasto.index = 1
	arrasto.position = dedo + Vector2(60.0, 0.0)
	mapa._mexer(arrasto)
	_checar(mapa.escala < 2.0, "dois dedos juntando afastam o mapa")
	mapa.ver(Vector2(99999.0, 0.0), 0.001)
	_checar(PlantaCidade.AREA.grow(1.0).encloses(Rect2(mapa._no_mundo(Vector2.ZERO), mapa._folha.size / mapa.escala)), "o mapa nunca descola da beirada")
	_cidade.mapa.fechar()
	await _quadros(3)
	_checar(not get_tree().paused, "fecha e o jogo volta")


func _testar_partida() -> void:
	print("Salvar e voltar")
	Partida.cama = {}
	_cidade.salvar()
	var tempo: int = Time.get_ticks_usec()
	var antes: Dictionary = _cidade._retrato()
	var levou: float = (Time.get_ticks_usec() - tempo) / 1000.0
	_checar(Partida.tem_salvo() and Partida.cama.is_empty(), "salvar guarda o lugar de agora, sem mexer na cama")
	_checar(levou < 25.0, "sem travar o jogo: %.1f ms" % levou)
	_checar(((antes["mundo"] as Dictionary).values()[0] as Variant) != null, "com o que já foi aberto na cidade")
	_cidade._ao_acordar()
	_checar(not Partida.cama.is_empty(), "dormir marca o ponto de volta")
	Partida.nova()
	_checar(not Partida.tem_salvo() and Partida.cama.is_empty(), "partida nova começa do zero")
