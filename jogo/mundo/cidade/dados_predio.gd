class_name DadosPredio
extends Resource
## Um tipo de construção, já com as malhas prontas. Feito por ferramentas/assar_predios.gd.
##
## Todas as casas do mesmo tipo usam a mesma malha, então a cidade inteira cabe na memória do celular.
## A frente fica em +Z e o piso, em y = 0.

## Paredes, telhado e fachada.
@export var fora: ArrayMesh
## Piso, divisórias e móveis: só aparece de perto.
@export var dentro: ArrayMesh
## Versão simples, para ver ao longe.
@export var longe: ArrayMesh
## Colisão: centro, tamanho e giro (x em graus, para rampa de escada; y no lugar do giro) de cada caixa, em trios.
@export var caixas: PackedVector3Array = []
## Largura e profundidade ocupadas.
@export var medida: Vector2 = Vector2.ONE
## Partes cobertas por teto: retângulo em x e z.
@export var cobertos: Array[Rect2] = []
@export var teto: float = 2.8
## Portas, móveis com itens, camas e placas. Cada uma é um dicionário com "tipo" e "onde".
@export var pecas: Array[Dictionary] = []
## Janelas por onde uma pessoa passa: "onde" (peitoril, no meio), "giro" (+Z para a rua), "largura", "alto", "peitoril",
## "tipo" e "caixa" (qual das caixas de colisão é o vidro).
@export var janelas: Array[Dictionary] = []
## Onde pode haver zumbi lá dentro.
@export var tocas: PackedVector3Array = []
## Chance de cada um desses lugares ter um morto. PlantaCidade.NA_TOCA vale mais.
@export var morto: float = 0.3

var _formas: Array[BoxShape3D] = []


## As formas de colisão são criadas uma vez e servem a todas as casas iguais.
func formas() -> Array[BoxShape3D]:
	if _formas.is_empty():
		for indice: int in range(0, caixas.size(), 3):
			var forma: BoxShape3D = BoxShape3D.new()
			forma.size = caixas[indice + 1]
			_formas.append(forma)
	return _formas
