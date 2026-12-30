class_name PainelOpcoes
extends PanelContainer
## Tela de opções. As linhas são criadas a partir das listas abaixo.

signal voltar

const BARRAS: Array[StringName] = [
	&"volume", &"sensibilidade_toque", &"sensibilidade_mouse", &"sensibilidade_controle"]
const CHAVES: Array[StringName] = [
	&"inverter_vertical", &"vibracao", &"balanco_camera", &"correr_ao_empurrar", &"mostrar_fps"]
const LIMITES_FPS: Array[int] = [30, 60, 0]

var _barras: Dictionary[StringName, HSlider] = {}
var _chaves: Dictionary[StringName, CheckButton] = {}
var _fps: OptionButton

@onready var _linhas: VBoxContainer = %Linhas
@onready var _voltar: Button = %Voltar


func _ready() -> void:
	for opcao: StringName in BARRAS:
		var barra: HSlider = HSlider.new()
		barra.min_value = 0.0 if opcao == &"volume" else 0.2
		barra.max_value = 1.0 if opcao == &"volume" else 3.0
		barra.step = 0.05
		barra.custom_minimum_size = Vector2(300.0, 44.0)
		barra.value_changed.connect(_ao_mudar_barra.bind(opcao))
		_barras[opcao] = barra
		_criar_linha(opcao, barra)
	for opcao: StringName in CHAVES:
		var chave: CheckButton = CheckButton.new()
		chave.custom_minimum_size.y = 44.0
		chave.toggled.connect(_ao_mudar_chave.bind(opcao))
		_chaves[opcao] = chave
		_criar_linha(opcao, chave)
	_fps = OptionButton.new()
	for limite: int in LIMITES_FPS:
		_fps.add_item("OPCAO_SEM_LIMITE" if limite == 0 else str(limite))
	_fps.custom_minimum_size = Vector2(160.0, 44.0)
	_fps.item_selected.connect(_ao_mudar_fps)
	_criar_linha(&"limite_fps", _fps)
	(%RestaurarOpcoes as Button).pressed.connect(_restaurar)
	_voltar.pressed.connect(voltar.emit)


func abrir() -> void:
	_ler_valores()
	_voltar.grab_focus()


func _criar_linha(opcao: StringName, controle: Control) -> void:
	var linha: HBoxContainer = HBoxContainer.new()
	var nome: Label = Label.new()
	nome.text = "OPCAO_" + String(opcao).to_upper()
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(nome)
	linha.add_child(controle)
	_linhas.add_child(linha)


func _ler_valores() -> void:
	for opcao: StringName in _barras:
		_barras[opcao].set_value_no_signal(Configuracoes.obter_float(opcao))
	for opcao: StringName in _chaves:
		_chaves[opcao].set_pressed_no_signal(Configuracoes.obter_bool(opcao))
	_fps.select(maxi(LIMITES_FPS.find(Configuracoes.obter_int(&"limite_fps")), 0))


func _ao_mudar_barra(valor: float, opcao: StringName) -> void:
	Configuracoes.definir(opcao, valor)


func _ao_mudar_chave(ligada: bool, opcao: StringName) -> void:
	Configuracoes.definir(opcao, ligada)


func _ao_mudar_fps(indice: int) -> void:
	Configuracoes.definir(&"limite_fps", LIMITES_FPS[indice])


func _restaurar() -> void:
	Configuracoes.restaurar_padroes()
	_ler_valores()
