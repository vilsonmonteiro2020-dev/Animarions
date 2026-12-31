class_name ArmaDeGente
extends GestoDeTiro
## A arma de fogo na mão de outra pessoa. Gasta munição de verdade: quando acaba, acabou.

var pilha: PilhaItem
var reserva: int = 0

@onready var _dono: Humano = get_parent()


func arma() -> PilhaItem:
	return pilha if pilha != null and pilha.item.arma is DadosArmaFogo else null


func dados() -> DadosArmaFogo:
	return pilha.item.arma as DadosArmaFogo


func tem_tiro() -> bool:
	return arma() != null and pilha.municao > 0


## Sem bala na arma nem fora dela.
func acabou() -> bool:
	return arma() == null or (pilha.municao <= 0 and reserva <= 0)


func pronta() -> bool:
	return tem_tiro() and not recarregando() and desde_o_tiro > dados().duracao


func recarregar() -> void:
	if arma() != null and not recarregando() and reserva > 0 and pilha.municao < pilha.capacidade():
		_comecar_recarga(pilha)


## Um tiro do olho até o ponto. espalha em radianos.
func atirar(ponto: Vector3, espalha: float) -> void:
	pilha.municao -= 1
	_voltas += 1
	desde_o_tiro = 0.0
	var olhos: Vector3 = _dono.olhos()
	var mira: Basis = Basis.looking_at(ponto - olhos)
	Balistica.disparar(_dono, olhos, mira, pilha, espalha)
	EfeitosTiro.de(_dono).clarear(olhos + mira * Vector3(0.05, -0.1, -0.75), 1.0)
	EfeitosTiro.de(_dono).capsula(olhos, mira, dados())
	_dono.soar(dados().som, 4.0, 140.0)
	Barulho.fazer(_dono.global_position, dados().barulho, _dono)


func _tem_reserva(_municao: DadosItem) -> bool:
	return reserva > 0


func _tirar_da_reserva(_municao: DadosItem, quantas: int) -> int:
	var saem: int = mini(quantas, reserva)
	reserva -= saem
	return saem


func _estalar(nome: StringName) -> void:
	Sons.tocar_em(nome, _dono.olhos(), -8.0)
