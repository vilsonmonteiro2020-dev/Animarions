class_name TelaLigacao
extends TelaModal
## Ligação direta: um jogo da memória com sinais inventados nas pontas dos fios. O tempo não para, e cada erro
## solta faísca e faz barulho.

const PARES: int = 4
const ERRO: float = 11.0
## Cada sinal é um traço, em pontos de 0 a 1.
const SINAIS: Array[Array] = [
	[Vector2(0.2, 0.8), Vector2(0.5, 0.2), Vector2(0.8, 0.8), Vector2(0.35, 0.55), Vector2(0.65, 0.55)],
	[Vector2(0.2, 0.3), Vector2(0.8, 0.3), Vector2(0.2, 0.7), Vector2(0.8, 0.7)],
	[Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(0.2, 0.5), Vector2(0.8, 0.5), Vector2(0.5, 0.15)],
	[Vector2(0.25, 0.2), Vector2(0.25, 0.8), Vector2(0.75, 0.5), Vector2(0.75, 0.2), Vector2(0.5, 0.2)],
	[Vector2(0.2, 0.5), Vector2(0.4, 0.2), Vector2(0.6, 0.8), Vector2(0.8, 0.5)],
	[Vector2(0.3, 0.2), Vector2(0.7, 0.2), Vector2(0.7, 0.6), Vector2(0.3, 0.6), Vector2(0.3, 0.85), Vector2(0.75, 0.85)],
]
const FIOS: Array[Color] = [Color(0.86, 0.26, 0.2), Color(0.95, 0.78, 0.25), Color(0.32, 0.62, 0.9), Color(0.4, 0.76, 0.4)]

var jogador: Jogador
## Qual sinal está em cada ponta.
var cartas: Array[int] = []
var feitas: Array[bool] = []

var _veiculo: VeiculoVivo
var _botoes: Array[Button] = []
var _viradas: Array[int] = []
var _espera: float = 0.0


func _ready() -> void:
	super()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var tudo: VBoxContainer = VBoxContainer.new()
	tudo.add_theme_constant_override(&"separation", 12)
	_painel.add_child(tudo)
	tudo.add_child(_rotulo(&"LIGACAO_TITULO", 26))
	var dica: Label = _rotulo(&"LIGACAO_DICA", 18)
	dica.modulate.a = 0.7
	tudo.add_child(dica)
	var grade: GridContainer = GridContainer.new()
	grade.columns = PARES
	grade.add_theme_constant_override(&"h_separation", 14)
	grade.add_theme_constant_override(&"v_separation", 14)
	grade.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tudo.add_child(grade)
	for qual: int in PARES * 2:
		var botao: Button = Button.new()
		botao.custom_minimum_size = Vector2(112.0, 112.0)
		botao.pressed.connect(virar.bind(qual))
		botao.draw.connect(_desenhar.bind(qual))
		_botoes.append(botao)
		grade.add_child(botao)
	tudo.add_child(_botao(&"MENU_FECHAR", fechar))


func mostrar(veiculo: VeiculoVivo) -> void:
	_veiculo = veiculo
	_viradas.clear()
	_espera = 0.0
	cartas.clear()
	feitas.clear()
	var quais: Array = range(SINAIS.size())
	quais.shuffle()
	for par: int in PARES:
		cartas.append_array([quais[par] as int, quais[par] as int])
		feitas.append_array([false, false])
	cartas.shuffle()
	abrir()
	_botoes[0].grab_focus()
	_redesenhar()


## Quem está debaixo do volante não para o mundo.
func abrir() -> void:
	visible = true
	Entrada.soltar_tudo()
	Entrada.em_cena = true
	Entrada.atualizar_mouse()


func fechar() -> void:
	if visible:
		Entrada.em_cena = false
	super()


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	if jogador.dirigindo != _veiculo or jogador.bloqueado:
		fechar()
		return
	if _espera > 0.0:
		_espera -= delta
		if _espera <= 0.0:
			_viradas.clear()
			_redesenhar()


func virar(qual: int) -> void:
	if _espera > 0.0 or feitas[qual] or _viradas.has(qual):
		return
	_viradas.append(qual)
	Sons.tocar(&"destranca", -18.0)
	if _viradas.size() == 2:
		if cartas[_viradas[0]] == cartas[_viradas[1]]:
			for certa: int in _viradas:
				feitas[certa] = true
			_viradas.clear()
		else:
			_espera = 0.75
			Sons.tocar(&"impacto", -12.0)
			Barulho.fazer(_veiculo.global_position, ERRO, jogador)
			Entrada.vibrar(60, 0.5)
	_redesenhar()
	if not feitas.has(false):
		_veiculo.estado.ligacao_direta = true
		fechar()
		_veiculo.alternar_motor()


func _redesenhar() -> void:
	for botao: Button in _botoes:
		botao.queue_redraw()


func _desenhar(qual: int) -> void:
	var botao: Button = _botoes[qual]
	var lado: Vector2 = botao.size
	if qual >= cartas.size():
		return
	var aberta: bool = feitas[qual] or _viradas.has(qual)
	var fio: Color = FIOS[qual % FIOS.size()]
	botao.draw_line(Vector2(lado.x * 0.5, 0.0), Vector2(lado.x * 0.5, 14.0), fio, 7.0, true)
	if not aberta:
		botao.draw_circle(lado * 0.5, 9.0, Color(fio, 0.75), true, -1.0, true)
		return
	var traco: PackedVector2Array = []
	for ponto: Vector2 in SINAIS[cartas[qual]]:
		traco.append(ponto * (lado - Vector2(44.0, 44.0)) + Vector2(22.0, 24.0))
	botao.draw_polyline(traco, Color(0.6, 0.95, 0.55) if feitas[qual] else Color.WHITE, 5.0, true)
