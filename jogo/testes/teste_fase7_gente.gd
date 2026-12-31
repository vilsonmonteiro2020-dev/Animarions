extends TesteBase
## Confere quem vive no mundo: reputação, conversa, pedidos, troca, arma apontada e jogo salvo.

var c: Cidade


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	c = _area as Cidade
	c.acampamento.abertura.pular()
	_sem_zumbis()
	c.eventos.falta = 9999.0
	TempoJogo.minutos = 11.0 * 60.0
	_conferir_reputacao()
	_conferir_postos()
	await _conferir_lugares()
	await _conferir_celia()
	await _conferir_troca()
	await _conferir_arma_apontada()
	_conferir_recado()
	_conferir_salvo()
	await _terminar()


func _conferir_reputacao() -> void:
	print("== Reputação")
	var fama: Reputacao = Reputacao.new()
	_checar(fama.faixa(&"moradores") == 2 and not fama.hostil(&"moradores"), "ninguém conhece quem chega")
	_checar(fama.hostil(&"corvos"), "os Corvos não gostam de ninguém de fora")
	fama.mudar(&"moradores", 40)
	_checar(fama.pontos[&"geral"] == 16, "a fama corre: o geral também sobe")
	_checar(fama.preco(&"moradores") < Reputacao.new().preco(&"moradores"), "amigos pagam menos")
	fama.mudar(&"moradores", -500)
	_checar(fama.pontos[&"moradores"] == -100 and fama.hostil(&"moradores"), "vai no máximo a -100, e aí atacam")
	_checar(Reputacao.rivais(&"corvos", &"moradores") and not Reputacao.rivais(&"moradores", &"andarilhos"), "todos contra os Corvos")


func _conferir_postos() -> void:
	print("== Quem mora onde")
	for id: StringName in [&"celia_0", &"rui_0", &"taina_0", &"castelo_0", &"estacao_0"]:
		var ficha: Gente.Ficha = c.gente.pessoa(id)
		_checar(ficha != null and ficha.lugar.y >= PlantaCidade.altura(ficha.lugar) - 0.1, "%s tem lugar no mundo" % id)
	_checar(c.gente.fichas.all(func(ficha: Gente.Ficha) -> bool:
		return ficha.lugar.distance_to(_jogador.global_position) > 250.0), "ninguém perto do acampamento do começo")
	for nome: String in DirAccess.get_files_at("res://humanos/dados"):
		var dados: DadosHumano = load("res://humanos/dados/" + nome.trim_suffix(".remap")) as DadosHumano
		if dados == null:
			continue
		var faltam: Array[String] = []
		for parte: String in ["OI", "MIRA", "LUTA", "PERDEU", "FOGE", "RENDE", "FLANCO"]:
			var chave: String = "FALA_%s_%s" % [dados.falas, parte]
			if tr(chave) == chave:
				faltam.append(chave)
		for assunto: DadosAssunto in dados.assuntos:
			if tr(assunto.resposta()) == String(assunto.resposta()):
				faltam.append(assunto.resposta())
		_checar(faltam.is_empty() and tr(dados.nome) != String(dados.nome), "%s tem todas as falas %s" % [nome, faltam])


## Ninguém nasce dentro de parede, banco ou muro.
func _conferir_lugares() -> void:
	_jogador.set_physics_process(false)
	for posto: DadosPosto in c.gente.postos:
		var deles: Array[Gente.Ficha] = c.gente.fichas.filter(func(ficha: Gente.Ficha) -> bool: return ficha.bando == posto.id)
		_jogador.global_position = deles[0].casa + Vector3(0.0, 40.0, 0.0)
		c.carregador.montar_agora()
		await _fisica(2)
		c.gente.atualizar()
		for ficha: Gente.Ficha in deles:
			if ficha.humano != null:
				ficha.humano._tempo = 99.0
		await _fisica(50)
		for ficha: Gente.Ficha in deles:
			var andou: float = INF if ficha.humano == null else Vector2(ficha.humano.global_position.x - ficha.casa.x, ficha.humano.global_position.z - ficha.casa.z).length()
			_checar(andou < 0.3 and ficha.humano.is_on_floor(), "%s está de pé no lugar certo (%.2f m)" % [ficha.id, andou])
	_jogador.set_physics_process(true)


