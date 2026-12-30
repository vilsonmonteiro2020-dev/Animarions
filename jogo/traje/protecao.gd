class_name Protecao
extends RefCounted
## Onde o zumbi morde e se o traje segura.

const PARTES: Array[DadosItem.Lugar] = Traje.PARTES
## Chance de cada parte, na ordem de PARTES: cabeça, pescoço, tronco, braços, mãos e pernas.
const DE_PERTO: Array[float] = [0.10, 0.30, 0.15, 0.35, 0.10, 0.0]
const NO_GOLPE: Array[float] = [0.05, 0.12, 0.23, 0.45, 0.15, 0.0]
const RASTEJANDO: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.15, 0.85]
## Mesmo segurando os dentes, a pancada chega.
const DANO_QUE_PASSA: float = 0.35


static func sortear(rasteja: bool, agarrado: bool) -> DadosItem.Lugar:
	var chances: Array[float] = RASTEJANDO if rasteja else (DE_PERTO if agarrado else NO_GOLPE)
	var sorte: float = randf()
	for i: int in PARTES.size():
		sorte -= chances[i]
		if sorte < 0.0:
			return PARTES[i]
	return DadosItem.Lugar.PERNAS if rasteja else DadosItem.Lugar.BRACOS


## Chance de segurar a mordida. Peça gasta protege menos.
static func chance(pilha: PilhaItem) -> float:
	if pilha == null or pilha.item.protecao == null:
		return 0.0
	return pilha.item.protecao.resistencia * lerpf(0.5, 1.0, pilha.durabilidade / 100.0)
