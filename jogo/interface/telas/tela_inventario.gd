class_name TelaInventario
extends TelaOficina
## Itens, saúde e diário do jogador, e a troca de itens com armários e gavetas.

enum Aba { ITENS, TRAJE, SAUDE, DIARIO, ABRIGO }

const ALTURA_CONTEUDO: float = 430.0
## Só se desmonta o que está ao alcance (m).
const DESMONTA_ATE: float = 4.0
const NOMES_ABAS: Array[StringName] = [&"ABA_ITENS", &"ABA_TRAJE", &"ABA_SAUDE", &"ABA_DIARIO", &"ABA_ABRIGO"]

## Só no mundo aberto: sem ele, a aba do abrigo some.
var abrigo: Abrigo
var objetivos: Objetivos
var gente: Gente
var missoes: Missoes

var _aba: Aba = Aba.ITENS
var _recipiente: Recipiente
var _selecionada: PilhaItem
var _abas: Array[Button] = []
var _conteudo: HBoxContainer
var _peso: Label
var _aviso: Label
var _quadros_aberta: int = 0


func _ready() -> void:
	super()
	largura_do_nome = 130.0
	var lista: VBoxContainer = VBoxContainer.new()
	lista.custom_minimum_size = Vector2(1080.0, 0.0)
	_painel.add_child(lista)
	var topo: HBoxContainer = HBoxContainer.new()
	topo.add_theme_constant_override(&"separation", 8)
	lista.add_child(topo)
	for indice: int in NOMES_ABAS.size():
		var aba: Button = _botao(NOMES_ABAS[indice], _trocar_aba.bind(indice))
		aba.toggle_mode = true
		_abas.append(aba)
		topo.add_child(aba)
	topo.add_child(_botao(&"MENU_FECHAR", fechar))
	_conteudo = HBoxContainer.new()
	_conteudo.custom_minimum_size.y = ALTURA_CONTEUDO
	_conteudo.add_theme_constant_override(&"separation", 18)
	lista.add_child(_conteudo)
	var rodape: HBoxContainer = HBoxContainer.new()
	lista.add_child(rodape)
	_aviso = _rotulo("", 20)
	_aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aviso.modulate = Color(1.0, 0.78, 0.35)
	_peso = _rotulo("", 20)
	rodape.add_child(_aviso)
	rodape.add_child(_peso)


func iniciar(novo_jogador: Jogador) -> void:
	jogador = novo_jogador
	jogador.aviso.connect(func(chave: StringName) -> void: _aviso.text = chave)


func mostrar(recipiente: Recipiente = null) -> void:
	_recipiente = recipiente
	_abas[Aba.ABRIGO].visible = abrigo != null
	_selecionada = null
	_aviso.text = ""
	_trocar_aba(Aba.ITENS)
	abrir()
	_abas[0].grab_focus()


func fechar() -> void:
	if _recipiente != null:
		_recipiente.animar(false)
		_recipiente = null
	super()


func _process(delta: float) -> void:
	super(delta)
	# No quadro em que a tela abre, a ação "mochila" ainda está apertada.
	if visible and Input.is_action_just_pressed(&"mochila") and _quadros_aberta > 1:
		fechar()
	_quadros_aberta = _quadros_aberta + 1 if visible else 0


func _trocar_aba(nova: int) -> void:
	_aba = nova as Aba
	for indice: int in _abas.size():
		_abas[indice].set_pressed_no_signal(indice == nova)
	_atualizar()


func _atualizar() -> void:
	for antigo: Node in _conteudo.get_children():
		_conteudo.remove_child(antigo)
		antigo.queue_free()
	var mochila: Inventario = jogador.inventario
	_peso.text = tr(&"INV_PESO") % [mochila.peso(), mochila.capacidade()]
	_peso.modulate = Color(1.0, 0.35, 0.3) if mochila.peso() > mochila.capacidade() else Color.WHITE
	match _aba:
		Aba.ITENS:
			_montar_itens()
		Aba.TRAJE:
			_montar_traje()
		Aba.SAUDE:
			_montar_saude()
		Aba.DIARIO:
			_montar_diario()
		Aba.ABRIGO:
			_montar_abrigo()


# --- Abrigo ----------------------------------------------------------------

