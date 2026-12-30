extends SceneTree
## Confere o jogo já exportado: zumbis nascem e as peças do jipe têm material. Uso em CLAUDE.md.


func _initialize() -> void:
	var floresta: Node = (load("res://mundo/floresta/floresta.tscn") as PackedScene).instantiate()
	root.add_child(floresta)
	await create_timer(0.5).timeout
	var zumbis: int = floresta.get_node(^"Horda").get_child_count()
	var sem_cor: int = 0
	for raiz: NodePath in [^"Horda", ^"Jipe/Modelo"]:
		for no: Node in floresta.get_node(raiz).find_children("*", "MeshInstance3D", true, false):
			sem_cor += int((no as MeshInstance3D).material_override == null)
	var bom: bool = zumbis > 0 and sem_cor == 0
	print("%s: %d zumbis, %d peças sem material" % ["PACOTE BOM" if bom else "PACOTE RUIM", zumbis, sem_cor])
	quit(0 if bom else 1)
