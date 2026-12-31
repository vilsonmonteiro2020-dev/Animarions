class_name Fogo
extends Node3D
## Poça de fogo do molotov. Queima quem pisa nela; o zumbi sai em chamas e ainda arde um pouco.

const RAIO: float = 2.2
const DURA: float = 9.0
const DURA_NA_CHUVA: float = 5.5
const ARDE: float = 4.0
const INTERVALO: float = 0.5
const DANO_NO_JOGADOR: float = 7.0
const QUEIMA: DadosArma = preload("res://combate/fogo.tres")
const CHAMA: Shader = preload("res://combate/chama.gdshader")

## Quanto tempo cada um ainda queima, e a chama presa nele.
var _ardendo: Dictionary[Alvo, float] = {}
var _chamas: Dictionary[Alvo, CPUParticles3D] = {}
var _dura: float = DURA
var _tempo: float = 0.0
var _pulso: float = 0.0
var _luz: OmniLight3D
var _poca: CPUParticles3D
var _fumaca: CPUParticles3D
var _som: AudioStreamPlayer3D


static func acender(pai: Node, onde: Vector3) -> Fogo:
	var novo: Fogo = Fogo.new()
	pai.add_child(novo)
	novo.global_position = onde
	return novo


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima != null and clima.chovendo() and clima.fora > 0.5:
		_dura = DURA_NA_CHUVA
	_poca = _labareda(34, RAIO * 0.85, 0.85, 0.9)
	add_child(_poca)
	_fumaca = EfeitosTiro.nuvem(14, 2.8, Color(0.13, 0.13, 0.14, 0.13), 0.55, 1.5, 0.7)
	_fumaca.one_shot = false
	_fumaca.explosiveness = 0.0
	_fumaca.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fumaca.emission_sphere_radius = RAIO * 0.5
	_fumaca.direction = Vector3.UP
	_fumaca.position.y = 0.8
	add_child(_fumaca)
	_fumaca.emitting = true
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.55, 0.20)
	_luz.omni_range = 9.0
	_luz.position.y = 0.9
	add_child(_luz)
	_som = AudioStreamPlayer3D.new()
	_som.bus = &"Mundo"
	_som.stream = Sons.obter(&"fogo")
	_som.max_distance = 28.0
	add_child(_som)
	_som.play()


func aceso() -> bool:
	return _tempo < _dura


func _physics_process(delta: float) -> void:
	_tempo += delta
	var forca: float = 1.0 - smoothstep(_dura - 1.6, _dura, _tempo)
	_luz.light_energy = (1.7 + 0.5 * sin(_tempo * 17.0) + 0.3 * sin(_tempo * 41.0)) * maxf(forca, 0.0)
	_som.volume_db = linear_to_db(maxf(forca, 0.01)) - 4.0
	if not aceso() and _poca.emitting:
		_poca.emitting = false
		_fumaca.emitting = false
	_pulso -= delta
	if _pulso <= 0.0:
		_pulso = INTERVALO
		_queimar()
	for alvo: Alvo in _chamas:
		_chamas[alvo].global_position = alvo.global_position + Vector3.UP * lerpf(0.9, 0.2, alvo.quanto_caido())
	if _tempo > _dura + 3.0 and _ardendo.is_empty():
		queue_free()


func _queimar() -> void:
	if aceso():
		for no: Node in get_tree().get_nodes_in_group(&"alvo"):
			var alvo: Alvo = no
			if not alvo.morto() and alvo.is_visible_in_tree() and _dentro(alvo.global_position):
				_ardendo[alvo] = ARDE
		var jogador: Jogador = get_tree().get_first_node_in_group(&"jogador") as Jogador
		if jogador != null and _dentro(jogador.global_position) and not jogador.sobrevivencia.morto():
			jogador.sobrevivencia.ferir(DANO_NO_JOGADOR, &"MORTE_FOGO")
			Entrada.vibrar(60, 0.5)
	for alvo: Alvo in _ardendo.keys():
		if not _chamas.has(alvo):
			_chamas[alvo] = _labareda(12, 0.28, 0.45, 0.7)
			add_child(_chamas[alvo])
		_ardendo[alvo] -= INTERVALO
		if not alvo.morto():
			alvo.levar_golpe(QUEIMA.dano, QUEIMA, global_position, Alvo.Parte.TRONCO, get_tree().get_first_node_in_group(&"jogador") as Node3D)
		if _ardendo[alvo] <= 0.0:
			_ardendo.erase(alvo)
			_chamas[alvo].queue_free()
			_chamas.erase(alvo)


func _dentro(lugar: Vector3) -> bool:
	return absf(lugar.y - global_position.y) < 1.2 and Vector2(
		lugar.x - global_position.x, lugar.z - global_position.z).length() < RAIO


static func _labareda(quantas: int, raio: float, tamanho: float, vida: float) -> CPUParticles3D:
	var fogo: CPUParticles3D = CPUParticles3D.new()
	fogo.amount = quantas
	fogo.lifetime = vida
	fogo.preprocess = 0.2
	fogo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fogo.emission_box_extents = Vector3(raio * 0.8, 0.04, raio * 0.8)
	fogo.direction = Vector3.UP
	fogo.spread = 10.0
	fogo.gravity = Vector3(0.0, 1.2, 0.0)
	fogo.initial_velocity_min = 0.3
	fogo.initial_velocity_max = 0.9
	fogo.scale_amount_min = 0.55
	fogo.scale_amount_max = 1.15
	var murcha: Curve = Curve.new()
	murcha.add_point(Vector2(0.0, 0.35))
	murcha.add_point(Vector2(0.25, 1.0))
	murcha.add_point(Vector2(1.0, 0.1))
	fogo.scale_amount_curve = murcha
	fogo.lifetime_randomness = 0.4
	var rampa: Gradient = Gradient.new()
	rampa.colors = [Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 0.6, 0.4, 0.0)]
	rampa.offsets = [0.0, 0.15, 1.0]
	fogo.color_ramp = rampa
	fogo.anim_offset_max = 1.0
	var folha: QuadMesh = QuadMesh.new()
	folha.size = Vector2(tamanho * 0.75, tamanho * 1.35)
	folha.center_offset.y = tamanho * 0.45
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = CHAMA
	tinta.set_shader_parameter(&"manchas", Feridas.MANCHAS)
	folha.material = tinta
	fogo.mesh = folha
	fogo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fogo
