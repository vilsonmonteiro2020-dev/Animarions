class_name DadosCamera
extends Resource
## Números das câmeras. Edite camera_padrao.tres para ajustar.

@export_group("Terceira pessoa (m)")
@export var distancia: float = 2.3
@export var distancia_mirando: float = 1.2
@export var ombro: float = 0.42
@export var ombro_mirando: float = 0.5
@export var altura_extra: float = 0.08
@export var raio_colisao: float = 0.18
@export var rapidez_afastar: float = 6.0
@export var distancia_esconder_corpo: float = 0.55
@export_flags_3d_physics var camadas_colisao: int = 1

@export_group("Lente (graus, na vertical)")
@export var campo_primeira: float = 62.0
@export var campo_terceira: float = 56.0
@export var zoom_mira: float = 14.0
@export var abertura_corrida: float = 7.0
@export_range(10.0, 89.0) var limite_vertical: float = 80.0

@export_group("Sensação")
@export var tempo_troca: float = 0.28
@export_range(0.1, 1.0) var fator_sensibilidade_mira: float = 0.6
## Giros da onda do balanço por metro andado, em radianos.
@export var balanco_por_metro: float = 4.2
@export var balanco_vertical: float = 0.035
@export var balanco_lateral: float = 0.025
