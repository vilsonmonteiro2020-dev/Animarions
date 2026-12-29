extends Node
## Tira fotos do jogo em vários pontos, para conferir o visual sem abrir o editor.
## Uso: godot --path . res://testes/capturas.tscn -- --toque --pasta=/caminho
## Com --so=01,08 tira só as fotos cujos nomes começam assim.

const AREA: PackedScene = preload("res://mundo/area_teste/area_teste.tscn")

var _pasta: String = "user://capturas"
var _so: PackedStringArray = []
var _jogador: Jogador


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=").split(",")
	DirAccess.make_dir_recursive_absolute(_pasta)
	Configuracoes.caminho = "user://opcoes_capturas.cfg"
	Configuracoes.restaurar_padroes()
	var area: Node3D = AREA.instantiate()
	area.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(area)
	_jogador = area.get_node(^"Jogador")
	var menu: MenuPausa = (area.get_node(^"InterfaceJogo") as InterfaceJogo).menu
	await _foto("01_inicio", Vector3(-3, 0.02, -11.6), -1.2, false)
	await _foto("02_corredor_1p", Vector3(0, 0.02, -14.5), PI, false, [&"mover_frente"])
	await _foto("03_corredor_3p", Vector3(0, 0.02, -13), PI, true, [&"mover_frente"])
	await _foto("04_patio_correndo", Vector3(3, 0.02, 12), 0.7, true, [&"mover_frente", &"correr"])
	await _foto("05_agachado", Vector3(-10.7, 0.02, 5), PI + 0.5, true, [&"agachar"])
	await _foto("06_escada_mirando", Vector3(8, 0.02, 20), -0.7, true, [&"agachar", &"mirar"])
	await _foto("07_mirando_1p", Vector3(8, 0.02, 20), -0.7, false, [])
	menu._abrir(MenuPausa.Tela.PAUSA)
	await _salvar("08_pausa")
	menu._abrir(MenuPausa.Tela.OPCOES)
	await _salvar("09_opcoes")
	menu._abrir(MenuPausa.Tela.EDITOR)
	await _salvar("10_editor")
	get_tree().quit()


func _foto(nome: String, posicao: Vector3, guinada: float, terceira: bool,
		acoes: Array[StringName] = []) -> void:
	if not _quer(nome):
		return
	_jogador.global_position = posicao
	_jogador.reset_physics_interpolation()
	_jogador.camera.guinada = guinada
	_jogador.camera.inclinacao = -0.1
	if _jogador.camera.em_primeira_pessoa() == terceira:
		_jogador.camera.alternar()
	for acao: StringName in acoes:
		Input.action_press(acao)
	for tick: int in 45:
		await get_tree().physics_frame
	await _salvar(nome)
	for acao: StringName in acoes:
		Input.action_release(acao)


func _quer(nome: String) -> bool:
	return _so.is_empty() or _so.has(nome.left(2))


func _salvar(nome: String) -> void:
	if not _quer(nome):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_pasta.path_join(nome + ".png"))
