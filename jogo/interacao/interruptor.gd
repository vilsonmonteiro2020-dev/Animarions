class_name Interruptor
extends Interagivel
## Liga e desliga as lâmpadas de um circuito, quando há energia.

@export var circuito: StringName

var ligado: bool = true


func _ready() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.84, 0.78)
	var forma: BoxMesh = BoxMesh.new()
	forma.size = Vector3(0.09, 0.13, 0.025)
	forma.material = material
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	add_child(malha)


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_INTERRUPTOR"


func interagir(jogador: Jogador) -> void:
	Sons.tocar_em(&"interruptor", global_position)
	if not RedeEletrica.de(self).ligada:
		jogador.aviso.emit(&"AVISO_SEM_ENERGIA")
		return
	por(not ligado)


func por(aceso: bool) -> void:
	ligado = aceso
	for no: Node in get_tree().get_nodes_in_group(&"lampadas"):
		var lampada: Lampada = no
		if lampada.circuito == circuito and RedeEletrica.de(lampada) == RedeEletrica.de(self):
			lampada.alternar_circuito(ligado)