func _montar_abrigo() -> void:
	var montar: VBoxContainer = _coluna(&"ABRIGO_MONTAR")
	montar.size_flags_stretch_ratio = 3.2
	_conteudo.add_child(montar)
	var lista: VBoxContainer = _lista_rolavel(montar)
	for dados: DadosMovel in Abrigo.catalogo():
		_linha_de_trabalho(lista, dados.icone(), tr(dados.nome()), dados.custo, &"ABRIGO_ESCOLHER", _comecar_a_montar.bind(dados))
	var aqui: VBoxContainer = _coluna(&"ABRIGO_AQUI")
	_conteudo.add_child(aqui)
	lista = _lista_rolavel(aqui)
	_contar_do_lugar(lista)
	for movel: Abrigo.Movel in abrigo.moveis:
		if movel.onde.origin.distance_to(jogador.global_position) < DESMONTA_ATE:
			var botao: Button = _linha(tr(&"ABRIGO_DESMONTAR") % tr(movel.dados.nome()), false, _desmontar.bind(movel))
			botao.disabled = not abrigo.pode_desmontar(movel)
			lista.add_child(botao)


## Quanto da casa está protegido e quem mora nela.
func _contar_do_lugar(lista: VBoxContainer) -> void:
	var textos: PackedStringArray = []
	var onde: Vector3 = jogador.global_position
	var conta: Vector2i = abrigo.protecao(onde)
	if conta.y > 0:
		textos.append(tr(&"ABRIGO_PROTECAO") % [conta.x, conta.y])
	else:
		textos.append(tr(&"ABRIGO_NA_RUA"))
	if abrigo.em(onde) != null:
		var gente_daqui: PackedStringArray = []
		for ficha: Gente.Ficha in abrigo.moradores():
			gente_daqui.append(tr(ficha.dados.nome) + (tr(&"ABRIGO_A_CAMINHO") if ficha.chega_em >= 0.0 else ""))
		textos.append(tr(&"ABRIGO_MORADORES") % (", ".join(gente_daqui) if not gente_daqui.is_empty() else tr(&"ABRIGO_NINGUEM")))
	elif conta.y > 0:
		textos.append(tr(&"ABRIGO_FALTA_CAMA"))
	for texto: String in textos:
		var rotulo: Label = _rotulo(texto, 18)
		rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(rotulo)


func _comecar_a_montar(dados: DadosMovel) -> void:
	fechar()
	abrigo.montador.comecar(dados)


func _desmontar(movel: Abrigo.Movel) -> void:
	abrigo.desmontar(movel)
	Sons.tocar(&"conserto", -6.0)
	_atualizar()


# --- Itens -----------------------------------------------------------------

func _montar_itens() -> void:
	if _recipiente != null:
		_conteudo.add_child(_coluna_itens(_recipiente.nome, _recipiente.inventario))
	_conteudo.add_child(_coluna_itens(&"INV_MOCHILA", jogador.inventario))
	_conteudo.add_child(_coluna_detalhes())


func _coluna_itens(titulo: StringName, origem: Inventario) -> Control:
	var coluna: VBoxContainer = _coluna(titulo)
	# Com armário aberto, sobra lugar para três por linha; sozinha, a mochila usa a largura toda.
	coluna.size_flags_stretch_ratio = 1.0 if _recipiente != null else 2.1
	var lista: VBoxContainer = _lista_rolavel(coluna)
	var grade: HFlowContainer = HFlowContainer.new()
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override(&"h_separation", 7)
	grade.add_theme_constant_override(&"v_separation", 7)
	lista.add_child(grade)
	if origem == jogador.inventario:
		for lugar: DadosItem.Lugar in origem.equipados:
			# O traje tem a própria aba.
			if lugar not in Traje.PARTES:
				grade.add_child(_celula(origem.equipados[lugar], true, _tirar.bind(lugar)))
	for pilha: PilhaItem in origem.pilhas:
		grade.add_child(_celula(pilha, false, _selecionar.bind(pilha)))
	if grade.get_child_count() == 0:
		lista.add_child(_rotulo(&"INV_VAZIO", 20))
	if origem != jogador.inventario and not origem.pilhas.is_empty():
		coluna.add_child(_botao(&"INV_PEGAR_TUDO", _pegar_tudo))
	return coluna


func _celula(pilha: PilhaItem, em_uso: bool, acao: Callable) -> CelulaItem:
	var celula: CelulaItem = CelulaItem.new()
	celula.montar(pilha, em_uso, pilha == _selecionada)
	celula.pressed.connect(acao)
	return celula


