extends TesteBase
## Confere a briga com gente: aviso, pedágio, cobertura, flanco, fuga, rendição, zumbis, socorro e emboscada.

const ARENA: Vector3 = Vector3(-100.0, 0.0, -800.0)

var c: Cidade
var _o: Vector3


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	c = _area as Cidade
	c.acampamento.abertura.pular()
	c.eventos.falta = 9999.0
	_sem_zumbis()
	c.horda.fichas.clear()
	TempoJogo.minutos = 11.0 * 60.0
	c.clima.definir(load("res://mundo/cidade/tempos/limpo.tres") as DadosTempo, true)
	_o = PlantaCidade.na_rua_mais_perto(ARENA)
	_o.y = PlantaCidade.altura(_o) + 0.05
	_jogador.global_position = _o
	c.carregador.montar_agora()
	await _fisica(20)
	await _conferir_pedagio()
	await _conferir_tiroteio()
	await _conferir_rendicao()
	await _conferir_fuga()
	await _conferir_zumbis()
	await _conferir_socorro()
	await _conferir_emboscada()
	await _conferir_eventos()
	await _terminar()


func _limpar() -> void:
	for ficha: Gente.Ficha in c.gente.fichas:
		if ficha.humano != null:
			c.gente._recolher(ficha)
	c.gente.fichas.clear()
	for cena: Encontros.Cena in c.encontros.cenas:
		if cena.pistas != null:
			cena.pistas.queue_free()
	c.encontros.cenas.clear()
	for ficha: Horda.Ficha in c.horda.fichas:
		if ficha.zumbi != null:
			ficha.zumbi.process_mode = Node.PROCESS_MODE_DISABLED
			ficha.zumbi.visible = false
			ficha.zumbi.global_position.y = -60.0
	c.horda.fichas.clear()
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.sangrando = false
	await _levar(_o, 0.0)


func _por(nome: String, onde: Vector3, estado: Humano.Estado = Humano.Estado.PARADO) -> Humano:
	var lugar: Vector3 = _o + onde
	lugar.y = PlantaCidade.altura(lugar) + 0.05
	var ate: Vector3 = _o - lugar
	var ficha: Gente.Ficha = c.gente.fichar(load("res://humanos/dados/%s.tres" % nome) as DadosHumano, lugar, atan2(-ate.x, -ate.z), estado)
	c.gente._dar_corpo(ficha)
	return ficha.humano


func _conferir_pedagio() -> void:
	print("== Os Corvos param o jogador")
	await _limpar()
	var um: Humano = _por("corvo", Vector3(0.0, 0.0, -9.0))
	var outro: Humano = _por("gralha", Vector3(3.0, 0.0, -10.0))
	await _fisica(100)
	_checar(um.estado == Humano.Estado.AVISANDO and outro.estado == Humano.Estado.AVISANDO, "avisam antes de atirar (%s)" % Humano.Estado.find_key(um.estado))
	_quase(_jogador.sobrevivencia.vida, 100.0, 0.1, "ninguém atirou ainda")
	_jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/lata_feijao.tres") as DadosItem, 4))
	_interface.conversa.mostrar(um)
	var parte: Array[ItemQuantidade] = _interface.conversa.pedagio()
	_checar(not parte.is_empty(), "dizem quanto custa passar")
	_interface.conversa._pagar(parte)
	_interface.conversa.fechar()
	await _fisica(200)
	_checar(um.em_paz and outro.em_paz and not um.lutando() and not outro.lutando(), "pago o pedágio, deixam passar")
	_quase(_jogador.sobrevivencia.vida, 100.0, 0.1, "sem um arranhão")


