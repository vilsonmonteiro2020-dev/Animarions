extends Node3D
## Uma foto com todos os itens lado a lado.
## Uso: godot --path . res://testes/capturas_itens.tscn -- --pasta=/caminho


func _ready() -> void:
	var pasta: String = "user://capturas"
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			pasta = argumento.trim_prefix("--pasta=")
	DirAccess.make_dir_recursive_absolute(pasta)
	var ambiente: WorldEnvironment = WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.background_mode = Environment.BG_COLOR
	ambiente.environment.background_color = Color(0.17, 0.19, 0.21)
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	ambiente.environment.ambient_light_energy = 0.6
	add_child(ambiente)
	var luz: DirectionalLight3D = DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, -0.6, 0.0)
	add_child(luz)
	var indice: int = 0
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: DadosItem = load("res://itens/dados/" + arquivo)
		var malha: MeshInstance3D = VisualItem.criar(item)
		add_child(malha)
		var tamanho: float = malha.mesh.get_aabb().size.length()
		malha.scale = Vector3.ONE * 0.95 / tamanho
		@warning_ignore("integer_division")
		malha.position = Vector3(indice % 6 * 1.05 - 2.6, 0.0, (indice / 6) * 1.25 - 1.9)
		malha.rotation.y = 0.35
		indice += 1
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.fov = 40.0
	camera.look_at_from_position(Vector3(0.0, 6.4, 4.4), Vector3(0.0, 0.1, 0.15))
	for quadro: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(pasta.path_join("itens.png"))
	get_tree().quit()
