class_name TabelaSaque
extends Resource
## O que costuma haver num tipo de móvel. Edite os .tres desta pasta para mudar a sorte.

## Chance de não haver nada.
@export_range(0.0, 1.0) var vazio: float = 0.2
@export var minimo: int = 1
@export var maximo: int = 2
## Item → (peso no sorteio, menor quantidade, maior quantidade).
@export var itens: Dictionary[DadosItem, Vector3] = {}


## fartura muda a quantidade média: 0,6 tira quatro em cada dez coisas; 1,5 dá meia rodada a mais.
func sortear(sorte: RandomNumberGenerator, fartura: float = 1.0) -> Array[PilhaItem]:
	var saida: Array[PilhaItem] = _rodada(sorte)
	if fartura > 1.0 and sorte.randf() < fartura - 1.0:
		saida.append_array(_rodada(sorte))
	elif fartura < 1.0:
		saida = saida.filter(func(_pilha: PilhaItem) -> bool: return sorte.randf() < fartura)
	return saida


func _rodada(sorte: RandomNumberGenerator) -> Array[PilhaItem]:
	var saida: Array[PilhaItem] = []
	if sorte.randf() < vazio:
		return saida
	var restam: Dictionary[DadosItem, Vector3] = itens.duplicate()
	for vez: int in sorte.randi_range(minimo, maximo):
		var escolhido: DadosItem = _escolher(restam, sorte)
		if escolhido == null:
			break
		var conta: Vector3 = restam[escolhido]
		saida.append(PilhaItem.new(escolhido, sorte.randi_range(int(conta.y), int(conta.z))))
		restam.erase(escolhido)
	return saida


static func _escolher(restam: Dictionary[DadosItem, Vector3], sorte: RandomNumberGenerator) -> DadosItem:
	var total: float = 0.0
	for item: DadosItem in restam:
		total += restam[item].x
	var alvo: float = sorte.randf() * total
	for item: DadosItem in restam:
		alvo -= restam[item].x
		if alvo <= 0.0:
			return item
	return null
