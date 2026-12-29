extends Node
## Testa a Fase 1 de ponta a ponta, simulando dedos na tela.
## Termina com código 0 se tudo passou, 1 se algo falhou.

const AREA: PackedScene = preload("res://mundo/area_teste/area_teste.tscn")
const OPCOES_TESTE: String = "user://opcoes_teste.cfg"

var _area: Node3D
var _jogador: Jogador
var _interface: InterfaceJogo
var _controles: ControlesToque
var _falhas: int = 0
var _total: int = 0


func _ready() -> void:
	# Continua rodando com o jogo pausado, para testar os menus.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Configuracoes.caminho = OPCOES_TESTE
	DirAccess.remove_absolute(OPCOES_TESTE)
	Configuracoes.restaurar_padroes()
	_area = AREA.instantiate()
	_area.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_area)
	_jogador = _area.get_node(^"Jogador")
	_interface = _area.get_node(^"InterfaceJogo")
	_controles = _interface.controles
	await _fisica(30)

	await _testar_andar()
	await _testar_camera_por_toque()
	await _testar_agachar()
	await _testar_pulo_e_escada()
	await _testar_cameras()
	await _testar_colisao_camera()
	await _testar_paredes()
	await _testar_outros_dispositivos()
	await _testar_menu_e_editor()
	_testar_telas()
	_testar_textos()

	DirAccess.remove_absolute(OPCOES_TESTE)
	print("RESULTADO: %d de %d verificações passaram" % [_total - _falhas, _total])
	get_tree().quit(1 if _falhas > 0 else 0)


func _testar_andar() -> void:
	print("Andar e correr")
	await _levar(Vector3(0, 0.05, -14), PI)
	_checar(_jogador.is_on_floor(), "o jogador fica no chão")
	var base: Vector2 = _controles.analogico().position
	var inicio: Vector3 = _jogador.global_position
	await _tocar(0, base, true)
	_checar(Entrada.dispositivo == Entrada.Dispositivo.TOQUE, "tocar na tela ativa o modo de toque")
	_checar(_controles.mostrando(), "os controles de toque aparecem")
	await _arrastar(0, base, base + Vector2(0, -80))
	await _fisica(60)
	_checar(_jogador.global_position.z > inicio.z + 1.5, "o analógico anda para a frente da câmera")
	_quase(_jogador.velocidade_no_chao(), _jogador.dados.velocidade_andar, 0.1, "velocidade de caminhada")
	await _arrastar(0, base + Vector2(0, -80), base + Vector2(0, -150))
	await _fisica(40)
	_checar(_jogador.correndo, "empurrar além da borda faz correr")
	_quase(_jogador.velocidade_no_chao(), _jogador.dados.velocidade_correr, 0.2, "velocidade de corrida")
	await _tocar(0, base + Vector2(0, -150), false)
	await _fisica(30)
	_checar(_jogador.velocidade_no_chao() < 0.05, "soltar o dedo para o personagem")
	_checar(not _jogador.correndo, "soltar o dedo para de correr")

	await _levar(Vector3(0, 0.05, 3), PI)
	await _tocar(0, base, true)
	await _arrastar(0, base, base + Vector2(0, -80))
	await _apertar(&"correr")
	await _fisica(20)
	_checar(_jogador.correndo, "o botão correr funciona")
	_checar(_controles.botao_da_acao(&"correr").ligado, "o botão correr fica aceso")
	await _tocar(0, base, false)
	await _fisica(20)


