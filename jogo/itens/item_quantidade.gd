class_name ItemQuantidade
extends Resource
## Um item colocado no cenário: qual, quantos e há quanto tempo está ali.

@export var item: DadosItem
@export_range(1, 99) var quantidade: int = 1
@export var idade_horas: float = 0.0
