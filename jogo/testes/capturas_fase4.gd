extends TesteBase
## Fotos da Fase 4: caixas e bancada no mapa, telas, controles, arremesso e fogo.
## Uso: godot --path . --fixed-fps 60 res://testes/capturas_fase4.tscn -- --toque --pasta=/caminho --lugar=floresta|hospital

const TRAJE: Array[String] = ["mascara_beisebol", "gola_kevlar", "jaqueta_couro", "protetor_braco", "luvas_taticas", "perneiras_couro"]

var _pasta: String = "user://capturas"


func _ready() -> void:
	var lugar: String = "floresta"
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--lugar="):
			lugar = argumento.trim_prefix("--lugar=")
	DirAccess.make_dir_recursive_absolute(_pasta)
	await _preparar(load("res://mundo/%s/%s.tscn" % [lugar, lugar]) as PackedScene)
	Configuracoes.definir(&"ajuste_automatico", false)
	for zumbi: Node in get_tree().get_nodes_in_group(&"zumbi"):
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	if lugar == "hospital":
		await _hospital()
	else:
		await _floresta()
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


func _hospital() -> void:
	(_area as Hospital).abertura.pular()
	_equipar("lanterna_na_pistola")
	await _olhar("50_garagem", Vector3(20.6, 0.05, 9.6), Vector3(19.6, 0.8, 12.6))
	await _olhar("51_armario", Vector3(25.4, 0.05, 8.6), Vector3(27.7, 1.0, 9.2))
	await _olhar("52_viatura", Vector3(55.6, 0.05, 23.6), Vector3(53.0, 0.5, 20.6))
	await _olhar("53_balcao", Vector3(34.0, 0.05, 11.6), Vector3(31.4, 0.4, 9.4))


func _floresta() -> void:
	(_area as Floresta).horda.set_physics_process(false)
	await _olhar("60_acampamento", Vector3(9.2, 0.2, 24.4), Vector3(6.4, 0.4, 19.8))
	for id: String in TRAJE:
		_jogador.inventario.adicionar(_nova(id))
	for id: String in ["silenciador", "mira_ponto", "revolver", "taco", "cachecol", "colete_tatico", "despertador"]:
		_jogador.inventario.pilhas.append(_nova(id))
	for id: String in ["sucata", "fita", "pano", "madeira", "pecas", "municao_pistola", "molotov"]:
		_jogador.inventario.pilhas.append(PilhaItem.new(_item(id), 5))
	for id: String in TRAJE:
		_jogador.inventario.equipar(_jogador.inventario.pilhas.filter(func(p: PilhaItem) -> bool: return p.item.id == StringName(id))[0])
	_equipar("pistola")
	await _olhar("61_controles", Vector3(9.2, 0.2, 24.4), Vector3(14.0, 1.2, 30.0))
	_interface.inventario.mostrar()
	await _salvar("62_mochila")
	_interface.inventario._trocar_aba(TelaInventario.Aba.TRAJE)
	await _salvar("63_traje")
	_interface.inventario.fechar()
	(_area.get_node(^"Bancada") as Bancada).interagir(_jogador)
	for aba: int in TelaBancada.Aba.size():
		_interface.bancada._trocar_aba(aba)
		await _salvar("64_bancada%d" % aba)
	_interface.bancada.fechar()
	_equipar("molotov")
	Input.action_press(&"mirar")
	await _olhar("65_curva", Estrada.ponto(0.27) + Vector3.UP * 0.2, Estrada.ponto(0.30) + Vector3.UP)
	Input.action_release(&"mirar")
	Fogo.acender(_area, Estrada.ponto(0.288) + Vector3.UP * 0.1)
	# Fumaça e fogo só andam em quadro desenhado.
	for quadro: int in 90:
		await RenderingServer.frame_post_draw
	await _olhar("66_fogo", Estrada.ponto(0.27) + Vector3.UP * 0.2, Estrada.ponto(0.30))


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _nova(id: String) -> PilhaItem:
	var pilha: PilhaItem = PilhaItem.new(_item(id))
	pilha.durabilidade = 72.0
	pilha.municao = pilha.capacidade()
	return pilha


func _equipar(id: String) -> void:
	var pilha: PilhaItem = _nova("pistola" if id == "lanterna_na_pistola" else id)
	if id == "lanterna_na_pistola":
		pilha.pecas.append(_nova("lanterna"))
		_jogador.tiro.lanterna = true
	_jogador.inventario.equipados[DadosItem.Lugar.MAO] = pilha
	_jogador.inventario.mudou.emit()


func _olhar(nome: String, de: Vector3, para: Vector3) -> void:
	await _levar(de, atan2(-(para.x - de.x), -(para.z - de.z)))
	_jogador.camera.inclinacao = -0.12
	await _salvar(nome)


## Fora da foto o jogo anda sem desenhar: é o que mais demora sem placa de vídeo. Precisa de --fixed-fps.
func _salvar(nome: String) -> void:
	RenderingServer.render_loop_enabled = false
	await _quadros(40)
	RenderingServer.render_loop_enabled = true
	for quadro: int in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_pasta.path_join(nome + ".jpg"), 0.92)
	print("%s: %d chamadas, %d triângulos" % [nome, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
