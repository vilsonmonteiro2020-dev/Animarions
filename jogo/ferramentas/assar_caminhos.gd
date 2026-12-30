extends SceneTree
## Calcula por onde os zumbis podem andar no hospital e guarda em mundo/hospital/caminhos.tres.
##
## Rode depois de gerar_hospital.py:
##   godot --headless --path jogo -s ferramentas/assar_caminhos.gd

const DESTINO: String = "res://mundo/hospital/caminhos.tres"
const QUADROS: int = 20


func _initialize() -> void:
	_assar.call_deferred()


func _assar() -> void:
	var hospital: Node3D = (load("res://mundo/hospital/hospital.tscn") as PackedScene).instantiate()
	root.add_child(hospital)
	# Ele se põe no lugar dele em Manhattan; a conta é feita na origem.
	hospital.transform = Transform3D.IDENTITY
	for quadro: int in QUADROS:
		await physics_frame
	var malha: NavigationMesh = NavigationMesh.new()
	malha.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malha.geometry_collision_mask = 1
	malha.cell_size = 0.1
	malha.cell_height = 0.1
	malha.agent_radius = 0.3
	malha.agent_height = 1.7
	malha.agent_max_climb = 0.2
	# Tampos de mesa e de balcão são pequenos demais para virar caminho.
	malha.region_min_size = 25.0
	malha.filter_baking_aabb = AABB(Vector3(-2.0, -0.5, -9.0), Vector3(48.0, 3.1, 22.4))
	var fonte: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(malha, fonte, hospital)
	NavigationServer3D.bake_from_source_geometry_data(malha, fonte)
	print("%d polígonos" % malha.get_polygon_count())
	ResourceSaver.save(malha, DESTINO)
	hospital.queue_free()
	await process_frame
	quit()
