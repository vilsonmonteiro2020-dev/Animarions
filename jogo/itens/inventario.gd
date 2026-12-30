class_name Inventario
extends RefCounted
## Lista de itens com limite de peso. Serve ao jogador e a armários e gavetas.

signal mudou
signal item_recebido(item: DadosItem, quantidade: int)

const CAPACIDADE_SEM_MOCHILA: float = 8.0
## Dá para carregar um pouco além do limite, mas o jogador fica lento.
const FOLGA_EXCESSO: float = 1.3
const LENTIDAO_MAXIMA: float = 0.5

var pilhas: Array[PilhaItem] = []
## Mochila e roupa em uso: ficam fora da lista, mas pesam.
var equipados: Dictionary[DadosItem.Lugar, DadosItem] = {}
var sem_limite: bool = false


func capacidade() -> float:
	if equipados.has(DadosItem.Lugar.MOCHILA):
		return equipados[DadosItem.Lugar.MOCHILA].capacidade
	return CAPACIDADE_SEM_MOCHILA


func peso() -> float:
	var total: float = 0.0
	for pilha: PilhaItem in pilhas:
		total += pilha.peso()
	for item: DadosItem in equipados.values():
		total += item.peso
	return total


## 1 = velocidade normal; cai quando passa do limite de peso.
func fator_velocidade() -> float:
	return clampf(remap(peso(), capacidade(), capacidade() * FOLGA_EXCESSO, 1.0, LENTIDAO_MAXIMA),
		LENTIDAO_MAXIMA, 1.0)


func cabem(item: DadosItem) -> int:
	if sem_limite or item.peso <= 0.0:
		return 999
	return maxi(floori((capacidade() * FOLGA_EXCESSO - peso() + 0.001) / item.peso), 0)


## Guarda o que couber e devolve quantas unidades ficaram de fora.
func adicionar(pilha: PilhaItem) -> int:
	var entrando: int = mini(pilha.quantidade, cabem(pilha.item))
	var resta: int = entrando
	for existente: PilhaItem in pilhas:
		if resta > 0 and existente.aceita(pilha):
			var soma: int = mini(resta, pilha.item.maximo_por_pilha - existente.quantidade)
			existente.quantidade += soma
			resta -= soma
	while resta > 0:
		var nova: PilhaItem = PilhaItem.new(pilha.item, mini(resta, pilha.item.maximo_por_pilha))
		nova.criado_em = pilha.criado_em
		pilhas.append(nova)
		resta -= nova.quantidade
	if entrando > 0:
		mudou.emit()
		item_recebido.emit(pilha.item, entrando)
	return pilha.quantidade - entrando


func retirar(pilha: PilhaItem, quantidade: int) -> void:
	pilha.quantidade -= quantidade
	if pilha.quantidade <= 0:
		pilhas.erase(pilha)
	mudou.emit()


## Passa a pilha inteira, ou o que couber, para outro inventário.
func transferir(pilha: PilhaItem, destino: Inventario) -> bool:
	var sobrou: int = destino.adicionar(pilha)
	var passou: int = pilha.quantidade - sobrou
	if passou > 0:
		retirar(pilha, passou)
	return sobrou == 0


func contar(id: StringName) -> int:
	var total: int = 0
	for pilha: PilhaItem in pilhas:
		if pilha.item.id == id:
			total += pilha.quantidade
	return total


func tem(id: StringName) -> bool:
	return contar(id) > 0


func gastar(id: StringName) -> bool:
	for pilha: PilhaItem in pilhas:
		if pilha.item.id == id:
			retirar(pilha, 1)
			return true
	return false


func tem_categoria(categoria: DadosItem.Categoria) -> bool:
	return (pilhas.any(func(pilha: PilhaItem) -> bool: return pilha.item.categoria == categoria)
		or equipados.values().any(func(item: DadosItem) -> bool: return item.categoria == categoria))


func equipar(pilha: PilhaItem) -> void:
	var item: DadosItem = pilha.item
	var antigo: DadosItem = equipados.get(item.lugar)
	retirar(pilha, 1)
	equipados[item.lugar] = item
	if antigo != null:
		# Troca direta: a peça antiga volta para a lista mesmo com excesso de peso.
		pilhas.append(PilhaItem.new(antigo))
	mudou.emit()


## Falha se, sem a mochila, o resto ficar pesado demais para carregar.
func desequipar(lugar: DadosItem.Lugar) -> bool:
	var item: DadosItem = equipados[lugar]
	if lugar == DadosItem.Lugar.MOCHILA and peso() > CAPACIDADE_SEM_MOCHILA * FOLGA_EXCESSO:
		return false
	equipados.erase(lugar)
	pilhas.append(PilhaItem.new(item))
	mudou.emit()
	return true


## Arma na mão, ou null com as mãos vazias.
func arma() -> DadosArma:
	return equipados[DadosItem.Lugar.MAO].arma if equipados.has(DadosItem.Lugar.MAO) else null


func aquecimento() -> float:
	var total: float = 0.0
	for item: DadosItem in equipados.values():
		total += item.aquecimento
	return total
