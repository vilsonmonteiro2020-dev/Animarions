class_name Oficina
extends RefCounted
## O que a bancada sabe fazer, sem tela: consertar, instalar peças e fabricar.

const PASTA: String = "res://bancada/receitas/"

static var _receitas: Array[DadosReceita] = []


static func receitas() -> Array[DadosReceita]:
	if _receitas.is_empty():
		for arquivo: String in ResourceLoader.list_directory(PASTA):
			_receitas.append(load(PASTA + arquivo) as DadosReceita)
	return _receitas


static func pode_fabricar(inventario: Inventario, receita: DadosReceita) -> bool:
	return inventario.tem_tudo(receita.ingredientes)


static func fabricar(inventario: Inventario, receita: DadosReceita) -> bool:
	if not pode_fabricar(inventario, receita):
		return false
	inventario.consumir_tudo(receita.ingredientes)
	inventario.adicionar(PilhaItem.new(receita.resultado.item, receita.resultado.quantidade))
	return true


## Tudo o que tem conserto e está gasto: na mão, no corpo e na mochila.
static func gastos(inventario: Inventario) -> Array[PilhaItem]:
	return _todas(inventario).filter(func(pilha: PilhaItem) -> bool:
		return not pilha.item.conserto.is_empty() and pilha.durabilidade < 99.5)


static func pode_consertar(inventario: Inventario, pilha: PilhaItem) -> bool:
	return pilha.durabilidade < 99.5 and inventario.tem_tudo(pilha.item.conserto)


static func consertar(inventario: Inventario, pilha: PilhaItem) -> bool:
	if not pode_consertar(inventario, pilha):
		return false
	inventario.consumir_tudo(pilha.item.conserto)
	pilha.durabilidade = minf(pilha.durabilidade + pilha.item.conserta, 100.0)
	pilha.emperrada = false
	inventario.mudou.emit()
	return true


## Armas que aceitam alguma peça.
static func armas(inventario: Inventario) -> Array[PilhaItem]:
	return _todas(inventario).filter(func(pilha: PilhaItem) -> bool:
		return pilha.item.arma != null and not pilha.item.arma.encaixes.is_empty())


static func pecas_que_servem(inventario: Inventario, arma: PilhaItem) -> Array[PilhaItem]:
	return inventario.pilhas.filter(func(pilha: PilhaItem) -> bool:
		return pilha.item.peca != null and arma.item.arma.aceita(pilha.item.peca) and arma.peca(pilha.item.peca.tipo) == null)


static func instalar(inventario: Inventario, arma: PilhaItem, peca: PilhaItem) -> bool:
	if not arma.item.arma.aceita(peca.item.peca) or arma.peca(peca.item.peca.tipo) != null:
		return false
	arma.pecas.append(peca.copiar(1))
	inventario.retirar(peca, 1)
	return true


static func remover(inventario: Inventario, arma: PilhaItem, peca: PilhaItem) -> void:
	arma.pecas.erase(peca)
	inventario.pilhas.append(peca)
	# Sem o carregador maior, as balas que sobram voltam para a mochila.
	var sobra: int = arma.municao - arma.capacidade()
	if arma.item.arma is DadosArmaFogo and sobra > 0:
		arma.municao -= sobra
		inventario.adicionar(PilhaItem.new((arma.item.arma as DadosArmaFogo).municao, sobra))
	inventario.mudou.emit()


static func _todas(inventario: Inventario) -> Array[PilhaItem]:
	var lista: Array[PilhaItem] = []
	lista.assign(inventario.equipados.values())
	lista.append_array(inventario.pilhas)
	return lista
