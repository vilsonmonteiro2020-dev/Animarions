extends SceneTree
## Confere o jogo já exportado: zumbis nascem, a cidade monta, as peças têm material e os itens têm modelo. Uso em CLAUDE.md.


func _initialize() -> void:
	await process_frame
	# A conferência não mexe na partida de ninguém.
	root.get_node(^"Partida").set(&"caminho", "")
	root.get_node(^"Partida").call(&"nova")
	var floresta: Node = (load("res://mundo/floresta/floresta.tscn") as PackedScene).instantiate()
	root.add_child(floresta)
	await create_timer(0.5).timeout
	var zumbis: int = floresta.get_node(^"Horda").get_child_count()
	var sem_cor: int = 0
	for raiz: NodePath in [^"Horda", ^"Jipe/Modelo"]:
		for no: Node in floresta.get_node(raiz).find_children("*", "MeshInstance3D", true, false):
			sem_cor += int((no as MeshInstance3D).material_override == null)
	var carros: int = 0
	for no: Node in floresta.get_children():
		# Citar a classe aqui a compilaria antes de o jogo carregar os autoloads.
		if no.name.begins_with("Veiculo_"):
			carros += int((no.get(&"_tinta") as ShaderMaterial).get_shader_parameter(&"gotas") is Texture2D)
	var hospital: Node = (load("res://mundo/hospital/hospital.tscn") as PackedScene).instantiate()
	var caminhos: int = (hospital.get_node(^"Caminhos") as NavigationRegion3D).navigation_mesh.get_polygon_count()
	var nascimentos: int = hospital.get_node(^"Mortos").get_child_count()
	hospital.free()
	var itens: int = 0
	var visual: GDScript = load("res://itens/visual_item.gd")
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: Resource = load("res://itens/dados/" + arquivo)
		itens += int(visual.call(&"tem", item) as bool and item.call(&"icone") != null)
	floresta.queue_free()
	var cidade: Node = (load("res://mundo/cidade/cidade.tscn") as PackedScene).instantiate()
	root.add_child(cidade)
	await create_timer(1.0).timeout
	var fichas: int = (cidade.get_node(^"Horda").get(&"fichas") as Array).size()
	var blocos: Dictionary = cidade.get_node(^"Carregador").get(&"blocos")
	var moveis: int = cidade.find_children("*", "Node3D", true, false).filter(func(no: Node) -> bool: return no.get(&"inventario") != null).size()
	var predios: int = 0
	for arquivo: String in ResourceLoader.list_directory("res://mundo/cidade/predios"):
		var predio: Resource = load("res://mundo/cidade/predios/" + arquivo)
		predios += int(not (predio.get(&"caixas") as Array).is_empty() and predio.get(&"fora") != null)
	var ruas: int = ResourceLoader.list_directory("res://mundo/cidade/caminhos").size()
	var quadras: int = ResourceLoader.list_directory("res://mundo/cidade/quadras").size()
	var vistas: int = ResourceLoader.list_directory("res://mundo/cidade/vistas").size()
	var cheia: bool = fichas > 500 and blocos.size() >= 20 and predios >= 30 and ruas == 1008 and quadras == 1008 and vistas > 30 and moveis > 0
	print("cidade: %d mortos, %d de %d quadras montadas, %d vistas, %d construções, %d mapas de caminho, %d móveis por perto" % [fichas, blocos.size(), quadras, vistas, predios, ruas, moveis])
	# Cada pessoa precisa de corpo e pele: a exportação já perdeu material antes.
	var pessoas: int = 0
	for nome: String in ["celia", "rui", "taina", "davi", "andarilho", "corvo", "gralha", "corva", "lia"]:
		var pele: StandardMaterial3D = load("res://humanos/modelos/%s.tres" % nome) as StandardMaterial3D
		if ResourceLoader.exists("res://humanos/modelos/%s.glb" % nome) and pele != null and pele.albedo_texture != null:
			pessoas += 1
	var bom: bool = pessoas == 9 and cheia and zumbis > 0 and sem_cor == 0 and itens >= 60 and carros == 6 and caminhos > 100 and nascimentos == 10
	print("%s: %d zumbis, %d peças sem material, %d itens com modelo e imagem, %d veículos pintados, %d caminhos, %d zumbis no hospital, %d pessoas" % [
		"PACOTE BOM" if bom else "PACOTE RUIM", zumbis, sem_cor, itens, carros, caminhos, nascimentos, pessoas])
	quit(0 if bom else 1)