func _coluna_detalhes() -> Control:
	var coluna: VBoxContainer = _coluna(&"INV_DETALHES")
	if _selecionada == null:
		var dica: Label = _rotulo(&"INV_ESCOLHA", 20)
		dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		coluna.add_child(dica)
		return coluna
	var item: DadosItem = _selecionada.item
	var titulo: Label = _rotulo(_descrever(_selecionada), 18)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(titulo)
	var foto: TextureRect = TextureRect.new()
	foto.texture = item.icone()
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.custom_minimum_size.y = 128.0
	coluna.add_child(foto)
	var descricao: Label = _rotulo(item.descricao(), 18)
	descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	descricao.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(descricao)
	coluna.add_child(_rotulo(tr(&"INV_PESO_ITEM") % _selecionada.peso(), 18))
	if not jogador.inventario.pilhas.has(_selecionada):
		coluna.add_child(_botao(&"INV_PEGAR", _pegar))
		return coluna
	if item.lugar != DadosItem.Lugar.NENHUM:
		coluna.add_child(_botao(&"INV_VESTIR", _usar))
	elif item.eh_consumivel():
		coluna.add_child(_botao(&"INV_USAR", _usar))
	if _recipiente != null:
		coluna.add_child(_botao(&"INV_GUARDAR", _guardar))
	coluna.add_child(_botao(&"INV_LARGAR", _largar))
	return coluna


func _descrever(pilha: PilhaItem) -> String:
	var texto: String = tr(pilha.item.nome())
	if pilha.quantidade > 1:
		texto += " ×%d" % pilha.quantidade
	if pilha.item.tem_estado():
		texto += " " + tr(&"INV_DURABILIDADE") % ceili(pilha.durabilidade)
	if pilha.item.protecao != null:
		texto += " · " + tr(pilha.item.protecao.nome)
	if pilha.item.arma is DadosArmaFogo:
		texto += " " + tr(&"INV_BALAS") % [pilha.municao, pilha.capacidade()]
	match pilha.estado():
		PilhaItem.Estado.PASSADO:
			texto += " " + tr(&"INV_PASSADO")
		PilhaItem.Estado.ESTRAGADO:
			texto += " " + tr(&"INV_ESTRAGADO")
	return texto


func _selecionar(pilha: PilhaItem) -> void:
	_selecionada = pilha
	_aviso.text = ""
	_atualizar()


func _usar() -> void:
	_aviso.text = ""
	var remedio: bool = _selecionada.item.categoria == DadosItem.Categoria.REMEDIO
	var antes: int = _selecionada.quantidade
	jogador.usar(_selecionada)
	if remedio and (_selecionada.quantidade < antes or not jogador.inventario.pilhas.has(_selecionada)):
		# Fecha para mostrar as mãos fazendo o curativo.
		_selecionada = null
		fechar()
		return
	_depois_de_mexer()


func _largar() -> void:
	jogador.largar(_selecionada)
	Sons.tocar(&"pegar")
	_depois_de_mexer()


func _pegar() -> void:
	_mover(_selecionada, _recipiente.inventario, jogador.inventario)
	_depois_de_mexer()


func _guardar() -> void:
	_mover(_selecionada, jogador.inventario, _recipiente.inventario)
	_depois_de_mexer()


func _pegar_tudo() -> void:
	for pilha: PilhaItem in _recipiente.inventario.pilhas.duplicate():
		_mover(pilha, _recipiente.inventario, jogador.inventario)
	_depois_de_mexer()


func _mover(pilha: PilhaItem, de: Inventario, para: Inventario) -> void:
	_aviso.text = &"" if de.transferir(pilha, para) else &"AVISO_PESADO"
	Sons.tocar(&"pegar")


func _tirar(lugar: DadosItem.Lugar) -> void:
	_aviso.text = &"" if jogador.inventario.desequipar(lugar) else &"AVISO_MOCHILA_CHEIA"
	_depois_de_mexer()


func _depois_de_mexer() -> void:
	var existe: bool = jogador.inventario.pilhas.has(_selecionada) or (
		_recipiente != null and _recipiente.inventario.pilhas.has(_selecionada))
	if not existe:
		_selecionada = null
	_atualizar()
	_abas[_aba].grab_focus()


# --- Traje -----------------------------------------------------------------

