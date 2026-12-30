extends TesteBase
## Fase 6: o 4x4 de ponta a ponta — estado das peças, partida, direção, dano, zumbis, telas, toque e jogo salvo.

var _carro: VeiculoVivo
var _cidade: Cidade


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_cidade.acampamento.abertura.pular()
	await _fisica(3)
	_sem_zumbis()
	_estado_puro()
	await _vagas()
	await _entrar_e_ligar()
	await _dirigir()
	await _cameras()
	await _barulho()
	await _zumbis()
	await _consertar()
	await _fios()
	await _toque()
	await _agua_e_batida()
	await _salvar()
	await _terminar()


func _pilha(nome: String, quantas: int = 1) -> void:
	_jogador.inventario.sem_limite = true
	_jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/%s.tres" % nome) as DadosItem, quantas))


func _estado_puro() -> void:
	print("Estado das peças")
	var e: EstadoVeiculo = EstadoVeiculo.new(Frota.JIPE, "teste")
	_checar(e.problema() == &"AVISO_SEM_CHAVE", "sem chave não liga")
	e.com_chave = true
	_checar(e.problema() == &"AVISO_TANQUE_VAZIO", "tanque vazio não liga")
	e.gasolina = 10.0
	_checar(e.problema() == &"", "com chave e gasolina, liga")
	e.pecas[&"bateria"] = 0.0
	_checar(e.problema() == &"AVISO_SEM_BATERIA", "sem bateria não liga")
	e.pecas[&"bateria"] = 100.0
	var cheio: float = e.aderencia()
	e.pecas[&"pneu_te"] = 0.0
	_checar(e.aderencia() < cheio and e.puxa() < 0.0, "pneu vazio segura menos e puxa para o lado dele")
	e.andar(1000.0, 60.0, 0.5)
	_quase(e.gasolina, 10.0 - 9.45 - 0.24, 0.3, "1 km gasta gasolina")
	_checar(e.pecas[&"motor"] < 100.0 and e.pecas[&"pneu_fe"] < 100.0, "andar gasta motor e pneus")
	var antes: Dictionary = e.retrato()
	var outro: EstadoVeiculo = EstadoVeiculo.new(Frota.JIPE, "teste")
	outro.restaurar(antes)
	_checar(outro.retrato() == antes, "o estado vai e volta do jogo salvo")
	var sem: EstadoVeiculo = EstadoVeiculo.new(Frota.JIPE, "a")
	var com: EstadoVeiculo = EstadoVeiculo.new(Frota.JIPE, "b")
	com.melhorias[&"grade"] = true
	sem.bater(60.0, true)
	com.bater(60.0, true)
	_checar(com.pecas[&"lataria"] > sem.pecas[&"lataria"], "a grade frontal segura parte da batida")


func _vagas() -> void:
	print("Carros no mapa")
	_checar(_cidade.frota.estados.size() == 9, "nove carros no mapa")
	for id: String in Frota.VAGAS:
		var lugar: Vector3 = _cidade.frota.lugar_de(id)
		_jogador.global_position = lugar + Vector3(0.0, 0.3, 4.5)
		_cidade.carregador.montar_agora()
		_cidade.frota._procurar()
		await _fisica(6)
		var carro: VeiculoVivo = _cidade.frota.vivos.get(id)
		var livre: bool = carro != null and carro.global_position.distance_to(lugar) < 0.6
		if livre:
			var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			var caixa: BoxShape3D = BoxShape3D.new()
			caixa.size = Vector3(1.9, 1.2, 4.2)
			consulta.shape = caixa
			consulta.transform = carro.global_transform.translated_local(Vector3.UP * 1.25)
			consulta.collision_mask = 1
			consulta.exclude = [carro.get_rid()]
			livre = carro.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty() and carro._saida() != Vector3.INF
		_checar(livre, "vaga livre: " + id)


