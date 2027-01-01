class_name MenuPausa
extends Control
## Pausa, opções e editor de botões. Funciona por toque, mouse, teclado e controle.

## Abriu o menu: boa hora de salvar.
signal pausou
signal medir

const INICIO: String = "res://interface/menu_inicial/menu_inicial.tscn"
const CIDADE: String = "res://mundo/cidade/cidade.tscn"
const FLORESTA: String = "res://mundo/floresta/floresta.tscn"

enum Tela { FECHADO, PAUSA, OPCOES, EDITOR }

var controles: ControlesToque
var jogador: Jogador

var _tela: Tela = Tela.FECHADO
var _simulava_toque: bool = false
## Quem sabe salvar a partida. Devolve a chave do texto que conta como foi. Sem isto, o botão some.
var ao_salvar: Callable = Callable()

@onready var _fundo: ColorRect = $Fundo
@onready var _pausa: Control = $Margem/Area/Pausa
@onready var _opcoes: PainelOpcoes = $Margem/Area/Opcoes
@onready var _editor: Control = $Margem/Area/Editor
@onready var _testes: VBoxContainer = %Testes
@onready var _continuar: Button = %Continuar
@onready var _tamanho: HSlider = %Tamanho
@onready var _opacidade: HSlider = %Opacidade
@onready var _selecao: Label = %Selecao


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_continuar.pressed.connect(_abrir.bind(Tela.FECHADO))
	(%BotaoOpcoes as Button).pressed.connect(_abrir.bind(Tela.OPCOES))
	(%EditarBotoes as Button).pressed.connect(_abrir.bind(Tela.EDITOR))
	(%Salvar as Button).pressed.connect(_salvar)
	(%Inicio as Button).pressed.connect(ir_ao_inicio)
	_criar_viagens()
	(%Sair as Button).pressed.connect(_sair)
	# No navegador quem fecha o jogo é a aba.
	(%Sair as Button).visible = not OS.has_feature("web")
	(%RestaurarBotoes as Button).pressed.connect(_restaurar_botoes)
	(%ConcluirBotoes as Button).pressed.connect(_abrir.bind(Tela.PAUSA))
	_opcoes.voltar.connect(_abrir.bind(Tela.PAUSA))
	_opcoes.medir.connect(func() -> void:
		_abrir(Tela.FECHADO)
		medir.emit())
	_tamanho.min_value = ControlesToque.ESCALA_MINIMA
	_tamanho.max_value = ControlesToque.ESCALA_MAXIMA
	_tamanho.value_changed.connect(_ao_mudar_tamanho)
	_opacidade.value_changed.connect(_ao_mudar_opacidade)
	_mostrar_tela()


func iniciar(controles_toque: ControlesToque, novo_jogador: Jogador) -> void:
	controles = controles_toque
	jogador = novo_jogador
	_criar_testes()
	controles.botao_selecionado.connect(_ao_selecionar_botao)


func _notification(what: int) -> void:
	# Botão "voltar" do Android e saída do aplicativo.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_recuar()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _tela == Tela.FECHADO and is_node_ready():
		_abrir(Tela.PAUSA)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"pausar"):
		_recuar()
	elif _tela != Tela.FECHADO and Input.is_action_just_pressed(&"ui_cancel"):
		_recuar()


func tela_atual() -> Tela:
	return _tela


func _recuar() -> void:
	# Outra tela está aberta, ou acabou de fechar com este mesmo aperto.
	if _tela == Tela.FECHADO and (get_tree().paused
			or TelaModal.quadro_fechamento == Engine.get_process_frames()):
		return
	match _tela:
		Tela.FECHADO, Tela.OPCOES, Tela.EDITOR:
			_abrir(Tela.PAUSA)
		Tela.PAUSA:
			_abrir(Tela.FECHADO)


