extends Node
## Fotos da Fase 3. Uso: xvfb-run godot ... res://testes/capturas_fase3.tscn -- --pasta=/caminho --so=60,61
## 60 a 69 no hospital, 70 a 79 na floresta.

const TIPOS: Array[String] = ["corredor", "gritador", "blindado", "rastejante", "lento"]

var _pasta: String = "user://capturas"
var _so: String = ""
var _area: Node3D
var _jogador: Jogador
var _horda: Horda
var _hospital: Hospital
## Os lugares do hospital são medidos a partir dele.
var _base: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=")
	DirAccess.make_dir_recursive_absolute(_pasta)
	Configuracoes.caminho = "user://opcoes_fotos_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", 1)
	Entrada.dispositivo = Entrada.Dispositivo.TOQUE
	var floresta: bool = _so.to_int() >= 70
	var cena: String = "res://mundo/floresta/floresta.tscn" if floresta else "res://mundo/cidade/cidade.tscn"
	Partida.caminho = ""
	Partida.nova()
	_area = (load(cena) as PackedScene).instantiate()
	add_child(_area)
	_jogador = _area.get_node(^"Jogador")
	_horda = _area.get_node(^"%Horda")
	if not floresta:
		_hospital = (_area as Cidade).hospital
		_base = _hospital.global_transform
		_hospital.abertura.pular()
		(_area as Cidade).interface.visao.desfoque = 0.0
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.fraqueza = 0.0
	await _esperar(6)
	_horda.set_physics_process(false)
	match _so:
		"60":
			await _foto(Vector3(9.3, 0.1, 1.2), Vector3(12.9, 0.7, 2.2))
		"61":
			await _tipos(Vector3(37.0, 0.1, 10.5), Vector3(37.0, 0.0, 6.6), 0.95)
		"62":
			await _agarrao()
		"63":
			await _esconder(^"Corredor/ArmarioVestiario", Vector3(3.0, 0.1, 0.9))
		"64":
			await _esconder(^"Enfermaria/SobACama2", Vector3(15.5, 0.1, -2.6))
		"68":
			RedeEletrica.de(_hospital).ligada = true
			await _foto(Vector3(20.0, 0.1, 5.4), Vector3(14.9, 1.1, 9.0))
		"69":
			await _foto(Vector3(3.4, 0.1, 0.8), Vector3(2.0, 1.0, 2.6))
		"58":
			await _rosto("blindado")
		"59":
			await _rosto("gritador")
		"57":
			await _rosto("corredor")
		"56":
			await _rosto("rastejante")
		"70":
			await _perto_de("Veiculo_carro_popular", 4.6, 0.7)
		"71":
			await _perto_de("Veiculo_viatura", 5.0, 0.6)
		"72":
			await _perto_de("Veiculo_moto_viagem", 3.2, 0.8)
		"73":
			await _perto_de("Veiculo_picape_velha", 5.4, -0.6)
		"74":
			await _perto_de("Veiculo_moto_custom", 3.0, -0.9)
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


func _esperar(quantos: int) -> void:
	# Só desenha os últimos quadros: muito mais rápido sem placa de vídeo. Exige --fixed-fps 60.
	# Tirar isto se o jogo passar a usar partículas na placa de vídeo.
	for vez: int in quantos:
		RenderingServer.render_loop_enabled = vez >= quantos - 5
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true


func _foto(de: Vector3, alvo: Vector3, espera: int = 60) -> void:
	alvo = _base * alvo
	_jogador.global_position = _base * de
	_jogador.reset_physics_interpolation()
	await _esperar(2)
	var ate: Vector3 = alvo - _jogador.global_position - Vector3.UP * _jogador.altura_dos_olhos()
	_jogador.camera.guinada = atan2(-ate.x, -ate.z)
	_jogador.camera.inclinacao = atan2(ate.y, Vector2(ate.x, ate.z).length())
	await _esperar(espera)
	await _salvar()


