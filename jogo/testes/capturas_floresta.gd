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
	await _olhar("30_inicio", _jogador.global_position, Vector3(-15.0, 0.0, 32.0))
	await _enfileirar("31_fila", Zumbi.Estado.PARADO, 2.7)
	await _enfileirar("32_cacando", Zumbi.Estado.PERSEGUINDO, 2.9)
	await _enfileirar("40_rosto", Zumbi.Estado.PARADO, 1.0)
	await _enfileirar("41_bote", Zumbi.Estado.ATACANDO, 1.5)
	await _enfileirar("42_costas", Zumbi.Estado.PARADO, 2.7, PI)
	await _enfileirar("43_rosto_mulher", Zumbi.Estado.PARADO, 1.0, 0.0, 1)
	await _bater("44_cano", "cano")
	await _bater("45_faca", "faca_cozinha")
	await _bater("46_soco", "")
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
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


## Põe os quatro zumbis lado a lado, parados na pose pedida, a esta distância do jogador.
func _enfileirar(nome: String, estado: Zumbi.Estado, longe: float, giro: float = 0.0, meio: int = 0) -> void:
	if not _quer(nome):
		return
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	var lado: Vector3 = rumo.cross(Vector3.UP)
	var linha: float = 0.0 if longe < 2.0 else 1.5
	for indice: int in 4:
		var zumbi: Zumbi = _floresta.horda.zumbis[indice]
		zumbi.set_physics_process(false)
		zumbi.global_position = centro + rumo * longe + lado * ((indice - meio) * 1.0 - linha)
		zumbi.rotation.y = atan2(rumo.x, rumo.z) + giro
		zumbi.estado = estado
		zumbi._tempo = zumbi.dados.duracao - zumbi.dados.preparo
		zumbi.velocity = Vector3.ZERO if estado != Zumbi.Estado.PERSEGUINDO else rumo * -1.2
		zumbi.reset_physics_interpolation()
	_jogador.sobrevivencia.process_mode = Node.PROCESS_MODE_DISABLED
	await _olhar(nome, centro, centro + rumo)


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


## O instante em que o golpe chega.
func _bater(nome: String, arma: String) -> void:
	if not _quer(nome):
		return
	_jogador.inventario.equipados.erase(DadosItem.Lugar.MAO)
	if arma != "":
		_jogador.inventario.equipados[DadosItem.Lugar.MAO] = PilhaItem.new(load("res://itens/dados/%s.tres" % arma) as DadosItem)
	await _enfileirar(nome, Zumbi.Estado.ATORDOADO, 1.25)
	for quadro: int in 60:
		await get_tree().process_frame
	_jogador.combate.atacar()
	for tick: int in roundi(_jogador.combate.arma.duracao * _jogador.combate.arma.momento * 60.0):
		await get_tree().physics_frame
	await _salvar(nome)
