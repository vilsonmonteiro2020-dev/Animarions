class_name TelaMapa
extends TelaModal
## Mapa em tela cheia: vista de satélite, terras em cores e símbolos. Arrasta e aproxima.

const FOLHA: String = "res://interface/icones/vale.jpg"
const SIMBOLO: String = "res://interface/icones/mapa_%s.svg"
## Até quantos pontos de tela vale um metro.
const PERTO: float = 5.0
## A partir daqui os lugares também mostram o nome.
const COM_NOMES: float = 1.25
const PAPEL: Color = Color(0.98, 0.97, 0.93)
const BEIRA: Color = Color(0.05, 0.045, 0.035, 0.9)
const CARRO: Color = Color(1.0, 0.82, 0.22)
const EVENTO: Color = Color(1.0, 0.62, 0.28)
## O símbolo de cada terra, onde ele fica (x e z do mundo) e o aviso de perigo.
const TERRAS: Dictionary[String, Array] = {
	"centro": ["cidade", Vector2(0.0, 40.0), &"MAPA_PERIGO_ALTO"], "base": ["q", Vector2(640.0, -826.0), &"MAPA_PERIGO_ALTO"],
	"serra": ["vila", Vector2(-40.0, -840.0), &"MAPA_PERIGO_MEDIO"], "redes": ["vila", Vector2(740.0, 10.0), &"MAPA_PERIGO_MEDIO"],
	"estacao": ["e", Vector2(-640.0, -190.0), &"MAPA_PERIGO_MEDIO"], "castelo": ["k", Vector2(250.0, -560.0), &"MAPA_PERIGO_MEDIO"],
	"farol": ["f", Vector2(-640.0, 440.0), &"MAPA_PERIGO_BAIXO"], "pinheiral": ["mata", Vector2(-700.0, -1010.0), &"MAPA_PERIGO_BAIXO"],
	"gralhas": ["mata", Vector2(620.0, -1060.0), &"MAPA_PERIGO_MEDIO"], "nevoa": ["mata", Vector2(130.0, -640.0), &"MAPA_PERIGO_MEDIO"],
	"restinga": ["mata", Vector2(-640.0, 230.0), &"MAPA_PERIGO_BAIXO"], "araucaria": ["fazenda", Vector2(-600.0, -640.0), &"MAPA_PERIGO_BAIXO"],
	"sao_jorge": ["fazenda", Vector2(-350.0, -360.0), &"MAPA_PERIGO_BAIXO"], "ventania": ["fazenda", Vector2(430.0, -330.0), &"MAPA_PERIGO_BAIXO"],
	"mirante": ["fazenda", Vector2(-960.0, -380.0), &"MAPA_PERIGO_BAIXO"], "moinho": ["fazenda", Vector2(860.0, -500.0), &"MAPA_PERIGO_BAIXO"],
	"maresia": ["fazenda", Vector2(-900.0, 10.0), &"MAPA_PERIGO_BAIXO"],
}
## Lugares que já têm o nome da terra em volta: de longe, uma marca só.
const REPETIDOS: Array[String] = ["e", "k", "f", "q", "h", "t"]
## Um toque anda no máximo isto (pontos de tela); mais que isso é arrastar.
const TREMIDA: float = 14.0
## Tocar perto assim de um símbolo marca o lugar dele.
const IMA: float = 30.0
const MARCAS: Dictionary[StringName, String] = {&"MAPA_SUPRIMENTOS": "caixa", &"MAPA_TIROS": "tiros", &"MAPA_SOCORRO": "socorro"}
const AMIGO: Color = Color(0.62, 0.9, 0.62)
const PEDIDO: Color = Color(1.0, 0.85, 0.35)

var jogador: Jogador
var eventos: EventosCidade
var frota: Frota
var gps: Gps
var abrigo: Abrigo
var gente: Gente
var missoes: Missoes
## Quadras por onde o jogador já passou.
var vistos: Dictionary[Vector2i, bool] = {}
## Pontos de tela por metro, e o lugar do mundo no meio da tela.
var escala: float = 1.0
var centro: Vector2 = Vector2.ZERO

var _abriu: int = 0
var _folha: Control
var _imagem: Texture2D
var _simbolos: Dictionary[String, Texture2D] = {}
var _titulo: Label
var _texto: Label
var _letra: FontVariation
var _dedos: Dictionary[int, Vector2] = {}
var _apagar: Button
var _dica: Label
## Onde o dedo ou o mouse desceu, e se ainda pode ser um toque.
var _desceu: Vector2 = Vector2.ZERO
var _e_toque: bool = false


