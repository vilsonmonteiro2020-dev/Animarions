extends Node
## Fotos do hospital, para conferir o visual sem abrir o editor.
## Uso: godot --path . --fixed-fps 60 res://testes/capturas_fase2.tscn -- --toque --pasta=/caminho --so=01,08 --qualidade=2

var _pasta: String = "user://capturas"
var _qualidade: int = Graficos.Qualidade.MEDIA
var _so: PackedStringArray = []
var _hospital: Hospital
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
	Partida.caminho = ""
	Partida.nova()
	var cidade: Cidade = (load("res://mundo/cidade/cidade.tscn") as PackedScene).instantiate()
	cidade.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cidade)
	_hospital = cidade.hospital
	_jogador = cidade.jogador
	_interface = cidade.interface
	if _quer("01"):
		cidade.acampamento.abertura._animacao.custom_step(8.6)
		await _salvar("01_abertura")
	cidade.acampamento.abertura.pular()
	_jogador.global_position = _hospital.to_global(Vector3(2.9, 0.02, -4.4))
	cidade.carregador.montar_agora()
	await _foto("02_quarto", Vector2(4.9, -1.2), 0.75)
	_interface.visao.desfoque = 0.0
	await _foto("03_corredor", Vector2(1.5, 1.5), -PI * 0.5)
	await _foto("04_enfermaria", Vector2(18, -1.0), 0.0, true)
	await _foto("05_barricada", Vector2(20.8, 1.6), -PI * 0.5)
	await _foto("06_cozinha", Vector2(34, -1.0), -0.6)
	await _foto("07_necroterio", Vector2(5, 4.2), PI, true)
	RedeEletrica.de(_hospital).ligada = true
	await _foto("08_garagem", Vector2(19, 5.0), PI - 0.5, true)
	await _foto("09_recepcao", Vector2(36, 4.5), PI)
	await _foto("10_farmacia", Vector2(30, -1.0), 0.5)
	await _foto("11_saida", Vector2(37, 11.0), PI)
	await _foto("18_entrada", Vector2(38.5, 24.0), 0.1, true)
	await _foto("20_ambulancia", Vector2(18.5, 5.2), PI + 0.8)
	await _foto("16_enfermaria_luz", Vector2(18, -1.0), 0.0)
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	corpo.levar_mordida()
	corpo.vida = 22.0
	await _foto("12_ferido", Vector2(17.1, -4.0), 0.0)
	for entrada: ItemQuantidade in (_hospital.get_node(^"Cozinha/Geladeira") as Recipiente).conteudo:
		_jogador.inventario.adicionar(PilhaItem.new(entrada.item, entrada.quantidade, entrada.idade_horas * 60.0))
	_interface.inventario.mostrar(_hospital.get_node(^"Cozinha/Despensa") as Recipiente)
	_interface.inventario._selecionar(_jogador.inventario.pilhas[0])
	await _salvar("13_itens")
	_interface.inventario._trocar_aba(TelaInventario.Aba.SAUDE)
	await _salvar("14_saude")
	_interface.inventario.fechar()
	var documento: Documento = _hospital.get_node(^"Quarto/Doc_ficha_rasgada")
	_interface.documento.mostrar(documento.dados)
	await _salvar("15_documento")
	_interface.documento.hide()
	_interface.menu._abrir(MenuPausa.Tela.OPCOES)
	await _salvar("21_opcoes")
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


func _quer(nome: String) -> bool:
	return _so.is_empty() or _so.has(nome.left(2))


func _foto(nome: String, posicao: Vector2, guinada: float, terceira: bool = false) -> void:
	if not _quer(nome):
		return
	_jogador.global_position = _hospital.to_global(Vector3(posicao.x, 0.02, posicao.y))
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
