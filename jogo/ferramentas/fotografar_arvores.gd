extends Node3D
## Fotografa as árvores da cidade para o cartão que as representa ao longe: mundo/cidade/vale/arvore_longe.png.
##
##   godot ferramentas/fotografar_arvores.tscn   (precisa de tela)

const LADO: int = 512
## O mesmo tamanho de vale/arvore_longe.tres.
const MEDIDA: float = 11.0
## Os pinheiros cabem num quadro maior, com a mesma proporção de vale/ao_longe.gdshader.
const ESTICA: float = 1.4
const DESCE: float = 0.4


func _ready() -> void:
	var arvoredo: Arvoredo = Arvoredo.new()
	var folha: Image = Image.create_empty(LADO * Arvoredo.TIPOS, LADO, false, Image.FORMAT_RGBA8)
	for tipo: int in Arvoredo.TIPOS:
		var tela: SubViewport = SubViewport.new()
		tela.size = Vector2i(LADO, LADO) * 2
		tela.own_world_3d = true
		tela.transparent_bg = true
		tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(tela)
		var ar: WorldEnvironment = WorldEnvironment.new()
		ar.environment = Environment.new()
		ar.environment.background_mode = Environment.BG_COLOR
		ar.environment.background_color = Color(0, 0, 0, 0)
		ar.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		ar.environment.ambient_light_color = Color.WHITE
		ar.environment.ambient_light_energy = 1.0
		tela.add_child(ar)
		for parte: Array in [[arvoredo.troncos[tipo], arvoredo.cascas[tipo]], [arvoredo.copas[tipo], arvoredo.folhagens[tipo]]]:
			var no: MeshInstance3D = MeshInstance3D.new()
			no.mesh = parte[0]
			no.material_override = parte[1]
			tela.add_child(no)
		var camera: Camera3D = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		var medida: float = MEDIDA * (1.0 if tipo < Arvoredo.PINHEIRO else ESTICA)
		camera.size = medida
		camera.position = Vector3(0.0, medida * 0.5 - DESCE, 20.0)
		tela.add_child(camera)
		for quadro: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var foto: Image = tela.get_texture().get_image()
		foto.convert(Image.FORMAT_RGBA8)
		foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		folha.blit_rect(foto, Rect2i(0, 0, LADO, LADO), Vector2i(tipo * LADO, 0))
	folha.fix_alpha_edges()
	folha.save_png("res://mundo/cidade/vale/arvore_longe.png")
	get_tree().quit()
