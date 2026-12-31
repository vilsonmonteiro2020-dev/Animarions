class_name TelaConversa
extends TelaModal
## Falar com alguém: perguntas, pedidos, troca, socorro, pedágio e rendição. A cara da conversa muda com a reputação.

## Um saqueador se dá por satisfeito com coisas que valham isto.
const PEDAGIO: float = 14.0
## Vida que um curativo bem feito devolve.
const CUIDADO: float = 40.0
const HUMOR: Array[StringName] = [&"HUMOR_ODEIA", &"HUMOR_DESCONFIA", &"HUMOR_ESTRANHO", &"HUMOR_GOSTA", &"HUMOR_AMIGO"]
const COR_HUMOR: Array[Color] = [Color(0.95, 0.3, 0.25), Color(0.95, 0.6, 0.3), Color(0.85, 0.85, 0.82), Color(0.65, 0.88, 0.6), Color(0.45, 0.92, 0.55)]
## O que cura quem está caído, do mais simples ao mais caro.
const CURATIVOS: Array[StringName] = [&"bandagem", &"kit_medico"]

var jogador: Jogador
var gente: Gente
var missoes: Missoes
var encontros: Encontros
var abrigo: Abrigo
var gps: Gps
var troca: TelaTroca

var pessoa: Humano

var _nome: Label
var _humor: Label
var _fala: Label
var _lista: VBoxContainer


func _ready() -> void:
	super()
	# A pessoa continua à vista: a conversa fica embaixo.
	_centro.size_flags_vertical = Control.SIZE_SHRINK_END
	(get_child(0) as ColorRect).color = Color(0.0, 0.0, 0.0, 0.25)
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.custom_minimum_size = Vector2(1000.0, 0.0)
	coluna.add_theme_constant_override(&"separation", 8)
	_painel.add_child(coluna)
	var topo: HBoxContainer = HBoxContainer.new()
	coluna.add_child(topo)
	_nome = _rotulo("", 26)
	_nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_humor = _rotulo("", 18)
	topo.add_child(_nome)
	topo.add_child(_humor)
	_fala = _rotulo("", 22)
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.custom_minimum_size.y = 62.0
	coluna.add_child(_fala)
	var caixa: VBoxContainer = VBoxContainer.new()
	caixa.custom_minimum_size.y = 200.0
	coluna.add_child(caixa)
	_lista = _lista_rolavel(caixa)


func mostrar(com: Humano) -> void:
	pessoa = com
	com.ficha.conhecido = true
	com.olhar = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	var chegou: DadosMissao = missoes.falou_com(com.ficha.bando)
	var fala: StringName = _primeira_fala()
	if chegou != null:
		fala = chegou.texto("_R")
	_montar(fala)
	abrir()


func _primeira_fala() -> StringName:
	var base: String = "FALA_%s_" % pessoa.dados.falas
	match pessoa.estado:
		Humano.Estado.RENDIDO:
			return base + "RENDE"
		Humano.Estado.PEDINDO:
			return base + "PEDE"
		Humano.Estado.MAOS_AO_ALTO:
			return base + "MIRA"
		Humano.Estado.AVISANDO:
			return base + "AVISO"
	if pessoa.dados.grupo == &"corvos":
		return base + "PAZ"
	return "%sOI_%d" % [base, gente.reputacao.faixa(pessoa.dados.grupo)]


func _montar(fala: StringName) -> void:
	_nome.text = pessoa.dados.nome
	var faixa: int = gente.reputacao.faixa(pessoa.dados.grupo)
	_humor.text = "%s · %s" % [tr("GRUPO_" + String(pessoa.dados.grupo if not pessoa.fingindo else &"andarilhos").to_upper()), tr(HUMOR[faixa if not pessoa.fingindo else 2])]
	_humor.modulate = COR_HUMOR[faixa if not pessoa.fingindo else 2]
	_fala.text = "“%s”" % tr(fala) if not String(fala).begins_with("OBSERVA") else tr(fala)
	for antigo: Node in _lista.get_children():
		_lista.remove_child(antigo)
		antigo.queue_free()
	match pessoa.estado:
		Humano.Estado.RENDIDO:
			_opcoes_do_rendido()
		Humano.Estado.PEDINDO:
			_opcoes_do_ferido()
		Humano.Estado.AVISANDO:
			_opcoes_do_pedagio()
		_:
			if pessoa.dados.grupo != &"corvos":
				_opcoes_da_conversa()
	_opcao(tr(&"CONVERSA_TCHAU"), fechar)
	_focar.call_deferred()


func _focar() -> void:
	if visible and _lista.get_child_count() > 0:
		(_lista.get_child(0) as Button).grab_focus()


func _opcao(texto: String, acao: Callable, pode: bool = true) -> void:
	var botao: Button = _linha(texto, false, acao)
	botao.disabled = not pode
	_lista.add_child(botao)


# --- Conversa comum ----------------------------------------------------------

