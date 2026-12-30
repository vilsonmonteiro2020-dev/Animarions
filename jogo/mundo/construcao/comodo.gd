class_name Comodo
extends Node3D
## Junta, ao carregar, os blocos deste cômodo que têm o mesmo material.
##
## No editor cada bloco continua separado e editável; no jogo, dezenas de
## objetos viram poucos, o que alivia muito o celular. A colisão não muda.


func _ready() -> void:
	var por_material: Dictionary[Material, Array] = {}
	for filho: Node in get_children():
		if filho is Bloco:
			var bloco: Bloco = filho
			por_material.get_or_add(bloco.material, []).append(bloco)
	for material: Material in por_material:
		_juntar(material, por_material[material])


func _juntar(material: Material, blocos: Array) -> void:
	var construtor: SurfaceTool = SurfaceTool.new()
	for bloco: Bloco in blocos:
		construtor.append_from(bloco.malha_visual().mesh, 0, bloco.transform)
		bloco.malha_visual().queue_free()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = construtor.commit()
	malha.material_override = material
	add_child(malha)
