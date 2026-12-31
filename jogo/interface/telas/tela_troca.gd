class_name TelaTroca
extends TelaModal
## Troca sem dinheiro: cada um põe coisas na mesa, e o outro só aceita se valer a pena.

var jogador: Jogador
var gente: Gente
var pessoa: Humano

## O que está na mesa: pilha → quantas unidades.
var ofereco: Dictionary[PilhaItem, int] = {}
var peco: Dictionary[PilhaItem, int] = {}

var _titulo: Label
var _colunas: HBoxContainer
var _conta: Label
var _fechar_negocio: Button


func _ready() -> void:
	super()
	var lista: VBoxContainer = VBoxContainer.new()
	lista.custom_minimum_size = Vector2(1080.0, 0.0)
	_painel.add_child(lista)
	_titulo = _rotulo("", 26)
	lista.add_child(_titulo)
	var dica: Label = _rotulo(&"TROCA_DICA", 17)
	dica.modulate.a = 0.65
	lista.add_child(dica)
	_colunas = HBoxContainer.new()
	_colunas.custom_minimum_size.y = 370.0
	_colunas.add_theme_constant_override(&"separation", 18)
	lista.add_child(_colunas)
	_conta = _rotulo("", 21)
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lista.add_child(_conta)
	var botoes: HBoxContainer = HBoxContainer.new()
	botoes.add_theme_constant_override(&"separation", 10)
	lista.add_child(botoes)
	_fechar_negocio = _botao(&"TROCA_FECHAR_NEGOCIO", trocar)
	botoes.add_child(_fechar_negocio)
	botoes.add_child(_botao(&"TROCA_LIMPAR", _limpar))
	botoes.add_child(_botao(&"MENU_FECHAR", fechar))


func mostrar(com: Humano) -> void:
	pessoa = com
	_titulo.text = tr(&"TROCA_COM") % tr(com.dados.nome)
	_limpar()
	abrir()


func _limpar() -> void:
	ofereco.clear()
	peco.clear()
	_atualizar()


func _soma(mesa: Dictionary[PilhaItem, int]) -> float:
	var total: float = 0.0
	for pilha: PilhaItem in mesa:
		total += pilha.valor(mesa[pilha])
	return total


## Quanto a pessoa quer pelo que foi pedido: depende do que ela pensa do jogador.
func preco() -> int:
	return ceili(_soma(peco) * gente.reputacao.preco(pessoa.dados.grupo))


func oferta() -> int:
	return floori(_soma(ofereco))


func aceita() -> bool:
	return not (peco.is_empty() and ofereco.is_empty()) and oferta() >= preco() and not peco.is_empty()


func _atualizar() -> void:
	for antigo: Node in _colunas.get_children():
		_colunas.remove_child(antigo)
		antigo.queue_free()
	_colunas.add_child(_mesa(&"TROCA_SEU", jogador.inventario, ofereco))
	_colunas.add_child(_mesa(&"TROCA_DELE", gente.estoque_de(pessoa.ficha), peco))
	_conta.text = tr(&"TROCA_CONTA") % [oferta(), preco()]
	_conta.modulate = Color(0.55, 0.9, 0.55) if aceita() else Color(1.0, 0.78, 0.35)
	_fechar_negocio.disabled = not aceita()


func _mesa(titulo: StringName, origem: Inventario, mesa: Dictionary[PilhaItem, int]) -> Control:
	var coluna: VBoxContainer = _coluna(titulo)
	var grade: HFlowContainer = HFlowContainer.new()
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override(&"h_separation", 7)
	grade.add_theme_constant_override(&"v_separation", 7)
	_lista_rolavel(coluna).add_child(grade)
	for pilha: PilhaItem in origem.pilhas:
		if pilha.valor() <= 0.0:
			continue
		var celula: CelulaItem = CelulaItem.new()
		celula.montar(pilha, false, mesa.has(pilha))
		celula.pressed.connect(_por.bind(pilha, mesa))
		if mesa.has(pilha):
			var quantas: Label = _rotulo("✓ %d" % mesa[pilha], 18)
			quantas.position = Vector2(8.0, 98.0)
			quantas.add_theme_constant_override(&"outline_size", 5)
			celula.add_child(quantas)
		grade.add_child(celula)
	if grade.get_child_count() == 0:
		grade.add_child(_rotulo(&"TROCA_NADA", 20))
	return coluna


## Cada toque põe mais uma na mesa; depois da última, tira tudo.
func _por(pilha: PilhaItem, mesa: Dictionary[PilhaItem, int]) -> void:
	var quantas: int = mesa.get(pilha, 0) + 1
	if quantas > pilha.quantidade:
		mesa.erase(pilha)
	else:
		mesa[pilha] = quantas
	Sons.tocar(&"pegar", -8.0)
	_atualizar()


func trocar() -> void:
	if not aceita():
		return
	var dele: Inventario = gente.estoque_de(pessoa.ficha)
	for pilha: PilhaItem in ofereco:
		dele.adicionar(pilha.copiar(ofereco[pilha]))
		jogador.inventario.retirar(pilha, ofereco[pilha])
	for pilha: PilhaItem in peco:
		var saiu: PilhaItem = pilha.copiar(peco[pilha])
		dele.retirar(pilha, peco[pilha])
		Missoes.dar(jogador, saiu)
	# Quem negocia direito vai ganhando confiança.
	if _soma(peco) >= 8.0:
		gente.reputacao.mudar(pessoa.dados.grupo, 1)
	Sons.tocar(&"roupa")
	_limpar()
