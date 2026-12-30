class_name TelaBancada
extends TelaModal
## Tela da bancada: consertar, instalar peças nas armas e fabricar.

enum Aba { CONSERTAR, PECAS, FABRICAR }

const NOMES_ABAS: Array[StringName] = [&"BANCADA_CONSERTAR", &"BANCADA_PECAS", &"BANCADA_FABRICAR"]
const ALTURA_CONTEUDO: float = 430.0
const FALTA: Color = Color(1.0, 0.45, 0.35)

var jogador: Jogador

var _aba: Aba = Aba.CONSERTAR
var _abas: Array[Button] = []
var _conteudo: HBoxContainer
var _aviso: Label
var _arma: PilhaItem


func _ready() -> void:
	super()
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
	_aviso = _rotulo("", 20)
	_aviso.modulate = Color(1.0, 0.78, 0.35)
	lista.add_child(_aviso)


func mostrar() -> void:
	_arma = null
	_aviso.text = ""
	_trocar_aba(Aba.CONSERTAR)
	abrir()
	_abas[0].grab_focus()


func _trocar_aba(nova: int) -> void:
	_aba = nova as Aba
	for indice: int in _abas.size():
		_abas[indice].set_pressed_no_signal(indice == nova)
	_atualizar()


func _atualizar() -> void:
	for antigo: Node in _conteudo.get_children():
		_conteudo.remove_child(antigo)
		antigo.queue_free()
	match _aba:
		Aba.CONSERTAR:
			_montar_consertos()
		Aba.PECAS:
			_montar_pecas()
		Aba.FABRICAR:
			_montar_receitas()


func _montar_consertos() -> void:
	var lista: VBoxContainer = _nova_lista(&"BANCADA_CONSERTAR_DICA")
	var gastos: Array[PilhaItem] = Oficina.gastos(jogador.inventario)
	for pilha: PilhaItem in gastos:
		var ate: int = ceili(minf(pilha.durabilidade + pilha.item.conserta, 100.0))
		_linha_de_trabalho(lista, pilha.item, tr(&"BANCADA_DE_ATE") % [tr(pilha.item.nome()), ceili(pilha.durabilidade), ate],
			pilha.item.conserto, &"BANCADA_FAZER_CONSERTO", _consertar.bind(pilha))
	if gastos.is_empty():
		lista.add_child(_rotulo(&"BANCADA_NADA_GASTO", 20))


func _montar_receitas() -> void:
	var lista: VBoxContainer = _nova_lista(&"BANCADA_FABRICAR_DICA")
	for receita: DadosReceita in Oficina.receitas():
		var item: DadosItem = receita.resultado.item
		var nome: String = tr(item.nome())
		if receita.resultado.quantidade > 1:
			nome += " ×%d" % receita.resultado.quantidade
		_linha_de_trabalho(lista, item, nome, receita.ingredientes, &"BANCADA_FAZER", _fabricar.bind(receita))


func _montar_pecas() -> void:
	var armas: Array[PilhaItem] = Oficina.armas(jogador.inventario)
	if not armas.has(_arma):
		_arma = armas[0] if not armas.is_empty() else null
	var coluna: VBoxContainer = _coluna(&"BANCADA_ARMAS")
	_conteudo.add_child(coluna)
	var grade: HFlowContainer = _nova_grade(_lista_rolavel(coluna))
	for pilha: PilhaItem in armas:
		grade.add_child(_celula(pilha, pilha == jogador.inventario.na_mao(), pilha == _arma, _escolher.bind(pilha)))
	if _arma == null:
		coluna.add_child(_rotulo(&"BANCADA_SEM_ARMA", 20))
		return
	var presas: VBoxContainer = _coluna(&"BANCADA_INSTALADAS")
	_conteudo.add_child(presas)
	grade = _nova_grade(_lista_rolavel(presas))
	for peca: PilhaItem in _arma.pecas:
		grade.add_child(_celula(peca, true, false, _remover.bind(peca)))
	presas.add_child(_dica(&"BANCADA_TOQUE_TIRAR"))
	var soltas: VBoxContainer = _coluna(&"BANCADA_DISPONIVEIS")
	_conteudo.add_child(soltas)
	grade = _nova_grade(_lista_rolavel(soltas))
	for peca: PilhaItem in Oficina.pecas_que_servem(jogador.inventario, _arma):
		grade.add_child(_celula(peca, false, false, _instalar.bind(peca)))
	soltas.add_child(_dica(&"BANCADA_TOQUE_POR"))


