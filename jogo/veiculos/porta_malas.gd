class_name PortaMalas
extends Recipiente
## O porta-malas de um carro: tem limite de peso e guarda tudo no estado do veículo.


func _init(estado: EstadoVeiculo) -> void:
	nome = &"RECIPIENTE_PORTA_MALAS"
	inventario = estado.porta_malas


## A caixa e a tampa já são do carro: não monta móvel nenhum.
func _ready() -> void:
	pass


func texto_acao(jogador: Jogador) -> StringName:
	return &"ACAO_PORTA_MALAS" if jogador.dirigindo == null else &""


func animar(abrir: bool) -> void:
	Sons.tocar_em(&"porta_carro_abre" if abrir else &"porta_carro_fecha", ponto_foco(), _volume)
