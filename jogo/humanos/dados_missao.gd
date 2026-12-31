class_name DadosMissao
extends Resource
## Um pedido de alguém. Textos: MISSAO_<ID> (título), _P (pedido), _O (o que falta) e _F (agradecimento).

enum Tipo {
	## Levar os itens de "itens" a quem pediu.
	TRAZER,
	## Acabar com "quantos" zumbis perto de "lugar".
	LIMPAR,
	## Falar com a pessoa "para".
	RECADO,
	## Vencer "quantos" saqueadores: mortos, rendidos ou postos para correr.
	VENCER,
}

@export var id: StringName
@export var tipo: Tipo = Tipo.TRAZER
@export var itens: Array[ItemQuantidade] = []
@export var quantos: int = 0
## Letra da planta, como "s" para a escola.
@export var lugar: String = ""
@export var raio: float = 45.0
## Id de quem recebe o recado.
@export var para: StringName
## Só aparece depois desta outra.
@export var depois_de: StringName
## Reputação mínima com o grupo para receber o pedido.
@export var reputacao: int = -10
@export_group("Recompensa")
@export var paga: Array[ItemQuantidade] = []
@export var ganha: int = 10


func texto(parte: String = "") -> StringName:
	return "MISSAO_%s%s" % [String(id).to_upper(), parte]