func _testar_camera_por_toque() -> void:
	print("Girar a câmera")
	await _levar(Vector3(0, 0.05, 4), 0.0)
	var livre: Vector2 = _controles.size * Vector2(0.6, 0.35)
	var base: Vector2 = _controles.analogico().position
	await _tocar(1, livre, true)
	await _arrastar(1, livre, livre + Vector2(100, 0))
	_quase(_jogador.camera.guinada, -100 * Entrada.RAD_POR_PIXEL_TOQUE, 0.02, "arrastar à direita gira a câmera")
	_checar(_jogador.velocidade_no_chao() < 0.05, "arrastar à direita não anda")
	await _tocar(0, base, true)
	await _arrastar(0, base, base + Vector2(0, -80))
	var antes: float = _jogador.camera.guinada
	await _arrastar(1, livre + Vector2(100, 0), livre)
	await _fisica(20)
	_checar(_jogador.velocidade_no_chao() > 1.0 and _jogador.camera.guinada > antes + 0.3,
		"andar e olhar ao mesmo tempo, com dois dedos")
	await _tocar(0, base, false)
	await _tocar(1, livre, false)
	var mira: BotaoToque = _controles.botao_da_acao(&"mirar")
	antes = _jogador.camera.guinada
	await _tocar(2, mira.position, true)
	await _fisica(3)
	_checar(_jogador.mirando, "o botão mirar funciona")
	await _arrastar(2, mira.position, mira.position + Vector2(-80, 0))
	await _tocar(2, mira.position, false)
	_checar(_jogador.camera.guinada > antes + 0.1, "o dedo no botão também gira a câmera")
	_checar(_jogador.mirando, "a mira continua ligada ao soltar")
	await _apertar(&"mirar")
	_checar(not _jogador.mirando, "tocar de novo desliga a mira")
	await _tocar(1, livre, true)
	for vez: int in 5:
		await _arrastar(1, livre, livre + Vector2(0, -300))
	await _tocar(1, livre, false)
	_checar(rad_to_deg(_jogador.camera.inclinacao) <= 80.01, "a câmera não vira de cabeça para baixo")
	await _apertar(&"atacar")
	var aviso: Label = _interface.hud.get_node(^"Aviso")
	_checar(aviso.text == "AVISO_SEM_ARMA" and aviso.modulate.a > 0.5, "atacar sem arma mostra aviso")


func _testar_agachar() -> void:
	print("Agachar")
	await _levar(Vector3(-10.7, 0.05, 6), PI)
	await _segurar(&"mover_frente", 60)
	_checar(_jogador.global_position.z < 7.6, "em pé não entra na passagem baixa")
	await _apertar(&"agachar")
	_checar(_jogador.agachado, "o botão agachar funciona")
	await _segurar(&"mover_frente", 180)
	_checar(_jogador.global_position.z > 8.5, "agachado entra na passagem baixa")
	await _apertar(&"agachar")
	_checar(_jogador.agachado, "não levanta sem espaço")
	await _segurar(&"mover_frente", 330)
	_checar(_jogador.global_position.z > 13.0, "sai do outro lado")
	await _apertar(&"agachar")
	_checar(not _jogador.agachado, "levanta quando há espaço")


func _testar_pulo_e_escada() -> void:
	print("Pulo e escada")
	await _levar(Vector3(0, 0.05, 20), 0.0)
	var chao: float = _jogador.global_position.y
	var topo: float = chao
	Input.action_press(&"pular")
	await _fisica(2)
	Input.action_release(&"pular")
	for quadro: int in 60:
		await _fisica(1)
		topo = maxf(topo, _jogador.global_position.y)
	_quase(topo - chao, _jogador.dados.altura_pulo, 0.1, "altura do pulo")
	_checar(_jogador.is_on_floor(), "volta ao chão")
	await _levar(Vector3(11, 0.05, 19), 0.0)
	await _segurar(&"mover_frente", 170)
	_quase(_jogador.global_position.y, 2.0, 0.08, "sobe a escada até a plataforma")


func _testar_cameras() -> void:
	print("Duas câmeras")
	await _levar(Vector3(0, 0.05, 18), 0.0)
	_checar(_jogador.camera.em_primeira_pessoa(), "começa em primeira pessoa")
	_checar(_distancia_camera() < 0.15, "a primeira pessoa fica nos olhos")
	_checar(_jogador.camera.maos.visible, "as mãos aparecem em primeira pessoa")
	await _apertar(&"trocar_camera")
	await _fisica(90)
	_checar(not _jogador.camera.em_primeira_pessoa(), "o botão troca a câmera")
	_quase(_distancia_camera(), 2.35, 0.2, "distância da terceira pessoa")
	_checar(not _jogador.camera.maos.visible, "as mãos somem em terceira pessoa")
	await _segurar(&"mover_direita", 50)
	_checar(absf(angle_difference(_jogador.corpo.rotation.y, -PI * 0.5)) < 0.3,
		"em terceira pessoa o corpo vira para onde anda")
	await _apertar(&"trocar_camera")
	await _fisica(40)
	_checar(_distancia_camera() < 0.15, "volta para a primeira pessoa")