func _salvar() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_pasta, _so])
	print("desenhos ", _so, " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _novo(tipo: DadosZumbi, lugar: Vector3, estado: Zumbi.Estado, indice: int = 0) -> Zumbi:
	var ficha: Horda.Ficha = Horda.Ficha.new()
	ficha.lugar = _base * lugar
	ficha.tipo = tipo
	ficha.aparencia = tipo.aparencias[indice % tipo.aparencias.size()]
	ficha.estado = estado
	ficha.vida = tipo.vida
	_horda._dar_corpo(ficha)
	return ficha.zumbi


func _tipos(de: Vector3, centro: Vector3, passo: float) -> void:
	for zumbi: Zumbi in _horda.zumbis:
		zumbi.global_position.y = -60.0
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	for i: int in TIPOS.size():
		var lugar: Vector3 = centro + Vector3((i - 2) * passo, 0.05, 0.9 if TIPOS[i] == "rastejante" else 0.0)
		var zumbi: Zumbi = _novo(load("res://zumbis/%s.tres" % TIPOS[i]) as DadosZumbi, lugar, Zumbi.Estado.PARADO)
		zumbi.rotation.y = PI
		zumbi.jogador = null
		zumbi.set_physics_process(false)
		if TIPOS[i] == "gritador":
			zumbi.estado = Zumbi.Estado.GRITANDO
	await _foto(de, centro + Vector3.UP * 0.95)


func _rosto(nome: String) -> void:
	for zumbi: Zumbi in _horda.zumbis:
		zumbi.global_position.y = -60.0
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	var centro: Vector3 = Vector3(37.0, 0.05, 6.0)
	for i: int in 3:
		var zumbi: Zumbi = _novo(load("res://zumbis/%s.tres" % nome) as DadosZumbi, centro + Vector3((i - 1) * 1.1, 0.0, 0.0), Zumbi.Estado.PARADO)
		zumbi.rotation.y = PI + (i - 1) * 1.2
		zumbi.jogador = null
		zumbi.set_physics_process(false)
	(_area as Cidade).interface.visible = false
	_jogador.camera.maos.scale = Vector3.ONE * 0.001
	await _foto(centro + Vector3(0.0, 0.1, 1.9), centro + Vector3.UP * (0.4 if nome == "rastejante" else 1.0))


func _agarrao() -> void:
	_jogador.global_position = _base * Vector3(4.6, 0.1, 1.5)
	var zumbi: Zumbi = _novo(load("res://zumbis/lento.tres") as DadosZumbi, Vector3(5.45, 0.1, 1.5), Zumbi.Estado.PERSEGUINDO)
	zumbi.rotation.y = PI * 0.5
	await _esperar(5)
	_jogador.agarrao._folga = 0.0
	zumbi.agarrar()
	for vez: int in 9:
		await _esperar(4)
		_jogador.agarrao.progresso = 0.55
	await _salvar()


func _esconder(caminho: NodePath, onde_zumbi: Vector3) -> void:
	var lugar: Esconderijo = _hospital.get_node(caminho)
	_jogador.global_position = lugar.to_global(Vector3(0.0, 0.05, 1.2))
	await _esperar(8)
	if not _so == "63":
		(_hospital.get_node(^"Corredor/Porta3") as Porta)._mover(_jogador, 0.0)
	_novo(load("res://zumbis/lento.tres") as DadosZumbi, onde_zumbi, Zumbi.Estado.PARADO, 2).rotation.y = 0.8
	lugar.interagir(_jogador)
	await _esperar(70)
	await _salvar()


func _perto_de(nome: String, longe: float, giro: float) -> void:
	var carro: Veiculo = _area.get_node(nome)
	var de: Vector3 = carro.global_position - carro.global_basis.z.rotated(Vector3.UP, giro) * longe
	de.y = (_area.get_node(^"Terreno") as Terreno).altura(Vector2(de.x, de.z)) + 0.1
	await _foto(de, carro.global_position + Vector3.UP * 0.7)
