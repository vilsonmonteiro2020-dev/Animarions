extends Node3D
## Fotografa cada modelo de item com fundo transparente, para a mochila.
## Rode de novo quando mudar um modelo, e depois importe o projeto:
## godot --path . --rendering-method gl_compatibility res://ferramentas/fotografar_itens.tscn

const LADO: int = 192
const PASTA: String = "res://itens/icones/"
## Compridos ficam na diagonal, para encher o quadro.
const COMPRIDO: float = 4.0
## Os que ficam melhor de outro lado: a jaqueta em pé, o mostrador do despertador de frente.
const VIRADOS: Dictionary[StringName, Basis] = {
	&"jaqueta_couro": Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP),
	&"despertador": Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
}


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
	for luz: Array in [[Vector3(-0.8, 0.7, 0.0), 1.5, Color(1.0, 0.96, 0.90)], [Vector3(-0.3, -2.3, 0.0), 0.7, Color(0.75, 0.85, 1.0)]]:
		var sol: DirectionalLight3D = DirectionalLight3D.new()
		sol.rotation = luz[0]
		sol.light_energy = luz[1]
		sol.light_color = luz[2]
		janela.add_child(sol)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.01
	janela.add_child(camera)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: DadosItem = load("res://itens/dados/" + arquivo)
		var malha: MeshInstance3D = VisualItem.criar(item)
		janela.add_child(malha)
		var caixa: AABB = malha.mesh.get_aabb()
		var comprido: bool = caixa.size.x > maxf(caixa.size.y, caixa.size.z) * COMPRIDO * 0.6
		malha.rotation = Vector3(0.0, 0.0, 0.0) if comprido else Vector3(0.0, -0.45, 0.0)
		var de_onde: Vector3 = Vector3(0.0, 1.0, 0.45) if comprido else Vector3(0.0, 0.55, 1.0)
		if comprido and caixa.size.z < caixa.size.y * 0.8:
			# Armas e lâminas aparecem de lado.
			de_onde = Vector3(0.0, 0.25, 1.0)
		if VIRADOS.has(item.id):
			malha.basis = Basis(Vector3.UP, -0.35) * VIRADOS[item.id]
		var meio: Vector3 = malha.basis * caixa.get_center()
		camera.look_at_from_position(meio + de_onde.normalized() * 2.0, meio)
		if comprido:
			camera.rotate_object_local(Vector3.BACK, -0.70)
		# Aproxima até o objeto quase encostar nas bordas.
		var maior: float = 0.0
		for canto: int in 8:
			var ponto: Vector3 = camera.global_transform.affine_inverse() * (malha.basis * caixa.get_endpoint(canto))
			maior = maxf(maior, maxf(absf(ponto.x), absf(ponto.y)))
		camera.size = maior * 2.0 * 1.04
		for quadro: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var foto: Image = janela.get_texture().get_image()
		foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		foto.save_png(PASTA + item.id + ".png")
		malha.free()
	get_tree().quit()