func _montar_traje() -> void:
	var vestido: VBoxContainer = _coluna(&"TRAJE_VESTIDO")
	vestido.size_flags_stretch_ratio = 1.6
	_conteudo.add_child(vestido)
	var grade: GridContainer = GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override(&"h_separation", 14)
	grade.add_theme_constant_override(&"v_separation", 6)
	_lista_rolavel(vestido).add_child(grade)
	for lugar: DadosItem.Lugar in Traje.PARTES:
		var caixa: VBoxContainer = VBoxContainer.new()
		grade.add_child(caixa)
		var nome: Label = _rotulo("LUGAR_" + String(DadosItem.Lugar.find_key(lugar)), 15)
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caixa.add_child(nome)
		var pilha: PilhaItem = jogador.inventario.equipados.get(lugar)
		if pilha != null:
			caixa.add_child(_celula(pilha, true, _tirar.bind(lugar)))
		else:
			var vazio: Button = Button.new()
			vazio.custom_minimum_size = CelulaItem.TAMANHO
			vazio.text = &"TRAJE_NADA"
			vazio.disabled = true
			caixa.add_child(vazio)
		var segura: Label = _rotulo(tr(&"TRAJE_SEGURA") % roundi(Protecao.chance(pilha) * 100.0), 14)
		segura.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		segura.modulate.a = 0.75 if pilha != null else 0.35
		caixa.add_child(segura)

	var guardado: VBoxContainer = _coluna(&"TRAJE_GUARDADO")
	_conteudo.add_child(guardado)
	var pecas: HFlowContainer = HFlowContainer.new()
	pecas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pecas.add_theme_constant_override(&"h_separation", 7)
	pecas.add_theme_constant_override(&"v_separation", 7)
	var lista: VBoxContainer = _lista_rolavel(guardado)
	lista.add_child(pecas)
	for pilha: PilhaItem in jogador.inventario.pilhas:
		if pilha.item.protecao != null:
			pecas.add_child(_celula(pilha, false, _vestir.bind(pilha)))
	if pecas.get_child_count() == 0:
		var dica: Label = _rotulo(&"TRAJE_DICA", 18)
		dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dica.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(dica)
	guardado.add_child(_rotulo(tr(&"TRAJE_BARULHO") % roundi(jogador.inventario.barulho_do_traje() * 100.0), 16))


func _vestir(pilha: PilhaItem) -> void:
	_aviso.text = ""
	jogador.usar(pilha)
	_depois_de_mexer()


# --- Saúde -----------------------------------------------------------------

func _montar_saude() -> void:
	var corpo: Sobrevivencia = jogador.sobrevivencia
	var medidas: VBoxContainer = _coluna(&"SAUDE_ESTADO")
	_conteudo.add_child(medidas)
	_barra(medidas, &"SAUDE_VIDA", corpo.vida)
	_barra(medidas, &"SAUDE_FOME", corpo.fome)
	_barra(medidas, &"SAUDE_SEDE", corpo.sede)
	_barra(medidas, &"SAUDE_SONO", corpo.sono)
	_barra(medidas, &"SAUDE_STAMINA", corpo.stamina)
	medidas.add_child(_rotulo(tr(&"SAUDE_TEMPERATURA") % corpo.temperatura, 20))
	medidas.add_child(_rotulo(tr(&"SAUDE_HORA") % [TempoJogo.dia(), TempoJogo.hora_texto()], 20))

	var problemas: VBoxContainer = _coluna(&"SAUDE_PROBLEMAS")
	_conteudo.add_child(problemas)
	var lista: VBoxContainer = _lista_rolavel(problemas)
	for chave: StringName in problemas_atuais():
		var rotulo: Label = _rotulo(chave, 20)
		rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(rotulo)
	if corpo.infectado:
		lista.add_child(_rotulo(tr(&"SAUDE_INFECCAO") % roundi(corpo.infeccao), 20))


