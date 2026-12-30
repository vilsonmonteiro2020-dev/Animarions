class_name BombaGasolina
extends Interagivel
## Bomba do posto: ainda sobra um resto em cada uma. Enche o galão vazio ou o carro parado ao lado.

const PERTO: float = 5.5

## Quantas vezes 20 litros ainda há. Quem decide e lembra é o Carregador.
var resta: int = 0


func texto_acao(jogador: Jogador) -> StringName:
	return &"ACAO_ENCHER_GALAO" if jogador.inventario.tem(Mecanica.GALAO_VAZIO.id) else &"ACAO_BOMBA"


func interagir(jogador: Jogador) -> void:
	if resta <= 0:
		jogador.aviso.emit(&"AVISO_BOMBA_SECA")
		return
	if jogador.inventario.gastar(Mecanica.GALAO_VAZIO.id):
		jogador.inventario.adicionar(PilhaItem.new(Mecanica.GALAO_CHEIO))
		jogador.aviso.emit(&"AVISO_TIROU_GASOLINA")
	else:
		var carro: EstadoVeiculo = _carro_ao_lado()
		if carro == null:
			jogador.aviso.emit(&"AVISO_FALTA_GALAO")
			return
		if carro.gasolina >= carro.cabe_no_tanque() - 1.0:
			jogador.aviso.emit(&"AVISO_TANQUE_CHEIO")
			return
		carro.gasolina = minf(carro.gasolina + Mecanica.LITROS_DO_GALAO, carro.cabe_no_tanque())
		jogador.aviso.emit(&"AVISO_ABASTECEU")
	resta -= 1
	Sons.tocar_em(&"beber", ponto_foco(), -6.0)
	Barulho.fazer(global_position, 8.0, jogador)


func _carro_ao_lado() -> EstadoVeiculo:
	for no: Node in get_tree().get_nodes_in_group(&"veiculo_vivo"):
		var carro: VeiculoVivo = no
		if carro.distancia_ate(global_position) < PERTO:
			return carro.estado
	return null