func _entrar_e_ligar() -> void:
	print("Entrar e ligar")
	var id: String = Frota.PRIMEIRO
	_jogador.global_position = _cidade.frota.lugar_de(id) + Vector3(0.0, 0.3, 4.5)
	_cidade.carregador.montar_agora()
	_cidade.frota._procurar()
	await _fisica(6)
	_carro = _cidade.frota.vivos[id]
	_checar(_carro.estado.pecas[&"pneu_te"] == 0.0 and _carro.estado.porta_malas.tem(&"pneu"), "o primeiro carro tem um pneu vazio e outro no porta-malas")
	_checar(_cidade.frota.conhecidos.has(id), "chegar perto marca o carro no mapa")
	await _fisica(120)
	_checar(not _carro.is_physics_processing(), "parado, o carro dorme")
	var porta: Vector3 = _carro.global_transform * Vector3(-1.75, 0.2, 0.15)
	_jogador.global_position = porta
	_jogador.velocity = Vector3.ZERO
	_jogador.camera.guinada = _carro.global_rotation.y - PI * 0.5
	_jogador.camera.inclinacao = -0.2
	await _fisica(12)
	_checar(_jogador.detector.texto == &"ACAO_ENTRAR_CARRO", "a porta oferece entrar (%s)" % _jogador.detector.texto)
	_pilha("chave_jipe")
	await _apertar_acao(&"interagir")
	_checar(_jogador.dirigindo == _carro, "entrou no carro")
	await _quadros(30)
	_checar(_carro.estado.com_chave and not _jogador.inventario.tem(&"chave_jipe"), "a chave serviu")
	_carro.estado.pecas[&"motor"] = 90.0
	await _apertar_acao(&"ligar_motor")
	await _fisica(90)
	_checar(_carro.ligado, "o motor pegou")
	_checar(_interface.painel.visible and not _interface.hud._balas.visible, "o painel aparece e as balas somem")


func _apertar_acao(acao: StringName) -> void:
	Input.action_press(acao)
	await _fisica(2)
	Input.action_release(acao)
	await _fisica(2)


func _na_estrada() -> void:
	# Trecho reto e livre, longe das casas.
	_carro.estado.gasolina = 50.0
	for peca: StringName in EstadoVeiculo.PECAS:
		_carro.estado.pecas[peca] = 100.0
	var ponto: Vector3 = PlantaCidade.na_rua_mais_perto(Vector3(-150.0, 0.0, -300.0))
	var rumo: Vector3 = PlantaCidade.rumo_da_rua(ponto)
	_carro.global_transform = Transform3D(Basis(Vector3.UP, atan2(-rumo.x, -rumo.z)), ponto + Vector3.UP * 0.1)
	_carro.rapidez = 0.0
	_carro._lateral = 0.0
	_carro.reset_physics_interpolation()
	_jogador.global_position = _carro.global_position
	_cidade.carregador.montar_agora()
	await _fisica(20)


func _dirigir() -> void:
	print("Dirigir")
	await _na_estrada()
	var de: Vector3 = _carro.global_position
	var tanque: float = _carro.estado.gasolina
	Input.action_press(&"acelerar")
	await _fisica(150)
	_checar(_carro.rapidez > 8.0, "acelerou (%.1f m/s)" % _carro.rapidez)
	_checar(_carro.global_position.distance_to(de) > 9.0, "andou (%.1f m)" % _carro.global_position.distance_to(de))
	_checar(_jogador.global_position.distance_to(_carro.global_position) < 1.2, "o jogador vai junto")
	_checar(_carro.estado.gasolina < tanque, "gastou gasolina")
	var chao: float = PlantaCidade.altura(_carro.global_position)
	_quase(_carro.global_position.y, chao, 0.35, "as rodas estão no chão")
	Input.action_release(&"acelerar")
	Input.action_press(&"frear")
	await _fisica(75)
	_checar(absf(_carro.rapidez) < 3.0, "freou (%.1f)" % _carro.rapidez)
	await _fisica(90)
	_checar(_carro.rapidez < -0.5, "segurando o freio, dá ré (%.1f)" % _carro.rapidez)
	Input.action_release(&"frear")
	await _na_estrada()
	var guinada: float = _carro.global_rotation.y
	Input.action_press(&"acelerar")
	Input.action_press(&"mover_direita")
	await _fisica(80)
	_checar(angle_difference(guinada, _carro.global_rotation.y) < -0.15, "virou para a direita (%.2f)" % angle_difference(guinada, _carro.global_rotation.y))
	Input.action_release(&"mover_direita")
	await _apertar_acao(&"interagir")
	_checar(_jogador.dirigindo != null, "andando não dá para sair")
	Input.action_release(&"acelerar")
	Input.action_press(&"freio_de_mao")
	await _fisica(100)
	Input.action_release(&"freio_de_mao")
	_checar(absf(_carro.rapidez) < 0.3, "o freio de mão para o carro")