## Foto, nome, o que gasta e o botão, em uma faixa.
func _linha_de_trabalho(lista: VBoxContainer, item: DadosItem, nome: String, gasta: Array[ItemQuantidade],
		texto: StringName, acao: Callable) -> void:
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 14)
	linha.add_child(_foto(item, 64.0))
	var rotulo: Label = _rotulo(nome, 20)
	rotulo.custom_minimum_size.x = 330.0
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha.add_child(rotulo)
	for parte: ItemQuantidade in gasta:
		var tem: int = jogador.inventario.contar(parte.item.id)
		var caixa: VBoxContainer = VBoxContainer.new()
		caixa.custom_minimum_size.x = 112.0
		caixa.tooltip_text = parte.item.nome()
		caixa.add_child(_foto(parte.item, 44.0))
		var quanto: Label = _rotulo("%s %d/%d" % [tr(parte.item.nome()), tem, parte.quantidade], 13)
		quanto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quanto.modulate = Color.WHITE if tem >= parte.quantidade else FALTA
		caixa.add_child(quanto)
		linha.add_child(caixa)
	var vao: Control = Control.new()
	vao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(vao)
	var botao: Button = _botao(texto, acao)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_END
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao.disabled = not jogador.inventario.tem_tudo(gasta)
	linha.add_child(botao)
	lista.add_child(linha)


func _foto(item: DadosItem, lado: float) -> TextureRect:
	var foto: TextureRect = TextureRect.new()
	foto.texture = item.icone()
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.custom_minimum_size = Vector2(lado, lado)
	return foto


func _nova_lista(titulo: StringName) -> VBoxContainer:
	var coluna: VBoxContainer = _coluna(titulo)
	_conteudo.add_child(coluna)
	return _lista_rolavel(coluna)


func _nova_grade(lista: VBoxContainer) -> HFlowContainer:
	var grade: HFlowContainer = HFlowContainer.new()
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override(&"h_separation", 7)
	grade.add_theme_constant_override(&"v_separation", 7)
	lista.add_child(grade)
	return grade


func _dica(texto: StringName) -> Label:
	var dica: Label = _rotulo(texto, 16)
	dica.modulate.a = 0.6
	return dica


func _celula(pilha: PilhaItem, em_uso: bool, marcada: bool, acao: Callable) -> CelulaItem:
	var celula: CelulaItem = CelulaItem.new()
	celula.montar(pilha, em_uso, marcada)
	celula.pressed.connect(acao)
	return celula


func _escolher(pilha: PilhaItem) -> void:
	_arma = pilha
	_atualizar()


func _consertar(pilha: PilhaItem) -> void:
	_depois(Oficina.consertar(jogador.inventario, pilha), &"AVISO_CONSERTADO")


func _fabricar(receita: DadosReceita) -> void:
	_depois(Oficina.fabricar(jogador.inventario, receita), &"AVISO_FABRICADO")


func _instalar(peca: PilhaItem) -> void:
	_depois(Oficina.instalar(jogador.inventario, _arma, peca), &"AVISO_PECA_INSTALADA")


func _remover(peca: PilhaItem) -> void:
	Oficina.remover(jogador.inventario, _arma, peca)
	_depois(true, &"AVISO_PECA_TIRADA")


func _depois(deu_certo: bool, texto: StringName) -> void:
	if deu_certo:
		Sons.tocar(&"conserto", -4.0)
		Barulho.fazer(jogador.global_position, 6.0, jogador)
		_aviso.text = texto
	_atualizar()
	_abas[_aba].grab_focus()
