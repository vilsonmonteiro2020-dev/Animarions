class_name DadosPosto
extends Resource
## Onde moram certas pessoas: um prédio do mapa e o lugar de cada uma em volta dele.

@export var id: StringName
## Letra da planta (como "f", o farol)...
@export var lugar: String = ""
## ...ou a quadra e o nome do prédio.
@export var quadra: Vector2i = Vector2i(-1, -1)
@export var predio: String = ""
@export var pessoas: Array[DadosHumano] = []
## Lugar de cada pessoa, medido do prédio. A frente dele é +Z.
@export var pontos: Array[Vector3] = []
## Dias até o posto se encher de novo depois que todos caírem. Zero = nunca.
@export var volta_em: float = 0.0


func onde() -> Transform3D:
	if lugar != "":
		return PlantaCidade.procurar(lugar)[0]
	for construido: Array in PlantaCidade.montar(quadra).predios:
		if construido[0] == predio:
			return PlantaCidade.no_mundo(construido[1] as Transform3D, quadra)
	push_error("posto sem prédio: %s" % id)
	return Transform3D.IDENTITY
