class_name AnalogicoVirtual
extends BotaoToque
## Analógico que nasce onde o dedo toca e volta ao lugar ao soltar.

const ZONA_MORTA: float = 0.14
## Empurrar para a frente além desta distância (em raios) faz correr.
const LIMITE_CORRER: float = 1.35

var valor: Vector2 = Vector2.ZERO
var empurrado: bool = false

var _descanso: Vector2 = Vector2.ZERO


func posicionar(centro: Vector2, novo_raio: float) -> void:
	_descanso = centro
	super(centro, novo_raio)


func comecar(ponto: Vector2) -> void:
	position = ponto
	apertado = true
	mover_para(ponto)


func mover_para(ponto: Vector2) -> void:
	var puxao: Vector2 = (ponto - position) / raio
	empurrado = puxao.y < 0.0 and -puxao.y >= LIMITE_CORRER
	puxao = puxao.limit_length(1.0)
	# Desconta a zona morta sem criar um salto na velocidade.
	var forca: float = clampf((puxao.length() - ZONA_MORTA) / (1.0 - ZONA_MORTA), 0.0, 1.0)
	valor = puxao.normalized() * forca
	queue_redraw()


func soltar() -> void:
	valor = Vector2.ZERO
	empurrado = false
	apertado = false
	position = _descanso


func _draw() -> void:
	draw_circle(Vector2.ZERO, raio, COR_FUNDO, true, -1.0, true)
	draw_circle(Vector2.ZERO, raio, COR_ACESO if empurrado else COR_BORDA, false, 2.0, true)
	draw_circle(valor * raio * 0.75, raio * 0.42, Color(1.0, 1.0, 1.0, 0.5), true, -1.0, true)
	if selecionado:
		draw_circle(Vector2.ZERO, raio + 5.0, COR_SELECAO, false, 4.0, true)
