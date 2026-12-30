extends TesteBase
## As opções de imagem, som e sensação: cada uma existe no menu, vem ligada e muda mesmo alguma coisa.

const OPCOES: Array[StringName] = [
	&"texturas_pbr", &"luz_dinamica", &"sombras", &"neblina_volumetrica", &"poeira", &"som_espacial",
	&"tremor_camera", &"campo_dinamico", &"borrao_movimento", &"pos_processamento",
]


func _ready() -> void:
	await _preparar_hospital()
	_hospital.abertura.pular()
	await _fisica(30)
	_sem_zumbis()
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.ALTA)
	_testar_menu()
	_testar_texturas()
	await _testar_ar()
	await _testar_camera()
	await _testar_borrao()
	await _testar_som()
	_terminar()


func _testar_menu() -> void:
	print("Opções")
	for chave: StringName in OPCOES:
		var texto: String = "OPCAO_" + String(chave).to_upper()
		_checar(Configuracoes.obter_bool(chave) and tr(texto) != texto, "%s vem ligada: %s" % [chave, tr(texto)])


func _testar_texturas() -> void:
	print("Texturas e sombras")
	var parede: StandardMaterial3D = load("res://mundo/cidade/materiais/reboco.tres")
	var mapa: Texture2D = parede.roughness_texture
	_checar(parede.normal_enabled and mapa != null and parede.ao_enabled, "a parede tem relevo, rugosidade e sombra miúda")
	Configuracoes.definir(&"texturas_pbr", false)
	_checar(not parede.normal_enabled and parede.roughness_texture == null, "dá para desligar")
	Configuracoes.definir(&"texturas_pbr", true)
	_checar(parede.normal_enabled and parede.roughness_texture == mapa, "e ligar de novo, igual ao que era")
	var graficos: Graficos = _area.get_node(^"%Graficos")
	Configuracoes.definir(&"sombras", false)
	_checar(not graficos.sol.shadow_enabled, "dá para desligar as sombras")
	Configuracoes.definir(&"sombras", true)
	_checar(graficos.sol.shadow_enabled, "e ligar de novo")


func _testar_ar() -> void:
	print("Névoa e poeira")
	var ar: ArVisivel = _area.find_children("*", "ArVisivel", true, false)[0]
	Configuracoes.definir(&"chuva_forte", false)
	await _levar(Vector3(37.0, 0.05, 17.0), 0.0)
	(_area as Cidade).clima.chuva = 0.0
	await _fisica(120)
	_checar(ar._nevoa.visible, "há véus de névoa na rua")
	_checar(ar._poeira.visible, "há poeira no ar")
	Configuracoes.definir(&"neblina_volumetrica", false)
	Configuracoes.definir(&"poeira", false)
	await _fisica(20)
	_checar(not ar._nevoa.visible and not ar._poeira.visible, "dá para desligar as duas")
	Configuracoes.definir(&"neblina_volumetrica", true)
	Configuracoes.definir(&"poeira", true)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.BAIXA)
	_checar(ar._nevoa.mesh == null, "na qualidade baixa os véus não pesam")
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.ALTA)


func _testar_camera() -> void:
	print("Tremor e campo de visão")
	var camera: CameraJogador = _jogador.camera
	await _fisica(60)
	_checar(camera._abalo == 0.0, "parado, a câmera não treme")
	var olhar: float = camera.guinada
	var campo: float = camera.lente.fov
	camera.abalar(0.8, 4.0)
	await _quadros(2)
	_checar(camera._tremer(0.0).length() > 0.0005, "um impacto treme a imagem")
	_checar(camera.lente.fov > campo + 1.5, "e abre o campo de visão")
	await _fisica(60)
	_checar(camera._abalo == 0.0 and absf(camera.lente.fov - campo) < 0.3, "tudo volta ao lugar em um segundo")
	_quase(camera.guinada, olhar, 0.0001, "e a mira não saiu do lugar")
	Configuracoes.definir(&"tremor_camera", false)
	Configuracoes.definir(&"campo_dinamico", false)
	camera.abalar(0.8, 4.0)
	_checar(camera._abalo == 0.0 and absf(camera._chute) < 0.01, "desligados, nada acontece")
	Configuracoes.definir(&"tremor_camera", true)
	Configuracoes.definir(&"campo_dinamico", true)


func _testar_borrao() -> void:
	print("Borrão de movimento")
	var visao: EfeitosVisao = _interface.visao
	await _quadros(10)
	_checar(not visao._camada_borrao.visible, "parado, não borra nem pesa")
	for vez: int in 6:
		_jogador.camera.guinada += 0.12
		await _fisica(1)
	await _quadros(1)
	_checar(visao._camada_borrao.visible and absf(visao._rastro.x) > absf(visao._rastro.y), "girando depressa, borra para o lado")
	await _quadros(20)
	_checar(not visao._camada_borrao.visible, "parou de girar, a imagem volta a ser nítida")


func _testar_som() -> void:
	print("Som espacial")
	var canal: int = AudioServer.get_bus_index(&"Mundo")
	var eco: AudioEffectReverb = AudioServer.get_bus_effect(canal, 1)
	var na_rua: float = eco.wet
	await _levar(Vector3(4.5, 0.05, -1.2), PI)
	await _fisica(120)
	_checar(AudioServer.is_bus_effect_enabled(canal, 1) and eco.wet > na_rua + 0.05, "dentro do hospital há mais eco que na rua")
	var voz: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	_area.add_child(voz)
	var olho: Vector3 = get_viewport().get_camera_3d().global_position
	# Do outro lado da parede do quarto, no corredor.
	voz.global_position = _base * Vector3(4.5, 1.5, 14.0)
	Sons.situar(voz)
	_checar(voz.attenuation_filter_cutoff_hz < 1000.0 and voz.volume_db < -5.0, "som atrás da parede chega abafado")
	voz.global_position = olho + Vector3.UP * 0.4
	Sons.situar(voz)
	_checar(voz.attenuation_filter_cutoff_hz > 5000.0, "sem parede no caminho, chega limpo")
	Configuracoes.definir(&"som_espacial", false)
	await _quadros(3)
	_checar(not AudioServer.is_bus_effect_enabled(canal, 1), "dá para desligar")
	Configuracoes.definir(&"som_espacial", true)
	voz.queue_free()
