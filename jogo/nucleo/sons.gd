extends Node
## Toca efeitos curtos. Autoload "Sons".

const PASTA: String = "res://sons/%s.wav"
const VOZES: int = 8

var _interface: Array[AudioStreamPlayer] = []
var _mundo: Array[AudioStreamPlayer3D] = []
var _proxima_interface: int = 0
var _proxima_mundo: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for indice: int in VOZES:
		var plana: AudioStreamPlayer = AudioStreamPlayer.new()
		plana.bus = &"Interface"
		add_child(plana)
		_interface.append(plana)
		var espacial: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		espacial.bus = &"Mundo"
		espacial.max_distance = 25.0
		add_child(espacial)
		_mundo.append(espacial)


## Som de menu ou do próprio jogador: não tem posição.
func tocar(nome: StringName, volume_db: float = 0.0) -> void:
	var voz: AudioStreamPlayer = _interface[_proxima_interface]
	_proxima_interface = (_proxima_interface + 1) % VOZES
	voz.stream = obter(nome)
	voz.volume_db = volume_db
	voz.play()


func tocar_em(nome: StringName, posicao: Vector3, volume_db: float = 0.0) -> void:
	var voz: AudioStreamPlayer3D = _mundo[_proxima_mundo]
	_proxima_mundo = (_proxima_mundo + 1) % VOZES
	voz.stream = obter(nome)
	voz.global_position = posicao
	voz.volume_db = volume_db
	voz.pitch_scale = randf_range(0.94, 1.06)
	voz.play()


func obter(nome: StringName) -> AudioStream:
	return load(PASTA % nome)


## Deixa o mundo abafado (1) ou normal (0), como na abertura.
func abafar(quanto: float) -> void:
	var canal: int = AudioServer.get_bus_index(&"Mundo")
	AudioServer.set_bus_effect_enabled(canal, 0, quanto > 0.01)
	var filtro: AudioEffectLowPassFilter = AudioServer.get_bus_effect(canal, 0)
	filtro.cutoff_hz = lerpf(9000.0, 350.0, sqrt(clampf(quanto, 0.0, 1.0)))
