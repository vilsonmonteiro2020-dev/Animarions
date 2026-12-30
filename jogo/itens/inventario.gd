class_name Inventario
extends RefCounted
## Lista de itens com limite de peso. Serve ao jogador e a armários e gavetas.

signal mudou
signal item_recebido(item: DadosItem, quantidade: int)
signal arma_quebrou(item: DadosItem)
## Uma peça do traje se rasgou.
signal peca_rasgou(item: DadosItem)
## Falta pouco para a arma quebrar.
signal arma_gasta

const CAPACIDADE_SEM_MOCHILA: float = 8.0
## Dá para carregar um pouco além do limite, mas o jogador fica lento.
const FOLGA_EXCESSO: float = 1.3
const LENTIDAO_MAXIMA: float = 0.5
const ARMA_FRACA: float = 25.0

var pilhas: Array[PilhaItem] = []
## Mochila, roupa, traje e arma em uso: ficam fora da lista, mas pesam.
var equipados: Dictionary[DadosItem.Lugar, PilhaItem] = {}
var sem_limite: bool = false
## Limite próprio, em kg, como o de um porta-malas. Zero = o da mochila.
var limite: float = 0.0
## Estado da arma que está na mão, de 0 a 100.
var durabilidade_na_mao: float:
	get:
		return na_mao().durabilidade if na_mao() != null else 100.0
	set(valor):
		if na_mao() != null:
			na_mao().durabilidade = valor


func capacidade() -> float:
	if limite > 0.0:
		return limite
	if equipados.has(DadosItem.Lugar.MOCHILA):
		return equipados[DadosItem.Lugar.MOCHILA].item.capacidade
	return CAPACIDADE_SEM_MOCHILA


func peso() -> float:
	var total: float = 0.0
	for pilha: PilhaItem in pilhas:
		total += pilha.peso()
	for pilha: PilhaItem in equipados.values():
		total += pilha.peso()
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
		var nova: PilhaItem = pilha.copiar(1 if pilha.item.tem_estado() else mini(resta, pilha.item.maximo_por_pilha))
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
	return consumir(id, 1) == 1


## Tira até tantas unidades, de quantas pilhas precisar. Devolve quantas conseguiu.
func consumir(id: StringName, quantas: int) -> int:
	var falta: int = quantas
	for pilha: PilhaItem in pilhas.duplicate():
		if falta > 0 and pilha.item.id == id:
			var parte: int = mini(falta, pilha.quantidade)
			falta -= parte
			retirar(pilha, parte)
	return quantas - falta


func tem_tudo(lista: Array[ItemQuantidade]) -> bool:
	return lista.all(func(parte: ItemQuantidade) -> bool: return contar(parte.item.id) >= parte.quantidade)


func consumir_tudo(lista: Array[ItemQuantidade]) -> void:
	for parte: ItemQuantidade in lista:
		consumir(parte.item.id, parte.quantidade)


func tem_categoria(categoria: DadosItem.Categoria) -> bool:
	return (pilhas.any(func(pilha: PilhaItem) -> bool: return pilha.item.categoria == categoria)
		or equipados.values().any(func(pilha: PilhaItem) -> bool: return pilha.item.categoria == categoria))


func equipar(pilha: PilhaItem) -> void:
	var item: DadosItem = pilha.item
	var antiga: PilhaItem = equipados.get(item.lugar)
	equipados[item.lugar] = pilha.copiar(1)
	retirar(pilha, 1)
	if antiga != null:
		# Troca direta: a peça antiga volta para a lista mesmo com excesso de peso.
		_guardar(antiga)
	mudou.emit()


func _guardar(volta: PilhaItem) -> void:
	for pilha: PilhaItem in pilhas:
		if pilha.aceita(volta):
			pilha.quantidade += volta.quantidade
			return
	pilhas.append(volta)


## Falha se, sem a mochila, o resto ficar pesado demais para carregar.
func desequipar(lugar: DadosItem.Lugar) -> bool:
	if lugar == DadosItem.Lugar.MOCHILA and peso() > CAPACIDADE_SEM_MOCHILA * FOLGA_EXCESSO:
		return false
	var volta: PilhaItem = equipados[lugar]
	equipados.erase(lugar)
	_guardar(volta)
	mudou.emit()
	return true


## Arma na mão, ou null com as mãos vazias.
func arma() -> DadosArma:
	return na_mao().item.arma if na_mao() != null else null


func na_mao() -> PilhaItem:
	return equipados.get(DadosItem.Lugar.MAO)


## Some com o que está na mão: arremessou ou quebrou.
func soltar_da_mao() -> void:
	equipados.erase(DadosItem.Lugar.MAO)
	mudou.emit()


## Cada uso gasta a arma. No zero ela quebra e some da mão; arma de fogo só para de funcionar.
func gastar_arma(quanto: float) -> void:
	var arma_: PilhaItem = na_mao()
	if quanto <= 0.0 or arma_ == null:
		return
	var antes: float = arma_.durabilidade
	arma_.durabilidade = maxf(antes - quanto, 0.0)
	if arma_.durabilidade <= 0.0 and arma_.item.arma is not DadosArmaFogo:
		# As peças instaladas se salvam.
		for solta: PilhaItem in arma_.pecas:
			pilhas.append(solta)
		soltar_da_mao()
		arma_quebrou.emit(arma_.item)
	elif antes >= ARMA_FRACA and arma_.durabilidade < ARMA_FRACA:
		arma_gasta.emit()


## A peça do traje perde durabilidade; no zero, se rasga e some.
func gastar_peca(lugar: DadosItem.Lugar, quanto: float) -> void:
	var pilha: PilhaItem = equipados.get(lugar)
	if pilha == null:
		return
	pilha.durabilidade -= quanto
	if pilha.durabilidade <= 0.0:
		equipados.erase(lugar)
		mudou.emit()
		peca_rasgou.emit(pilha.item)


## Quanto o traje inteiro aumenta o barulho dos passos.
func barulho_do_traje() -> float:
	var total: float = 0.0
	for pilha: PilhaItem in equipados.values():
		if pilha.item.protecao != null:
			total += pilha.item.protecao.barulho
	return total


func aquecimento() -> float:
	var total: float = 0.0
	for pilha: PilhaItem in equipados.values():
		total += pilha.item.aquecimento
	return total
