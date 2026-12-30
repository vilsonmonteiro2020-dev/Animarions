class_name VisualItem
extends RefCounted
## Aparência dos itens. Todos os modelos moram em um arquivo só e dividem a mesma textura.
##
## Saem de ferramentas/gerar_itens.py. O nome da malha é o id do item.

const CENA: String = "res://itens/modelos/itens.glb"
const MATERIAL: ShaderMaterial = preload("res://itens/modelos/item.tres")
const VIDRO: StandardMaterial3D = preload("res://itens/modelos/vidro.tres")

static var _malhas: Dictionary[StringName, Mesh] = {}
static var _brilhante: ShaderMaterial


static func tem(item: DadosItem) -> bool:
	_carregar()
	return _malhas.has(item.id)


static func criar(item: DadosItem) -> MeshInstance3D:
	_carregar()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = _malhas[item.id]
	malha.set_surface_override_material(0, MATERIAL)
	if malha.mesh.get_surface_count() > 1:
		malha.set_surface_override_material(1, VIDRO)
	return malha


## Com um brilho leve: item no chão precisa ser visto no escuro, numa tela pequena.
static func criar_para_o_chao(item: DadosItem) -> MeshInstance3D:
	var malha: MeshInstance3D = criar(item)
	if _brilhante == null:
		_brilhante = MATERIAL.duplicate() as ShaderMaterial
		_brilhante.set_shader_parameter(&"brilho_no_escuro", 0.14)
	malha.set_surface_override_material(0, _brilhante)
	return malha


static func _carregar() -> void:
	if not _malhas.is_empty():
		return
	var cena: Node = (load(CENA) as PackedScene).instantiate()
	for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
		_malhas[no.name] = (no as MeshInstance3D).mesh
	cena.free()
