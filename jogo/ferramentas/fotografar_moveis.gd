extends Node3D
## Fotografa os móveis do abrigo com fundo transparente, para a lista de montar. Depois importe o projeto:
## godot --path . --rendering-method gl_compatibility res://ferramentas/fotografar_moveis.tscn

const LADO: int = 192


func _ready() -> void:
	var janela: SubViewport = SubViewport.new()
	janela.size = Vector2i.ONE * LADO * 4
	janela.transparent_bg = true
	janela.own_world_3d = true
	janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(janela)
	var ambiente: WorldEnvironment = WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.background_mode = Environment.BG_CLEAR_COLOR
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.80, 0.86, 0.95)
	ambiente.environment.ambient_light_energy = 0.75
	janela.add_child(ambiente)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, 0.5, 0.0)
	sol.light_energy = 1.6
	janela.add_child(sol)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	janela.add_child(camera)
	for dados: DadosMovel in Abrigo.catalogo():
		var no: Node3D = Abrigo.modelo(dados)
		janela.add_child(no)
		if no is Tabuas:
			(no as Tabuas).por(60)
		var alto: float = dados.tamanho.y
		var meio: Vector3 = Vector3(0.0, alto * 0.5, 0.0)
		camera.look_at_from_position(meio + Vector3(0.75, 0.62, 1.0).normalized() * 6.0, meio)
		camera.size = dados.tamanho.length() * 0.93
		for quadro: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var foto: Image = janela.get_texture().get_image()
		foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		foto.save_png("res://abrigo/icones/%s.png" % dados.id)
		no.free()
	get_tree().quit()
