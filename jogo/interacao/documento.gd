class_name Documento
extends Interagivel
## Bilhete, prontuário ou gravador que o jogador lê ou escuta.

@export var dados: DadosDocumento


func _ready() -> void:
	var gravador: bool = dados.tipo == DadosDocumento.Tipo.GRAVACAO
	var forma: BoxMesh = BoxMesh.new()
	forma.size = Vector3(0.12, 0.035, 0.08) if gravador else Vector3(0.15, 0.004, 0.21)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.15, 0.17) if gravador else Color(0.85, 0.82, 0.7)
	material.emission_enabled = true
	material.emission = Color(0.7, 0.15, 0.1) if gravador else material.albedo_color
	material.emission_energy_multiplier = 0.15
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	malha.material_override = material
	malha.position.y = forma.size.y * 0.5 + 0.002
	add_child(malha)


func texto_acao(_jogador: Jogador) -> StringName:
	return (&"ACAO_OUVIR" if dados.tipo == DadosDocumento.Tipo.GRAVACAO else &"ACAO_LER")


func interagir(jogador: Jogador) -> void:
	jogador.guardar_documento(dados)
	jogador.documento_aberto.emit(dados)
