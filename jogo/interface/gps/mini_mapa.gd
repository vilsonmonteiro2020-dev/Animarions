class_name MiniMapa
extends Control
## O GPS do carro, no canto de cima à direita: o mapa gira com o carro, com a rota e a próxima curva.

const FOLHA: String = "res://interface/gps/folha.jpg"
const RAIO: float = 88.0
const LADOS: int = 48
## Desce esta distância quando os botões de toque estão no canto.
const COM_BOTOES: float = 84.0
## Pontos de tela por metro, parado e correndo.
const DEVAGAR: float = 0.95
const DEPRESSA: float = 0.55
const ROTA: Color = Color(0.28, 0.66, 1.0)
const PINO: Color = Color(1.0, 0.3, 0.24)
const SIMBOLO: String = "res://interface/icones/mapa_%s.svg"

var jogador: Jogador
var gps: Gps
var frota: Frota

var _escala: float = DEVAGAR
var _imagem: Texture2D
var _borda: PackedVector2Array = []
var _simbolos: Dictionary[String, Texture2D] = {}
## Do mundo (x e z) para a tela, com a frente do carro para cima.
var _para_a_tela: Transform2D = Transform2D.IDENTITY


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for vez: int in LADOS:
		_borda.append(Vector2.from_angle(vez * TAU / LADOS) * RAIO)


func _process(delta: float) -> void:
	visible = gps != null and jogador.dirigindo != null
	if not visible:
		# Fora do carro a imagem não ocupa memória.
		_imagem = null
		return
	if _imagem == null:
		_imagem = load(FOLHA)
	var correndo: float = clampf(absf(jogador.dirigindo.rapidez) / 20.0, 0.0, 1.0)
	_escala = lerpf(_escala, lerpf(DEVAGAR, DEPRESSA, correndo), 1.0 - exp(-1.5 * delta))
	queue_redraw()


func meio() -> Vector2:
	var desce: float = COM_BOTOES if Entrada.dispositivo == Entrada.Dispositivo.TOQUE else 8.0
	return Vector2(size.x - RAIO - 14.0, desce + RAIO + 4.0)


func _draw() -> void:
	var carro: VeiculoVivo = jogador.dirigindo
	if carro == null or _imagem == null:
		return
	var ali: Transform3D = carro.get_global_transform_interpolated()
	var eu: Vector2 = Vector2(ali.origin.x, ali.origin.z)
	var giro: float = ali.basis.get_euler().y
	var aqui: Vector2 = meio()
	_para_a_tela = Transform2D(giro, Vector2.ONE * _escala, 0.0, aqui) * Transform2D(0.0, -eu)
	_por_folha(aqui)
	_por_rota(aqui)
	_por_lugares(aqui)
	draw_arc(aqui, RAIO, 0.0, TAU, LADOS, Color(0.03, 0.035, 0.035, 0.9), 7.0, true)
	draw_arc(aqui, RAIO - 3.5, 0.0, TAU, LADOS, Color(1.0, 1.0, 1.0, 0.35), 1.5, true)
	if gps.ativo:
		_por_pino(aqui)
	_por_norte(aqui, giro)
	for folga: float in [1.4, 1.0]:
		draw_colored_polygon([aqui + Vector2(0.0, -12.0) * folga, aqui + Vector2(8.5, 9.0) * folga, aqui + Vector2(0.0, 4.5), aqui + Vector2(-8.5, 9.0) * folga],
			Color(0.05, 0.045, 0.035) if folga > 1.0 else Color(1.0, 0.86, 0.3))
	_por_aviso(aqui, eu, giro)


func _por_folha(aqui: Vector2) -> void:
	var volta: Transform2D = _para_a_tela.affine_inverse()
	var pontos: PackedVector2Array = []
	var onde: PackedVector2Array = []
	for beira: Vector2 in _borda:
		pontos.append(aqui + beira)
		onde.append((volta * (aqui + beira) - PlantaCidade.AREA.position) / PlantaCidade.AREA.size)
	draw_colored_polygon(pontos, Color(1.25, 1.25, 1.25), onde, _imagem)


func _por_rota(aqui: Vector2) -> void:
	if not gps.ativo or gps.rota.size() < 2:
		return
	var circulo: PackedVector2Array = []
	for beira: Vector2 in _borda:
		circulo.append(aqui + beira * 0.97)
	var linha: PackedVector2Array = [aqui]
	for ponto: Vector2 in gps.rota:
		var na_tela: Vector2 = _para_a_tela * ponto
		if na_tela.distance_to(linha[-1]) > 1.0:
			linha.append(na_tela)
	if linha.size() < 2:
		return
	var partes: Array[PackedVector2Array] = Geometry2D.intersect_polyline_with_polygon(linha, circulo)
	for parte: PackedVector2Array in partes:
		if parte.size() > 1:
			draw_polyline(parte, Color(0.02, 0.08, 0.2, 0.85), 9.0, true)
	for parte: PackedVector2Array in partes:
		if parte.size() > 1:
			draw_polyline(parte, ROTA, 5.5, true)


func _por_lugares(aqui: Vector2) -> void:
	for lugar: Array in PlantaCidade.dados().lugares:
		_por_simbolo(lugar[0] as String, Vector2(lugar[1] as float, lugar[2] as float), aqui, Color.WHITE)
	if frota != null:
		for id: String in frota.conhecidos:
			if frota.vivos.get(id) != jogador.dirigindo:
				var onde: Vector3 = frota.lugar_de(id)
				_por_simbolo("carro", Vector2(onde.x, onde.z), aqui, TelaMapa.CARRO)


