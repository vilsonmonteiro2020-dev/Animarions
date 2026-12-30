class_name Mecanica
extends RefCounted
## O que se sabe fazer em um carro, sem tela: consertar, trocar peça, instalar melhoria e mexer na gasolina.

const PASTA: String = "res://veiculos/servicos/"
const LITROS_DO_GALAO: float = 20.0
const GALAO_CHEIO: DadosItem = preload("res://itens/dados/galao_gasolina.tres")
const GALAO_VAZIO: DadosItem = preload("res://itens/dados/galao_vazio.tres")

static var _servicos: Array[DadosServicoVeiculo] = []


static func servicos() -> Array[DadosServicoVeiculo]:
	if _servicos.is_empty():
		for arquivo: String in ResourceLoader.list_directory(PASTA):
			_servicos.append(load(PASTA + arquivo) as DadosServicoVeiculo)
		_servicos.sort_custom(func(a: DadosServicoVeiculo, b: DadosServicoVeiculo) -> bool: return a.ordem < b.ordem)
	return _servicos


## A peça de que o serviço cuida neste carro; para "pneus", o pior dos quatro.
static func peca_de(servico: DadosServicoVeiculo, estado: EstadoVeiculo) -> StringName:
	if servico.peca != &"pneus":
		return servico.peca
	var pior: StringName = EstadoVeiculo.PNEUS[0]
	for pneu: StringName in EstadoVeiculo.PNEUS:
		if estado.pecas[pneu] < estado.pecas[pior]:
			pior = pneu
	return pior


static func precisa(servico: DadosServicoVeiculo, estado: EstadoVeiculo) -> bool:
	if servico.melhoria != &"":
		return not estado.melhorias.has(servico.melhoria)
	return estado.pecas[peca_de(servico, estado)] < 99.0


static func fazer(inventario: Inventario, estado: EstadoVeiculo, servico: DadosServicoVeiculo) -> bool:
	if not precisa(servico, estado) or not inventario.tem_tudo(servico.gasta):
		return false
	inventario.consumir_tudo(servico.gasta)
	if servico.melhoria != &"":
		estado.melhorias[servico.melhoria] = true
	else:
		var peca: StringName = peca_de(servico, estado)
		estado.pecas[peca] = minf(estado.pecas[peca] + servico.recupera, 100.0)
	estado.mudou.emit()
	return true


static func abastecer(inventario: Inventario, estado: EstadoVeiculo) -> bool:
	if estado.gasolina >= estado.cabe_no_tanque() - 1.0 or not inventario.gastar(GALAO_CHEIO.id):
		return false
	estado.gasolina = minf(estado.gasolina + LITROS_DO_GALAO, estado.cabe_no_tanque())
	inventario.adicionar(PilhaItem.new(GALAO_VAZIO))
	estado.mudou.emit()
	return true


static func tirar_gasolina(inventario: Inventario, estado: EstadoVeiculo) -> bool:
	if estado.gasolina < LITROS_DO_GALAO or not inventario.gastar(GALAO_VAZIO.id):
		return false
	estado.gasolina -= LITROS_DO_GALAO
	inventario.adicionar(PilhaItem.new(GALAO_CHEIO))
	estado.mudou.emit()
	return true
