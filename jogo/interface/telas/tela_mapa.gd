class_name TelaMapa
extends TelaModal
## Mapa da cidade desenhado a partir da mesma planta que constrói o mundo.

const LADO: float = 560.0
const CORES: Dictionary[String, Color] = {
	"f": Color(0.16, 0.2, 0.13), "k": Color(0.16, 0.2, 0.13), "h": Color(0.36, 0.36, 0.26), "c": Color(0.4, 0.37, 0.33),
	"a": Color(0.36, 0.33, 0.31), "q": Color(0.27, 0.36, 0.22), "m": Color(0.44, 0.41, 0.36), "g": Color(0.44, 0.41, 0.36),
	"p": Color(0.34, 0.39, 0.46), "o": Color(0.42, 0.36, 0.3), "s": Color(0.45, 0.39, 0.3), "l": Color(0.42, 0.45, 0.42),
}
## Os lugares que aparecem escritos, e para que lado do quarteirão vai o nome.
const ESCRITOS: Dictionary[String, Vector2] = {
	"m": Vector2(1.0, 0.0), "g": Vector2(1.0, 0.0), "p": Vector2(-1.0, 0.0), "o": Vector2(0.0, -1.0),
	"s": Vector2(0.0, -1.0), "l": Vector2(1.0, 0.0), "q": Vector2(0.0, -1.0),
}

var jogador: Jogador
var eventos: EventosCidade
## Quarteirões por onde o jogador já passou.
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
	_folha.custom_minimum_size = Vector2(LADO, LADO)
	_folha.clip_contents = true
	_folha.draw.connect(_desenhar)
	linha.add_child(_folha)
	var coluna: VBoxContainer = _coluna(&"MAPA_TITULO")
	coluna.custom_minimum_size.x = 250.0
	linha.add_child(coluna)
	_texto = _rotulo("", 20)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(_texto)
	coluna.add_child(_botao(&"MENU_FECHAR", fechar))


func mostrar() -> void:
	var clima: ClimaCidade = get_tree().get_first_node_in_group(&"clima") as ClimaCidade
	_texto.text = tr(&"MAPA_LEGENDA") % [tr(PlantaCidade.nome_do_lugar(jogador.global_position)), TempoJogo.dia(),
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
	return Vector2(ponto.x + PlantaCidade.MEIO, ponto.z + PlantaCidade.MEIO) * LADO / (PlantaCidade.MEIO * 2.0)


func _desenhar() -> void:
	var q: float = LADO / PlantaCidade.QUANTOS
	var fonte: Font = get_theme_default_font()
	var rua: float = PlantaCidade.MEIA_RUA * LADO / (PlantaCidade.MEIO * 2.0)
	for z: int in PlantaCidade.QUANTOS:
		for x: int in PlantaCidade.QUANTOS:
			var casa: Vector2i = Vector2i(x, z)
			var letra: String = PlantaCidade.zona(casa)
			var claro: float = 1.0 if vistos.has(casa) else 0.78
			var area: Rect2 = Rect2(x * q, z * q, q, q)
			_folha.draw_rect(area, CORES[letra] * Color(claro, claro, claro))
			var lados: Array[bool] = PlantaCidade.ruas_de(casa)
			var asfalto: Color = Color(0.12, 0.12, 0.12)
			if lados[0]:
				_folha.draw_rect(Rect2(area.position, Vector2(q, rua)), asfalto)
			if lados[1]:
				_folha.draw_rect(Rect2(area.position + Vector2(0.0, q - rua), Vector2(q, rua)), asfalto)
			if lados[2]:
				_folha.draw_rect(Rect2(area.position, Vector2(rua, q)), asfalto)
			if lados[3]:
				_folha.draw_rect(Rect2(area.position + Vector2(q - rua, 0.0), Vector2(rua, q)), asfalto)
			for predio: Array in PlantaCidade.montar(casa).predios:
				var medida: Vector2 = BlocoCidade.dados_de(predio[0]).medida
				var chao: Rect2 = PlantaCidade.no_mundo(Rect2(-medida * 0.5, medida), predio[1])
				var fator: float = q / PlantaCidade.LADO
				_folha.draw_rect(Rect2(area.position + chao.position * fator, chao.size * fator), Color(0.62, 0.55, 0.47) * Color(claro, claro, claro))
	for letra: String in ESCRITOS:
		for casa: Vector2i in PlantaCidade.procurar(letra):
			var nome: String = tr(PlantaCidade.NOMES[letra])
			var largo: float = fonte.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var lado: Vector2 = ESCRITOS[letra]
			var onde: Vector2 = (Vector2(casa) + Vector2(0.5, 0.5)) * q + Vector2(-largo * 0.5, 4.0)
			onde += lado * Vector2(largo * 0.5 + q * 0.5 + 5.0, q * 0.5 + 9.0)
			_folha.draw_rect(Rect2(onde + Vector2(-3.0, -11.0), Vector2(largo + 6.0, 15.0)), Color(0.05, 0.05, 0.05, 0.75))
			_folha.draw_string(fonte, onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.9, 0.78))
	if eventos != null:
		for lugar: Vector3 in eventos.marcas:
			_folha.draw_circle(_no_papel(lugar), 6.0, Color(0.9, 0.42, 0.16))
			_folha.draw_string(fonte, _no_papel(lugar) + Vector2(9.0, 5.0), tr(eventos.marcas[lugar]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.7, 0.45))
	# O jogador: uma seta para onde ele olha.
	var eu: Vector2 = _no_papel(jogador.global_position)
	var frente: Vector2 = Vector2.UP.rotated(-jogador.camera.guinada)
	var asa: Vector2 = frente.orthogonal()
	_folha.draw_colored_polygon([eu + frente * 11.0, eu - frente * 7.0 + asa * 7.0, eu - frente * 3.0, eu - frente * 7.0 - asa * 7.0], Color(1.0, 0.95, 0.75))