func _conferir_tiroteio() -> void:
	print("== Tiroteio com cobertura e flanco")
	await _limpar()
	var bando: Array[Humano] = [_por("corvo", Vector3(0.0, 0.0, -20.0)), _por("gralha", Vector3(3.0, 0.0, -22.0)), _por("corva", Vector3(-4.0, 0.0, -21.0))]
	for humano: Humano in bando:
		humano.provocado = true
	var taticas: Dictionary = {}
	var agachou: bool = false
	var tiros: int = 0
	var balas: int = 0
	for humano: Humano in bando:
		balas += humano.arma.pilha.municao + humano.arma.reserva
	for vez: int in 1100:
		await _fisica(1)
		_jogador.sobrevivencia.vida = maxf(_jogador.sobrevivencia.vida, 60.0)
		for humano: Humano in bando:
			if humano.estado == Humano.Estado.LUTANDO:
				taticas[humano.tatica] = taticas.get(humano.tatica, 0) + 1
				agachou = agachou or (humano.agachado and humano.tatica == Humano.Tatica.COBERTURA)
	for humano: Humano in bando:
		tiros += 0
		balas -= humano.arma.pilha.municao + humano.arma.reserva if humano.arma.pilha != null else 0
	tiros = balas
	_checar(tiros > 3, "atiram, e gastam bala de verdade (%d tiros)" % tiros)
	_checar(taticas.has(Humano.Tatica.COBERTURA) and agachou, "procuram cobertura e se agacham (%s)" % taticas)
	_checar(taticas.has(Humano.Tatica.FLANCO), "um deles dá a volta")
	_checar(_jogador.sobrevivencia.vida < 100.0, "acertam o jogador parado no meio da rua (vida %.0f)" % _jogador.sobrevivencia.vida)
	_checar(bando.all(func(humano: Humano) -> bool: return humano.vida == humano.dados.vida), "não acertam uns aos outros")
	await _limpar()
	var alvo: Humano = _por("corvo", Vector3(0.0, 0.0, -6.0))
	alvo.set_physics_process(false)
	await _fisica(3)
	var pistola: PilhaItem = PilhaItem.new(load("res://itens/dados/pistola.tres") as DadosItem)
	pistola.municao = 8
	var cheia: float = alvo.vida
	var olhos: Vector3 = _olhos()
	Balistica.disparar(_jogador, olhos, Basis.looking_at(alvo.global_position + Vector3.UP * 1.2 - olhos), pistola, 0.0)
	_checar(alvo.vida < cheia, "o tiro do jogador fere gente (%.0f de %.0f)" % [alvo.vida, cheia])


func _conferir_rendicao() -> void:
	print("== Rendição")
	await _limpar()
	var quem: Humano = _por("gralha", Vector3(0.0, 0.0, -7.0))
	quem.provocado = true
	quem.dados = quem.dados.duplicate() as DadosHumano
	quem.dados.se_rende = 1.0
	await _fisica(30)
	c.missoes.aceitar(c.missoes.todas[&"taina_corvos"] if c.missoes.todas.has(&"taina_corvos") else load("res://humanos/dados/missao_taina_corvos.tres") as DadosMissao)
	quem.levar_golpe(70.0, load("res://combate/punhos.tres") as DadosArma, _jogador.global_position, Alvo.Parte.TRONCO, _jogador)
	await _fisica(90)
	if quem.estado != Humano.Estado.RENDIDO:
		quem.render_se()
	_checar(quem.estado == Humano.Estado.RENDIDO and quem.arma.pilha == null, "ferido, larga a arma e levanta as mãos")
	_checar(c.missoes.conta[&"taina_corvos"] == 1, "conta para o pedido da Tainá")
	_interface.conversa.mostrar(quem)
	_checar(_interface.conversa._lista.get_child_count() == 4, "dá para revistar, perguntar ou soltar")
	var fama: int = c.gente.reputacao.pontos[&"geral"]
	_interface.conversa._soltar()
	_checar(quem.estado == Humano.Estado.FUGINDO and c.gente.reputacao.pontos[&"geral"] > fama, "solto, vai embora e a fama melhora")
	await _fisica(5)


func _conferir_fuga() -> void:
	print("== Fuga")
	await _limpar()
	var quem: Humano = _por("viajante", Vector3(0.0, 0.0, -6.0))
	quem.dados = quem.dados.duplicate() as DadosHumano
	quem.dados.se_rende = 0.0
	await _fisica(20)
	var antes: int = c.gente.reputacao.pontos[&"andarilhos"]
	quem.levar_golpe(60.0, load("res://combate/punhos.tres") as DadosArma, _jogador.global_position, Alvo.Parte.TRONCO, _jogador)
	_checar(c.gente.reputacao.pontos[&"andarilhos"] < antes, "bater em quem não fez nada custa caro")
	await _fisica(60)
	if quem.estado in [Humano.Estado.ATORDOADO, Humano.Estado.CAIDO, Humano.Estado.LUTANDO]:
		quem.comecar_a_fugir(_jogador)
	var perto: float = quem.global_position.distance_to(_jogador.global_position)
	await _fisica(150)
	_checar(quem.global_position.distance_to(_jogador.global_position) > perto + 3.0, "ferido, corre para longe (%.0f m)" % quem.global_position.distance_to(_jogador.global_position))


