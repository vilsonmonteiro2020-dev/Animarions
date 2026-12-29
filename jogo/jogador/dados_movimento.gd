class_name DadosMovimento
extends Resource
## Números do movimento. Edite os arquivos .tres para ajustar sem mexer no código.

@export_group("Velocidade (m/s)")
@export var velocidade_andar: float = 2.6
@export var velocidade_correr: float = 5.4
@export var velocidade_agachado: float = 1.3
@export var velocidade_mirando: float = 1.6
## Andar para trás é mais lento.
@export_range(0.1, 1.0) var fator_para_tras: float = 0.75

@export_group("Aceleração (m/s²)")
@export var aceleracao: float = 16.0
@export var desaceleracao: float = 20.0
@export var aceleracao_no_ar: float = 3.0

@export_group("Pulo")
@export var altura_pulo: float = 0.9
@export var gravidade: float = 18.0
## Tempo em que ainda dá para pular depois de sair da beirada.
@export var tolerancia_beirada: float = 0.12
## Tempo em que o botão de pulo é lembrado antes de tocar o chão.
@export var memoria_pulo: float = 0.12

@export_group("Corpo (m)")
@export var altura_em_pe: float = 1.8
@export var altura_agachado: float = 1.1
@export var olhos_em_pe: float = 1.66
@export var olhos_agachado: float = 0.98
