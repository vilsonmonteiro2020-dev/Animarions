class_name PainelDirecao
extends Control
## Painel do carro, no pé da tela, ao lado dos sinais do corpo: velocidade, gasolina e luzes de aviso.

const LARGO: float = 176.0
const APAGADA: Color = Color(1.0, 1.0, 1.0, 0.16)
const ALERTA: Color = Color(1.0, 0.42, 0.28)
const ACESA: Color = Color(0.55, 0.9, 0.5)

var jogador: Jogador


func _process(_delta: float) -> void:
	visible = jogador != null and jogador.dirigindo != null
	if visible:
		queue_redraw()


func _draw() -> void:
	var carro: VeiculoVivo = jogador.dirigindo
	if carro == null:
		return
	var estado: EstadoVeiculo = carro.estado
	var letra: Font = get_theme_default_font()
	var base: Vector2 = Vector2(size.x * 0.5 - LARGO - 74.0, size.y - 96.0)
	draw_style_box(_fundo(), Rect2(base, Vector2(LARGO, 86.0)))
	draw_string(letra, base + Vector2(6.0, 48.0), str(roundi(absf(carro.rapidez) * 3.6)), HORIZONTAL_ALIGNMENT_RIGHT, 72.0, 40)
	draw_string(letra, base + Vector2(84.0, 48.0), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 1.0, 1.0, 0.7))
	draw_string(letra, base + Vector2(122.0, 47.0), "R" if carro.rapidez < -0.3 else ("P" if not carro.ligado else "D"), HORIZONTAL_ALIGNMENT_CENTER, 50.0, 28,
		ACESA if carro.ligado else ALERTA)
	# Gasolina.
	var parte: float = estado.gasolina / estado.cabe_no_tanque()
	draw_rect(Rect2(base + Vector2(16.0, 60.0), Vector2(LARGO - 32.0, 6.0)), APAGADA)
	draw_rect(Rect2(base + Vector2(16.0, 60.0), Vector2((LARGO - 32.0) * parte, 6.0)), ALERTA if parte < 0.12 else Color(0.95, 0.76, 0.32))
	# Luzes: motor, bateria, pneu, lataria, farol.
	var pior: float = 100.0
	for pneu: StringName in EstadoVeiculo.PNEUS:
		pior = minf(pior, estado.pecas[pneu])
	var luzes: Array[Array] = [[&"PAINEL_MOTOR", estado.pecas[&"motor"] < 35.0, ALERTA], [&"PAINEL_BATERIA", estado.pecas[&"bateria"] < 25.0, ALERTA],
		[&"PAINEL_PNEU", pior < 25.0, ALERTA], [&"PAINEL_FAROL", carro.farol, ACESA], [&"PAINEL_RADIO", carro.radio, ACESA]]
	for qual: int in luzes.size():
		draw_string(letra, base + Vector2(6.0 + qual * 33.0, 81.0), tr(luzes[qual][0] as StringName), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 9,
			luzes[qual][2] as Color if luzes[qual][1] else APAGADA)


static func _fundo() -> StyleBoxFlat:
	var caixa: StyleBoxFlat = StyleBoxFlat.new()
	caixa.bg_color = Color(0.03, 0.035, 0.035, 0.62)
	caixa.set_corner_radius_all(12)
	return caixa
