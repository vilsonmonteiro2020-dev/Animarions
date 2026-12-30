class_name DadosSobrevivencia
extends Resource
## Ritmo das necessidades do corpo. Tempos em dias, horas ou minutos do jogo.

@export_group("Necessidades")
@export var dias_fome: float = 3.0
@export var dias_sede: float = 1.5
@export var dias_sono: float = 1.0
@export var horas_para_dormir_tudo: float = 8.0
## Gasto de fome e sede durante o sono.
@export var fator_dormindo: float = 0.5

@export_group("Vida (por minuto de jogo)")
@export var dano_fome: float = 0.05
@export var dano_sede: float = 0.12
@export var dano_sangramento: float = 0.4
@export var dano_temperatura: float = 0.1
@export var cura_natural: float = 0.04

@export_group("Stamina (por segundo real)")
@export var segundos_correndo: float = 12.0
@export var recarga: float = 12.0
@export var espera_recarga: float = 0.8
@export var custo_pulo: float = 8.0
## Depois de esgotar, só volta a correr a partir deste valor.
@export var minimo_para_correr: float = 20.0

@export_group("Infecção")
@export var dias_ate_o_fim: float = 2.0
@export var fator_com_antibiotico: float = 0.1
@export var horas_doente: float = 4.0

@export_group("Fraqueza do coma")
@export var velocidade_fraco: float = 0.6
@export var stamina_fraco: float = 0.5
