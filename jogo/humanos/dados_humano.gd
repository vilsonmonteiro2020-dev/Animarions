class_name DadosHumano
extends Resource
## Números e jeito de um tipo de pessoa. Edite o .tres para ajustar sem mexer no código.

## corvos (saqueadores), moradores (sobreviventes) ou andarilhos (neutros).
@export var grupo: StringName = &"andarilhos"
## Chave do nome mostrado na tela, como PESSOA_CELIA.
@export var nome: StringName = &"PESSOA_ANDARILHO"
## Modelos que este tipo pode usar.
@export var aparencias: Array[StringName] = [&"andarilho"]
## Mulher: muda a voz.
@export var mulher: bool = false
@export var vida: float = 100.0
## Chaves das frases: FALA_<falas>_OI, _MIRA, _LUTA, _RENDE...
@export var falas: StringName = &"ANDARILHO"

@export_group("O que carrega")
## Vazio = só os punhos.
@export var arma: DadosItem
## Balas fora da arma.
@export var municao: int = 24
@export var bolsos: TabelaSaque

@export_group("Movimento (m/s)")
@export var andando: float = 1.35
@export var correndo: float = 4.2
@export var giro: float = 7.0
## Até onde passeia em volta do posto (m).
@export var raio_do_passeio: float = 5.0

@export_group("Sentidos")
@export var visao: float = 42.0
@export var cone: float = 70.0
## Segundos para ter certeza, no limite da visão.
@export var tempo_para_notar: float = 1.4
@export var ouvido: float = 0.8
## Segundos até desistir de quem perdeu de vista.
@export var memoria: float = 9.0

@export_group("Luta")
## Metade da abertura dos tiros, em graus, parado e atirando em alguém parado.
@export var pontaria: float = 1.9
## Segundos entre ver o alvo e o primeiro tiro.
@export var reacao: float = 0.8
@export var rajada: Vector2i = Vector2i(1, 3)
## Descanso entre rajadas (s).
@export var pausa: Vector2 = Vector2(0.9, 2.0)
## Parte da vida abaixo da qual desiste de lutar.
@export_range(0.0, 1.0) var desiste: float = 0.4
## Chance de se render em vez de fugir.
@export_range(0.0, 1.0) var se_rende: float = 0.5
@export_range(0.0, 1.0) var flanqueia: float = 0.6

@export_group("Conversa")
@export var assuntos: Array[DadosAssunto] = []
@export var missoes: Array[DadosMissao] = []
## O que tem para trocar. Vazio = não troca.
@export var estoque: TabelaSaque

@export_group("Morando no abrigo")
## O que põe no baú a cada dia. Vazio = não aceita morar com ninguém.
@export var ajuda: TabelaSaque
## Volta as tábuas à força inteira todo dia.
@export var conserta_tabuas: bool = false
## Cuida de ferimentos uma vez por dia.
@export var cuida: bool = false
