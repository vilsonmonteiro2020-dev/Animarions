class_name TelaMapa
extends TelaModal
## Mapa de Manhattan, desenhado dos mesmos dados que constroem o mundo.

const FOLHA: Texture2D = preload("res://interface/icones/manhattan.png")
const TAMANHO: Vector2 = Vector2(760.0, 608.0)
## Cor dos nomes.
const MARCA: Color = Color(0.95, 0.9, 0.78)

var jogador: Jogador
var eventos: EventosCidade
## Quadras por onde o jogador já passou.
var vistos: Dictionary[Vector2i, bool] = {}

var _abriu: int = 0
var _folha: Control
var _texto: Label


func _ready() -> void:
	super()
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 22)
	_painel.add_child(linha)
	_folha = Control.new()
	_folha.custom_minimum_size = TAMANHO
	_folha.clip_contents = true
	_folha.draw.connect(_desenhar)
	linha.add_child(_folha)
	var coluna: VBoxContainer = _coluna(&"MAPA_TITULO")
	coluna.custom_minimum_size.x = 230.0
	linha.add_child(coluna)
	_texto = _rotulo("", 19)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(_texto)
	# A licença dos dados pede o crédito à vista.
	var credito: Label = _rotulo(&"MAPA_CREDITO", 11)
	credito.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(credito)
	coluna.add_child(_botao(&"MENU_FECHAR", fechar))


func mostrar() -> void:
	var clima: ClimaCidade = get_tree().get_first_node_in_group(&"clima") as ClimaCidade
	var aqui: Vector3 = jogador.global_position
	var esquina: PackedStringArray = PlantaCidade.endereco(aqui)
	_texto.text = tr(&"MAPA_LEGENDA") % [tr(PlantaCidade.nome_do_lugar(aqui)), esquina[0], esquina[1], TempoJogo.dia(),
		TempoJogo.hora_texto(), tr(clima.tempo.nome) if clima != null else ""]
	_folha.queue_redraw()
	_abriu = Engine.get_process_frames()
	abrir()


func _process(delta: float) -> void:
	super(delta)
	# No quadro em que abre, a ação "mapa" ainda está apertada.
	if visible and Input.is_action_just_pressed(&"mapa") and Engine.get_process_frames() > _abriu + 1:
		fechar()


func _no_papel(ponto: Vector3) -> Vector2:
	return (Vector2(ponto.x, ponto.z) - PlantaCidade.AREA.position) / PlantaCidade.AREA.size * TAMANHO


func _desenhar() -> void:
	var fonte: Font = get_theme_default_font()
	_folha.draw_texture_rect(FOLHA, Rect2(Vector2.ZERO, TAMANHO), false)
	# O que ainda não se visitou fica mais escuro.
	var q: Vector2 = TAMANHO / Vector2(PlantaCidade.COLUNAS, PlantaCidade.LINHAS)
	for casa: Vector2i in PlantaCidade.casas():
		if not vistos.has(casa):
			_folha.draw_rect(Rect2(Vector2(casa) * q, q), Color(0.0, 0.0, 0.0, 0.26))
	for lugar: Array in PlantaCidade.dados().lugares:
		_marcar(_no_papel(Vector3(lugar[1], 0.0, lugar[2])), tr(PlantaCidade.NOMES[lugar[0]]), Color(0.86, 0.72, 0.4), fonte)
	if eventos != null:
		for lugar: Vector3 in eventos.marcas:
			_marcar(_no_papel(lugar), tr(eventos.marcas[lugar]), Color(0.95, 0.45, 0.18), fonte)
	# O jogador: uma seta para onde ele olha.
	var eu: Vector2 = _no_papel(jogador.global_position)
	var frente: Vector2 = Vector2.UP.rotated(-jogador.camera.guinada)
	var asa: Vector2 = frente.orthogonal()
	_folha.draw_colored_polygon([eu + frente * 11.0, eu - frente * 7.0 + asa * 7.0, eu - frente * 3.0, eu - frente * 7.0 - asa * 7.0], Color(1.0, 0.95, 0.75))


func _marcar(onde: Vector2, nome: String, cor: Color, fonte: Font) -> void:
	_folha.draw_circle(onde, 4.5, Color(0.05, 0.05, 0.05))
	_folha.draw_circle(onde, 3.2, cor)
	var largo: float = fonte.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var letra: Vector2 = onde + Vector2(8.0, 4.0)
	if letra.x + largo > TAMANHO.x - 6.0:
		letra.x = onde.x - largo - 8.0
	_folha.draw_rect(Rect2(letra + Vector2(-3.0, -11.0), Vector2(largo + 6.0, 15.0)), Color(0.05, 0.05, 0.05, 0.75))
	_folha.draw_string(fonte, letra, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MARCA)
