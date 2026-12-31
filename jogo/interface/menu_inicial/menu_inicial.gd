class_name MenuInicial
extends Control
## Primeira tela do jogo: continuar, novo jogo, partidas salvas, opções e créditos.

const CIDADE: String = "res://mundo/cidade/cidade.tscn"
const FUNDO: Texture2D = preload("res://interface/menu_inicial/fundo.jpg")
const OPCOES: PackedScene = preload("res://interface/menu_pausa/painel_opcoes.tscn")
const VENTO: AudioStream = preload("res://sons/vento.wav")
const LARGO: float = 330.0
const CLARO: Color = Color(0.92, 0.92, 0.88)
const APAGADO: Color = Color(0.92, 0.92, 0.88, 0.62)

enum Tela { INICIO, DIFICULDADE, ESCOLHER_VAGA, PARTIDAS, OPCOES, CREDITOS, CARREGANDO }

var tela: Tela = Tela.INICIO

var _dificuldade: DadosDificuldade
var _lado: VBoxContainer
var _centro: CenterContainer
var _opcoes: PainelOpcoes


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Solta o ponteiro do mouse, que na partida fica preso.
	Entrada.em_cena = true
	Entrada.atualizar_mouse()
	_criar_fundo()
	var margem: MargemSegura = MargemSegura.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margem)
	_lado = VBoxContainer.new()
	_lado.alignment = BoxContainer.ALIGNMENT_CENTER
	_lado.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_lado.add_theme_constant_override(&"separation", 10)
	var recuo: MarginContainer = MarginContainer.new()
	recuo.add_theme_constant_override(&"margin_left", 64)
	recuo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margem.add_child(recuo)
	recuo.add_child(_lado)
	_centro = CenterContainer.new()
	_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margem.add_child(_centro)
	_opcoes = OPCOES.instantiate()
	_opcoes.voltar.connect(func() -> void:
		Configuracoes.salvar()
		mostrar(Tela.INICIO))
	_centro.add_child(_opcoes)
	var vento: AudioStreamPlayer = AudioStreamPlayer.new()
	vento.stream = VENTO
	vento.volume_db = -14.0
	vento.autoplay = true
	add_child(vento)
	mostrar(Tela.INICIO)


func _exit_tree() -> void:
	Entrada.em_cena = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_recuar()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"ui_cancel"):
		_recuar()


func _recuar() -> void:
	if tela == Tela.OPCOES:
		Configuracoes.salvar()
	if tela not in [Tela.INICIO, Tela.CARREGANDO]:
		mostrar(Tela.INICIO)


func mostrar(nova: Tela) -> void:
	tela = nova
	for antigo: Node in _lado.get_children():
		_lado.remove_child(antigo)
		antigo.queue_free()
	for antigo: Node in _centro.get_children():
		if antigo != _opcoes:
			_centro.remove_child(antigo)
			antigo.queue_free()
	_opcoes.visible = tela == Tela.OPCOES
	_centro.visible = tela not in [Tela.INICIO, Tela.CARREGANDO]
	match tela:
		Tela.INICIO:
			_montar_inicio()
		Tela.DIFICULDADE:
			_montar_dificuldades()
		Tela.ESCOLHER_VAGA:
			_montar_vagas(&"MENU_ESCOLHA_VAGA", false)
		Tela.PARTIDAS:
			_montar_vagas(&"MENU_PARTIDAS", true)
		Tela.OPCOES:
			_opcoes.abrir()
		Tela.CREDITOS:
			_montar_creditos()
		Tela.CARREGANDO:
			_por_titulo()
			_rotulo(_lado, &"MENU_CARREGANDO", 24, CLARO)


# --- Telas -------------------------------------------------------------------

func _montar_inicio() -> void:
	_por_titulo()
	var recente: int = Partida.mais_recente()
	if recente >= 0:
		var continuar: Button = _botao(_lado, &"MENU_CONTINUAR", jogar.bind(recente))
		var como: Dictionary = Partida.resumo(recente)
		_rotulo(_lado, tr(&"MENU_CONTINUAR_DE") % [tr(como["lugar"] as String), tr((como["dificuldade"] as DadosDificuldade).nome()), _dia(como)], 16, APAGADO)
		_focar.call_deferred(continuar)
	var novo: Button = _botao(_lado, &"MENU_NOVO", mostrar.bind(Tela.DIFICULDADE))
	if recente >= 0:
		_botao(_lado, &"MENU_CARREGAR", mostrar.bind(Tela.PARTIDAS))
	else:
		_focar.call_deferred(novo)
	_botao(_lado, &"MENU_OPCOES", mostrar.bind(Tela.OPCOES))
	_botao(_lado, &"MENU_CREDITOS", mostrar.bind(Tela.CREDITOS))
	# No navegador quem fecha o jogo é a aba.
	if not OS.has_feature("web"):
		_botao(_lado, &"MENU_SAIR", func() -> void: get_tree().quit())


func _montar_dificuldades() -> void:
	var lista: VBoxContainer = _painel(&"MENU_ESCOLHA_DIFICULDADE")
	for opcao: DadosDificuldade in Partida.DIFICULDADES:
		var linha: HBoxContainer = HBoxContainer.new()
		linha.add_theme_constant_override(&"separation", 18)
		var botao: Button = _botao(linha, opcao.nome(), _escolher.bind(opcao))
		botao.custom_minimum_size.x = 230.0
		var texto: Label = _rotulo(linha, opcao.descricao(), 18, CLARO)
		texto.custom_minimum_size.x = 520.0
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lista.add_child(linha)
		if opcao.id == &"normal":
			_focar.call_deferred(botao)
	_botao(lista, &"MENU_VOLTAR", mostrar.bind(Tela.INICIO))


