extends TesteBase
## O GPS: marcar no mapa com o dedo, rota pela estrada, mini mapa no carro, chegada e jogo salvo.

var _cidade: Cidade
var _gps: Gps
var _mapa: TelaMapa


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_cidade.acampamento.abertura.pular()
	await _fisica(3)
	_sem_zumbis()
	_gps = _cidade.gps
	_mapa = _cidade.mapa
	_rotas()
	await _tocar_no_mapa()
	await _no_carro()
	await _salvar()
	await _terminar()


func _rotas() -> void:
	print("Rotas")
	var pior: int = 0
	for terra: String in TelaMapa.TERRAS:
		var ate: Vector2 = TelaMapa.TERRAS[terra][1]
		var antes: int = Time.get_ticks_usec()
		_gps.marcar(ate)
		pior = maxi(pior, Time.get_ticks_usec() - antes)
		var fora: int = 0
		var pontos: int = 0
		# Tirando a saída e a chegada, tudo tem que ser estrada.
		for vez: int in range(2, _gps.rota.size() - 2):
			pontos += 1
			var perto: Vector3 = PlantaCidade.na_rua_mais_perto(Vector3(_gps.rota[vez].x, 0.0, _gps.rota[vez].y))
			if Vector2(perto.x, perto.z).distance_to(_gps.rota[vez]) > 1.0:
				fora += 1
		var direto: float = _gps._aqui().distance_to(_gps.destino)
		_checar(fora == 0 and _gps.falta >= direto - 1.0 and _gps.falta < direto * 3.0 + 200.0 and _gps.rota[-1] == _gps.destino,
			"rota até %s: %s, %d pontos" % [terra, Gps.em_texto(_gps.falta), pontos])
	var volta: float = _comprido(PlantaCidade.rota(Vector3(-300.0, 0.0, -360.0), Vector3(-10.0, 0.0, -300.0)))
	_checar(volta < 450.0, "a Estrada de São Jorge se liga à da Serra (%.0f m)" % volta)
	_checar(pior < 60000, "calcular é rápido (%.1f ms)" % (pior / 1000.0))
	_gps.marcar(Vector2(1000.0, 560.0))
	_checar(PlantaCidade.solo_em(Vector3(_gps.destino.x, 0.0, _gps.destino.y)) != 7, "marcar no mar leva à estrada mais próxima")
	_gps.apagar()
	_checar(Gps.em_texto(1430.0) == "1,4 km" and Gps.em_texto(87.0) == "90 m", "distâncias em português")


func _comprido(caminho: PackedVector3Array) -> float:
	var soma: float = 0.0
	for vez: int in range(1, caminho.size()):
		soma += caminho[vez - 1].distance_to(caminho[vez])
	return soma


func _dedo(ponto: Vector2, desceu: bool, qual: int = 0) -> void:
	var toque: InputEventScreenTouch = InputEventScreenTouch.new()
	toque.index = qual
	toque.position = ponto
	toque.pressed = desceu
	_mapa._mexer(toque)


func _tocar_no_mapa() -> void:
	print("Marcar no mapa")
	_mapa.mostrar()
	await _quadros(3)
	_mapa.ver(Vector2(-300.0, -250.0), 2.0)
	_checar(not _mapa._apagar.visible, "sem destino, não há o que apagar")
	var meio: Vector2 = _mapa._folha.size * Vector2(0.4, 0.5)
	var lugar: Vector2 = _mapa._no_mundo(meio)
	_dedo(meio, true)
	_mapa._arrastar(0, meio + Vector2(80.0, 0.0))
	_dedo(meio + Vector2(80.0, 0.0), false)
	_checar(not _gps.ativo, "arrastar o mapa não marca")
	_dedo(meio, true, 0)
	_dedo(meio + Vector2(120.0, 0.0), true, 1)
	_dedo(meio + Vector2(120.0, 0.0), false, 1)
	_dedo(meio, false, 0)
	_checar(not _gps.ativo, "dois dedos não marcam")
	_mapa.ver(Vector2(-300.0, -250.0), 2.0)
	_dedo(meio, true)
	_dedo(meio, false)
	_checar(_gps.ativo and _gps.destino.distance_to(lugar) < 40.0, "um toque marca o destino ali")
	_checar(_mapa._apagar.visible, "aparece o botão de apagar")
	await _quadros(2)
	_dedo(_mapa.na_tela(_gps.destino) - Vector2(0.0, 14.0), true)
	_dedo(_mapa.na_tela(_gps.destino) - Vector2(0.0, 14.0), false)
	_checar(not _gps.ativo, "tocar no pino apaga")
	var posto: Array = PlantaCidade.dados().lugares.filter(func(l: Array) -> bool: return l[0] == "g")[0]
	var la: Vector2 = Vector2(posto[1] as float, posto[2] as float)
	_mapa.ver(la, 3.0)
	_mapa.tocar(_mapa.na_tela(la) + Vector2(8.0, -20.0))
	_checar(_gps.destino.distance_to(la) < 0.5, "tocar no símbolo marca o lugar exato")
	_mapa.fechar()
	await _quadros(3)


