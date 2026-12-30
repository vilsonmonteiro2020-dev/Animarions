class_name DadosObjetivo
extends Resource
## Uma tarefa da história. O texto vem da tradução: OBJ_<ID>.

enum Condicao {
	## Ter um item com o id em "alvo".
	ITEM,
	## Ter qualquer item da categoria escolhida.
	CATEGORIA,
	## Acontecer o evento com o nome em "alvo".
	EVENTO,
}

@export var id: StringName
@export var condicao: Condicao = Condicao.EVENTO
@export var alvo: StringName
@export var categorias: Array[DadosItem.Categoria] = []


func texto() -> StringName:
	return "OBJ_" + String(id).to_upper()
