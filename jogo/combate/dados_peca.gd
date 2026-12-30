class_name DadosPeca
extends Resource
## Peça que a bancada instala em uma arma.

enum Tipo {SILENCIADOR, MIRA, LANTERNA, CARREGADOR, EMPUNHADURA, LAMINA}

@export var tipo: Tipo
## Multiplica o alcance do barulho do tiro.
@export var barulho: float = 1.0
## Multiplica o coice.
@export var coice: float = 1.0
## Multiplica o espalhamento dos tiros.
@export var dispersao: float = 1.0
@export var dano: float = 1.0
## Multiplica o desgaste da arma.
@export var desgaste: float = 1.0
## Quanto a própria peça se gasta por uso, de 100.
@export var gasta: float = 0.0
## Graus a mais de aproximação ao mirar.
@export var aproxima: float = 0.0