## As três vagas, para jogar ou apagar; ou, com todas cheias, para escolher qual dá lugar à partida nova.
func _montar_vagas(titulo: StringName, para_jogar: bool) -> void:
	var lista: VBoxContainer = _painel(titulo)
	for qual: int in Partida.VAGAS:
		var como: Dictionary = Partida.resumo(qual)
		var linha: HBoxContainer = HBoxContainer.new()
		linha.add_theme_constant_override(&"separation", 14)
		lista.add_child(linha)
		var textos: VBoxContainer = VBoxContainer.new()
		textos.custom_minimum_size.x = 470.0
		linha.add_child(textos)
		if como.is_empty():
			_rotulo(textos, tr(&"MENU_VAGA") % (qual + 1), 20, CLARO)
			_rotulo(textos, &"MENU_VAGA_LIVRE", 16, APAGADO)
			linha.custom_minimum_size.y = 56.0
			continue
		_rotulo(textos, "%s · %s" % [tr(&"MENU_VAGA") % (qual + 1), tr(como["lugar"] as String)], 20, CLARO)
		var minutos: int = int(como["minutos"] as float)
		var jogado: int = int(como["jogado"] as float / 60.0)
		_rotulo(textos, tr(&"MENU_VAGA_RESUMO") % [tr((como["dificuldade"] as DadosDificuldade).nome()), _dia(como),
			minutos / 60 % 24, minutos % 60, jogado / 60, jogado % 60], 16, APAGADO)
		if para_jogar:
			_botao(linha, &"MENU_JOGAR", jogar.bind(qual)).custom_minimum_size.x = 130.0
		var apagar: Button = _botao(linha, &"MENU_APAGAR", Callable())
		apagar.custom_minimum_size.x = 190.0
		apagar.pressed.connect(_apagar.bind(apagar, qual, para_jogar))
	_botao(lista, &"MENU_VOLTAR", mostrar.bind(Tela.INICIO))


## Só no segundo toque.
func _apagar(botao: Button, qual: int, para_jogar: bool) -> void:
	if botao.text != &"MENU_APAGAR_CERTEZA":
		botao.text = &"MENU_APAGAR_CERTEZA"
		return
	Partida.apagar_vaga(qual)
	if para_jogar:
		mostrar(Tela.PARTIDAS if Partida.mais_recente() >= 0 else Tela.INICIO)
	else:
		comecar(qual)


func _montar_creditos() -> void:
	var lista: VBoxContainer = _painel(&"MENU_CREDITOS")
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(860.0, 440.0)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lista.add_child(rolagem)
	var texto: Label = _rotulo(rolagem, tr(&"CREDITOS_TEXTO") + "\n\n\nGODOT ENGINE\n\n" + Engine.get_license_text(), 17, CLARO)
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_focar.call_deferred(_botao(lista, &"MENU_VOLTAR", mostrar.bind(Tela.INICIO)))


# --- Jogar -------------------------------------------------------------------

func jogar(qual: int) -> void:
	Partida.abrir_vaga(qual)
	_entrar()


func _escolher(opcao: DadosDificuldade) -> void:
	_dificuldade = opcao
	var livre: int = Partida.vaga_livre()
	if livre < 0:
		mostrar(Tela.ESCOLHER_VAGA)
	else:
		comecar(livre)


func comecar(qual: int) -> void:
	Partida.abrir_vaga(qual)
	Partida.nova(_dificuldade)
	_entrar()


## Montar o mundo leva alguns segundos: antes, mostra que está carregando.
func _entrar() -> void:
	mostrar(Tela.CARREGANDO)
	for quadro: int in 3:
		await get_tree().process_frame
	get_tree().change_scene_to_file(CIDADE)


## O botão pode ter saído da tela até aqui.
func _focar(botao: Button) -> void:
	if is_instance_valid(botao) and botao.is_inside_tree():
		botao.grab_focus()


# --- Peças -------------------------------------------------------------------

func _criar_fundo() -> void:
	var foto: TextureRect = TextureRect.new()
	foto.texture = FUNDO
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(foto)
	# Escurece o lado dos botões.
	var sombra: TextureRect = TextureRect.new()
	var passagem: GradientTexture2D = GradientTexture2D.new()
	passagem.gradient = Gradient.new()
	passagem.gradient.colors = PackedColorArray([Color(0.02, 0.025, 0.03, 0.9), Color(0.02, 0.025, 0.03, 0.0)])
	passagem.width = 128
	passagem.height = 4
	sombra.texture = passagem
	sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sombra.anchor_right = 0.7
	add_child(sombra)


func _por_titulo() -> void:
	_rotulo(_lado, &"MENU_TITULO", 50, CLARO)
	_rotulo(_lado, &"MENU_SUBTITULO", 20, APAGADO)
	var vao: Control = Control.new()
	vao.custom_minimum_size.y = 18.0
	_lado.add_child(vao)


func _painel(titulo: StringName) -> VBoxContainer:
	var painel: PanelContainer = PanelContainer.new()
	_centro.add_child(painel)
	var lista: VBoxContainer = VBoxContainer.new()
	lista.add_theme_constant_override(&"separation", 14)
	painel.add_child(lista)
	_rotulo(lista, titulo, 26, CLARO).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lista


func _rotulo(pai: Control, texto: String, tamanho: int, cor: Color) -> Label:
	var rotulo: Label = Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override(&"font_size", tamanho)
	rotulo.modulate = cor
	pai.add_child(rotulo)
	return rotulo


func _botao(pai: Control, texto: StringName, acao: Callable) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(LARGO, 56.0)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if pai == _lado else Control.SIZE_FILL
	if acao.is_valid():
		botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


## O primeiro dia é o 1.
func _dia(como: Dictionary) -> int:
	return int(como["minutos"] as float / Abrigo.DIA) + 1