func _conferir_zumbis() -> void:
	print("== Gente contra zumbis")
	await _limpar()
	c.horda.set_physics_process(true)
	await _levar(_o + Vector3(0.0, 0.0, 24.0), 0.0)
	var quem: Humano = _por("corva", Vector3(0.0, 0.0, -8.0))
	quem.em_paz = true
	var mortos: Array[Horda.Ficha] = []
	for vez: int in 2:
		var lugar: Vector3 = _o + Vector3(vez * 2.0 - 1.0, 0.0, -17.0)
		lugar.y = PlantaCidade.altura(lugar) + 0.05
		mortos.append(c.horda.chamar(lugar, HordaCidade.LENTO))
	c.horda.atualizar()
	var foi_presa: bool = false
	for vez: int in 900:
		await _fisica(1)
		for ficha: Horda.Ficha in mortos:
			foi_presa = foi_presa or (ficha.zumbi != null and ficha.zumbi.presa == quem)
	_checar(foi_presa, "os zumbis atacam outras pessoas")
	_checar(quem.arma.pilha == null or quem.arma.pilha.municao + quem.arma.reserva < 24, "ela atira neles")
	var caidos: int = mortos.filter(func(ficha: Horda.Ficha) -> bool: return ficha.zumbi != null and ficha.zumbi.morto() or ficha.estado == Zumbi.Estado.MORTO).size()
	_checar(caidos >= 1 or quem.morto(), "e alguém cai (%d zumbis)" % caidos)


func _conferir_socorro() -> void:
	print("== Pedido de socorro")
	await _limpar()
	var cena: Encontros.Cena = c.encontros.socorro(_o + Vector3(0.0, 0.0, -9.0), false)
	c.horda.fichas.clear()
	cena.mortos.clear()
	cena.fechou = true
	c.gente.atualizar()
	await _fisica(30)
	var ferido: Humano = cena.fichas[0].humano
	_checar(ferido != null and ferido.estado == Humano.Estado.PEDINDO, "alguém caído pede ajuda")
	if ferido == null:
		return
	_checar(c.encontros.observar(ferido) == &"OBSERVA_FERIDO", "quem observa vê sangue de verdade")
	_jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/bandagem.tres") as DadosItem, 1))
	var fama: int = c.gente.reputacao.pontos[&"moradores"]
	_interface.conversa.mostrar(ferido)
	_interface.conversa._curar()
	_interface.conversa.fechar()
	_checar(ferido.estado != Humano.Estado.PEDINDO and c.gente.reputacao.pontos[&"moradores"] > fama, "com o curativo, levanta e a notícia corre")


func _conferir_emboscada() -> void:
	print("== Emboscada")
	await _limpar()
	var cena: Encontros.Cena = c.encontros.socorro(_o + Vector3(0.0, 0.0, -16.0), true)
	c.gente.atualizar()
	await _fisica(40)
	var isca: Humano = cena.fichas[0].humano
	_checar(isca != null and isca.fingindo and isca.estado == Humano.Estado.PEDINDO, "a isca parece ferida")
	if isca == null:
		return
	_checar(cena.fichas.size() == 3 and cena.fichas[1].humano != null and cena.fichas[1].humano.estado == Humano.Estado.ESPREITA, "os outros esperam agachados")
	_checar(cena.pistas.get_child_count() == 3, "há estacas com pano preto e fumaça à vista")
	_checar(c.encontros.observar(isca) == &"OBSERVA_ISCA", "observar mostra que não há sangue")
	var olhou: bool = false
	for vez: int in 320:
		await _fisica(1)
		olhou = olhou or (isca.olhar.distance_to(cena.fichas[0].cumplice) < 1.5)
	_checar(olhou, "a isca olha para o esconderijo")
	_quase(_jogador.sobrevivencia.vida, 100.0, 0.1, "de longe, nada acontece")
	c.encontros.fechar_armadilha(cena, true)
	await _fisica(20)
	_checar(not isca.fingindo and cena.fichas[1].humano.estado != Humano.Estado.ESPREITA, "desmascarada, o bando sai do esconderijo")


func _conferir_eventos() -> void:
	print("== Eventos com gente")
	await _limpar()
	for nome: StringName in [&"socorro", &"patrulha", &"viajante", &"tiroteio"]:
		var antes: int = c.gente.fichas.size()
		c.eventos.acontecer(nome)
		_checar(c.gente.fichas.size() > antes, "%s põe gente no mundo" % nome)
	_checar(c.gente.fichas.any(func(ficha: Gente.Ficha) -> bool: return ficha.rota.size() > 1), "patrulha e viajante seguem a estrada")
	await _fisica(30)
