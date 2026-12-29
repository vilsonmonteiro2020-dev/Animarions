class_name LuzFalhando
extends OmniLight3D
## Lâmpada com mau contato: fica acesa e, de tempos em tempos, pisca.

@export var intervalo_minimo: float = 1.5
@export var intervalo_maximo: float = 6.0

var _energia: float
var _espera: float = 0.0
var _piscadas: int = 0


func _ready() -> void:
	_energia = light_energy
	_espera = randf_range(intervalo_minimo, intervalo_maximo)


func _process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0:
		return
	if _piscadas == 0:
		_piscadas = randi_range(2, 7) * 2
	_piscadas -= 1
	var apagada: bool = _piscadas % 2 == 1
	light_energy = _energia * 0.05 if apagada else _energia
	_espera = (randf_range(0.03, 0.16) if _piscadas > 0
		else randf_range(intervalo_minimo, intervalo_maximo))
