class_name Jipe
extends AnimatableBody3D
## Jipe velho que dá voltas sozinho na estrada. Para quando há alguém na frente.

const FORMA_FEIXE: Shader = preload("res://mundo/floresta/feixe.gdshader")
const FORMA_BORRIFO: Shader = preload("res://mundo/floresta/borrifo.gdshader")
const GOTAS: Array[int] = [140, 420, 700]

@export var rapidez: float = 6.0
## Distância à frente em que freia (m).
@export var freio: float = 9.0
@export var raio_da_roda: float = 0.42
## Centro das quatro rodas e dos dois faróis, em relação ao carro. A frente é -z.
@export var rodas: Array[Vector3] = []
@export var farois: Array[Vector3] = []
@export var lente: Material
@export var jogador: Node3D
@export_range(0.0, 1.0) var volta: float = 0.0

var velocidade: float = 0.0

var _comprimento: float = 1.0
var _nos_das_rodas: Array[Node3D] = []
var _borrifo: MeshInstance3D
var _feixe: ShaderMaterial
var _motor: AudioStreamPlayer3D


func _ready() -> void:
	sync_to_physics = false
	_comprimento = 0.0
	for passo: int in Estrada.PASSOS:
		_comprimento += Estrada.ponto(float(passo) / Estrada.PASSOS).distance_to(
			Estrada.ponto(float(passo + 1) / Estrada.PASSOS))
	for no: Node in find_children("Roda*", "Node3D", true, false):
		_nos_das_rodas.append(no as Node3D)
	_acender_farois()
	_borrifo = MeshInstance3D.new()
	_borrifo.material_override = ShaderMaterial.new()
	(_borrifo.material_override as ShaderMaterial).shader = FORMA_BORRIFO
	_borrifo.custom_aabb = AABB(Vector3(-3.0, 0.0, -3.0), Vector3(6.0, 4.0, 12.0))
	_borrifo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_borrifo.layers = 2
	add_child(_borrifo)
	_motor = AudioStreamPlayer3D.new()
	_motor.stream = Sons.obter(&"gerador")
	_motor.bus = &"Mundo"
	_motor.max_distance = 45.0
	_motor.unit_size = 5.0
	add_child(_motor)
	_motor.play()
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()
	_posicionar()


func _physics_process(delta: float) -> void:
	var alvo: float = 0.0 if caminho_ocupado() else rapidez
	velocidade = move_toward(velocidade, alvo, delta * (9.0 if alvo == 0.0 else 2.0))
	volta = fposmod(volta + velocidade * delta / _comprimento, 1.0)
	_posicionar()
	for roda: Node3D in _nos_das_rodas:
		roda.rotate_object_local(Vector3.RIGHT, -velocidade * delta / raio_da_roda)
	(_borrifo.material_override as ShaderMaterial).set_shader_parameter(&"velocidade", velocidade)
	_motor.pitch_scale = 0.8 + velocidade * 0.09


## Há alguém na faixa por onde o jipe vai passar?
func caminho_ocupado() -> bool:
	if jogador == null:
		return false
	var perto: Vector3 = to_local(jogador.global_position)
	return absf(perto.x) < 2.2 and perto.z < 2.6 and perto.z > -freio


## O jipe em movimento está em cima deste lugar?
func atropela(lugar: Vector3) -> bool:
	var perto: Vector3 = to_local(lugar)
	return velocidade > 1.5 and absf(perto.x) < 1.35 and perto.z > -2.9 and perto.z < 2.2


func _posicionar() -> void:
	var aqui: Vector3 = Estrada.ponto(volta)
	var ali: Vector3 = Estrada.ponto(volta + 1.0 / _comprimento)
	var balanco: float = sin(volta * _comprimento * 1.9) * 0.012 * velocidade / maxf(rapidez, 0.1)
	look_at_from_position(aqui, ali, Vector3.UP.rotated((ali - aqui).normalized(), balanco))


func _acender_farois() -> void:
	_feixe = ShaderMaterial.new()
	_feixe.shader = FORMA_FEIXE
	var bojo: SphereMesh = SphereMesh.new()
	bojo.radius = 0.12
	bojo.height = 0.24
	bojo.radial_segments = 16
	bojo.rings = 8
	bojo.material = lente
	for lugar: Vector3 in farois:
		var vidro: MeshInstance3D = MeshInstance3D.new()
		vidro.mesh = bojo
		vidro.position = lugar + Vector3(0.0, 0.0, 0.09)
		vidro.scale.z = 0.5
		vidro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(vidro)
		var luz: SpotLight3D = SpotLight3D.new()
		luz.position = lugar
		luz.rotation.x = -0.07
		luz.light_color = Color(1.0, 0.87, 0.66)
		luz.light_energy = 6.0
		luz.spot_range = 26.0
		luz.spot_angle = 27.0
		luz.spot_angle_attenuation = 0.8
		luz.spot_attenuation = 0.9
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 60.0
		add_child(luz)
		var cone: MeshInstance3D = MeshInstance3D.new()
		cone.mesh = criar_cone(9.0, 0.09, 1.9)
		cone.material_override = _feixe
		cone.position = lugar
		cone.rotation.x = -0.05
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cone)


static func criar_cone(comprimento: float, inicio: float, fim: float) -> ArrayMesh:
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lados: int = 20
	for anel: int in 9:
		var parte: float = anel / 8.0
		for lado: int in lados + 1:
			var giro: float = TAU * lado / lados
			var volta_do_cone: Vector3 = Vector3(cos(giro), sin(giro), 0.0)
			construtor.set_normal(volta_do_cone)
			construtor.set_uv(Vector2(float(lado) / lados, parte))
			construtor.add_vertex(volta_do_cone * lerpf(inicio, fim, parte) + Vector3.FORWARD * comprimento * parte)
	for anel: int in 8:
		for lado: int in lados:
			var canto: int = anel * (lados + 1) + lado
			for indice: int in [canto, canto + 1, canto + lados + 2, canto, canto + lados + 2, canto + lados + 1]:
				construtor.add_index(indice)
	return construtor.commit()


func _ajustar() -> void:
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, GOTAS.size() - 1)
	_borrifo.visible = Configuracoes.obter_bool(&"chuva_forte")
	_feixe.set_shader_parameter(&"forca", 0.2 if Configuracoes.obter_bool(&"neblina") else 0.08)
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gota: int in GOTAS[qualidade]:
		var pneu: Vector3 = rodas[gota % rodas.size()] + Vector3(0.0, -raio_da_roda, raio_da_roda * 0.6)
		for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			construtor.set_uv(canto)
			construtor.set_uv2(Vector2(gota, 0.0))
			construtor.add_vertex(pneu)
	_borrifo.mesh = construtor.commit()
