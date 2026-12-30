extends Node3D
## Fotos dos carros e motos lado a lado.
## Uso: godot --path . res://testes/capturas_veiculos.tscn -- --pasta=/caminho

const NOMES: Array[String] = ["carro_popular", "seda", "viatura", "ambulancia", "picape_velha",
	"carro_enferrujado", "moto_policia", "moto_popular", "moto_viagem", "moto_custom"]

const LUZES: Array[Veiculo.Luzes] = [Veiculo.Luzes.FAROIS, Veiculo.Luzes.PISCA_ALERTA, Veiculo.Luzes.GIROFLEX,
	Veiculo.Luzes.GIROFLEX, Veiculo.Luzes.FAROIS, Veiculo.Luzes.APAGADAS, Veiculo.Luzes.GIROFLEX,
	Veiculo.Luzes.FAROIS, Veiculo.Luzes.FAROIS, Veiculo.Luzes.FAROIS]


func _ready() -> void:
	var pasta: String = "user://capturas"
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			pasta = argumento.trim_prefix("--pasta=")
	DirAccess.make_dir_recursive_absolute(pasta)
	var ambiente: WorldEnvironment = WorldEnvironment.new()
	ambiente.environment = Environment.new()
	var ceu: Sky = Sky.new()
	ceu.sky_material = ProceduralSkyMaterial.new()
	(ceu.sky_material as ProceduralSkyMaterial).sky_top_color = Color(0.10, 0.12, 0.15)
	(ceu.sky_material as ProceduralSkyMaterial).sky_horizon_color = Color(0.22, 0.25, 0.28)
	ambiente.environment.background_mode = Environment.BG_SKY
	ambiente.environment.sky = ceu
	ambiente.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	ambiente.environment.glow_enabled = true
	var chao: MeshInstance3D = MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	(chao.mesh as PlaneMesh).size = Vector2(40.0, 40.0)
	chao.material_override = load("res://mundo/clima/chao_molhado.tres") as Material
	add_child(chao)
	add_child(ambiente)
	var luz: DirectionalLight3D = DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, -0.6, 0.0)
	luz.light_energy = 0.5
	add_child(luz)
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.fov = 34.0
	for nome: String in NOMES:
		var modelo: Veiculo = Veiculo.new()
		modelo.modelo = nome
		modelo.luzes = LUZES[NOMES.find(nome)]
		add_child(modelo)
		modelo._molhado = 1.0
		modelo._tinta.set_shader_parameter(&"molhado", 1.0)
		modelo.set_process(false)
		modelo._relogio = 0.05
		modelo._iluminar()
		var longe: float = 1.75 if nome.begins_with("moto") else (4.6 if nome == "ambulancia" else 3.6)
		camera.look_at_from_position(Vector3(-1.0, 0.75, -1.5) * longe * 1.2, Vector3(0.0, 0.7 if longe < 3.0 else 0.75, 0.0))
		for quadro: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(pasta.path_join(nome + ".png"))
		modelo.free()
	get_tree().quit()
