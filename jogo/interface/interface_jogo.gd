class_name InterfaceJogo
extends CanvasLayer
## Liga o jogador à HUD, aos controles de toque e ao menu de pausa.

@export var jogador: Jogador

@onready var controles: ControlesToque = %ControlesToque
@onready var hud: Hud = %Hud
@onready var menu: MenuPausa = %MenuPausa


func _ready() -> void:
	menu.iniciar(controles)
	menu.voltar_ao_inicio_pedido.connect(jogador.voltar_ao_inicio)
	jogador.aviso.connect(hud.mostrar_aviso)
	jogador.estado_mudou.connect(_ao_mudar_estado)


func _ao_mudar_estado() -> void:
	controles.marcar(&"correr", jogador.correndo)
	controles.marcar(&"agachar", jogador.agachado)
	controles.marcar(&"mirar", jogador.mirando)
	hud.marcar_mirando(jogador.mirando)
