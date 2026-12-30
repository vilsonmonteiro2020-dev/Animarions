class_name OlhoFurtivo
extends Control
## Olho no alto da tela: aparece agachado ou quando alguém desconfia. Abre com a luz, enche com a
## suspeita e fica vermelho quando o jogador é caçado.

const COR_CALMA: Color = Color(0.92, 0.92, 0.88)
const COR_SUSPEITA: Color = Color(0.95, 0.68, 0.22)
const COR_CACADO: Color = Color(0.95, 0.24, 0.18)
const LARGURA: float = 21.0

var jogador: Jogador
var _abertura: float = 1.0
var _forca: float = 0.0


func _process(delta: float) -> void:
	var furtivo: Furtividade = jogador.furtividade
	var mostra: bool = furtivo.cacado or furtivo.suspeita > 0.05 or jogador.agachado or jogador.escondido != null
	_forca = move_toward(_forca, 1.0 if mostra else 0.0, delta * 4.0)
	var aberto: float = 0.08 if jogador.escondido != null else clampf(furtivo.visibilidade(), 0.15, 1.0)
	_abertura = lerpf(_abertura, aberto, 1.0 - exp(-8.0 * delta))
	visible = _forca > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var furtivo: Furtividade = jogador.furtividade
	var cor: Color = COR_CALMA.lerp(COR_SUSPEITA, clampf(furtivo.suspeita * 2.0, 0.0, 1.0))
	if furtivo.cacado:
		cor = COR_CACADO
	cor.a = _forca
	var centro: Vector2 = Vector2(size.x * 0.5, 74.0)
	var alto: float = lerpf(1.5, 12.0, _abertura)
	draw_circle(centro, LARGURA + 6.0, Color(0.03, 0.035, 0.035, 0.5 * _forca), true, -1.0, true)
	var cima: PackedVector2Array = []
	var baixo: PackedVector2Array = []
	for passo: int in 17:
		var parte: float = passo / 16.0
		var x: float = lerpf(-LARGURA, LARGURA, parte)
		var y: float = sin(parte * PI) * alto
		cima.append(centro + Vector2(x, -y))
		baixo.append(centro + Vector2(x, y))
	draw_polyline(cima, cor, 2.5, true)
	draw_polyline(baixo, cor, 2.5, true)
	draw_circle(centro, minf(alto * 0.72, 7.0), cor, true, -1.0, true)
	if furtivo.suspeita > 0.0:
		draw_arc(centro, LARGURA + 6.0, -PI * 0.5, -PI * 0.5 + TAU * minf(furtivo.suspeita, 1.0), 40, cor, 3.0, true)