func _cameras() -> void:
	print("Câmeras")
	var camera: CameraJogador = _jogador.camera
	camera._primeira = true
	await _quadros(60)
	var olhos: Vector3 = _carro.chassi.get_global_transform_interpolated() * _carro.dados.olhos
	_checar(camera.global_position.distance_to(olhos) < 0.05, "em primeira pessoa a vista fica no banco")
	_checar(not camera.maos.visible and _jogador.corpo.sem_cabeca, "o corpo aparece ao volante, sem a cabeça na frente da vista")
	var ossos: EsqueletoHumano = _jogador.corpo._ossos
	for lado: int in 2:
		var mao: Vector3 = ossos.esqueleto.global_transform * ossos.esqueleto.get_bone_global_pose(ossos.osso("mao_" + EsqueletoHumano.LADOS[lado])).origin
		var longe: float = mao.distance_to(_carro.chassi.volante.global_position)
		_checar(longe > 0.14 and longe < 0.33, "a mão %d segura o volante (%.2f m do meio)" % [lado, longe])
	camera._primeira = false
	await _quadros(90)
	var recuo: float = camera.global_position.distance_to(_carro.global_position)
	_checar(recuo > 3.5 and recuo < 8.0, "em terceira pessoa vê o carro inteiro (%.1f m)" % recuo)
	_checar(not _jogador.corpo.sem_cabeca, "por fora o motorista tem cabeça")
	camera._primeira = true
	await _quadros(40)


var _ouvidos: Array[float] = []


func _barulho() -> void:
	print("Barulho e luz")
	var escuta: Callable = func(_origem: Vector3, alcance: float, _de: Node) -> void: _ouvidos.append(alcance)
	Barulho.aconteceu.connect(escuta)
	await _fisica(60)
	_checar(not _ouvidos.is_empty() and _ouvidos.max() > 10.0, "o motor ligado faz barulho")
	_ouvidos.clear()
	await _apertar_acao(&"buzina")
	_checar(not _ouvidos.is_empty() and _ouvidos.max() > 35.0, "a buzina se ouve de longe")
	await _apertar_acao(&"ligar_motor")
	_checar(not _carro.ligado, "desligou o motor")
	await _fisica(60)
	_ouvidos.clear()
	await _fisica(60)
	_checar(_ouvidos.is_empty() or _ouvidos.max() < 5.0, "desligado, silêncio")
	await _apertar_acao(&"radio")
	await _fisica(60)
	_checar(_carro.radio and _ouvidos.max() > 15.0, "o rádio também chama")
	await _apertar_acao(&"radio")
	var bateria: float = _carro.estado.pecas[&"bateria"]
	await _apertar_acao(&"farol")
	await _fisica(60)
	_checar(_carro.farol and _carro._facho.visible and _carro.estado.pecas[&"bateria"] < bateria, "o farol acende e gasta bateria com o motor desligado")
	await _apertar_acao(&"farol")
	_ouvidos.clear()
	_checar(_carro.armar_alarme(), "dá para armar o alarme")
	_checar(not _carro.apitando(), "o alarme espera antes de tocar")
	_carro._arma_alarme = 0.1
	await _fisica(70)
	_checar(_carro.apitando() and _ouvidos.max() > 35.0, "o alarme toca e se ouve de longe")
	_carro._alarme = 0.01
	await _fisica(3)
	Barulho.aconteceu.disconnect(escuta)