func _testar_colisao_camera() -> void:
	print("Câmera não atravessa paredes")
	if _jogador.camera.em_primeira_pessoa():
		await _apertar(&"trocar_camera")
	var espaco: PhysicsDirectSpaceState3D = _jogador.get_world_3d().direct_space_state
	var atravessou: int = 0
	var poses: int = 0
	for ponto: Vector3 in [Vector3(1.05, 0.05, -10), Vector3(-1.05, 0.05, -15.5),
			Vector3(0, 0.05, -8), Vector3(-5.2, 0.05, -8.9), Vector3(0, 0.05, 0.1)]:
		await _levar(ponto, 0.0)
		await _fisica(40)
		for giro: int in 12:
			for altura: float in [-1.2, -0.4, 0.3, 1.1]:
				_jogador.camera.guinada = TAU * giro / 12.0
				_jogador.camera.inclinacao = altura
				await get_tree().process_frame
				await get_tree().process_frame
				poses += 1
				var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					_olhos(), _jogador.camera.global_position, 1)
				var esfera: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				var forma: SphereShape3D = SphereShape3D.new()
				forma.radius = 0.1
				esfera.shape = forma
				esfera.transform.origin = _jogador.camera.global_position
				esfera.collision_mask = 1
				if (not espaco.intersect_ray(raio).is_empty()
						or not espaco.intersect_shape(esfera, 1).is_empty()):
					atravessou += 1
	_checar(atravessou == 0, "nenhuma de %d posições atravessa parede (falhas: %d)" % [poses, atravessou])
	_jogador.camera.inclinacao = 0.0
	await _apertar(&"trocar_camera")


func _testar_paredes() -> void:
	print("Paredes sólidas")
	await _levar(Vector3(0, 0.05, -10), PI * 0.5)
	Input.action_press(&"correr")
	await _segurar(&"mover_frente", 90)
	Input.action_release(&"correr")
	_checar(_jogador.global_position.x > -1.2, "correr contra a parede não atravessa")
	_jogador.global_position.y = -40.0
	await _fisica(3)
	_checar(_jogador.global_position.y > -1.0, "cair do mapa devolve ao início")


func _testar_outros_dispositivos() -> void:
	print("Controle, teclado e mouse")
	await _levar(Vector3(0, 0.05, 4), PI)
	var alavanca: InputEventJoypadMotion = InputEventJoypadMotion.new()
	alavanca.axis = JOY_AXIS_LEFT_Y
	alavanca.axis_value = -1.0
	Input.parse_input_event(alavanca)
	await _fisica(30)
	_checar(_jogador.velocidade_no_chao() > 2.0, "a alavanca do controle anda")
	_checar(not _controles.mostrando(), "os botões de toque somem ao usar controle")
	var solta: InputEventJoypadMotion = alavanca.duplicate()
	solta.axis_value = 0.0
	Input.parse_input_event(solta)
	await _fisica(20)
	for apertada: bool in [true, false]:
		var tecla: InputEventKey = InputEventKey.new()
		tecla.physical_keycode = KEY_C
		tecla.device = InputEvent.DEVICE_ID_KEYBOARD
		tecla.pressed = apertada
		Input.parse_input_event(tecla)
		await _fisica(3)
	_checar(_jogador.agachado, "a tecla C agacha")
	_checar(Entrada.dispositivo == Entrada.Dispositivo.TECLADO_MOUSE, "o teclado é reconhecido")
	await _apertar(&"agachar")
	var clique: InputEventMouseButton = InputEventMouseButton.new()
	clique.device = InputEvent.DEVICE_ID_EMULATION
	clique.button_index = MOUSE_BUTTON_LEFT
	clique.pressed = true
	Input.parse_input_event(clique)
	await get_tree().process_frame
	_checar(not Input.is_action_pressed(&"atacar"), "clique emulado pelo toque não dispara ataque")
	clique = clique.duplicate()
	clique.pressed = false
	Input.parse_input_event(clique)


