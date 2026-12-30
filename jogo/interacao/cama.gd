class_name Cama
extends Interagivel
## Lugar para dormir. Avança o relógio e recupera o sono.

const SONO_SUFICIENTE: float = 85.0


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_DORMIR"


func interagir(jogador: Jogador) -> void:
	var corpo: Sobrevivencia = jogador.sobrevivencia
	if corpo.sangrando:
		jogador.aviso.emit(&"AVISO_DORMIR_SANGRANDO")
	elif corpo.sono > SONO_SUFICIENTE:
		jogador.aviso.emit(&"AVISO_SEM_SONO")
	else:
		jogador.dormir_pedido.emit()
