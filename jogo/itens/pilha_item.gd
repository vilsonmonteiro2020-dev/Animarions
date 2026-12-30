class_name PilhaItem
extends RefCounted
## Unidades iguais de um item dentro de um inventário.

enum Estado { BOM, PASSADO, ESTRAGADO }

const PARTE_PASSADA: float = 0.7

var item: DadosItem
var quantidade: int
## Minuto do relógio do mundo em que a comida ficou pronta.
var criado_em: float
## Estado da arma ou da peça de roupa, de 0 (quebrada) a 100.
var durabilidade: float = 100.0
## Balas dentro da arma.
var municao: int = 0
## A arma travou: precisa recarregar para soltar.
var emperrada: bool = false
## Peças instaladas, cada uma com o próprio desgaste.
var pecas: Array[PilhaItem] = []


func _init(novo_item: DadosItem, nova_quantidade: int = 1, idade_minutos: float = 0.0) -> void:
	item = novo_item
	quantidade = nova_quantidade
	criado_em = TempoJogo.minutos - idade_minutos


## Outra pilha igual, com o mesmo estado.
func copiar(nova_quantidade: int = quantidade) -> PilhaItem:
	var copia: PilhaItem = PilhaItem.new(item, nova_quantidade)
	copia.criado_em = criado_em
	copia.durabilidade = durabilidade
	copia.municao = municao
	copia.emperrada = emperrada
	copia.pecas = pecas.duplicate()
	return copia


func peso() -> float:
	var total: float = item.peso * quantidade
	for instalada: PilhaItem in pecas:
		total += instalada.peso()
	return total


## A peça instalada desse tipo, ou null.
func peca(tipo: DadosPeca.Tipo) -> PilhaItem:
	for instalada: PilhaItem in pecas:
		if instalada.item.peca.tipo == tipo:
			return instalada
	return null


## Quantas balas cabem, contando o carregador maior.
func capacidade() -> int:
	var fogo: DadosArmaFogo = item.arma as DadosArmaFogo
	if fogo == null:
		return 0
	return fogo.capacidade + (fogo.capacidade_extra if peca(DadosPeca.Tipo.CARREGADOR) != null else 0)


## Junta o efeito de todas as peças instaladas em um dos números de DadosPeca.
func fator(qual: StringName) -> float:
	var total: float = 1.0
	for instalada: PilhaItem in pecas:
		total *= instalada.item.peca.get(qual) as float
	return total


## Cada uso gasta as peças. Devolve verdadeiro se alguma acabou.
func gastar_pecas() -> bool:
	var antes: int = pecas.size()
	for instalada: PilhaItem in pecas.duplicate():
		instalada.durabilidade -= instalada.item.peca.gasta
		if instalada.durabilidade <= 0.0:
			pecas.erase(instalada)
	return pecas.size() < antes


func estado() -> Estado:
	if item.horas_para_estragar <= 0.0:
		return Estado.BOM
	var parte: float = (TempoJogo.minutos - criado_em) / (item.horas_para_estragar * 60.0)
	if parte >= 1.0:
		return Estado.ESTRAGADO
	return Estado.PASSADO if parte >= PARTE_PASSADA else Estado.BOM


## Comida de idades diferentes não se mistura: a velha não pode rejuvenescer.
func aceita(outra: PilhaItem) -> bool:
	return (outra.item == item and not item.tem_estado() and quantidade < item.maximo_por_pilha
		and (item.horas_para_estragar <= 0.0 or absf(outra.criado_em - criado_em) < 60.0))
