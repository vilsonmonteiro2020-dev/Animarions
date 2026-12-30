class_name Clima
extends Node3D
## Tempestade: chuva, respingos, chão molhado, neblina, relâmpagos e os sons.
##
## Dentro do prédio a chuva só se ouve abafada; perto do portão aberto, tudo chega aos poucos.

const FORMA_CHUVA: Shader = preload("res://mundo/clima/chuva.gdshader")
const FORMA_RESPINGOS: Shader = preload("res://mundo/clima/respingos.gdshader")

@export var dados: DadosClima
@export var ambiente: WorldEnvironment
@export var sol: DirectionalLight3D
@export var exterior: Comodo
@export var raio: DirectionalLight3D
@export var portao: PortaoEletrico
@export var chao: ShaderMaterial
## Onde o prédio acaba e o céu começa (eixo z).
@export var frente_do_predio: float = 13.2
## Mapa sem prédio nenhum: chove em todo lugar.
@export var sempre_fora: bool = false
## Velocidade dos pingos (m/s). O lado inclina os riscos, como vento.
@export var queda: Vector3 = Vector3(1.6, -15.0, 0.7)

## 0 = dentro do prédio, 1 = na rua.
var fora: float = 0.0

var _chuva: MeshInstance3D
var _respingos: MeshInstance3D
var _som: AudioStreamPlayer
var _trovao: AudioStreamPlayer
var _espera: float = 7.0
var _clarao: float = 0.0
var _energia_sol: float = 1.0


func _ready() -> void:
	add_to_group(&"clima")
	_chuva = _criar_camada(FORMA_CHUVA)
	_respingos = _criar_camada(FORMA_RESPINGOS)
	_som = _criar_som(&"chuva")
	_trovao = _criar_som(&"trovao")
	_energia_sol = sol.light_energy
	raio.light_energy = 0.0
	raio.visible = false
	(_chuva.material_override as ShaderMaterial).set_shader_parameter(&"queda", queda)
	if sempre_fora:
		fora = 1.0
	Configuracoes.mudou.connect(_aplicar)
	_aplicar()


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	fora = move_toward(fora, _quanto_fora(camera.global_position), delta * 1.2)
	var vento_e_agua: float = fora
	var ceu: Environment = ambiente.environment
	ceu.fog_density = lerpf(dados.neblina_dentro, dados.neblina_fora, vento_e_agua)
	ceu.fog_light_color = dados.cor_dentro.lerp(dados.cor_fora, vento_e_agua)
	ceu.fog_height_density = dados.rasteira * vento_e_agua
	ceu.ambient_light_energy = (lerpf(dados.ambiente_dentro, dados.ambiente_fora, vento_e_agua)
		+ _clarao * 0.9 * vento_e_agua)
	_som.volume_db = lerpf(dados.volume_dentro_db, dados.volume_fora_db, sqrt(vento_e_agua))
	# De dentro, com o pátio escondido, o sol não ilumina nada: nem se calcula.
	# Sem sombras ele atravessaria as paredes, então só acende conforme se sai.
	sol.light_energy = _energia_sol * (1.0 if sol.shadow_enabled else vento_e_agua)
	sol.visible = (exterior == null or exterior.mostrando()) and sol.light_energy > 0.01
	_relampejar(delta)
	Sons.ambientar(fora, 0.0)


## Dispara um relâmpago agora. O trovão chega depois, conforme a distância.
func trovejar() -> void:
	var animacao: Tween = create_tween()
	animacao.tween_property(self, ^"_clarao", 1.0, 0.05)
	animacao.tween_property(self, ^"_clarao", 0.25, 0.09)
	animacao.tween_property(self, ^"_clarao", 0.8, 0.05)
	animacao.tween_property(self, ^"_clarao", 0.0, 0.5)


func chovendo() -> bool:
	return _chuva.visible


## Luz do céu sobre quem está na rua, de 0 a 1. Usada para saber quanto o jogador aparece.
func claridade() -> float:
	return 0.15 if TempoJogo.noite() else 0.6


## Quanto o tempo encurta a visão dos zumbis. 1 = nada.
func fator_visao() -> float:
	return 1.0


## Quanto sobra do alcance de cada barulho na rua.
func fator_som() -> float:
	return Barulho.ABAFA_CHUVA if chovendo() else 1.0


## Quanta névoa rasteira há na rua, de 0 a 1.
func quanta_nevoa() -> float:
	return 0.4


