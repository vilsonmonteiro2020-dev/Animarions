class_name DadosArma
extends Resource
## Números de um golpe corpo a corpo. Edite o .tres para ajustar.

enum Movimento {SOCO, PANCADA, CORTE}

@export var movimento: Movimento = Movimento.SOCO
@export var dano: float = 14.0
## Até onde alcança, a partir do corpo do jogador (m).
@export var alcance: float = 1.35
## Metade da abertura em que acerta, em graus.
@export var abertura: float = 40.0
@export var duracao: float = 0.55
## Em que parte da duração o golpe chega, de 0 a 1.
@export_range(0.1, 0.9) var momento: float = 0.42
@export var folego: float = 7.0
## Chance de o zumbi cambalear, de 0 a 1.
@export_range(0.0, 1.0) var atordoa: float = 0.35
## Chance de derrubar, de 0 a 1.
@export_range(0.0, 1.0) var derruba: float = 0.0
## Chance a mais quando acerta a perna.
@export_range(0.0, 1.0) var derruba_na_perna: float = 0.35
## Multiplica o dano na cabeça.
@export var na_cabeca: float = 2.0
## Multiplica o dano pelas costas de quem não percebeu.
@export var furtivo: float = 2.0
## Até onde se ouve a pancada (m).
@export var barulho: float = 4.0
## Quanto da arma se gasta por acerto, de 100.
@export var desgaste: float = 0.0

@export_group("Na mão")
## Ponto do modelo que fica dentro da mão, em metros ao longo dele.
@export var cabo: float = 0.0
## Altura do meio do cabo no modelo. Negativo = metade da altura do item.
@export var altura_do_cabo: float = -1.0
## Metade da grossura do cabo (m). Zero = a pega padrão.
@export var grossura: float = 0.0
## Onde cada tipo de peça se prende, no espaço do modelo. Só estes tipos servem na arma.
@export var encaixes: Dictionary[DadosPeca.Tipo, Vector3] = {}


func aceita(peca: DadosPeca) -> bool:
	return encaixes.has(peca.tipo)
