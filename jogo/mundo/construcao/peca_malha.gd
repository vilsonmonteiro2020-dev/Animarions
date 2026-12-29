@tool
class_name PecaMalha
extends RefCounted
## Funções comuns para gerar a malha das peças de cenário.


## Acrescenta um retângulo. O lado visível é o de direita × cima.
static func face(construtor: SurfaceTool, centro: Vector3, direita: Vector3, cima: Vector3,
		largura: float, altura: float) -> void:
	var dx: Vector3 = direita * largura * 0.5
	var dy: Vector3 = cima * altura * 0.5
	var cantos: Array[Vector3] = [centro - dx - dy, centro - dx + dy, centro + dx + dy, centro + dx - dy]
	construtor.set_normal(direita.cross(cima))
	for indice: int in [0, 1, 2, 0, 2, 3]:
		var ponto: Vector3 = cantos[indice]
		# Textura em metros, contada a partir da base da peça.
		construtor.set_uv(Vector2(ponto.dot(direita), -ponto.dot(cima)))
		construtor.add_vertex(ponto)
