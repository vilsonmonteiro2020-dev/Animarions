extends Node
## Relógio do mundo. Autoload "TempoJogo".

## Um dia de jogo (1440 minutos) dura 48 minutos reais.
const MINUTOS_POR_SEGUNDO: float = 0.5
const INICIO: float = 6.0 * 60.0 + 40.0

## Minutos desde a meia-noite do primeiro dia.
var minutos: float = INICIO


func _physics_process(delta: float) -> void:
	minutos += delta * MINUTOS_POR_SEGUNDO


func reiniciar() -> void:
	minutos = INICIO


func avancar(quantos: float) -> void:
	minutos += quantos


func dia() -> int:
	return floori(minutos / 1440.0) + 1


func noite() -> bool:
	var hora: int = floori(minutos / 60.0) % 24
	return hora < 6 or hora >= 19


func hora_texto() -> String:
	var do_dia: int = floori(minutos) % 1440
	return "%02d:%02d" % [floori(do_dia / 60.0), do_dia % 60]