func _por_simbolo(nome: String, lugar: Vector2, aqui: Vector2, cor: Color) -> void:
	var onde: Vector2 = _para_a_tela * lugar
	if onde.distance_to(aqui) > RAIO - 14.0:
		return
	if not _simbolos.has(nome):
		_simbolos[nome] = load(SIMBOLO % nome)
	draw_circle(onde, 12.0, Color(0.05, 0.045, 0.035, 0.7), true, -1.0, true)
	draw_texture_rect(_simbolos[nome], Rect2(onde - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false, cor)


## Longe demais para caber, o pino fica na beirada, do lado certo.
func _por_pino(aqui: Vector2) -> void:
	var onde: Vector2 = _para_a_tela * gps.destino
	por_pino(self, aqui + (onde - aqui).limit_length(RAIO - 6.0), 0.8)


## Pino vermelho com a ponta no lugar exato.
static func por_pino(folha: Control, ponta: Vector2, quanto: float) -> void:
	for volta: int in 2:
		var cresce: float = (1.22 if volta == 0 else 1.0) * quanto
		var cor: Color = Color(0.1, 0.02, 0.02, 0.9) if volta == 0 else PINO
		var bola: Vector2 = ponta - Vector2(0.0, 24.0 * quanto)
		folha.draw_colored_polygon([ponta + Vector2(0.0, (cresce - quanto) * 14.0), bola + Vector2(-9.5, 4.0) * cresce, bola + Vector2(9.5, 4.0) * cresce], cor)
		folha.draw_circle(bola, 11.0 * cresce, cor, true, -1.0, true)
	folha.draw_circle(ponta - Vector2(0.0, 24.0 * quanto), 4.5 * quanto, Color.WHITE, true, -1.0, true)


func _por_norte(aqui: Vector2, giro: float) -> void:
	var onde: Vector2 = aqui + Vector2.UP.rotated(giro) * RAIO
	draw_circle(onde, 10.0, Color(0.03, 0.035, 0.035, 0.95), true, -1.0, true)
	draw_string(get_theme_default_font(), onde + Vector2(-10.0, 5.0), tr(&"GPS_NORTE"), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 14)


func _por_aviso(aqui: Vector2, eu: Vector2, giro: float) -> void:
	var caixa: Rect2 = Rect2(aqui.x - RAIO, aqui.y + RAIO + 3.0, RAIO * 2.0, 38.0)
	draw_style_box(PainelDirecao._fundo(), caixa)
	var letra: Font = get_theme_default_font()
	if not gps.ativo:
		draw_multiline_string(letra, caixa.position + Vector2(4.0, 16.0), tr(&"GPS_SEM_DESTINO"), HORIZONTAL_ALIGNMENT_CENTER, caixa.size.x - 8.0, 13, 2, Color(1.0, 1.0, 1.0, 0.8))
		return
	var seta: Vector2 = caixa.position + Vector2(24.0, 19.0)
	var texto: String = tr(&"GPS_SIGA")
	var lado: int = 0
	if voltar(eu, giro):
		texto = tr(&"GPS_VOLTE")
		lado = 2
	elif gps.lado_da_curva != 0 and gps.ate_a_curva < 250.0:
		texto = tr(&"GPS_CURVA") % Gps.em_texto(gps.ate_a_curva)
		lado = gps.lado_da_curva
	_por_seta(seta, lado)
	draw_string(letra, caixa.position + Vector2(46.0, 16.0), texto, HORIZONTAL_ALIGNMENT_LEFT, caixa.size.x - 50.0, 14)
	draw_string(letra, caixa.position + Vector2(46.0, 32.0), tr(&"GPS_FALTAM") % Gps.em_texto(gps.falta), HORIZONTAL_ALIGNMENT_LEFT, caixa.size.x - 50.0, 13, Color(1.0, 1.0, 1.0, 0.72))


## A rota começa para trás do carro.
func voltar(eu: Vector2, giro: float) -> bool:
	var frente: Vector2 = Vector2.UP.rotated(-giro)
	var andado: float = 0.0
	for vez: int in range(1, gps.rota.size()):
		andado += gps.rota[vez - 1].distance_to(gps.rota[vez])
		if andado > 14.0:
			return frente.dot((gps.rota[vez] - eu).normalized()) < -0.6
	return false


## -1 esquerda, 0 em frente, 1 direita, 2 meia-volta.
func _por_seta(onde: Vector2, lado: int) -> void:
	var linha: PackedVector2Array
	match lado:
		0:
			linha = [Vector2(0, 11), Vector2(0, -5)]
		2:
			linha = [Vector2(6, 11), Vector2(6, -4), Vector2(3, -9), Vector2(-3, -9), Vector2(-6, -4), Vector2(-6, 3)]
		_:
			linha = [Vector2(-4 * lado, 11), Vector2(-4 * lado, -1), Vector2(-1 * lado, -4), Vector2(4 * lado, -4)]
	for vez: int in linha.size():
		linha[vez] += onde
	draw_polyline(linha, ROTA, 4.0, true)
	var rumo: Vector2 = (linha[-1] - linha[-2]).normalized()
	draw_colored_polygon([linha[-1] + rumo * 8.0, linha[-1] + rumo.orthogonal() * 7.0, linha[-1] - rumo.orthogonal() * 7.0], ROTA)
