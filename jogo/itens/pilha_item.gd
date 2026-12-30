class_name PilhaItem
extends RefCounted
## Unidades iguais de um item dentro de um inventário.

enum Estado { BOM, PASSADO, ESTRAGADO }

const PARTE_PASSADA: float = 0.7

var item: DadosItem
var quantidade: int
## Minuto do relógio do mundo em que a comida ficou pronta.
var criado_em: float
## Estado da arma, de 0 (quebrada) a 100.
var durabilidade: float = 100.0


func _init(novo_item: DadosItem, nova_quantidade: int = 1, idade_minutos: float = 0.0) -> void:
	item = novo_item
	quantidade = nova_quantidade
	criado_em = TempoJogo.minutos - idade_minutos


func peso() -> float:
	return item.peso * quantidade


func estado() -> Estado:
	if item.horas_para_estragar <= 0.0:
		return Estado.BOM
	var parte: float = (TempoJogo.minutos - criado_em) / (item.horas_para_estragar * 60.0)
	if parte >= 1.0:
		return Estado.ESTRAGADO
	return Estado.PASSADO if parte >= PARTE_PASSADA else Estado.BOM


## Comida de idades diferentes não se mistura: a velha não pode rejuvenescer.
func aceita(outra: PilhaItem) -> bool:
	return (outra.item == item and item.arma == null and quantidade < item.maximo_por_pilha
		and (item.horas_para_estragar <= 0.0 or absf(outra.criado_em - criado_em) < 60.0))
