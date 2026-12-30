class_name Pia
extends Interagivel
## Torneira com água suja: enche a garrafa vazia ou mata a sede na hora, com risco.

const AGUA_SUJA: DadosItem = preload("res://itens/dados/agua_suja.tres")


func texto_acao(jogador: Jogador) -> StringName:
	return &"ACAO_ENCHER" if jogador.inventario.tem(&"garrafa_vazia") else &"ACAO_BEBER_PIA"


func interagir(jogador: Jogador) -> void:
	if jogador.inventario.gastar(&"garrafa_vazia"):
		jogador.inventario.adicionar(PilhaItem.new(AGUA_SUJA))
		Sons.tocar_em(&"beber", ponto_foco())
	elif jogador.sobrevivencia.precisa_de(AGUA_SUJA):
		jogador.sobrevivencia.aplicar(AGUA_SUJA, PilhaItem.Estado.BOM)
		Sons.tocar_em(&"beber", ponto_foco())
	else:
		jogador.aviso.emit(&"AVISO_SEM_NECESSIDADE")
