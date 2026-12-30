class_name DadosServicoVeiculo
extends Resource
## Um conserto, uma troca de peça ou uma melhoria. Cada um é um .tres em veiculos/servicos/.
##
## O nome vem da tradução: SERVICO_<ID>.

@export var id: StringName
## Peça que melhora: motor, lataria, tanque, bateria ou pneus (o pior dos quatro).
@export var peca: StringName
## Quanto a peça recupera, de 100.
@export var recupera: float = 0.0
## Em vez de consertar, instala esta melhoria para sempre.
@export var melhoria: StringName
@export var gasta: Array[ItemQuantidade] = []
@export var ordem: int = 0


func nome() -> StringName:
	return "SERVICO_" + String(id).to_upper()