## Fica a um passo da pessoa, olhando para ela.
func _ir_ate(ficha: Gente.Ficha, longe: float = 1.3) -> Humano:
	var frente: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, ficha.giro)
	_jogador.global_position = ficha.lugar + frente * longe
	_jogador.reset_physics_interpolation()
	c.carregador.montar_agora()
	await _fisica(40)
	if ficha.humano == null:
		return null
	frente = -ficha.humano.global_basis.z
	await _levar(ficha.humano.global_position + frente * longe, ficha.humano.rotation.y + PI)
	return ficha.humano


func _conferir_celia() -> void:
	print("== Célia, na capela")
	var ficha: Gente.Ficha = c.gente.pessoa(&"celia_0")
	var celia: Humano = await _ir_ate(ficha)
	_checar(celia != null, "aparece quando o jogador chega")
	if celia == null:
		return
	_checar(absf(celia.global_position.y - ficha.casa.y) < 1.0 and celia.is_on_floor(), "de pé no chão")
	_checar(_jogador.detector.texto == &"ACAO_CONVERSAR", "dá para conversar (%s)" % _jogador.detector.texto)
	_interface.conversa.mostrar(celia)
	_checar(_interface.conversa.visible and get_tree().paused, "a conversa abre e o jogo espera")
	var missao: DadosMissao = celia.dados.missoes[0]
	var depois: DadosMissao = celia.dados.missoes[1]
	_checar(c.missoes.aberta(missao, 0) and not c.missoes.aberta(depois, 0), "o segundo pedido só vem depois do primeiro")
	_interface.conversa._aceitar(missao)
	_checar(c.missoes.ativa(missao.id) and not c.missoes.pode_entregar(missao, _jogador.inventario), "pedido aceito, ainda sem os remédios")
	for parte: ItemQuantidade in missao.itens:
		_jogador.inventario.adicionar(PilhaItem.new(parte.item, parte.quantidade))
	_checar(c.missoes.pode_entregar(missao, _jogador.inventario), "com os remédios, dá para entregar")
	var antes: int = c.gente.reputacao.pontos[&"moradores"]
	_interface.conversa._entregar(missao)
	_checar(_jogador.inventario.contar(&"analgesico") == 0 and _jogador.inventario.tem(&"kit_medico"), "entregou e recebeu a paga")
	_checar(c.gente.reputacao.pontos[&"moradores"] == antes + missao.ganha, "os moradores gostam mais do jogador")
	_checar(c.missoes.aberta(depois, 0), "e aparece o próximo pedido")
	_interface.conversa._aceitar(depois)
	_checar(_interface.mapa.gente_e_pedidos().size() == 2, "o mapa mostra a Célia e o lugar do pedido")
	var escola: Vector3 = Missoes.lugar_de(depois)
	for vez: int in depois.quantos:
		_checar(not c.missoes.pode_entregar(depois, _jogador.inventario), "faltam %d" % (depois.quantos - vez))
		c.missoes._contar(DadosMissao.Tipo.LIMPAR, escola + Vector3(vez, 0.0, 0.0))
	_checar(c.missoes.pode_entregar(depois, _jogador.inventario), "seis zumbis a menos perto da escola: cumprido")
	_interface.conversa.fechar()
	_interface.inventario.mostrar()
	_interface.inventario._trocar_aba(TelaInventario.Aba.DIARIO)
	_checar(_interface.inventario._conteudo.get_child_count() == 3, "o diário mostra os pedidos e a fama")
	_interface.inventario.fechar()
	await _fisica(3)


