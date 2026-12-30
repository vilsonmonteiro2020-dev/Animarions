class_name TelaAgarrao
extends Control
## Disputa do agarrão (anel e pedido de toques) e as frestas de quem está escondido.

const COR: Color = Color(0.95, 0.9, 0.82)
const COR_PERIGO: Color = Color(0.95, 0.24, 0.18)

var jogador: Jogador
var _pulso: float = 0.0
var _escuro: float = 0.0


func _process(delta: float) -> void:
	_pulso += delta
	_escuro = move_toward(_escuro, 1.0 if jogador.escondido != null else 0.0, delta * 2.5)
	visible = jogador.agarrao.ativo() or _escuro > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if _escuro > 0.0:
		_desenhar_frestas()
	if jogador.agarrao.ativo():
		_desenhar_disputa()


func _desenhar_disputa() -> void:
	var parte: float = clampf(jogador.agarrao.progresso, 0.0, 1.0)
	var centro: Vector2 = Vector2(size.x * 0.5, size.y * 0.78)
	var raio: float = 46.0 + 4.0 * sin(_pulso * 18.0)
	var cor: Color = COR_PERIGO.lerp(COR, parte)
	draw_circle(centro, raio + 8.0, Color(0.0, 0.0, 0.0, 0.55), true, -1.0, true)
	draw_arc(centro, raio, 0.0, TAU, 48, Color(cor, 0.25), 9.0, true)
	draw_arc(centro, raio, -PI * 0.5, -PI * 0.5 + TAU * parte, 48, cor, 9.0, true)
	var fonte: Font = get_theme_default_font()
	var texto: String = tr(&"AGARRAO_TOQUE" if Entrada.dispositivo == Entrada.Dispositivo.TOQUE else &"AGARRAO_TECLA")
	var largura: float = fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var onde: Vector2 = centro + Vector2(-largura * 0.5, -raio - 24.0)
	draw_string_outline(fonte, onde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0.0, 0.0, 0.0, 0.8))
	draw_string(fonte, onde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, cor)


## Armário: cinco frestas. Cama: só a faixa rente ao chão.
func _desenhar_frestas() -> void:
	var breu: Color = Color(0.01, 0.012, 0.012, 0.97 * _escuro)
	var cama: bool = jogador.escondido != null and jogador.escondido.tipo == Esconderijo.Tipo.CAMA
	if cama:
		draw_rect(Rect2(0.0, 0.0, size.x, size.y * 0.36), breu)
		draw_rect(Rect2(0.0, size.y * 0.86, size.x, size.y * 0.14), breu)
		return
	var passo: float = size.y / 6.0
	for faixa: int in 7:
		draw_rect(Rect2(0.0, faixa * passo - passo * 0.24, size.x, passo * 0.48), breu)
	draw_rect(Rect2(0.0, 0.0, size.x * 0.16, size.y), breu)
	draw_rect(Rect2(size.x * 0.84, 0.0, size.x * 0.16, size.y), breu)
