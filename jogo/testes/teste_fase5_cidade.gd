extends TesteBase
## Fase 5: a planta, o carregamento por quarteirões, as portas, os itens e a memória deles.

const CENA: PackedScene = preload("res://mundo/cidade/cidade.tscn")

var _cidade: Cidade
var _blocos: Carregador


func _ready() -> void:
	Partida.nova()
	await _preparar(CENA)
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
	await _testar_mapa()
	await _testar_partida()
	_terminar()


func _testar_planta() -> void:
	print("Planta")
	_checar(PlantaCidade.AREA.size == Vector2(PlantaCidade.COLUNAS, PlantaCidade.LINHAS) * PlantaCidade.LADO and PlantaCidade.AREA.size.x >= 1280.0, "o mapa tem 1,3 por 1 km")
	for letra: String in ["l", "m", "g", "p", "o", "s"]:
		_checar(not PlantaCidade.procurar(letra).is_empty(), "existe no mapa: " + tr(PlantaCidade.NOMES[letra]))
	var predios: int = 0
	var tipos: Dictionary[String, bool] = {}
	var zonas: Dictionary[String, bool] = {}
	for casa: Vector2i in PlantaCidade.casas():
		zonas[PlantaCidade.zona(casa)] = true
		for predio: Array in PlantaCidade.montar(casa).predios:
			predios += 1
			tipos[predio[0]] = true
	_checar(predios > 100 and tipos.size() == 12, "%d construções abertas de %d tipos" % [predios, tipos.size()])
	_checar(zonas.size() == 6, "os seis bairros aparecem")
	# Lugares de verdade, conferidos no mapa real.
	_checar(PlantaCidade.endereco(Vector3(3.0, 0.0, 5.0)) == PackedStringArray(["7th Avenue", "W 45th Street"]), "o zero é a 7ª Avenida com a rua 45")
	_checar(PlantaCidade.nome_do_lugar(Vector3(-15.0, 0.0, -90.0)) == &"LUGAR_TIMES_SQUARE", "a Times Square fica onde deve")
	_checar(PlantaCidade.nome_do_lugar(Vector3(380.0, 0.0, 285.0)) == &"LUGAR_BRYANT_PARK", "o Bryant Park também")
	_checar(PlantaCidade.dados().trechos.size() >= 300, "%d trechos de rua" % [PlantaCidade.dados().trechos.size() / 2.0])
	for nome: StringName in PlantaCidade.NOMES.values():
		_checar(tr(nome) != String(nome), "o lugar %s tem nome escrito" % nome)


func _testar_carregamento() -> void:
	print("Quarteirões")
	_checar(_jogador.is_on_floor(), "o jogador começa de pé no chão")
	_checar(_blocos.blocos.size() <= 49 and _blocos.blocos.size() >= 25, "%d quadras à volta, não as 320" % _blocos.blocos.size())
	_checar(_blocos.pronto_em(_jogador.global_position), "o quarteirão da chegada está pronto")
	# Anda três quarteirões em passos, como quem corre.
	var aqui: Vector3 = Vector3(130.0, 0.1, 5.5)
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
	await _levar(PlantaCidade.procurar("m")[1] * Vector3(0.0, 0.2, 2.0), 0.0)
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
	await _levar(Vector3(300.0, 0.2, 80.0), 0.0)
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
			_checar(_jogador.is_on_floor() and _blocos.coberto(_jogador.global_position)
				and tipos.get(&"porta", 0) > 0 and tipos.get(&"recipiente", 0) > 0,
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
	_checar(salas >= 5 and dentro >= salas * 0.9, "chega-se a %d de %d salas" % [dentro, salas])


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
	_cidade.mapa.fechar()
	await _quadros(3)
	_checar(not get_tree().paused, "fecha e o jogo volta")


func _testar_partida() -> void:
	print("Dormir e voltar")
	_jogador.sobrevivencia.sono = 20.0
	var cama: Vector3 = _jogador.global_position
	_jogador.sobrevivencia.vida = 60.0
	_cidade._ao_acordar()
	_checar(Partida.lugar.distance_to(cama) < 0.1 and Partida.guardada, "dormir marca o ponto de volta")
	var quantos: int = Partida.mundo.size()
	_checar(quantos > 0, "e guarda o que já foi aberto (%d anotações)" % quantos)
	var peso: float = _jogador.inventario.peso()
	_jogador.inventario.pilhas.clear()
	Partida.aliviar()
	Partida.devolver(_jogador)
	_quase(_jogador.inventario.peso(), peso, 0.01, "a mochila volta como estava na hora de dormir")
	_quase(_jogador.sobrevivencia.vida, 60.0, 0.1, "e a saúde também")
	Partida.nova()
	_checar(not Partida.guardada and Partida.mundo.is_empty(), "partida nova começa do zero")
