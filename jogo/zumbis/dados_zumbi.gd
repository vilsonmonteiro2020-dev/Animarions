class_name DadosZumbi
extends Resource
## Números de um tipo de zumbi. Edite o .tres para ajustar sem mexer no código.

@export var vida: float = 100.0
## Modelos que este tipo pode usar.
@export var aparencias: Array[StringName] = [&"faminto", &"mulher", &"operario", &"colete"]
## Anda arrastado no chão.
@export var rasteja: bool = false
## Capacete e colete por cima do modelo.
@export var veste_armadura: bool = false
## Parte do dano que passa: 1 = tudo.
@export_range(0.0, 1.0) var dano_na_cabeca: float = 1.0
@export_range(0.0, 1.0) var dano_no_tronco: float = 1.0
@export var tom_da_voz: float = 1.0

@export_group("Movimento (m/s)")
@export var rapidez_vagando: float = 0.45
@export var rapidez_investigando: float = 0.85
@export var rapidez_perseguindo: float = 1.25
@export var giro: float = 2.6
## Até onde se afasta do lugar em que nasceu quando não caça ninguém (m).
@export var raio_do_passeio: float = 9.0

@export_group("Sentidos")
## Alcance da visão com a presa de pé e na claridade (m).
@export var visao: float = 17.0
## Metade do cone de visão, em graus.
@export var cone: float = 75.0
## Segundos para ter certeza de que é gente, no limite da visão. Perto é bem mais rápido.
@export var tempo_para_notar: float = 1.8
## Multiplica o alcance de cada barulho.
@export var ouvido: float = 1.0
## Até onde sente cheiro de sangue (m).
@export var faro: float = 9.0
## Segundos até desistir depois de perder o jogador de vista.
@export var memoria: float = 7.0

@export_group("Ataque")
@export var alcance: float = 1.05
## Quanto pode errar: afastar-se mais que isso durante o bote escapa do golpe (m).
@export var alcance_do_golpe: float = 1.45
@export var preparo: float = 0.55
@export var duracao: float = 1.5
@export var dano: float = 11.0
@export_range(0.0, 1.0) var chance_de_morder: float = 0.06
@export_range(0.0, 1.0) var chance_de_agarrar: float = 0.35
## Quanto dificulta a disputa do agarrão.
@export var forca: float = 1.0
## Alcance do grito que chama os outros (m). Zero = não grita.
@export var grito: float = 0.0

@export_group("Queda")
@export var tempo_caido: float = 5.0
@export var tempo_para_levantar: float = 1.8
## Segundos sem reação depois de um golpe forte.
@export var tempo_atordoado: float = 0.75
