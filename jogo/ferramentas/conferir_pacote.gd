extends SceneTree
## Confere o jogo já exportado: zumbis nascem, as peças têm material e os itens têm modelo. Uso em CLAUDE.md.


func _initialize() -> void:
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
	var nascimentos: int = hospital.get_node(^"Horda").get_child_count()
	hospital.free()
	var itens: int = 0
	var visual: GDScript = load("res://itens/visual_item.gd")
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: Resource = load("res://itens/dados/" + arquivo)
		itens += int(visual.call(&"tem", item) as bool and item.call(&"icone") != null)
	var bom: bool = zumbis > 0 and sem_cor == 0 and itens >= 60 and carros == 6 and caminhos > 100 and nascimentos == 17
	print("%s: %d zumbis, %d peças sem material, %d itens com modelo e imagem, %d veículos pintados, %d caminhos, %d zumbis no hospital" % [
		"PACOTE BOM" if bom else "PACOTE RUIM", zumbis, sem_cor, itens, carros, caminhos, nascimentos])
	quit(0 if bom else 1)
