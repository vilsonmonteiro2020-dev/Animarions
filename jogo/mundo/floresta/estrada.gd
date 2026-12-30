class_name Estrada
extends RefCounted
## Traçado da estrada de lama: um circuito fechado, em volta da origem.

const MEIA_LARGURA: float = 2.6
const RAIO: Vector2 = Vector2(46.0, 27.0)
const PASSOS: int = 240


## Ponto do eixo da estrada. volta vai de 0 a 1.
static func ponto(volta: float) -> Vector3:
	var giro: float = volta * TAU
	var folga: float = 1.0 + 0.09 * sin(giro * 3.0 + 0.6) + 0.05 * sin(giro * 5.0)
	return Vector3(cos(giro) * RAIO.x * folga, 0.0, sin(giro) * RAIO.y * folga)


static func eixo() -> PackedVector2Array:
	var pontos: PackedVector2Array = []
	for passo: int in PASSOS + 1:
		var lugar: Vector3 = ponto(float(passo) / PASSOS)
		pontos.append(Vector2(lugar.x, lugar.z))
	return pontos


## Distância de um lugar até o meio da estrada.
static func distancia(lugar: Vector2, pontos: PackedVector2Array) -> float:
	var menor: float = INF
	for indice: int in pontos.size() - 1:
		var perto: Vector2 = Geometry2D.get_closest_point_to_segment(
			lugar, pontos[indice], pontos[indice + 1])
		menor = minf(menor, lugar.distance_squared_to(perto))
	return sqrt(menor)
