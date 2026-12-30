class_name MateriaisPbr
extends RefCounted
## Liga e desliga o relevo, a rugosidade e as sombras miúdas de todos os materiais do cenário.
##
## Os materiais são os mesmos objetos no jogo inteiro: mudar aqui muda em todo lugar.

const PASTAS: Array[String] = ["res://mundo/materiais/", "res://mundo/cidade/materiais/"]

static var _ligado: bool = true
## Material → [relevo, mapa de rugosidade, rugosidade, sombra miúda], para poder voltar.
static var _antes: Dictionary[StandardMaterial3D, Array] = {}


static func aplicar(ligado: bool) -> void:
	if ligado == _ligado:
		return
	_ligado = ligado
	RenderingServer.global_shader_parameter_set(&"relevo_das_texturas", 1.0 if ligado else 0.0)
	if ligado:
		for material: StandardMaterial3D in _antes:
			var como: Array = _antes[material]
			material.normal_enabled = como[0]
			material.roughness_texture = como[1]
			material.roughness = como[2]
			material.ao_enabled = como[3]
		_antes.clear()
		return
	for pasta: String in PASTAS:
		for arquivo: String in ResourceLoader.list_directory(pasta):
			var material: StandardMaterial3D = load(pasta + arquivo) as StandardMaterial3D if arquivo.ends_with(".tres") else null
			if material == null:
				continue
			_antes[material] = [material.normal_enabled, material.roughness_texture, material.roughness, material.ao_enabled]
			material.normal_enabled = false
			material.ao_enabled = false
			if material.roughness_texture != null:
				material.roughness_texture = null
				material.roughness = 0.85