func _zumbis() -> void:
	print("Zumbis")
	await _na_estrada()
	var zumbi: Zumbi = (load("res://zumbis/zumbi.tscn") as PackedScene).instantiate()
	zumbi.jogador = _jogador
	_cidade.add_child(zumbi)
	zumbi.renascer(HordaCidade.LENTO, _carro.global_transform * Vector3(-1.5, 0.1, 0.0), Zumbi.Estado.PERSEGUINDO)
	zumbi._sem_ver = -1.0
	var vida: float = _jogador.sobrevivencia.vida
	var lataria: float = _carro.estado.pecas[&"lataria"]
	await _fisica(240)
	_checar(_carro.estado.pecas[&"lataria"] < lataria, "o zumbi bate na lataria")
	_checar(_jogador.sobrevivencia.vida >= vida - 1.0 and not _jogador.agarrao.ativo(), "com os vidros inteiros quem dirige não apanha nem é agarrado")
	_carro.estado.pecas[&"lataria"] = 10.0
	_checar(_carro.apanhar(10.0, zumbi.global_position) > 0.3, "de vidro estourado, o golpe entra")
	_carro.estado.melhorias[&"vidros"] = true
	_checar(_carro.apanhar(10.0, zumbi.global_position) < 0.2, "a tela nos vidros segura")
	_carro.estado.melhorias.clear()
	_carro.estado.pecas[&"lataria"] = 100.0
	zumbi.renascer(HordaCidade.LENTO, _carro.global_transform * Vector3(0.0, 0.1, -9.0), Zumbi.Estado.PARADO)
	_carro.rapidez = 12.0
	await _fisica(60)
	_checar(zumbi.morto(), "atropelado a 43 km/h, o zumbi morre (vida %.0f)" % zumbi.vida)
	_checar(_carro.estado.pecas[&"lataria"] < 100.0, "atropelar estraga um pouco a lataria")
	zumbi.renascer(HordaCidade.LENTO, _carro.global_transform * Vector3(0.0, 0.1, -20.0), Zumbi.Estado.PARADO)
	zumbi.notar_luz(_carro.global_position)
	_checar(zumbi.estado == Zumbi.Estado.INVESTIGANDO, "o farol no escuro chama quem está longe")
	zumbi.queue_free()


func _consertar() -> void:
	print("Porta-malas, consertos e melhorias")
	await _na_estrada()
	await _apertar_acao(&"interagir")
	_checar(_jogador.dirigindo == null, "parado, sai do carro")
	await _fisica(10)
	_checar(_carro.distancia_ate(_jogador.global_position) > 0.15 and _jogador.is_on_floor(), "sai de pé, do lado de fora")
	var estado: EstadoVeiculo = _carro.estado
	_carro.porta_malas.interagir(_jogador)
	await _quadros(3)
	_checar(_interface.inventario.visible, "o porta-malas abre a tela de itens")
	_interface.inventario.fechar()
	await _quadros(3)
	for vez: int in 60:
		estado.porta_malas.adicionar(PilhaItem.new(load("res://itens/dados/bateria_carro.tres") as DadosItem))
	_checar(estado.porta_malas.peso() <= 190.0 * Inventario.FOLGA_EXCESSO + 0.1, "o porta-malas tem limite de peso")
	estado.pecas[&"pneu_td"] = 0.0
	_carro._mostrar_estado()
	_pilha("pneu")
	_checar(Mecanica.fazer(_jogador.inventario, estado, _servico(&"pneu")) and estado.pecas[&"pneu_td"] == 100.0, "troca o pneu vazio")
	_checar(not Mecanica.fazer(_jogador.inventario, estado, _servico(&"pneu")), "pneu bom não se troca")
	estado.pecas[&"motor"] = 20.0
	_checar(not Mecanica.fazer(_jogador.inventario, estado, _servico(&"motor")), "sem material não conserta")
	_pilha("pecas", 3)
	_pilha("fita")
	_checar(Mecanica.fazer(_jogador.inventario, estado, _servico(&"motor")) and estado.pecas[&"motor"] == 60.0, "conserta o motor com peças")
	estado.gasolina = 10.0
	_pilha("galao_gasolina")
	_checar(Mecanica.abastecer(_jogador.inventario, estado) and estado.gasolina == 30.0 and _jogador.inventario.tem(&"galao_vazio"), "o galão põe 20 litros e sobra vazio")
	_checar(Mecanica.tirar_gasolina(_jogador.inventario, estado) and _jogador.inventario.tem(&"galao_gasolina"), "dá para tirar gasolina de volta")
	var cabia: float = estado.cabe_no_tanque()
	for nome: String in ["sucata", "cano", "fita", "galao_vazio"]:
		_pilha(nome, 14)
	for qual: StringName in [&"grade", &"vidros", &"tanque_maior"]:
		_checar(Mecanica.fazer(_jogador.inventario, estado, _servico(qual)), "instala: " + String(qual))
	_checar(estado.cabe_no_tanque() > cabia and _carro.chassi._grade != null and _carro.chassi._reserva != null, "as melhorias valem e aparecem no carro")
	_bomba()
	_jogador.veiculo_aberto.emit(_carro)
	await _quadros(3)
	_checar(_interface.veiculo.visible and get_tree().paused, "o capô abre a tela do carro")
	_interface.veiculo.fechar()
	await _quadros(3)
	_checar(not get_tree().paused, "fechar volta ao jogo")


