class_name DadosDificuldade
extends Resource
## Uma das dificuldades do jogo. Escolhe-se ao começar uma partida e não muda depois.
##
## Textos: DIFICULDADE_<ID> e DIFICULDADE_<ID>_DESC.

@export var id: StringName = &"normal"
## Quanto se acha nos móveis e no chão: 1 = o de sempre.
@export var itens: float = 1.0
## Multiplica a vida perdida em golpes, tiros, quedas, batidas e fogo.
@export var dano: float = 1.0
## Dias de jogo da mordida até a morte, sem tratamento.
@export var dias_infeccao: float = 2.0
## Morreu, acabou: o jogo salvo é apagado.
@export var permanente: bool = false


func nome() -> StringName:
	return "DIFICULDADE_" + String(id).to_upper()


func descricao() -> StringName:
	return "DIFICULDADE_%s_DESC" % String(id).to_upper()
