class_name Dinossauro
extends StaticBody3D
## Dinossauro parado na chuva: respira, mexe a cauda e acompanha com a cabeça quem se mexe perto.
##
## É cenário: ainda não anda nem ataca.

@export var alvos: Array[Node3D] = []
@export var alcance: float = 28.0
## Quanto a cabeça pode virar (radianos).
@export var limite: float = 0.75

var olhar: float = 0.0

var _peles: Array[ShaderMaterial] = []


func _ready() -> void:
	for no: Node in find_children("*", "MeshInstance3D", true, false):
		var pele: ShaderMaterial = (no as MeshInstance3D).material_override as ShaderMaterial
		if pele != null:
			_peles.append(pele)


func _process(delta: float) -> void:
	olhar = lerpf(olhar, _angulo_do_alvo(), 1.0 - exp(-1.6 * delta))
	for pele: ShaderMaterial in _peles:
		pele.set_shader_parameter(&"olhar", olhar)


func _angulo_do_alvo() -> float:
	var melhor: float = 0.0
	var menor: float = alcance
	for alvo: Node3D in alvos:
		var ponto: Vector3 = to_local(alvo.global_position)
		var angulo: float = atan2(ponto.x, ponto.z)
		# Não torce o pescoço para trás.
		if ponto.length() < menor and absf(angulo) < 2.2:
			menor = ponto.length()
			melhor = clampf(angulo, -limite, limite)
	return melhor
