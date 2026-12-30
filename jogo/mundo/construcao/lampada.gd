class_name Lampada
extends Node3D
## Luminária de teto: acende com a rede elétrica ou, se for de emergência, sempre.

enum Tipo { REDE, EMERGENCIA, FALHANDO }

const COR_REDE: Color = Color(0.82, 0.95, 0.86)
const COR_EMERGENCIA: Color = Color(1.0, 0.42, 0.24)

@export var tipo: Tipo = Tipo.REDE
@export var energia: float = 0.95
@export var alcance: float = 5.5
## Lâmpadas do mesmo circuito obedecem ao mesmo interruptor. Vazio = sempre ligada.
@export var circuito: StringName = &""

var _luz: OmniLight3D
var _material: StandardMaterial3D
var _interruptor_ligado: bool = true
var _espera: float = 0.0
var _piscadas: int = 0


func _ready() -> void:
	add_to_group(&"lampadas")
	var cor: Color = COR_EMERGENCIA if tipo == Tipo.EMERGENCIA else COR_REDE
	_luz = OmniLight3D.new()
	_luz.light_color = cor
	_luz.omni_range = alcance
	_luz.omni_attenuation = 1.3
	_luz.position.y = -0.15
	_luz.distance_fade_enabled = true
	_luz.distance_fade_begin = 22.0
	_luz.distance_fade_length = 6.0
	add_child(_luz)
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.7, 0.72, 0.7)
	_material.emission_enabled = true
	_material.emission = cor
	var forma: BoxMesh = BoxMesh.new()
	forma.size = Vector3(0.24, 0.12, 0.1) if tipo == Tipo.EMERGENCIA else Vector3(0.25, 0.06, 1.2)
	forma.material = _material
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	add_child(malha)
	set_process(tipo == Tipo.FALHANDO)
	RedeEletrica.de(self).mudou.connect(func(_ligada: bool) -> void: _atualizar())
	_atualizar()


func _process(delta: float) -> void:
	# Com a energia de volta, a lâmpada ruim para de piscar.
	if RedeEletrica.de(self).ligada:
		return
	_espera -= delta
	if _espera > 0.0:
		return
	_piscadas = randi_range(2, 6) * 2 if _piscadas == 0 else _piscadas - 1
	_brilhar(energia * 0.8 if _piscadas % 2 == 0 else 0.02)
	_espera = randf_range(0.03, 0.18) if _piscadas > 0 else randf_range(1.0, 4.0)


func alternar_circuito(ligado: bool) -> void:
	_interruptor_ligado = ligado
	_atualizar()


func acesa() -> bool:
	return _luz.light_energy > 0.1


func _atualizar() -> void:
	var tem_energia: bool = tipo != Tipo.REDE or RedeEletrica.de(self).ligada
	_brilhar(energia if tem_energia and _interruptor_ligado else 0.0)


func _brilhar(forca: float) -> void:
	_luz.light_energy = forca
	_luz.visible = forca > 0.0
	_material.emission_energy_multiplier = forca * 1.6
