class_name PontoMira
extends Control
## Ponto no centro da tela. Vira uma cruz ao mirar; com arma de fogo, a abertura mostra o quanto o
## tiro pode desviar. Mirando pela arma em primeira pessoa, some: a mira é a da própria arma.

const COR: Color = Color(1.0, 1.0, 1.0, 0.75)
const SOMBRA: Color = Color(0.0, 0.0, 0.0, 0.5)
const DIRECOES: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]

var jogador: Jogador
var mirando: bool = false:
	set(valor):
		if mirando != valor:
			mirando = valor
			queue_redraw()

var _abre: float = 0.0


func _process(delta: float) -> void:
	var alvo: float = 0.0
	if jogador != null and jogador.tiro.arma() != null:
		var campo: float = tan(deg_to_rad(jogador.camera.lente.fov) * 0.5)
		alvo = maxf(tan(jogador.tiro.espalha()) / campo * size.y * 0.5, 5.0)
	if absf(alvo - _abre) > 0.3:
		_abre = lerpf(_abre, alvo, 1.0 - exp(-18.0 * delta))
		queue_redraw()


func _draw() -> void:
	var centro: Vector2 = size * 0.5
	if _abre > 1.0:
		if mirando and jogador.camera.em_primeira_pessoa():
			return
		for direcao: Vector2 in DIRECOES:
			_risco(centro + direcao * _abre, centro + direcao * (_abre + 9.0))
		return
	draw_circle(centro, 3.2, SOMBRA, true, -1.0, true)
	draw_circle(centro, 2.0, COR, true, -1.0, true)
	if mirando:
		for direcao: Vector2 in DIRECOES:
			_risco(centro + direcao * 8.0, centro + direcao * 17.0)


func _risco(de: Vector2, ate: Vector2) -> void:
	draw_line(de, ate, SOMBRA, 4.0)
	draw_line(de, ate, COR, 2.0)
