class_name Reputacao
extends RefCounted
## O que se fala do jogador, de -100 a +100: no geral e em cada grupo. Muda conversa, preço e quem atira primeiro.

signal mudou(grupo: StringName, quanto: int)

const GERAL: StringName = &"geral"
const GRUPOS: Array[StringName] = [&"geral", &"moradores", &"andarilhos", &"corvos"]
## Abaixo disto o grupo ataca ao ver. Os Corvos só poupam quem já respeitam.
const ATACA: Dictionary[StringName, int] = {&"moradores": -55, &"andarilhos": -65, &"corvos": 30}
## Parte do que um grupo pensa que chega aos ouvidos dos outros.
const ESPALHA: float = 0.4

var pontos: Dictionary[StringName, int] = {&"geral": 0, &"moradores": 0, &"andarilhos": 0, &"corvos": -20}


## Moradores e andarilhos se entendem; ninguém se entende com os Corvos.
static func rivais(um: StringName, outro: StringName) -> bool:
	return um != outro and (um == &"corvos" or outro == &"corvos")


## Como o grupo trata o jogador: conta o que ele viveu e, em parte, a fama geral.
func com(grupo: StringName) -> int:
	return clampi(pontos[grupo] + roundi(pontos[GERAL] * 0.3), -100, 100)


func hostil(grupo: StringName) -> bool:
	return com(grupo) < ATACA[grupo]


func mudar(grupo: StringName, quanto: int) -> void:
	if quanto == 0:
		return
	pontos[grupo] = clampi(pontos[grupo] + quanto, -100, 100)
	# O bem feito aos Corvos não dá boa fama a ninguém.
	if grupo != GERAL and grupo != &"corvos":
		pontos[GERAL] = clampi(pontos[GERAL] + roundi(quanto * ESPALHA), -100, 100)
	mudou.emit(grupo, quanto)


## 0 odiado, 1 malvisto, 2 desconhecido, 3 bem-visto, 4 amigo.
func faixa(grupo: StringName) -> int:
	var valor: int = com(grupo)
	return 0 if valor < -50 else 1 if valor < -10 else 2 if valor < 20 else 3 if valor < 55 else 4


## Quanto o grupo cobra pelo que tem: de 0,8 para amigos a 1,8 para malvistos.
func preco(grupo: StringName) -> float:
	return remap(com(grupo), -50.0, 100.0, 1.8, 0.8)


func retrato() -> Dictionary:
	var saida: Dictionary = {}
	for grupo: StringName in pontos:
		saida[String(grupo)] = pontos[grupo]
	return saida


func restaurar(antes: Dictionary) -> void:
	for grupo: String in antes:
		pontos[StringName(grupo)] = antes[grupo]