func _opcoes_da_conversa() -> void:
	var grupo: StringName = pessoa.dados.grupo
	var pontos: int = gente.reputacao.com(grupo)
	for missao: DadosMissao in pessoa.dados.missoes:
		if missoes.aberta(missao, pontos):
			_opcao(tr(&"CONVERSA_MISSAO") % tr(missao.texto()), _ouvir_pedido.bind(missao))
		elif missoes.ativa(missao.id):
			var pronta: bool = missoes.pode_entregar(missao, jogador.inventario)
			_opcao(tr(&"CONVERSA_ENTREGAR" if pronta else &"CONVERSA_FALTA") % tr(missao.texto()), _entregar.bind(missao), pronta)
	if pessoa.dados.estoque != null:
		_opcao(tr(&"CONVERSA_TROCAR"), _trocar)
	_opcoes_do_abrigo()
	for assunto: DadosAssunto in pessoa.dados.assuntos:
		if pontos >= assunto.reputacao:
			_opcao(tr(assunto.pergunta()), _perguntar.bind(assunto))
	if jogador.tiro.arma() != null and pessoa.ficha.id == &"" and not pessoa.ficha.vencido:
		_opcao(tr(&"CONVERSA_ASSALTAR"), _assaltar)


## Quem confia no jogador pode ir morar com ele, se houver cama.
func _opcoes_do_abrigo() -> void:
	var ficha: Gente.Ficha = pessoa.ficha
	if abrigo == null or ficha.chega_em >= 0.0:
		return
	if ficha.mora:
		if ficha.dados.cuida:
			_opcao(tr(&"CONVERSA_CUIDAR"), _pedir_cuidado)
		_opcao(tr(&"CONVERSA_DESPEDIR"), func() -> void:
			abrigo.despedir(ficha)
			_montar("FALA_%s_VOLTA" % ficha.dados.falas))
	elif abrigo.pode_convidar(ficha):
		var cabe: bool = abrigo.cama_livre() != null
		_opcao(tr(&"CONVERSA_CONVIDAR" if cabe else &"CONVERSA_SEM_CAMA"), func() -> void:
			if abrigo.convidar(ficha):
				_montar("FALA_%s_MUDA" % ficha.dados.falas), cabe)


## Uma vez por dia: limpa, costura e imobiliza.
func _pedir_cuidado() -> void:
	var ficha: Gente.Ficha = pessoa.ficha
	var corpo: Sobrevivencia = jogador.sobrevivencia
	if TempoJogo.minutos - ficha.cuidou_em < Abrigo.DIA:
		_montar("FALA_%s_JA_CUIDOU" % ficha.dados.falas)
		return
	if corpo.vida > 95.0 and not corpo.sangrando and not corpo.fratura and not corpo.mordida:
		_montar("FALA_%s_ESTA_BEM" % ficha.dados.falas)
		return
	ficha.cuidou_em = TempoJogo.minutos
	corpo.receber_cuidado(CUIDADO)
	Sons.tocar(&"faixa")
	_montar("FALA_%s_CUIDA" % ficha.dados.falas)


func _perguntar(assunto: DadosAssunto) -> void:
	if assunto.mostra != "":
		var perto: Vector3 = Vector3.INF
		for onde: Transform3D in PlantaCidade.procurar(assunto.mostra):
			if perto == Vector3.INF or onde.origin.distance_to(jogador.global_position) < perto.distance_to(jogador.global_position):
				perto = onde.origin
		gps.marcar(Vector2(perto.x, perto.z))
		jogador.aviso.emit(&"AVISO_MARCADO_NO_MAPA")
	_montar(assunto.resposta())


func _ouvir_pedido(missao: DadosMissao) -> void:
	_montar(missao.texto("_P"))
	for antigo: Node in _lista.get_children():
		_lista.remove_child(antigo)
		antigo.queue_free()
	_opcao(tr(&"CONVERSA_ACEITAR"), _aceitar.bind(missao))
	_opcao(tr(&"CONVERSA_RECUSAR"), func() -> void: _montar(_primeira_fala()))
	_focar.call_deferred()


func _aceitar(missao: DadosMissao) -> void:
	missoes.aceitar(missao)
	Sons.tocar(&"papel")
	_montar(&"CONVERSA_ANOTADO")


func _entregar(missao: DadosMissao) -> void:
	missoes.entregar(missao, jogador, gente.reputacao, pessoa.dados.grupo)
	Sons.tocar(&"pegar")
	_montar(missao.texto("_F"))


func _trocar() -> void:
	var com: Humano = pessoa
	fechar()
	troca.mostrar(com)


## Exigir tudo com a arma na mão. Funciona, e a notícia corre.
func _assaltar() -> void:
	var com: Humano = pessoa
	com.ficha.vencido = true
	gente.reputacao.mudar(com.dados.grupo, -25)
	for pilha: PilhaItem in gente.estoque_de(com.ficha).pilhas.duplicate():
		gente.estoque_de(com.ficha).transferir(pilha, com.bolsos.inventario)
	fechar()
	com.render_se()
	jogador.recipiente_aberto.emit(com.bolsos)