func _no_carro() -> void:
	print("No carro")
	_checar(not _interface.mini_mapa.visible, "a pé não há mini mapa")
	var id: String = Frota.PRIMEIRO
	_jogador.global_position = _cidade.frota.lugar_de(id) + Vector3(0.0, 0.3, 4.5)
	_cidade.carregador.montar_agora()
	_cidade.frota._procurar()
	await _fisica(6)
	var carro: VeiculoVivo = _cidade.frota.vivos[id]
	carro.estado.com_chave = true
	carro.estado.gasolina = 50.0
	carro.estado.pecas[&"pneu_te"] = 100.0
	carro.entrar(_jogador)
	carro.ligado = true
	await _quadros(5)
	var mini: MiniMapa = _interface.mini_mapa
	_checar(mini.visible and mini.meio().x > mini.size.x - 130.0 and mini.meio().y < mini.size.y * 0.35, "no carro, o mini mapa aparece no canto de cima à direita")
	Entrada.simular_toque(true)
	await _quadros(3)
	var junto: String = ""
	for b: BotaoToque in _controles._botoes:
		var perto: Vector2 = b.position.clamp(mini.meio() - Vector2.ONE * MiniMapa.RAIO, mini.meio() + Vector2(MiniMapa.RAIO, MiniMapa.RAIO + 41.0))
		if b.visible and perto.distance_to(b.position) < b.raio:
			junto += String(b.dados.id) + " "
	_checar(junto == "", "o mini mapa não cobre botão nenhum " + junto)
	Entrada.simular_toque(false)
	# Põe o carro na estrada, já no rumo da rota, e anda.
	var inicio: Vector3 = PlantaCidade.na_rua_mais_perto(Vector3(-150.0, 0.0, -300.0))
	carro.global_position = inicio + Vector3.UP * 0.1
	_jogador.global_position = inicio
	_gps.marcar(TelaMapa.TERRAS["centro"][1] as Vector2)
	var rumo: Vector2 = (_gps.rota[1] - _gps.rota[0]).normalized()
	carro.global_basis = Basis(Vector3.UP, atan2(-rumo.x, -rumo.y))
	carro.reset_physics_interpolation()
	_cidade.carregador.montar_agora()
	await _fisica(10)
	_checar(not mini.voltar(_gps._aqui(), carro.global_rotation.y), "no rumo certo não manda voltar")
	_checar(mini.voltar(_gps._aqui(), carro.global_rotation.y + PI), "de costas para a rota, manda dar meia-volta")
	await _quadros(3)
	var a_frente: Vector2 = mini._para_a_tela * (_gps._aqui() + rumo * 40.0)
	_checar(absf(a_frente.x - mini.meio().x) < 4.0 and a_frente.y < mini.meio().y - 15.0, "a frente do carro fica para cima")
	_checar(_gps._curvas.size() > 0 and _gps.lado_da_curva != 0, "sabe para que lado é a próxima curva")
	var falta: float = _gps.falta
	Input.action_press(&"acelerar")
	await _fisica(120)
	Input.action_release(&"acelerar")
	_checar(_gps.falta < falta - 4.0, "andando, a distância diminui (%.0f para %.0f m)" % [falta, _gps.falta])
	# Sai da rota: a conta se refaz a partir do lugar novo.
	carro.rapidez = 0.0
	carro.global_position = PlantaCidade.na_rua_mais_perto(Vector3(740.0, 0.0, 10.0)) + Vector3.UP * 0.1
	_jogador.global_position = carro.global_position
	_cidade.carregador.montar_agora()
	await _fisica(150)
	_checar(_gps._longe_da_rota(_gps._aqui()) < 5.0, "saiu da rota, ela se refaz")
	var avisos: Array[bool] = []
	_gps.chegou.connect(func() -> void: avisos.append(true))
	_gps.marcar(_gps._aqui() + Vector2(6.0, 0.0))
	await _fisica(20)
	_checar(not _gps.ativo and avisos.size() == 1, "chegar avisa e apaga o destino")
	carro.rapidez = 0.0
	carro.sair()
	await _quadros(3)
	_checar(not mini.visible, "ao sair do carro, o mini mapa some")


func _salvar() -> void:
	print("Salvar")
	_checar(not _cidade._retrato().has("gps"), "sem destino, nada a salvar")
	_gps.marcar(Vector2(100.0, -200.0))
	var antes: Vector2 = _gps.destino
	Partida.agora = bytes_to_var(var_to_bytes(_cidade._retrato()))
	_area.queue_free()
	await _quadros(4)
	_area = (load("res://mundo/cidade/cidade.tscn") as PackedScene).instantiate()
	_area.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_area)
	await _fisica(5)
	_checar((_area as Cidade).gps.ativo and (_area as Cidade).gps.destino == antes, "o destino continua marcado ao voltar")
	Partida.agora = {}