func _relampejar(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0 and chovendo():
		_espera = randf_range(dados.intervalo_minimo, dados.intervalo_maximo)
		if Configuracoes.obter_bool(&"relampagos"):
			trovejar()
		get_tree().create_timer(randf_range(0.5, 2.6), false).timeout.connect(_soar_trovao)
	raio.visible = _clarao > 0.01 and fora > 0.0
	raio.light_energy = _clarao * dados.energia_raio
	if raio.visible or (_chuva.material_override as ShaderMaterial).get_shader_parameter(&"clarao") != 0.0:
		var valor: float = _clarao if raio.visible else 0.0
		(_chuva.material_override as ShaderMaterial).set_shader_parameter(&"clarao", valor)
		chao.set_shader_parameter(&"clarao", valor)


func _soar_trovao() -> void:
	_trovao.volume_db = lerpf(-15.0, -2.0, fora) + randf_range(-4.0, 0.0)
	_trovao.pitch_scale = randf_range(0.8, 1.1)
	_trovao.play()


## Na rua é 1. Dentro, só conta com o portão aberto e a câmera perto dele.
func _quanto_fora(ponto: Vector3) -> float:
	if sempre_fora or ponto.z > frente_do_predio:
		return 1.0
	if portao == null or not portao.aberto:
		return 0.0
	return 0.55 * clampf(1.0 - ponto.distance_to(portao.global_position) / 9.0, 0.0, 1.0)


func _aplicar() -> void:
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, dados.riscos.size() - 1)
	var chove: bool = Configuracoes.obter_bool(&"chuva_forte")
	_chuva.visible = chove
	_respingos.visible = chove and dados.respingos[qualidade] > 0
	_chuva.mesh = criar_gotas(dados.riscos[qualidade], Vector3(22.0, 11.0, 22.0))
	if _respingos.visible:
		_respingos.mesh = criar_gotas(dados.respingos[qualidade], Vector3(18.0, 1.0, 18.0))
	chao.set_shader_parameter(&"pingando", 1.0 if chove and qualidade > 0 else 0.0)
	chao.set_shader_parameter(&"molhado", 1.0 if chove else 0.35)
	ambiente.environment.fog_enabled = Configuracoes.obter_bool(&"neblina")
	if chove and not _som.playing:
		_som.play()
	elif not chove:
		_som.stop()


func _criar_camada(forma: Shader) -> MeshInstance3D:
	var malha: MeshInstance3D = MeshInstance3D.new()
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = forma
	tinta.set_shader_parameter(&"clarao", 0.0)
	malha.material_override = tinta
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# O shader leva as gotas para perto da câmera; a Godot não tem como saber onde elas estão.
	if sempre_fora:
		tinta.set_shader_parameter(&"inicio_z", -10000.0)
		tinta.set_shader_parameter(&"marquise", Vector4.ZERO)
		malha.custom_aabb = AABB(Vector3(-200.0, -2.0, -200.0), Vector3(400.0, 30.0, 400.0))
	else:
		malha.custom_aabb = AABB(Vector3(0.0, -2.0, frente_do_predio), Vector3(75.0, 14.0, 30.0))
	# Fora do reflexo das poças, que tem câmera própria.
	malha.layers = 2
	add_child(malha)
	return malha


## Quadrados soltos: os quatro cantos guardam o mesmo ponto sorteado e o shader os abre.
static func criar_gotas(quantas: int, area: Vector3) -> ArrayMesh:
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = 11
	var pontos: PackedVector3Array = []
	var cantos: PackedVector2Array = []
	var indices: PackedInt32Array = []
	for gota: int in quantas:
		var ponto: Vector3 = Vector3(sorte.randf(), sorte.randf(), sorte.randf()) * area
		for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			pontos.append(ponto)
			cantos.append(canto)
		for indice: int in [0, 1, 2, 0, 2, 3]:
			indices.append(gota * 4 + indice)
	var partes: Array = []
	partes.resize(Mesh.ARRAY_MAX)
	partes[Mesh.ARRAY_VERTEX] = pontos
	partes[Mesh.ARRAY_TEX_UV] = cantos
	partes[Mesh.ARRAY_INDEX] = indices
	var malha: ArrayMesh = ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
	return malha


func _criar_som(nome: StringName) -> AudioStreamPlayer:
	var som: AudioStreamPlayer = AudioStreamPlayer.new()
	som.stream = Sons.obter(nome)
	som.bus = &"Mundo"
	add_child(som)
	return som