func _ready() -> void:
	super()
	_centro.visible = false
	_folha = Control.new()
	_folha.set_anchors_preset(Control.PRESET_FULL_RECT)
	_folha.clip_contents = true
	_folha.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_folha.draw.connect(_desenhar)
	_folha.gui_input.connect(_mexer)
	_folha.resized.connect(func() -> void: ver(centro, escala))
	add_child(_folha)
	move_child(_folha, 1)
	# Letra estreita e grossa, de placa.
	_letra = FontVariation.new()
	_letra.base_font = get_theme_default_font()
	_letra.variation_transform = Transform2D(Vector2(0.80, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	_letra.variation_embolden = 0.75
	var quadro: Control = Control.new()
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margem.add_child(quadro)
	var ficha: VBoxContainer = VBoxContainer.new()
	ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ficha.position = Vector2(26.0, 18.0)
	quadro.add_child(ficha)
	_titulo = _placa(30)
	_texto = _placa(19)
	ficha.add_child(_titulo)
	ficha.add_child(_texto)
	var botoes: VBoxContainer = VBoxContainer.new()
	botoes.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	botoes.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	botoes.offset_right = -22.0
	botoes.offset_top = 18.0
	botoes.add_theme_constant_override(&"separation", 10)
	quadro.add_child(botoes)
	botoes.add_child(_botao(&"MENU_FECHAR", fechar))
	botoes.add_child(_botao(&"+", func() -> void: aproximar(1.5, _folha.size * 0.5)))
	botoes.add_child(_botao(&"–", func() -> void: aproximar(1.0 / 1.5, _folha.size * 0.5)))
	_apagar = _botao(&"MAPA_APAGAR", _tirar_destino)
	botoes.add_child(_apagar)
	botoes.move_child(_apagar, 1)
	_dica = _placa(20)
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dica.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_dica.offset_top = -104.0
	_dica.offset_bottom = -74.0
	quadro.add_child(_dica)
	botoes.add_child(_botao(&"MAPA_ONDE_ESTOU", func() -> void: ver(_plano(jogador.global_position), maxf(escala, 2.0))))


func mostrar() -> void:
	# A imagem é grande: só ocupa memória com o mapa aberto.
	_imagem = load(FOLHA)
	var clima: ClimaCidade = get_tree().get_first_node_in_group(&"clima") as ClimaCidade
	var aqui: Vector3 = jogador.global_position
	var esquina: PackedStringArray = PlantaCidade.endereco(aqui)
	_titulo.text = tr(PlantaCidade.nome_do_lugar(aqui)).to_upper()
	_texto.text = tr(&"MAPA_LEGENDA") % [esquina[0], esquina[1], TempoJogo.dia(), TempoJogo.hora_texto(), tr(clima.tempo.nome) if clima != null else ""]
	_dedos.clear()
	_e_toque = false
	_contar_destino()
	_abriu = Engine.get_process_frames()
	abrir()
	ver(_plano(aqui), 1.6)


func fechar() -> void:
	super()
	_imagem = null
	_folha.queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	# No quadro em que abre, a ação "mapa" ainda está apertada.
	if Input.is_action_just_pressed(&"mapa") and Engine.get_process_frames() > _abriu + 1:
		fechar()
		return
	var anda: Vector2 = Input.get_vector(&"mover_esquerda", &"mover_direita", &"mover_frente", &"mover_tras") \
		+ Input.get_vector(&"olhar_esquerda", &"olhar_direita", &"olhar_cima", &"olhar_baixo")
	if anda != Vector2.ZERO:
		ver(centro + anda * 620.0 * delta / escala, escala)
	# No controle não há ponteiro: vale o meio da tela.
	if Entrada.dispositivo == Entrada.Dispositivo.CONTROLE and Input.is_action_just_pressed(&"interagir"):
		tocar(_folha.size * 0.5)
	# O anel em volta do jogador pulsa.
	_folha.queue_redraw()


## Põe um lugar no meio da tela. O mapa nunca descola das beiradas.
func ver(onde: Vector2, quanto: float) -> void:
	var tela: Vector2 = _folha.size
	if tela.x < 1.0:
		return
	var area: Rect2 = PlantaCidade.AREA
	escala = clampf(quanto, maxf(tela.x / area.size.x, tela.y / area.size.y), PERTO)
	var meio: Vector2 = tela * 0.5 / escala
	centro = onde.clamp(area.position + meio, area.end - meio)
	_folha.queue_redraw()


## Aproxima mantendo parado o lugar que está debaixo do dedo ou do ponteiro.
func aproximar(vezes: float, ponto: Vector2) -> void:
	var fixo: Vector2 = _no_mundo(ponto)
	var antes: float = escala
	ver(centro, escala * vezes)
	ver(fixo - (ponto - _folha.size * 0.5) / escala if escala != antes else centro, escala)


func na_tela(ponto: Vector2) -> Vector2:
	return (ponto - centro) * escala + _folha.size * 0.5


func _no_mundo(ponto: Vector2) -> Vector2:
	return centro + (ponto - _folha.size * 0.5) / escala


static func _plano(ponto: Vector3) -> Vector2:
	return Vector2(ponto.x, ponto.z)


func _mexer(evento: InputEvent) -> void:
	if evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed:
			_dedos[toque.index] = toque.position
			_desceu = toque.position
			_e_toque = _dedos.size() == 1
		else:
			if _e_toque and _dedos.has(toque.index) and toque.position.distance_to(_desceu) < TREMIDA:
				tocar(toque.position)
			_e_toque = false
			_dedos.erase(toque.index)
	elif evento is InputEventScreenDrag:
		var arrasto: InputEventScreenDrag = evento
		_arrastar(arrasto.index, arrasto.position)
	elif evento is InputEventMouse and evento.device != InputEvent.DEVICE_ID_EMULATION and not Entrada.toque_simulado:
		if evento is InputEventMouseButton and (evento as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var clique: InputEventMouseButton = evento
			if clique.pressed:
				_desceu = clique.position
				_e_toque = true
			elif _e_toque and clique.position.distance_to(_desceu) < TREMIDA:
				_e_toque = false
				tocar(clique.position)
		elif evento is InputEventMouseMotion and (evento as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			ver(centro - (evento as InputEventMouseMotion).relative / escala, escala)
		elif evento is InputEventMouseButton and evento.is_pressed():
			var roda: InputEventMouseButton = evento
			if roda.button_index == MOUSE_BUTTON_WHEEL_UP:
				aproximar(1.18, roda.position)
			elif roda.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				aproximar(1.0 / 1.18, roda.position)


## Um dedo arrasta; dois dedos arrastam e aproximam.
func _arrastar(dedo: int, para: Vector2) -> void:
	if not _dedos.has(dedo):
		return
	var de: Vector2 = _dedos[dedo]
	_dedos[dedo] = para
	ver(centro - (para - de) / escala / _dedos.size(), escala)
	for outro: int in _dedos:
		if outro != dedo:
			var antes: float = maxf(de.distance_to(_dedos[outro]), 20.0)
			aproximar(maxf(para.distance_to(_dedos[outro]), 20.0) / antes, (para + _dedos[outro]) * 0.5)
			return


## Tocar marca o destino; tocar no pino apaga.
func tocar(ponto: Vector2) -> void:
	if gps == null:
		return
	if gps.ativo and na_tela(gps.destino).distance_to(ponto + Vector2(0.0, 12.0)) < IMA:
		_tirar_destino()
		return
	gps.marcar(_ima(ponto))
	_contar_destino()


## Um símbolo perto do dedo puxa a marca para o lugar dele.
func _ima(ponto: Vector2) -> Vector2:
	var melhor: Vector2 = _no_mundo(ponto)
	var menor: float = IMA
	var lista: Array[Array] = []
	for lugar: Array in PlantaCidade.dados().lugares:
		lista.append([Vector2(lugar[1] as float, lugar[2] as float), 21.0])
	for terra: String in TERRAS:
		lista.append([TERRAS[terra][1], 24.0])
	if frota != null:
		for id: String in frota.conhecidos:
			lista.append([_plano(frota.lugar_de(id)), 21.0])
	if gente != null:
		for marca: Array in gente_e_pedidos():
			lista.append([marca[0], 21.0])
	for item: Array in lista:
		var onde: Vector2 = na_tela(item[0] as Vector2)
		var longe: float = minf(onde.distance_to(ponto), (onde - Vector2(0.0, item[1] as float)).distance_to(ponto))
		if longe < menor:
			menor = longe
			melhor = item[0]
	return melhor


func _tirar_destino() -> void:
	gps.apagar()
	_contar_destino()


func _contar_destino() -> void:
	_apagar.visible = gps != null and gps.ativo
	_dica.text = tr(&"MAPA_DICA_DESTINO")
	if _apagar.visible:
		_dica.text = tr(&"MAPA_DESTINO") % [tr(PlantaCidade.nome_do_lugar(Vector3(gps.destino.x, 0.0, gps.destino.y))), Gps.em_texto(gps.falta)]


# --- Desenho -----------------------------------------------------------------

func _desenhar() -> void:
	if _imagem == null:
		return
	var area: Rect2 = PlantaCidade.AREA
	_folha.draw_texture_rect(_imagem, Rect2(na_tela(area.position), area.size * escala), false)
	# O que ainda não se visitou fica um pouco mais escuro.
	var q: Vector2 = Vector2.ONE * PlantaCidade.LADO * escala
	for casa: Vector2i in PlantaCidade.casas():
		if not vistos.has(casa):
			_folha.draw_rect(Rect2(na_tela(area.position + Vector2(casa) * PlantaCidade.LADO), q), Color(0.03, 0.025, 0.02, 0.24))
	# De perto, o nome da terra cobriria as casas dela: some aos poucos.
	var tinta: Color = Color(PAPEL, 1.0 - 0.75 * smoothstep(1.8, 3.2, escala))
	for terra: String in TERRAS:
		var ficha: Array = TERRAS[terra]
		var onde: Vector2 = na_tela(ficha[1] as Vector2)
		_por_simbolo(ficha[0] as String, onde - Vector2(0.0, 24.0), 50.0, tinta)
		_escrever(tr(PlantaCidade.NOMES[terra]).to_upper(), onde + Vector2(0.0, 24.0), 23, tinta)
		_escrever(tr(ficha[2] as StringName), onde + Vector2(0.0, 42.0), 13, tinta)
	for lugar: Array in PlantaCidade.dados().lugares:
		if escala <= COM_NOMES and lugar[0] in REPETIDOS:
			continue
		_marcar(Vector2(lugar[1] as float, lugar[2] as float), lugar[0] as String, tr(PlantaCidade.NOMES[lugar[0]]), PAPEL)
	if eventos != null:
		for lugar: Vector3 in eventos.marcas:
			_marcar(_plano(lugar), MARCAS.get(eventos.marcas[lugar], "tiros") as String, tr(eventos.marcas[lugar]), EVENTO)
	if frota != null:
		for id: String in frota.conhecidos:
			if frota.vivos.get(id) == null or frota.vivos[id].motorista == null:
				_marcar(_plano(frota.lugar_de(id)), "carro", tr(&"MAPA_CARRO"), CARRO)
	for lugar: Vector3 in abrigos():
		_marcar(_plano(lugar), "abrigo", tr(&"MAPA_ABRIGO"), AMIGO)
	if gente != null:
		for lugar: Array in gente_e_pedidos():
			_marcar(lugar[0] as Vector2, lugar[1] as String, lugar[2] as String, lugar[3] as Color)
	_por_destino()
	_por_jogador()
	_folha.draw_rect(Rect2(0.0, 0.0, maxf(_titulo.size.x, _texto.size.x) + 52.0, 104.0), Color(0.05, 0.045, 0.035, 0.55))
	_por_legenda()


## Um por abrigo do jogador.
func abrigos() -> Array[Vector3]:
	return abrigo.lugares() if abrigo != null else ([] as Array[Vector3])


## Quem o jogador já conheceu e onde ficam os pedidos aceitos: [lugar, símbolo, nome, cor].
func gente_e_pedidos() -> Array[Array]:
	var lista: Array[Array] = []
	for ficha: Gente.Ficha in gente.fichas:
		if ficha.id != &"" and ficha.conhecido and ficha.dados.grupo != &"corvos" and not ficha.morta():
			lista.append([_plano(ficha.casa), "pessoa", tr(ficha.dados.nome), AMIGO])
	for missao: DadosMissao in missoes.todas.values():
		if missoes.situacao.get(missao.id) == Missoes.Situacao.ACEITA and missao.lugar != "":
			lista.append([_plano(Missoes.lugar_de(missao)), "pedido", tr(missao.texto()), PEDIDO])
	return lista


func _por_destino() -> void:
	if gps != null and gps.ativo:
		var linha: PackedVector2Array = [na_tela(_plano(jogador.global_position))]
		for ponto: Vector2 in gps.rota:
			linha.append(na_tela(ponto))
		_folha.draw_polyline(linha, Color(0.02, 0.08, 0.2, 0.85), 10.0, true)
		_folha.draw_polyline(linha, MiniMapa.ROTA, 6.0, true)
		MiniMapa.por_pino(_folha, na_tela(gps.destino), 1.35)
	if Entrada.dispositivo == Entrada.Dispositivo.CONTROLE:
		_folha.draw_arc(_folha.size * 0.5, 12.0, 0.0, TAU, 32, PAPEL, 2.5, true)
		_folha.draw_circle(_folha.size * 0.5, 2.5, PAPEL)


## Ponto no lugar exato, símbolo branco ao lado e o nome, se couber.
func _marcar(lugar: Vector2, simbolo: String, nome: String, cor: Color) -> void:
	var onde: Vector2 = na_tela(lugar)
	if not Rect2(Vector2.ZERO, _folha.size).grow(60.0).has_point(onde):
		return
	_folha.draw_circle(onde, 5.5, BEIRA)
	_folha.draw_circle(onde, 3.8, cor)
	_por_simbolo(simbolo, onde + Vector2(0.0, -21.0), 30.0, cor)
	if escala > COM_NOMES:
		_escrever(nome.to_upper(), onde + Vector2(0.0, 20.0), 15, cor)


func _por_simbolo(nome: String, meio: Vector2, lado: float, cor: Color) -> void:
	if not _simbolos.has(nome):
		_simbolos[nome] = load(SIMBOLO % nome)
	var caixa: Rect2 = Rect2(meio - Vector2.ONE * lado * 0.5, Vector2.ONE * lado)
	for desvio: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)] as Array[Vector2]:
		_folha.draw_texture_rect(_simbolos[nome], Rect2(caixa.position + desvio, caixa.size), false, Color(BEIRA, 0.45 * cor.a))
	_folha.draw_texture_rect(_simbolos[nome], caixa, false, cor)


func _escrever(texto: String, meio: Vector2, tamanho: int, cor: Color) -> void:
	var largo: float = _letra.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var onde: Vector2 = meio - Vector2(largo * 0.5, 0.0)
	_folha.draw_string_outline(_letra, onde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, 6, Color(BEIRA, BEIRA.a * cor.a))
	_folha.draw_string(_letra, onde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cor)


## Uma seta para onde o jogador olha, com um anel que pulsa.
func _por_jogador() -> void:
	var eu: Vector2 = na_tela(_plano(jogador.global_position))
	var pulso: float = fmod(Time.get_ticks_msec() * 0.0006, 1.0)
	_folha.draw_arc(eu, 14.0 + 20.0 * pulso, 0.0, TAU, 40, Color(1.0, 0.95, 0.6, 1.0 - pulso), 2.5, true)
	var frente: Vector2 = Vector2.UP.rotated(-jogador.camera.guinada)
	var asa: Vector2 = frente.orthogonal()
	for folga: float in [1.35, 1.0]:
		_folha.draw_colored_polygon([eu + frente * 17.0 * folga, eu - frente * 11.0 * folga + asa * 11.0 * folga, eu - frente * 5.0,
			eu - frente * 11.0 * folga - asa * 11.0 * folga], BEIRA if folga > 1.0 else Color(1.0, 0.86, 0.3))


func _por_legenda() -> void:
	var tela: Vector2 = _folha.size
	var tipos: Array[String] = ["l", "p", "m", "g", "o", "s", "i", "c", "a", "q", "d"]
	var y: float = tela.y - 44.0
	_folha.draw_rect(Rect2(0.0, y - 22.0, tela.x, 66.0), Color(0.05, 0.045, 0.035, 0.62))
	var largos: Array[float] = []
	var total: float = 0.0
	for tipo: String in tipos:
		largos.append(_letra.get_string_size(tr(PlantaCidade.NOMES[tipo]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 62.0)
		total += largos[-1]
	# Em tela estreita, tudo encolhe junto para caber.
	var cabe: float = minf(1.0, tela.x / total)
	var x: float = (tela.x - total * cabe) * 0.5
	for i: int in tipos.size():
		_por_simbolo(tipos[i], Vector2(x + 16.0 * cabe, y), 28.0 * cabe, PAPEL)
		_escrever(tr(PlantaCidade.NOMES[tipos[i]]).to_upper(), Vector2(x + (38.0 + (largos[i] - 62.0) * 0.5) * cabe, y + 6.0 * cabe), int(17.0 * cabe), PAPEL)
		x += largos[i] * cabe


func _placa(tamanho: int) -> Label:
	var placa: Label = _rotulo("", tamanho)
	placa.add_theme_font_override(&"font", _letra)
	placa.add_theme_color_override(&"font_outline_color", BEIRA)
	placa.add_theme_constant_override(&"outline_size", 7)
	placa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return placa
