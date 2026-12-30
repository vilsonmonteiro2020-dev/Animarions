class_name TelaDocumento
extends TelaModal
## Mostra bilhetes e prontuários. Gravações aparecem aos poucos, com chiado de fita.

const LETRAS_POR_SEGUNDO: float = 26.0
const TIPOS: Dictionary[DadosDocumento.Tipo, StringName] = {
	DadosDocumento.Tipo.BILHETE: &"TIPO_BILHETE",
	DadosDocumento.Tipo.PRONTUARIO: &"TIPO_PRONTUARIO",
	DadosDocumento.Tipo.GRAVACAO: &"TIPO_GRAVACAO",
}

var _tipo: Label
var _titulo: Label
var _texto: Label
var _rolagem: ScrollContainer
var _fechar: Button
var _fita: AudioStreamPlayer
var _tocando: bool = false
var _letras: float = 0.0


func _ready() -> void:
	super()
	var lista: VBoxContainer = VBoxContainer.new()
	lista.custom_minimum_size = Vector2(720.0, 0.0)
	_painel.add_child(lista)
	_tipo = _rotulo("", 16)
	_tipo.modulate = Color(1.0, 1.0, 1.0, 0.6)
	_titulo = _rotulo("", 28)
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rolagem = ScrollContainer.new()
	_rolagem.custom_minimum_size = Vector2(0.0, 380.0)
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_texto = _rotulo("", 22)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rolagem.add_child(_texto)
	_fechar = _botao(&"MENU_FECHAR", fechar)
	for controle: Control in [_tipo, _titulo, _rolagem, _fechar]:
		lista.add_child(controle)
	_fita = AudioStreamPlayer.new()
	_fita.bus = &"Interface"
	add_child(_fita)


func mostrar(documento: DadosDocumento) -> void:
	_tipo.text = TIPOS[documento.tipo]
	_titulo.text = documento.titulo()
	_texto.text = documento.texto()
	_rolagem.scroll_vertical = 0
	_tocando = documento.tipo == DadosDocumento.Tipo.GRAVACAO
	_letras = 0.0
	_texto.visible_characters = 0 if _tocando else -1
	if _tocando:
		_fita.stream = Sons.obter(&"fita")
		_fita.play()
	else:
		Sons.tocar(&"papel")
	abrir()
	_fechar.grab_focus()


func fechar() -> void:
	_fita.stop()
	_tocando = false
	super()


func _process(delta: float) -> void:
	super(delta)
	if not _tocando:
		return
	_letras += delta * LETRAS_POR_SEGUNDO
	_texto.visible_characters = int(_letras)
	if _texto.visible_ratio >= 1.0:
		_tocando = false
		_fita.stop()