func _abrir(nova: Tela) -> void:
	if nova == _tela:
		return
	if _tela == Tela.OPCOES or _tela == Tela.EDITOR:
		Configuracoes.salvar()
	if _tela == Tela.EDITOR:
		controles.editando = false
		Input.emulate_touch_from_mouse = _simulava_toque
	_tela = nova
	(%Salvar as Button).text = &"MENU_SALVAR"
	(%Salvar as Button).visible = ao_salvar.is_valid()
	Entrada.soltar_tudo()
	get_tree().paused = nova != Tela.FECHADO
	if nova == Tela.EDITOR:
		# Permite arrastar os botões com o mouse no computador.
		_simulava_toque = Input.emulate_touch_from_mouse
		Input.emulate_touch_from_mouse = true
		controles.editando = true
		_opacidade.set_value_no_signal(Configuracoes.obter_float(&"opacidade_botoes"))
	_mostrar_tela()
	Entrada.atualizar_mouse()
	if nova == Tela.PAUSA:
		pausou.emit()


func _mostrar_tela() -> void:
	visible = _tela != Tela.FECHADO
	_fundo.visible = _tela != Tela.EDITOR
	_pausa.visible = _tela == Tela.PAUSA
	_opcoes.visible = _tela == Tela.OPCOES
	_editor.visible = _tela == Tela.EDITOR
	_testes.visible = _tela == Tela.PAUSA and _testes.get_child_count() > 0
	match _tela:
		Tela.PAUSA:
			_continuar.grab_focus()
		Tela.OPCOES:
			_opcoes.abrir()
		Tela.EDITOR:
			_bloquear_area.call_deferred()


func _bloquear_area() -> void:
	# Espera o painel calcular o próprio tamanho.
	await get_tree().process_frame
	var painel: Control = %PainelEditor
	controles.area_bloqueada = Rect2(
		painel.global_position - controles.global_position, painel.size)


func _ao_selecionar_botao(botao: BotaoToque) -> void:
	_tamanho.editable = botao != null
	if botao == null:
		_selecao.text = &"EDITOR_DICA"
		return
	_selecao.text = "BOTAO_" + String(botao.dados.id).to_upper()
	_tamanho.set_value_no_signal(controles.escala_de(botao))


func _ao_mudar_tamanho(valor: float) -> void:
	controles.definir_escala_selecionado(valor)


func _ao_mudar_opacidade(valor: float) -> void:
	Configuracoes.definir(&"opacidade_botoes", valor)


func _restaurar_botoes() -> void:
	controles.restaurar_layout()


## Só nas versões de teste: provoca problemas que o hospital ainda não causa.
func _criar_testes() -> void:
	if not OS.is_debug_build():
		return
	var corpo: Sobrevivencia = jogador.sobrevivencia
	var acoes: Dictionary[StringName, Callable] = {
		&"TESTE_SANGRAR": corpo.sangrar,
		&"TESTE_FRATURA": corpo.fraturar,
		&"TESTE_MORDIDA": corpo.levar_mordida,
		&"TESTE_SEIS_HORAS": func() -> void:
			TempoJogo.avancar(360.0)
			corpo.passar_minutos(360.0),
	}
	var titulo: Label = Label.new()
	titulo.text = &"TESTE_TITULO"
	_testes.add_child(titulo)
	for chave: StringName in acoes:
		var botao: Button = Button.new()
		botao.text = chave
		botao.custom_minimum_size.y = 48.0
		botao.pressed.connect(func() -> void:
			_abrir(Tela.FECHADO)
			acoes[chave].call())
		_testes.add_child(botao)


## O próprio botão conta se deu certo.
func _salvar() -> void:
	(%Salvar as Button).text = ao_salvar.call() as StringName


## Sai da partida. Antes, grava onde se parou; morto, não há o que gravar.
func ir_ao_inicio(grava: bool = true) -> void:
	if grava:
		pausou.emit()
	Configuracoes.salvar()
	get_tree().paused = false
	Entrada.em_cena = false
	get_tree().change_scene_to_file(INICIO)


## A cidade é um mundo só. A floresta é um passeio à parte: o jogo salvo da cidade fica esperando.
func _criar_viagens() -> void:
	var na_floresta: bool = owner != null and owner.get_parent() is Floresta
	var botao: Button = %Viajar
	botao.text = &"MENU_VOLTAR_CIDADE" if na_floresta else &"MENU_IR_FLORESTA"
	botao.pressed.connect(viajar.bind(CIDADE if na_floresta else FLORESTA))


func viajar(destino: String) -> void:
	_abrir(Tela.FECHADO)
	get_tree().change_scene_to_file(destino)


func _sair() -> void:
	Configuracoes.salvar()
	get_tree().quit()
