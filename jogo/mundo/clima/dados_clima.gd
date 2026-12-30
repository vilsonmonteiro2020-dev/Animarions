class_name DadosClima
extends Resource
## Números da tempestade. Edite tempestade.tres para ajustar.

@export_group("Neblina")
@export var neblina_dentro: float = 0.011
@export var neblina_fora: float = 0.03
@export var cor_dentro: Color = Color(0.25, 0.285, 0.285)
@export var cor_fora: Color = Color(0.44, 0.475, 0.50)
## Camada mais densa rente ao chão, só do lado de fora.
@export var rasteira: float = 0.35

@export_group("Luz do ambiente")
@export var ambiente_dentro: float = 0.95
@export var ambiente_fora: float = 1.0

@export_group("Chuva")
@export var riscos: Array[int] = [1500, 4200, 7000]
@export var respingos: Array[int] = [0, 700, 1300]
@export var volume_fora_db: float = -3.0
@export var volume_dentro_db: float = -21.0

@export_group("Relâmpagos (s)")
@export var intervalo_minimo: float = 9.0
@export var intervalo_maximo: float = 24.0
@export var energia_raio: float = 3.2
