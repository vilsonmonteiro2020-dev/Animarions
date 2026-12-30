class_name PontoDoVeiculo
extends Interagivel
## Um lugar do carro em que se mexe: as duas portas, o capô e a boca do tanque.

enum Tipo { PORTA, CAPO, TANQUE }

var tipo: Tipo
var veiculo: VeiculoVivo


func _init(dono: VeiculoVivo, qual: Tipo, onde: Vector3) -> void:
	veiculo = dono
	tipo = qual
	position = onde


func texto_acao(jogador: Jogador) -> StringName:
	if jogador.dirigindo != null:
		return &"ACAO_SAIR_CARRO" if tipo == Tipo.PORTA and absf(veiculo.rapidez) < 0.6 else &""
	match tipo:
		Tipo.PORTA:
			return &"ACAO_ENTRAR_CARRO"
		Tipo.CAPO:
			return &"ACAO_VER_CARRO"
	if jogador.inventario.tem(&"galao_gasolina") and veiculo.estado.gasolina < veiculo.estado.cabe_no_tanque() - 1.0:
		return &"ACAO_ABASTECER"
	return &"ACAO_TIRAR_GASOLINA" if jogador.inventario.tem(&"galao_vazio") and veiculo.estado.gasolina >= Mecanica.LITROS_DO_GALAO else &""


func interagir(jogador: Jogador) -> void:
	match tipo:
		Tipo.PORTA:
			veiculo.entrar(jogador)
		Tipo.CAPO:
			jogador.veiculo_aberto.emit(veiculo)
		Tipo.TANQUE:
			if jogador.inventario.tem(&"galao_gasolina"):
				Mecanica.abastecer(jogador.inventario, veiculo.estado)
				jogador.aviso.emit(&"AVISO_ABASTECEU")
			else:
				Mecanica.tirar_gasolina(jogador.inventario, veiculo.estado)
				jogador.aviso.emit(&"AVISO_TIROU_GASOLINA")
			Sons.tocar_em(&"agua" if Sons.existe(&"agua") else &"beber", ponto_foco(), -6.0)
			Barulho.fazer(global_position, 5.0, jogador)
