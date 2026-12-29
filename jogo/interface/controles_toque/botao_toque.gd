class_name BotaoToque
extends Control
## Desenho de um botão redondo. Quem trata os dedos é ControlesToque.

const COR_FUNDO: Color = Color(0.05, 0.06, 0.06, 0.55)
const COR_BORDA: Color = Color(1.0, 1.0, 1.0, 0.55)
const COR_ACESO: Color = Color(0.70, 0.18, 0.16, 0.85)
const COR_SELECAO: Color = Color(1.0, 0.78, 0.3)

var dados: DadosBotaoToque
var raio: float = 40.0
var apertado: bool = false:
	set(valor):
		apertado = valor
		queue_redraw()
## Aceso quando o estado está ligado, por exemplo correndo ou agachado.
var ligado: bool = false:
	set(valor):
		ligado = valor
		queue_redraw()
var selecionado: bool = false:
	set(valor):
		selecionado = valor
		queue_redraw()


func _init(novos_dados: DadosBotaoToque) -> void:
	dados = novos_dados
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func posicionar(centro: Vector2, novo_raio: float) -> void:
	raio = novo_raio
	position = centro
	queue_redraw()


func contem(ponto: Vector2) -> bool:
	# Dedo é impreciso: a área de toque é um pouco maior que o desenho.
	return ponto.distance_to(position) <= raio * 1.15


func _draw() -> void:
	draw_circle(Vector2.ZERO, raio, COR_ACESO if ligado else COR_FUNDO, true, -1.0, true)
	draw_circle(Vector2.ZERO, raio, COR_BORDA, false, 2.0, true)
	if apertado:
		draw_circle(Vector2.ZERO, raio * 0.92, Color(1.0, 1.0, 1.0, 0.25), true, -1.0, true)
	if selecionado:
		draw_circle(Vector2.ZERO, raio + 5.0, COR_SELECAO, false, 4.0, true)
	if dados.icone != null:
		var lado: float = raio * 1.05
		draw_texture_rect(dados.icone, Rect2(-Vector2.ONE * lado * 0.5, Vector2.ONE * lado), false)