func _testar_menu_e_editor() -> void:
	print("Menu, opções e editor de botões")
	var menu: MenuPausa = _interface.menu
	await _levar(Vector3(0, 0.05, 4), PI)
	var base: Vector2 = _controles.analogico().position
	await _tocar(0, base, true)
	await _arrastar(0, base, base + Vector2(0, -80))
	await _apertar(&"pausar")
	_checar(get_tree().paused and menu.tela_atual() == MenuPausa.Tela.PAUSA, "o botão pausar abre o menu")
	_checar(Entrada.mover() == Vector2.ZERO, "pausar solta o analógico")
	await _tocar(0, base, false)
	(menu.get_node(^"%BotaoOpcoes") as Button).pressed.emit()
	await get_tree().process_frame
	_checar(menu.tela_atual() == MenuPausa.Tela.OPCOES, "abre as opções")
	var opcoes: Control = menu.get_node(^"Margem/Area/Opcoes")
	_checar(_interface.get_viewport().get_visible_rect().encloses(opcoes.get_global_rect()),
		"a tela de opções cabe na tela")
	(menu.get_node(^"%Voltar") as Button).pressed.emit()
	(menu.get_node(^"%EditarBotoes") as Button).pressed.emit()
	await _quadros(4)
	_checar(_controles.editando and _controles.mostrando(), "abre o editor de botões")

	var pular: BotaoToque = _controles.botao_da_acao(&"pular")
	var antes: Vector2 = pular.position
	await _tocar(0, antes, true)
	await _arrastar(0, antes, antes + Vector2(-60, 40))
	await _tocar(0, antes, false)
	_quase(pular.position.distance_to(antes + Vector2(-60, 40)), 0.0, 1.0, "arrastar move o botão")
	_checar(not Input.is_action_pressed(&"pular"), "editar não aciona o botão")
	var raio: float = pular.raio
	(menu.get_node(^"%Tamanho") as HSlider).value = 1.5
	_quase(pular.raio, raio * 1.5, 0.5, "o tamanho do botão muda")
	(menu.get_node(^"%Opacidade") as HSlider).value = 0.3
	_quase(_controles.modulate.a, 0.3, 0.01, "a transparência muda")
	(menu.get_node(^"%ConcluirBotoes") as Button).pressed.emit()
	Configuracoes.carregar()
	_quase(pular.position.distance_to(antes + Vector2(-60, 40)), 0.0, 1.0, "a posição fica salva no aparelho")
	_controles.restaurar_layout()
	_quase(pular.position.distance_to(antes), 0.0, 1.0, "restaurar devolve ao lugar")
	Configuracoes.restaurar_padroes()
	(menu.get_node(^"%Continuar") as Button).pressed.emit()
	_checar(not get_tree().paused and menu.tela_atual() == MenuPausa.Tela.FECHADO, "continuar volta ao jogo")
	await _fisica(5)


func _testar_telas() -> void:
	print("Telas de proporções diferentes")
	# A interface tem sempre ao menos 1280 x 720; o que sobra depende da proporção.
	for tela: Vector2 in [Vector2(1280, 720), Vector2(1280, 960), Vector2(1600, 720), Vector2(1680, 720)]:
		var controles: ControlesToque = ControlesToque.new()
		controles.layout = _controles.layout
		add_child(controles)
		controles.size = tela
		var lista: Array[BotaoToque] = []
		for dados: DadosBotaoToque in controles.layout.botoes:
			lista.append(controles.botao_da_acao(dados.acao))
		lista.append(controles.analogico())
		var ok: bool = true
		for i: int in lista.size():
			var quadro: Rect2 = Rect2(lista[i].position - Vector2.ONE * lista[i].raio, Vector2.ONE * lista[i].raio * 2.0)
			ok = ok and Rect2(Vector2.ZERO, tela).encloses(quadro)
			for j: int in range(i + 1, lista.size()):
				ok = ok and lista[i].position.distance_to(lista[j].position) >= lista[i].raio + lista[j].raio
		_checar(ok, "em %d x %d os botões cabem e não se sobrepõem" % [int(tela.x), int(tela.y)])
		controles.queue_free()
	var margens: Vector4 = MargemSegura.calcular(
		Rect2i(100, 0, 2200, 1080), Vector2i(2400, 1080), Vector2(1600, 720))
	_checar(margens.is_equal_approx(Vector4(66.6667, 0, 66.6667, 0)), "a margem do notch é calculada certo")


