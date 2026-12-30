class_name Nascimento
extends Marker3D
## Lugar onde um zumbi começa. A Horda decide quando ele ganha corpo.

@export var tipo: DadosZumbi
## Vazio = sorteia uma das aparências do tipo.
@export var aparencia: StringName = &""
@export var estado: Zumbi.Estado = Zumbi.Estado.PARADO