func _bomba() -> void:
	var bomba: BombaGasolina = BombaGasolina.new()
	bomba.resta = 2
	bomba.position = _carro.global_transform * Vector3(-2.5, 1.0, 0.0)
	_cidade.add_child(bomba)
	_carro.estado.gasolina = 5.0
	_jogador.inventario.consumir(&"galao_vazio", 99)
	bomba.interagir(_jogador)
	_checar(_carro.estado.gasolina == 25.0 and bomba.resta == 1, "a bomba do posto enche o carro parado ao lado")
	_pilha("galao_vazio")
	var cheios: int = _jogador.inventario.contar(&"galao_gasolina")
	bomba.interagir(_jogador)
	_checar(_jogador.inventario.contar(&"galao_gasolina") == cheios + 1 and bomba.resta == 0, "e enche o galão, até secar")
	bomba.queue_free()
	var pecas: Array[Dictionary] = BlocoCidade.dados_de("posto").pecas
	_checar(pecas.filter(func(p: Dictionary) -> bool: return p["tipo"] == &"bomba").size() == 4, "o posto tem quatro bombas")


func _servico(id: StringName) -> DadosServicoVeiculo:
	for servico: DadosServicoVeiculo in Mecanica.servicos():
		if servico.id == id:
			return servico
	return null


func _fios() -> void:
	print("Ligação direta")
	_carro.estado.com_chave = false
	_carro.estado.chave_no_quebra_sol = false
	_carro.estado.pecas[&"motor"] = 100.0
	_carro.entrar(_jogador)
	await _fisica(5)
	await _apertar_acao(&"ligar_motor")
	await _quadros(2)
	var tela: TelaLigacao = _interface.ligacao
	_checar(tela.visible and not _carro.ligado and not get_tree().paused, "sem chave abre a fiação, e o mundo não para")
	var errado: int = 1
	while tela.cartas[errado] == tela.cartas[0]:
		errado += 1
	tela.virar(0)
	tela.virar(errado)
	_checar(tela.feitas.count(true) == 0, "par errado não conta")
	await _quadros(60)
	for um: int in 8:
		for dois: int in range(um + 1, 8):
			if tela.visible and tela.cartas[um] == tela.cartas[dois] and not tela.feitas[um]:
				tela.virar(um)
				tela.virar(dois)
	await _fisica(90)
	_checar(_carro.estado.ligacao_direta and _carro.ligado and not tela.visible, "juntou os pares e o motor pegou")


func _toque() -> void:
	print("Toque")
	Entrada.simular_toque(true)
	await _quadros(3)
	var pedal: BotaoToque = _controles.botao_da_acao(&"acelerar")
	_checar(pedal.is_visible_in_tree() and not _controles.botao_da_acao(&"atacar").is_visible_in_tree(), "no carro, os pedais tomam o lugar dos golpes")
	var visiveis: Array[BotaoToque] = _controles._botoes.filter(func(b: BotaoToque) -> bool: return b.visible)
	var junto: String = ""
	for a: BotaoToque in visiveis:
		for b: BotaoToque in visiveis:
			if a != b and a.position.distance_to(b.position) < a.raio + b.raio:
				junto += "%s/%s " % [a.dados.id, b.dados.id]
	_checar(junto == "", "nenhum botão em cima de outro " + junto)
	await _na_estrada()
	await _tocar(3, pedal.position, true)
	await _fisica(60)
	_checar(_carro.rapidez > 2.0, "o dedo no pedal acelera (%.1f)" % _carro.rapidez)
	await _tocar(3, pedal.position, false)
	await _fisica(3)
	Entrada.simular_toque(false)