## Cada frase diz o que há de errado e como tratar.
func problemas_atuais() -> Array[StringName]:
	var corpo: Sobrevivencia = jogador.sobrevivencia
	var lista: Array[StringName] = []
	if corpo.fraqueza > 0.0:
		lista.append(&"PROBLEMA_FRAQUEZA")
	if corpo.sangrando:
		lista.append(&"PROBLEMA_SANGRAMENTO")
	if corpo.fratura:
		lista.append(&"PROBLEMA_FRATURA_TALA" if corpo.fratura_imobilizada else &"PROBLEMA_FRATURA")
	if corpo.mordida:
		lista.append(&"PROBLEMA_MORDIDA")
	if corpo.infectado:
		lista.append(&"PROBLEMA_INFECCAO_LENTA" if corpo.minutos_antibiotico > 0.0
			else &"PROBLEMA_INFECCAO")
	if corpo.minutos_doente > 0.0:
		lista.append(&"PROBLEMA_DOENTE")
	if corpo.temperatura < Sobrevivencia.FRIO:
		lista.append(&"PROBLEMA_FRIO")
	elif corpo.temperatura > Sobrevivencia.CALOR:
		lista.append(&"PROBLEMA_CALOR")
	if lista.is_empty():
		lista.append(&"PROBLEMA_NENHUM")
	return lista


func _barra(pai: Control, nome: StringName, valor: float) -> void:
	var linha: HBoxContainer = HBoxContainer.new()
	var rotulo: Label = _rotulo(nome, 20)
	rotulo.custom_minimum_size.x = 130.0
	linha.add_child(rotulo)
	var barra: ProgressBar = ProgressBar.new()
	barra.value = valor
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0.0, 18.0)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(barra)
	pai.add_child(linha)


# --- Diário ----------------------------------------------------------------

func _montar_diario() -> void:
	var tarefas: VBoxContainer = _coluna(&"DIARIO_OBJETIVOS")
	_conteudo.add_child(tarefas)
	var lista: VBoxContainer = _lista_rolavel(tarefas)
	if objetivos != null:
		for objetivo: DadosObjetivo in objetivos.lista:
			var feito: bool = objetivos.feitos.has(objetivo.id)
			if not feito and objetivo != objetivos.atual():
				continue
			var rotulo: Label = _rotulo(("✓ " if feito else "• ") + tr(objetivo.texto()), 20)
			rotulo.modulate.a = 0.5 if feito else 1.0
			rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lista.add_child(rotulo)
	if gente != null:
		_conteudo.add_child(_coluna_de_gente())
	var papeis: VBoxContainer = _coluna(&"DIARIO_DOCUMENTOS")
	_conteudo.add_child(papeis)
	var documentos: VBoxContainer = _lista_rolavel(papeis)
	for documento: DadosDocumento in jogador.documentos:
		documentos.add_child(_linha(tr(documento.titulo()), false, _reler.bind(documento)))
	if jogador.documentos.is_empty():
		documentos.add_child(_rotulo(&"DIARIO_VAZIO", 20))


## Os pedidos aceitos e o que cada grupo pensa do jogador.
func _coluna_de_gente() -> Control:
	var coluna: VBoxContainer = _coluna(&"DIARIO_PEDIDOS")
	var lista: VBoxContainer = _lista_rolavel(coluna)
	for missao: DadosMissao in missoes.todas.values():
		if not missoes.situacao.has(missao.id):
			continue
		var paga: bool = missoes.situacao[missao.id] == Missoes.Situacao.PAGA
		var texto: String = tr(missao.texto())
		if missoes.situacao[missao.id] == Missoes.Situacao.PRONTA:
			texto += "\n" + tr(&"DIARIO_VOLTE")
		elif not paga:
			texto += "\n" + tr(missao.texto("_O"))
			if missao.quantos > 0:
				texto += " (%d/%d)" % [missoes.conta[missao.id], missao.quantos]
		var rotulo: Label = _rotulo(("✓ " if paga else "• ") + texto, 18)
		rotulo.modulate.a = 0.5 if paga else 1.0
		rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(rotulo)
	if lista.get_child_count() == 0:
		lista.add_child(_rotulo(&"DIARIO_SEM_PEDIDOS", 18))
	var titulo: Label = _rotulo(&"DIARIO_FAMA", 18)
	titulo.modulate.a = 0.6
	coluna.add_child(titulo)
	for grupo: StringName in Reputacao.GRUPOS:
		var valor: int = gente.reputacao.pontos[grupo]
		var linha: Label = _rotulo("%s: %+d" % [tr("GRUPO_" + String(grupo).to_upper()), valor], 18)
		linha.modulate = TelaConversa.COR_HUMOR[0 if valor < -50 else 1 if valor < -10 else 2 if valor < 20 else 3 if valor < 55 else 4]
		coluna.add_child(linha)
	return coluna


func _reler(documento: DadosDocumento) -> void:
	fechar()
	jogador.documento_aberto.emit(documento)
