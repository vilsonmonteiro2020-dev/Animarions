class_name BarraMontagem
extends PanelContainer
## No alto da tela enquanto se monta algo: o que é, se dá para pôr ali e os botões de colocar, girar e cancelar.

var _montador: Montador
var _nome: Label
var _motivo: Label
var _girar: Button
var _colocar: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var coluna: VBoxContainer = VBoxContainer.new()
	add_child(coluna)
	_nome = Label.new()
	_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_nome)
	_motivo = Label.new()
	_motivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_motivo.add_theme_font_size_override(&"font_size", 17)
	coluna.add_child(_motivo)
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 10)
	coluna.add_child(linha)
	_colocar = _botao(linha, &"MONTAR_COLOCAR", func() -> void: _montador.confirmar())
	_girar = _botao(linha, &"MONTAR_GIRAR", func() -> void: _montador.girar())
	_botao(linha, &"MONTAR_CANCELAR", func() -> void: _montador.cancelar())


func acompanhar(montador: Montador) -> void:
	_montador = montador
	montador.comecou.connect(_mostrar)
	montador.terminou.connect(func() -> void: visible = false)
	montador.motivo_mudou.connect(func(_chave: StringName) -> void: _ler())


func _botao(pai: Control, texto: StringName, acao: Callable) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(150.0, 56.0)
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


func _mostrar(dados: DadosMovel) -> void:
	_nome.text = dados.nome()
	_girar.visible = dados.tipo != DadosMovel.Tipo.TABUAS
	visible = true
	_ler.call_deferred()


func _ler() -> void:
	var pode: bool = _montador.motivo == &""
	_motivo.text = &"MONTAR_PODE" if pode else _montador.motivo
	_motivo.modulate = Color(0.6, 0.95, 0.65) if pode else Color(1.0, 0.62, 0.5)
	_colocar.disabled = not pode