func _testar_textos() -> void:
	print("Textos")
	var padrao: RegEx = RegEx.create_from_string(
		"\"((?:HUD|AVISO|AJUDA|MENU|EDITOR|OPCAO|BOTAO|PLACA)_[A-Z0-9_]*[A-Z0-9])\"")
	var faltando: Array[String] = []
	var chaves: Array[String] = []
	for pasta: String in ["res://interface", "res://interface/hud", "res://interface/menu_pausa",
			"res://jogador", "res://mundo/area_teste"]:
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.get_extension() in ["gd", "tscn"]:
				for achado: RegExMatch in padrao.search_all(FileAccess.get_file_as_string(pasta.path_join(arquivo))):
					chaves.append(achado.get_string(1))
	for opcao: StringName in PainelOpcoes.BARRAS + PainelOpcoes.CHAVES:
		chaves.append("OPCAO_" + String(opcao).to_upper())
	for dados: DadosBotaoToque in _controles.layout.botoes:
		chaves.append("BOTAO_" + String(dados.id).to_upper())
	for chave: String in chaves:
		if tr(chave) == chave:
			faltando.append(chave)
	_checar(chaves.size() > 30 and faltando.is_empty(), "todos os %d textos têm tradução %s" % [chaves.size(), faltando])


# --- Ferramentas -----------------------------------------------------------

func _checar(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quase(valor: float, esperado: float, folga: float, descricao: String) -> void:
	_checar(absf(valor - esperado) <= folga, "%s (%.2f, esperado %.2f)" % [descricao, valor, esperado])


func _olhos() -> Vector3:
	return _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos()


func _distancia_camera() -> float:
	return _jogador.camera.global_position.distance_to(_olhos())


func _levar(posicao: Vector3, guinada: float) -> void:
	_jogador.global_position = posicao
	_jogador.velocity = Vector3.ZERO
	_jogador.reset_physics_interpolation()
	_jogador.camera.guinada = guinada
	_jogador.camera.inclinacao = 0.0
	await _fisica(15)


func _fisica(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().physics_frame


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame


func _segurar(acao: StringName, ticks: int) -> void:
	Input.action_press(acao)
	await _fisica(ticks)
	Input.action_release(acao)
	await _fisica(12)


## Toca no botão da tela que corresponde à ação.
func _apertar(acao: StringName) -> void:
	var ponto: Vector2 = _controles.botao_da_acao(acao).position
	await _tocar(9, ponto, true)
	await _fisica(3)
	await _tocar(9, ponto, false)
	await _fisica(3)


func _na_tela(ponto: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * (_controles.get_global_transform_with_canvas() * ponto)


func _tocar(dedo: int, ponto: Vector2, desceu: bool) -> void:
	var toque: InputEventScreenTouch = InputEventScreenTouch.new()
	toque.index = dedo
	toque.position = _na_tela(ponto)
	toque.pressed = desceu
	Input.parse_input_event(toque)
	await _quadros(2)


func _arrastar(dedo: int, de: Vector2, ate: Vector2) -> void:
	var arrasto: InputEventScreenDrag = InputEventScreenDrag.new()
	arrasto.index = dedo
	arrasto.position = _na_tela(ate)
	arrasto.relative = _na_tela(ate) - _na_tela(de)
	Input.parse_input_event(arrasto)
	await _quadros(2)
