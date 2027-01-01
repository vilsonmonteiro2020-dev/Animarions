extends Node
## Toca efeitos curtos. Autoload "Sons".

const PASTA: String = "res://sons/%s.wav"
const VOZES: int = 8
## Sons com mais de uma gravação: porta_abre1, porta_abre2... Nunca sai a mesma duas vezes seguidas.
const VARIACOES: Dictionary[StringName, int] = {
	&"porta_abre": 3, &"porta_fecha": 4, &"porta_range": 2, &"porta_trancada": 3, &"destranca": 2, &"batida_porta": 3,
	&"gaveta_madeira_abre": 3, &"gaveta_madeira_fecha": 3, &"gaveta_metal_abre": 3, &"gaveta_metal_fecha": 3,
	&"armario_madeira_abre": 2, &"armario_madeira_fecha": 3, &"armario_metal_abre": 2, &"armario_metal_fecha": 2,
	&"geladeira_abre": 2, &"geladeira_fecha": 2, &"tampa_metal_abre": 2, &"roupa": 2, &"batida_carro": 2,
	&"tiro_pistola": 2, &"tiro_revolver": 2, &"tiro_escopeta": 2, &"tiro_rifle": 2, &"tiro_abafado": 2, &"arma_seca": 3,
	&"janela_quebra": 2, &"batida_corpo": 2, &"corpo_cai": 2,
	&"socorro_mulher": 3, &"socorro_homem": 3, &"dor_homem": 4, &"dor_mulher": 3, &"morte_homem": 2,
	&"passo_azulejo": 6, &"passo_concreto": 6, &"passo_lama": 6, &"passo_mato": 6, &"passo_agua": 5, &"passo_madeira": 5,
	&"vidro": 3, &"gemido": 5, &"zumbi_ataque": 4, &"zumbi_morre": 2, &"martelo": 4,
	&"ferrolho_pistola": 2, &"bomba": 2, &"cartucho": 2, &"tambor": 2,
}

var _interface: Array[AudioStreamPlayer] = []
var _mundo: Array[AudioStreamPlayer3D] = []
var _proxima_interface: int = 0
var _proxima_mundo: int = 0
var _ultima: Dictionary[StringName, int] = {}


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
	situar(voz, volume_db)
	voz.pitch_scale = randf_range(0.94, 1.06)
	voz.play()


## Diz de onde o som vem: o lado, a distância e se há parede no caminho, que tira o agudo e abafa.
func situar(voz: AudioStreamPlayer3D, volume_db: float = 0.0) -> void:
	var ligado: bool = Configuracoes.obter_bool(&"som_espacial")
	voz.panning_strength = 1.25 if ligado else 0.35
	var tapado: bool = false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if ligado and camera != null and voz.is_inside_tree():
		var de: Vector3 = camera.global_position
		var ate: Vector3 = voz.global_position
		if de.distance_squared_to(ate) > 4.0:
			# Para um pouco antes: a própria porta ou o chão embaixo do som não contam.
			var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(de, ate + (de - ate).normalized() * 0.6 + Vector3.UP * 0.25, 1)
			tapado = not camera.get_world_3d().direct_space_state.intersect_ray(raio).is_empty()
	voz.attenuation_filter_cutoff_hz = 900.0 if tapado else 7000.0
	voz.attenuation_filter_db = -30.0 if tapado else -18.0
	voz.volume_db = volume_db - (6.0 if tapado else 0.0)


## O eco do lugar: curto num cômodo, comprido no corredor do hospital, quase nada na rua, entre os prédios.
func ambientar(fora: float, no_fundo: float) -> void:
	var canal: int = AudioServer.get_bus_index(&"Mundo")
	var ligado: bool = Configuracoes.obter_bool(&"som_espacial")
	AudioServer.set_bus_effect_enabled(canal, 1, ligado)
	if not ligado:
		return
	var eco: AudioEffectReverb = AudioServer.get_bus_effect(canal, 1)
	eco.room_size = lerpf(lerpf(0.35, 0.72, no_fundo), 0.85, fora)
	eco.damping = lerpf(0.55, 0.85, fora)
	eco.wet = lerpf(lerpf(0.16, 0.24, no_fundo), 0.07, fora)


## Três marteladas, como quem prega de verdade: a última é a mais firme.
func martelar(volume_db: float = -4.0) -> void:
	for vez: int in 3:
		tocar(&"martelo", volume_db + vez * 1.5)
		await get_tree().create_timer(0.34, true).timeout


## Todas as gravações do nome estão na pasta?
func existe(nome: StringName) -> bool:
	if not VARIACOES.has(nome):
		return ResourceLoader.exists(PASTA % nome)
	for vez: int in VARIACOES[nome]:
		if not ResourceLoader.exists(PASTA % (nome + str(vez + 1))):
			return false
	return true


func obter(nome: StringName) -> AudioStream:
	var quantas: int = VARIACOES.get(nome, 0)
	if quantas == 0:
		return load(PASTA % nome)
	var vez: int = (_ultima.get(nome, randi() % quantas) as int + randi_range(1, quantas - 1)) % quantas
	_ultima[nome] = vez
	return load(PASTA % (nome + str(vez + 1)))


## Deixa o mundo abafado (1) ou normal (0), como na abertura.
func abafar(quanto: float) -> void:
	var canal: int = AudioServer.get_bus_index(&"Mundo")
	AudioServer.set_bus_effect_enabled(canal, 0, quanto > 0.01)
	var filtro: AudioEffectLowPassFilter = AudioServer.get_bus_effect(canal, 0)
	filtro.cutoff_hz = lerpf(9000.0, 350.0, sqrt(clampf(quanto, 0.0, 1.0)))
