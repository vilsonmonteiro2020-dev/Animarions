class_name PontoMira
extends Control
## Ponto no centro da tela, que vira uma cruz ao mirar.

const COR: Color = Color(1.0, 1.0, 1.0, 0.75)
const SOMBRA: Color = Color(0.0, 0.0, 0.0, 0.5)

var mirando: bool = false:
	set(valor):
		if mirando != valor:
			mirando = valor
			queue_redraw()


func _draw() -> void:
	var centro: Vector2 = size * 0.5
	draw_circle(centro, 3.2, SOMBRA, true, -1.0, true)
	draw_circle(centro, 2.0, COR, true, -1.0, true)
	if mirando:
		for direcao: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(centro + direcao * 8.0, centro + direcao * 17.0, SOMBRA, 4.0)
			draw_line(centro + direcao * 8.0, centro + direcao * 17.0, COR, 2.0)
