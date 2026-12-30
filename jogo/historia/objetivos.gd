class_name Objetivos
extends Node
## Acompanha a lista de tarefas. Podem ser cumpridas fora de ordem.

signal mudou
signal concluido(objetivo: DadosObjetivo)

@export var lista: Array[DadosObjetivo] = []
@export var jogador: Jogador

var feitos: Dictionary[StringName, bool] = {}


func _ready() -> void:
	jogador.inventario.item_recebido.connect(_ao_receber)


func atual() -> DadosObjetivo:
	for objetivo: DadosObjetivo in lista:
		if not feitos.has(objetivo.id):
			return objetivo
	return null


func registrar_evento(evento: StringName) -> void:
	for objetivo: DadosObjetivo in lista:
		if objetivo.condicao == DadosObjetivo.Condicao.EVENTO and objetivo.alvo == evento:
			_concluir(objetivo)


func _ao_receber(item: DadosItem, _quantidade: int) -> void:
	for objetivo: DadosObjetivo in lista:
		if ((objetivo.condicao == DadosObjetivo.Condicao.ITEM and objetivo.alvo == item.id)
				or (objetivo.condicao == DadosObjetivo.Condicao.CATEGORIA
					and item.categoria in objetivo.categorias)):
			_concluir(objetivo)


func _concluir(objetivo: DadosObjetivo) -> void:
	if feitos.has(objetivo.id):
		return
	feitos[objetivo.id] = true
	concluido.emit(objetivo)
	mudou.emit()
