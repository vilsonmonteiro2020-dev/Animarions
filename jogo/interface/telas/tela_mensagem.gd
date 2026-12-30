class_name TelaMensagem
extends TelaModal
## Título, texto e botões. Usada na morte e no fim da fase.

var _titulo: Label
var _texto: Label
var _botoes: HBoxContainer


func _ready() -> void:
	super()
	var lista: VBoxContainer = VBoxContainer.new()
	lista.custom_minimum_size = Vector2(620.0, 0.0)
	lista.add_theme_constant_override(&"separation", 20)
	_painel.add_child(lista)
	_titulo = _rotulo("", 34)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto = _rotulo("", 22)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_botoes = HBoxContainer.new()
	_botoes.add_theme_constant_override(&"separation", 12)
	for controle: Control in [_titulo, _texto, _botoes]:
		lista.add_child(controle)


## Cada botão é um par: chave do texto e o que fazer.
func mostrar(titulo: StringName, texto: StringName, botoes: Dictionary[StringName, Callable]) -> void:
	_titulo.text = titulo
	_texto.text = texto
	for antigo: Node in _botoes.get_children():
		_botoes.remove_child(antigo)
		antigo.queue_free()
	for chave: StringName in botoes:
		_botoes.add_child(_botao(chave, botoes[chave]))
	abrir()
	(_botoes.get_child(0) as Button).grab_focus()
