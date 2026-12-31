class_name LadoDoTiro
extends Control
## Arco vermelho no meio da tela que aponta de onde veio o tiro ou a pancada.

const DURA: float = 1.6
const RAIO: float = 118.0

var jogador: Jogador

## Lugar → segundos que ainda fica na tela.
var _golpes: Dictionary[Vector3, float] = {}


func iniciar(quem: Jogador) -> void:
	jogador = quem
	quem.ferido_de.connect(func(lugar: Vector3) -> void:
		_golpes[lugar] = DURA)


func _process(delta: float) -> void:
	if _golpes.is_empty():
		return
	for lugar: Vector3 in _golpes.keys():
		_golpes[lugar] -= delta
		if _golpes[lugar] <= 0.0:
			_golpes.erase(lugar)
	queue_redraw()


func _draw() -> void:
	for lugar: Vector3 in _golpes:
		var ate: Vector3 = (lugar - jogador.global_position).rotated(Vector3.UP, -jogador.camera.guinada)
		var rumo: float = atan2(ate.z, ate.x)
		draw_arc(size * 0.5, RAIO, rumo - 0.34, rumo + 0.34, 20, Color(0.85, 0.08, 0.05, 0.75 * minf(_golpes[lugar], 1.0)), 9.0, true)
