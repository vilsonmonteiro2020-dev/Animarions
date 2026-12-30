class_name TelaModal
extends Control
## Base das telas que param o jogo: itens, documentos, morte e fim.

signal fechou

## Quadro em que uma tela fechou. O menu de pausa consulta, para que o mesmo
## toque em "voltar" não feche a tela e abra o menu logo em seguida.
static var quadro_fechamento: int = -1

var pode_voltar: bool = true

var _margem: MargemSegura
var _centro: CenterContainer
var _painel: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var fundo: ColorRect = ColorRect.new()
	fundo.color = Color(0.0, 0.0, 0.0, 0.6)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	_margem = MargemSegura.new()
	_margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margem)
	_centro = CenterContainer.new()
	_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margem.add_child(_centro)
	_painel = PanelContainer.new()
	_centro.add_child(_painel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible and pode_voltar:
		fechar()


func _process(_delta: float) -> void:
	if visible and pode_voltar and (Input.is_action_just_pressed(&"pausar")
			or Input.is_action_just_pressed(&"ui_cancel")):
		fechar()


func abrir() -> void:
	visible = true
	get_tree().paused = true
	Entrada.soltar_tudo()
	Entrada.atualizar_mouse()


func fechar() -> void:
	if not visible:
		return
	visible = false
	quadro_fechamento = Engine.get_process_frames()
	get_tree().paused = false
	Entrada.atualizar_mouse()
	fechou.emit()


func _botao(texto: StringName, acao: Callable) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(150.0, 52.0)
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.pressed.connect(acao)
	return botao


func _rotulo(texto: String, tamanho_letra: int = 22) -> Label:
	var rotulo: Label = Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override(&"font_size", tamanho_letra)
	return rotulo


func _coluna(titulo: StringName) -> VBoxContainer:
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.custom_minimum_size.x = 300.0
	coluna.size_flags_stretch_ratio = 1.0
	var rotulo: Label = _rotulo(titulo, 18)
	rotulo.modulate.a = 0.6
	coluna.add_child(rotulo)
	return coluna


func _lista_rolavel(pai: Control) -> VBoxContainer:
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.scroll_deadzone = 12
	pai.add_child(rolagem)
	var lista: VBoxContainer = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override(&"separation", 6)
	rolagem.add_child(lista)
	return lista


func _linha(texto: String, marcada: bool, acao: Callable) -> Button:
	var botao: Button = _botao(texto, acao)
	botao.alignment = HORIZONTAL_ALIGNMENT_LEFT
	botao.clip_text = true
	botao.add_theme_font_size_override(&"font_size", 20)
	# Deixa o arrasto do dedo chegar à lista, para rolar sem apertar.
	botao.mouse_filter = Control.MOUSE_FILTER_PASS
	if marcada:
		botao.add_theme_stylebox_override(&"normal", botao.get_theme_stylebox(&"pressed", &"Button"))
	return botao
