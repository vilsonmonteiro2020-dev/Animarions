extends Node
## Fotos da floresta, para conferir o visual sem abrir o editor.
## Uso: godot --path . --fixed-fps 60 res://testes/capturas_floresta.tscn -- --toque --pasta=/caminho --so=01,08 --qualidade=2

const FLORESTA: PackedScene = preload("res://mundo/floresta/floresta.tscn")

var _pasta: String = "user://capturas"
var _qualidade: int = Graficos.Qualidade.MEDIA
var _so: PackedStringArray = []
var _floresta: Floresta
var _jogador: Jogador
var _interface: InterfaceJogo


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=").split(",")
		elif argumento.begins_with("--qualidade="):
			_qualidade = argumento.trim_prefix("--qualidade=").to_int()
	DirAccess.make_dir_recursive_absolute(_pasta)
	Configuracoes.caminho = "user://opcoes_capturas_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	# Sem placa de vídeo a foto é lenta e o jogo baixaria a qualidade sozinho.
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", _qualidade)
	_floresta = FLORESTA.instantiate()
	_floresta.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_floresta)
	_jogador = _floresta.jogador
	_interface = _floresta.interface
	# O aviso do começo ficaria em todas as fotos.
	_interface.hud.visible = false
	var jipe: Jipe = _floresta.jipe
	var rex: Vector3 = (_floresta.get_node(^"%TRex") as Node3D).global_position
	var raptor: Node3D = _floresta.get_node(^"%Raptor")
	await _olhar("30_inicio", _jogador.global_position, rex)
	await _olhar("31_trex", rex.lerp(Vector3.ZERO, 0.26), rex)
	await _olhar("32_raptor", raptor.to_global(Vector3(1.7, 0.0, 3.0)), raptor.global_position)
	jipe.jogador = null
	jipe.velocidade = jipe.rapidez
	jipe.volta = 0.2
	await _olhar("33_jipe_frente", Estrada.ponto(0.24) + Vector3(2.6, 0.0, -1.0), Estrada.ponto(0.205))
	jipe.volta = 0.2
	await _olhar("34_jipe_tras", Estrada.ponto(0.172), Estrada.ponto(0.21))
	await _olhar("35_pocas", Estrada.ponto(0.27), Estrada.ponto(0.31))
	await _olhar("36_mata", Vector3(2.0, 0.1, 2.0), Vector3(20.0, 0.0, 14.0))
	jipe.volta = 0.2
	await _olhar("37_jipe_lado", Estrada.ponto(0.225).move_toward(Vector3.ZERO, 6.5), Estrada.ponto(0.218))
	jipe.volta = 0.2
	await _olhar("38_borrifo", Estrada.ponto(0.185).move_toward(Vector3.ZERO, 2.6), Estrada.ponto(0.213))
	await _olhar("39_escamas", raptor.to_global(Vector3(0.9, 0.0, 0.75)), raptor.global_position)
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


func _olhar(nome: String, daqui: Vector3, para: Vector3) -> void:
	var rumo: Vector3 = para - daqui
	await _foto(nome, Vector2(daqui.x, daqui.z), atan2(-rumo.x, -rumo.z))


func _quer(nome: String) -> bool:
	return _so.is_empty() or _so.has(nome.left(2))


func _foto(nome: String, posicao: Vector2, guinada: float, terceira: bool = false) -> void:
	if not _quer(nome):
		return
	_jogador.global_position = Vector3(
		posicao.x, (_floresta.get_node(^"Terreno") as Terreno).altura(posicao) + 0.05, posicao.y)
	_jogador.reset_physics_interpolation()
	_jogador.camera.guinada = guinada
	_jogador.camera.inclinacao = -0.1
	if _jogador.camera.em_primeira_pessoa() == terceira:
		_jogador.camera.alternar()
	for tick: int in 24:
		await get_tree().physics_frame
	await _salvar(nome)


func _salvar(nome: String) -> void:
	if not _quer(nome):
		return
	for quadro: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("%s: %d desenhos, %d triângulos" % [nome,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_viewport().get_texture().get_image().save_png(_pasta.path_join(nome + ".png"))
