extends Node3D
## Fotos do protagonista em várias poses, num cenário neutro.
## Uso: godot --path . --fixed-fps 60 res://testes/capturas_personagem.tscn -- --pasta=/caminho --so=parado,rosto

const JOGADOR: PackedScene = preload("res://jogador/jogador.tscn")

var _pasta: String = "user://capturas"
var _so: PackedStringArray = []
var _jogador: Jogador
var _camera: Camera3D = Camera3D.new()


func _ready() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=").split(",")
	DirAccess.make_dir_recursive_absolute(_pasta)
	_cenario()
	_jogador = JOGADOR.instantiate()
	add_child(_jogador)
	add_child(_camera)
	_camera.fov = 32.0
	# Só desenha na hora da foto. Depende de --fixed-fps e de não haver partículas na cena.
	RenderingServer.render_loop_enabled = false
	for tick: int in 20:
		await get_tree().physics_frame
	_jogador.set_physics_process(false)
	if _jogador.camera.em_primeira_pessoa():
		_jogador.camera.alternar()
	await _foto("parado", Vector3(0.0, 1.0, -3.6), 0.95)
	await _foto("costas", Vector3(1.6, 1.3, 3.1), 0.95)
	await _foto("mao", Vector3(-1.1, 1.1, -0.5), 0.95)
	await _foto("rosto", Vector3(0.25, 1.68, -0.95), 1.62)
	await _foto("perfil", Vector3(-0.85, 1.68, -0.5), 1.62)
	_jogador.velocity = Vector3(0.0, 0.0, -1.6)
	await _foto("andando1", Vector3(-3.4, 1.0, -1.2), 0.95)
	await _foto("andando2", Vector3(-3.4, 1.0, -1.2), 0.95, 50)
	await _foto("andando3", Vector3(0.0, 1.0, -3.6), 0.95, 47)
	_jogador.velocity = Vector3(0.0, 0.0, -5.2)
	await _foto("correndo1", Vector3(-3.4, 1.0, -1.2), 0.95)
	await _foto("correndo2", Vector3(-1.5, 1.0, -3.3), 0.95, 49)
	_jogador.velocity = Vector3.ZERO
	_jogador.agachado = true
	await _foto("agachado", Vector3(-2.8, 0.9, -2.2), 0.6)
	_jogador.agachado = false
	_jogador.mirando = true
	await _foto("guarda", Vector3(-1.6, 1.3, -3.0), 0.95)
	_jogador.mirando = false
	if _quer("maos"):
		_jogador.camera.alternar()
		await _foto("maos", Vector3.ZERO, 0.0)
		_jogador.mirando = true
		await _foto("maos_guarda", Vector3.ZERO, 0.0)
	get_tree().quit()


func _quer(nome: String) -> bool:
	return _so.is_empty() or _so.has(nome.trim_suffix("_guarda") if nome.begins_with("maos") else nome)


func _foto(nome: String, de: Vector3, altura: float, quadros: int = 50) -> void:
	if not _quer(nome):
		return
	for quadro: int in quadros:
		await get_tree().process_frame
	if nome.begins_with("maos"):
		_jogador.camera.lente.make_current()
	else:
		_camera.look_at_from_position(de, Vector3(0.0, altura, 0.0))
		_camera.make_current()
	RenderingServer.render_loop_enabled = true
	for quadro: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_pasta.path_join(nome + ".png"))
	RenderingServer.render_loop_enabled = false


func _cenario() -> void:
	var ambiente: WorldEnvironment = WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.background_mode = Environment.BG_COLOR
	ambiente.environment.background_color = Color(0.22, 0.24, 0.26)
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	ambiente.environment.ambient_light_energy = 0.55
	ambiente.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(ambiente)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation = Vector3(-0.75, PI + 0.6, 0.0)
	sol.light_color = Color(1.0, 0.94, 0.86)
	sol.light_energy = 1.3
	sol.shadow_enabled = true
	add_child(sol)
	var chao: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(20.0, 1.0, 20.0)
	colisao.shape = forma
	chao.add_child(colisao)
	var piso: MeshInstance3D = MeshInstance3D.new()
	var malha: BoxMesh = BoxMesh.new()
	malha.size = forma.size
	piso.mesh = malha
	var cinza: StandardMaterial3D = StandardMaterial3D.new()
	cinza.albedo_color = Color(0.3, 0.31, 0.32)
	piso.material_override = cinza
	chao.add_child(piso)
	chao.position.y = -0.5
	add_child(chao)