func _conferir_troca() -> void:
	print("== Troca")
	var celia: Humano = c.gente.pessoa(&"celia_0").humano
	var mesa: TelaTroca = _interface.troca
	mesa.mostrar(celia)
	var dela: Inventario = c.gente.estoque_de(celia.ficha)
	_checar(dela.pilhas.size() >= 4, "ela tem o que trocar (%d coisas)" % dela.pilhas.size())
	_jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/lata_feijao.tres") as DadosItem, 30))
	var quero: PilhaItem = dela.pilhas[0]
	var id: StringName = quero.item.id
	var tinha: int = _jogador.inventario.contar(id)
	mesa._por(quero, mesa.peco)
	_checar(not mesa.aceita(), "não dá nada de graça")
	for pilha: PilhaItem in _jogador.inventario.pilhas:
		while pilha.item.id == &"lata_feijao" and not mesa.aceita() and mesa.ofereco.get(pilha, 0) < pilha.quantidade:
			mesa._por(pilha, mesa.ofereco)
	_checar(mesa.aceita(), "aceita uma oferta justa (%d por %d)" % [mesa.oferta(), mesa.preco()])
	mesa.trocar()
	_checar(_jogador.inventario.contar(id) == tinha + (1 if id != &"lata_feijao" else 0) or id == &"lata_feijao", "a coisa veio para a mochila")
	_checar(dela.tem(&"lata_feijao"), "e a lata ficou com ela")
	mesa.fechar()
	await _fisica(3)


func _conferir_arma_apontada() -> void:
	print("== Arma apontada")
	var celia: Humano = c.gente.pessoa(&"celia_0").humano
	var pistola: PilhaItem = PilhaItem.new(load("res://itens/dados/pistola.tres") as DadosItem)
	pistola.municao = 8
	_jogador.inventario.adicionar(pistola)
	_jogador.inventario.equipar(pistola)
	await _levar(celia.global_position - celia.global_basis.z * 2.2, celia.rotation.y + PI)
	var antes: int = c.gente.reputacao.pontos[&"moradores"]
	for vez: int in 60:
		var ate: Vector3 = celia.global_position - _jogador.global_position
		_jogador.camera.guinada = atan2(-ate.x, -ate.z)
		Input.action_press(&"mirar")
		await _fisica(1)
	_checar(celia.estado == Humano.Estado.MAOS_AO_ALTO, "ela levanta as mãos (%s)" % Humano.Estado.find_key(celia.estado))
	_checar(c.gente.reputacao.pontos[&"moradores"] < antes, "e não gosta disso")
	Input.action_release(&"mirar")
	_jogador.camera.guinada += PI
	await _fisica(130)
	_checar(celia.estado != Humano.Estado.MAOS_AO_ALTO, "abaixada a arma, ela se acalma")
	_jogador.inventario.desequipar(DadosItem.Lugar.MAO)


func _conferir_recado() -> void:
	print("== Recado")
	var recado: DadosMissao = c.missoes.todas[&"rui_recado"]
	c.missoes.aceitar(recado)
	_checar(c.missoes.falou_com(&"celia") == null, "a Célia não era a destinatária")
	_checar(c.missoes.falou_com(&"taina") == recado and c.missoes.pode_entregar(recado, _jogador.inventario), "a Tainá recebeu o recado do Rui")


func _conferir_salvo() -> void:
	print("== Jogo salvo")
	var guardado: Dictionary = str_to_var(var_to_str({"gente": c.gente.retrato(), "missoes": c.missoes.retrato()})) as Dictionary
	var outra: Gente = Gente.new()
	outra.postos = c.gente.postos
	var pedidos: Missoes = Missoes.new()
	add_child(outra)
	add_child(pedidos)
	outra.iniciar(_jogador, c.carregador, pedidos, guardado["gente"] as Dictionary)
	pedidos.restaurar(guardado["missoes"] as Dictionary)
	_checar(outra.reputacao.pontos == c.gente.reputacao.pontos, "a fama volta igual")
	_checar(outra.pessoa(&"celia_0").conhecido, "a Célia continua conhecida")
	_checar(outra.pessoa(&"celia_0").estoque.pilhas.size() == c.gente.pessoa(&"celia_0").estoque.pilhas.size(), "com as mesmas coisas para trocar")
	_checar(pedidos.situacao == c.missoes.situacao and pedidos.conta == c.missoes.conta, "e os pedidos no mesmo ponto")
	outra.queue_free()
	pedidos.queue_free()
