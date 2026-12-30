class_name VisualItem
extends RefCounted
## Aparência dos itens. O nome da malha é o id do item.
##
## Itens comuns e armas moram em dois arquivos, cada um com a própria textura (ferramentas/gerar_itens.py
## e gerar_armas.py). O traje usa os materiais de tecido dele, e capacete e colete, os da tropa.

const COMUNS: String = "res://itens/modelos/itens.glb"
const ARMAS: String = "res://itens/modelos/armas.glb"
const DO_CARRO: String = "res://itens/modelos/itens_carro.glb"
## Mesmo modelo, outro item.
const IGUAIS: Dictionary[StringName, StringName] = {&"galao_vazio": &"galao_gasolina", &"chave_jipe": &"chave_garagem"}
const TRAJE: String = "res://traje/modelos/itens_traje.glb"
const MATERIAL: ShaderMaterial = preload("res://itens/modelos/item.tres")
const MATERIAL_ARMA: ShaderMaterial = preload("res://itens/modelos/arma.tres")
const MATERIAL_CARRO: ShaderMaterial = preload("res://itens/modelos/item_carro.tres")
const VIDRO: StandardMaterial3D = preload("res://itens/modelos/vidro.tres")
const DE_TROPA: Dictionary[StringName, String] = {&"colete_tatico": "colete_tatico"}

static var _malhas: Dictionary[StringName, Mesh] = {}
## De qual arquivo cada malha veio.
static var _origem: Dictionary[StringName, String] = {}
static var _brilhantes: Dictionary[ShaderMaterial, ShaderMaterial] = {}


static func tem(item: DadosItem) -> bool:
	_carregar()
	return _malhas.has(item.id)


static func criar(item: DadosItem) -> MeshInstance3D:
	return criar_malha(item.id)


## Também serve para partes soltas, como o ferrolho de uma arma.
static func criar_malha(nome: StringName) -> MeshInstance3D:
	_carregar()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = _malhas[nome]
	for i: int in malha.mesh.get_surface_count():
		malha.set_surface_override_material(i, material_de(nome, i))
	return malha


static func material_de(nome: StringName, superficie: int = 0) -> Material:
	_carregar()
	if _origem[nome] == TRAJE:
		return Traje.material_de(_malhas[nome], superficie)
	if DE_TROPA.has(nome):
		return load(Armadura.PASTA + DE_TROPA[nome] + ".tres") as Material
	if superficie > 0:
		return VIDRO
	if _origem[nome] == DO_CARRO:
		return MATERIAL_CARRO
	return MATERIAL_ARMA if _origem[nome] == ARMAS else MATERIAL


## Com um brilho leve: item no chão precisa ser visto no escuro, numa tela pequena.
static func criar_para_o_chao(item: DadosItem) -> MeshInstance3D:
	var malha: MeshInstance3D = criar(item)
	var comum: ShaderMaterial = malha.get_surface_override_material(0) as ShaderMaterial
	if comum in [MATERIAL, MATERIAL_ARMA, MATERIAL_CARRO]:
		if not _brilhantes.has(comum):
			_brilhantes[comum] = comum.duplicate() as ShaderMaterial
			_brilhantes[comum].set_shader_parameter(&"brilho_no_escuro", 0.14)
		malha.set_surface_override_material(0, _brilhantes[comum])
	return malha


static func _carregar() -> void:
	if not _malhas.is_empty():
		return
	for arquivo: String in [COMUNS, ARMAS, TRAJE, DO_CARRO]:
		_juntar(arquivo, arquivo, &"")
	for id: StringName in DE_TROPA:
		_juntar(Armadura.PASTA + DE_TROPA[id] + ".glb", Armadura.PASTA, id)
	for id: StringName in IGUAIS:
		_malhas[id] = _malhas[IGUAIS[id]]
		_origem[id] = _origem[IGUAIS[id]]


static func _juntar(arquivo: String, origem: String, nome: StringName) -> void:
	var cena: Node = (load(arquivo) as PackedScene).instantiate()
	for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
		var chave: StringName = no.name if nome == &"" else nome
		_malhas[chave] = (no as MeshInstance3D).mesh
		_origem[chave] = origem
	cena.free()