func _agua_e_batida() -> void:
	print("Batida e água")
	await _na_estrada()
	_carro.estado.melhorias.clear()
	var muro: StaticBody3D = StaticBody3D.new()
	var forma: CollisionShape3D = CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	(forma.shape as BoxShape3D).size = Vector3(12.0, 6.0, 1.0)
	muro.add_child(forma)
	muro.transform = _carro.global_transform.translated_local(Vector3(0.0, 1.0, -9.0))
	_cidade.add_child(muro)
	var vida: float = _jogador.sobrevivencia.vida
	_carro.rapidez = 16.0
	await _fisica(60)
	_checar(absf(_carro.rapidez) < 3.0 and _carro.estado.pecas[&"lataria"] < 80.0, "bater no muro para o carro e amassa (lataria %.0f, %.1f m/s)" % [_carro.estado.pecas[&"lataria"], _carro.rapidez])
	_checar(_carro.estado.pecas[&"motor"] < 100.0, "de frente, o motor sofre")
	_checar(_jogador.sobrevivencia.vida < vida, "batida forte machuca quem dirige")
	muro.queue_free()
	_jogador.sobrevivencia.vida = 100.0
	for peca: StringName in EstadoVeiculo.PECAS:
		_carro.estado.pecas[peca] = 100.0
	_carro.ligado = true
	# Mar adentro: a primeira água funda a oeste do farol.
	var praia: Vector3 = Vector3(-640.0, 0.0, 440.0)
	while PlantaCidade.MAR - PlantaCidade.altura(praia) < 1.0 and PlantaCidade.ate_a_borda(praia) > 30.0:
		praia.z += 1.0
	praia.y = PlantaCidade.altura(praia) + 0.1
	_carro.global_transform = Transform3D(Basis.IDENTITY, praia)
	_carro.rapidez = 0.0
	_jogador.global_position = praia
	_cidade.carregador.montar_agora()
	await _fisica(10)
	_checar(not _carro.ligado, "na água funda o motor afoga")


func _salvar() -> void:
	print("Salvar")
	await _na_estrada()
	_carro.estado.gasolina = 33.0
	var antes: Dictionary = _cidade._retrato()
	_checar(antes["frota"]["no_volante"] == Frota.PRIMEIRO, "o retrato sabe em que carro você está")
	var bytes: PackedByteArray = var_to_bytes(antes)
	_carro.sair()
	Partida.agora = bytes_to_var(bytes)
	_area.queue_free()
	await _quadros(4)
	_area = (load("res://mundo/cidade/cidade.tscn") as PackedScene).instantiate()
	_area.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_area)
	_cidade = _area as Cidade
	_jogador = _area.get_node(^"Jogador")
	_interface = _area.get_node(^"InterfaceJogo")
	await _fisica(20)
	_checar(_jogador.dirigindo != null, "voltou ao volante")
	_quase(_cidade.frota.estados[Frota.PRIMEIRO].gasolina, 33.0, 0.3, "com a mesma gasolina")
	_checar(_jogador.global_position.distance_to(antes["jogador"]["lugar"] as Vector3) < 1.5, "no mesmo lugar (%.1f m)" % _jogador.global_position.distance_to(antes["jogador"]["lugar"] as Vector3))
	_checar(_interface.controles.dirigindo, "com os pedais na tela")
	Partida.agora = {}
	_carro = _jogador.dirigindo
	_jogador.sobrevivencia.ferir(999.0, &"MORTE_BATIDA")
	await _quadros(5)
	_jogador.voltar_ao_inicio()
	await _fisica(10)
	_checar(_jogador.dirigindo == null and _carro.motorista == null and not _interface.controles.dirigindo, "morrer solta o volante, e o carro fica onde parou")
