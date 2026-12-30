class_name MonitorCardiaco
extends Node3D
## Monitor do leito 11: ainda apita na bateria. Queima quando alguém chega perto.

## A esta distância de quem chega, a tela queima (m).
const PERTO: float = 2.6

var _tela: StandardMaterial3D
var _som: AudioStreamPlayer3D
var _ligado: bool = false
var _espera: float = 0.6
var _traco: MeshInstance3D


func _ready() -> void:
	_tela = StandardMaterial3D.new()
	_tela.albedo_color = Color(0.01, 0.03, 0.02)
	_tela.emission_enabled = true
	_tela.emission = Color(0.1, 0.9, 0.35)
	_tela.emission_energy_multiplier = 0.0
	var forma: BoxMesh = BoxMesh.new()
	forma.size = Vector3(0.34, 0.24, 0.01)
	forma.material = _tela
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	add_child(malha)
	var linha: BoxMesh = BoxMesh.new()
	linha.size = Vector3(0.3, 0.008, 0.004)
	var brilho: StandardMaterial3D = StandardMaterial3D.new()
	brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brilho.albedo_color = Color(0.4, 1.0, 0.55)
	linha.material = brilho
	_traco = MeshInstance3D.new()
	_traco.mesh = linha
	_traco.position.z = 0.008
	_traco.visible = false
	add_child(_traco)
	_som = AudioStreamPlayer3D.new()
	_som.bus = &"Mundo"
	add_child(_som)
	ligar()


func _process(delta: float) -> void:
	if not _ligado:
		return
	_tela.emission_energy_multiplier = move_toward(
		_tela.emission_energy_multiplier, 0.12, delta * 3.0)
	_traco.scale.y = move_toward(_traco.scale.y, 1.0, delta * 90.0)
	var jogador: Node3D = get_tree().get_first_node_in_group(&"jogador")
	if jogador != null and jogador.global_position.distance_to(global_position) < PERTO:
		queimar()
		return
	_espera -= delta
	if _espera <= 0.0:
		_tela.emission_energy_multiplier = 0.7
		_traco.scale.y = 16.0
		_som.stream = Sons.obter(&"bipe")
		_som.play()
		# Batida irregular: às vezes falha, às vezes dispara.
		_espera = [0.45, 0.8, 0.95, 1.6].pick_random()


func ligar() -> void:
	_ligado = true
	_traco.visible = true


func queimar() -> void:
	if not _ligado:
		return
	_ligado = false
	_som.stream = Sons.obter(&"bipe_final")
	_som.play()
	_traco.scale.y = 1.0
	var animacao: Tween = create_tween()
	animacao.tween_property(_tela, ^"emission_energy_multiplier", 0.0, 1.4)
	animacao.tween_callback(_traco.hide)
