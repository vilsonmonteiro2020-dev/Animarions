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
	var itens: int = 0
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		itens += int(VisualItem.tem(load("res://itens/dados/" + arquivo) as DadosItem))
	var bom: bool = zumbis > 0 and sem_cor == 0 and itens >= 23
	print("%s: %d zumbis, %d peças sem material, %d itens com modelo" % [
		"PACOTE BOM" if bom else "PACOTE RUIM", zumbis, sem_cor, itens])
	quit(0 if bom else 1)
