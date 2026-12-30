class_name Floresta
extends Node3D
## Estrada de lama na floresta, na tempestade: zumbis à solta e o jipe velho dando voltas.
##
## Área à parte, aberta pelo menu de pausa. Não faz parte da história do hospital.

@onready var jogador: Jogador = $Jogador
@onready var interface: InterfaceJogo = $InterfaceJogo
@onready var clima: Clima = %Clima
@onready var jipe: Jipe = %Jipe
@onready var mata: Mata = $Mata
@onready var horda: Horda = %Horda


func _ready() -> void:
	TempoJogo.reiniciar()
	($Terreno as Terreno).montar()
	mata.montar()
	horda.montar($Terreno as Terreno, jogador, jipe)
	(%Graficos as Graficos).qualidade_reduzida.connect(
		interface.hud.mostrar_aviso.bind(&"AVISO_QUALIDADE"))
	interface.hud.mostrar_aviso(&"FLORESTA_DICA")