# --- Caído na estrada --------------------------------------------------------

func _opcoes_do_ferido() -> void:
	_opcao(tr(&"CONVERSA_OBSERVAR"), func() -> void: _montar(encontros.observar(pessoa)))
	var curativo: StringName = _curativo()
	_opcao(tr(&"CONVERSA_CURAR") if curativo != &"" else tr(&"CONVERSA_SEM_CURATIVO"), _curar, curativo != &"")
	_opcao(tr(&"CONVERSA_ACUSAR"), _acusar)


func _curativo() -> StringName:
	for id: StringName in CURATIVOS:
		if jogador.inventario.tem(id):
			return id
	return &""


func _curar() -> void:
	var com: Humano = pessoa
	if com.fingindo:
		# Chegou perto o bastante para a armadilha se fechar.
		fechar()
		encontros.fechar_armadilha(encontros.cena_de(com))
		return
	jogador.inventario.gastar(_curativo())
	Sons.tocar(&"roupa")
	encontros.curar(com)
	_montar("FALA_%s_OBRIGADO" % com.dados.falas)


func _acusar() -> void:
	var com: Humano = pessoa
	if com.fingindo:
		fechar()
		encontros.fechar_armadilha(encontros.cena_de(com), true)
		return
	gente.reputacao.mudar(com.dados.grupo, -4)
	_montar("FALA_%s_MAGOA" % com.dados.falas)


# --- Corvos ------------------------------------------------------------------

func _opcoes_do_pedagio() -> void:
	if pessoa.dados.grupo != &"corvos":
		return
	var parte: Array[ItemQuantidade] = pedagio()
	var nomes: PackedStringArray = []
	for item: ItemQuantidade in parte:
		nomes.append("%d× %s" % [item.quantidade, tr(item.item.nome())])
	_opcao(tr(&"CONVERSA_PAGAR") % ", ".join(nomes) if not parte.is_empty() else tr(&"CONVERSA_NADA_PARA_PAGAR"), _pagar.bind(parte), not parte.is_empty())
	_opcao(tr(&"CONVERSA_SAIR_ANDANDO"), fechar)
	_opcao(tr(&"CONVERSA_DESAFIAR"), _desafiar)


## Comida, remédio e munição da mochila que somem o preço da passagem. Vazio = não tem o bastante.
func pedagio() -> Array[ItemQuantidade]:
	var parte: Array[ItemQuantidade] = []
	var soma: float = 0.0
	var pilhas: Array[PilhaItem] = jogador.inventario.pilhas.filter(func(pilha: PilhaItem) -> bool:
		return not pilha.item.tem_estado() and pilha.valor() > 0.0)
	pilhas.sort_custom(func(a: PilhaItem, b: PilhaItem) -> bool: return a.item.valor < b.item.valor)
	for pilha: PilhaItem in pilhas:
		var quantas: int = mini(pilha.quantidade, ceili((PEDAGIO - soma) / pilha.valor(1)))
		if quantas <= 0:
			break
		var pedaco: ItemQuantidade = ItemQuantidade.new()
		pedaco.item = pilha.item
		pedaco.quantidade = quantas
		parte.append(pedaco)
		soma += pilha.valor(quantas)
	return parte if soma >= PEDAGIO else [] as Array[ItemQuantidade]


func _pagar(parte: Array[ItemQuantidade]) -> void:
	jogador.inventario.consumir_tudo(parte)
	Sons.tocar(&"pegar")
	gente.reputacao.mudar(&"corvos", 4)
	gente.fazer_as_pazes(pessoa)
	pessoa.estado = Humano.Estado.PARADO
	_montar(&"FALA_CORVO_PAGOU")


func _desafiar() -> void:
	var com: Humano = pessoa
	fechar()
	gente.provocar(com)
	com.provocado = true
	com.sair_da_tocaia()


func _opcoes_do_rendido() -> void:
	_opcao(tr(&"CONVERSA_REVISTAR"), func() -> void:
		var com: Humano = pessoa
		fechar()
		jogador.recipiente_aberto.emit(com.bolsos))
	if pessoa.dados.grupo == &"corvos":
		_opcao(tr(&"CONVERSA_ONDE_OS_OUTROS"), _interrogar)
	_opcao(tr(&"CONVERSA_SOLTAR"), _soltar)


func _interrogar() -> void:
	var castelo: Vector3 = PlantaCidade.procurar("k")[0].origin
	gps.marcar(Vector2(castelo.x, castelo.z))
	jogador.aviso.emit(&"AVISO_MARCADO_NO_MAPA")
	_montar(&"FALA_CORVO_ENTREGA")


## Poupar quem se rendeu melhora a fama; o bando também fica sabendo.
func _soltar() -> void:
	var com: Humano = pessoa
	gente.reputacao.mudar(Reputacao.GERAL, 5)
	if com.dados.grupo == &"corvos":
		gente.reputacao.mudar(&"corvos", 6)
	com.provocado = false
	com.em_paz = true
	fechar()
	com.comecar_a_fugir(jogador)
