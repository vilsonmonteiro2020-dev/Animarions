class_name Hospital
extends Node3D
## Roteiro do hospital: junta abertura, objetivos, morte, sono e saída.

const ESTADO_INICIAL: Dictionary[StringName, float] = {
	&"vida": 55.0, &"fome": 32.0, &"sede": 24.0, &"sono": 70.0, &"fraqueza": 1.0}

@onready var jogador: Jogador = $Jogador
@onready var interface: InterfaceJogo = $InterfaceJogo
@onready var abertura: Abertura = $Abertura
@onready var objetivos: Objetivos = $Objetivos


func _ready() -> void:
	TempoJogo.reiniciar()
	var corpo: Sobrevivencia = jogador.sobrevivencia
	for estado: StringName in ESTADO_INICIAL:
		corpo.set(estado, ESTADO_INICIAL[estado])
	corpo.stamina = corpo.stamina_maxima()
	interface.acompanhar_objetivos(objetivos)
	(%Gerador as Gerador).ligou.connect(objetivos.registrar_evento.bind(&"gerador_ligado"))
	(%Saida as Area3D).body_entered.connect(_ao_sair)
	jogador.documento_aberto.connect(func(_documento: DadosDocumento) -> void:
		objetivos.registrar_evento(&"documento_lido"))
	(%Graficos as Graficos).qualidade_reduzida.connect(
		interface.hud.mostrar_aviso.bind(&"AVISO_QUALIDADE"))
	abertura.terminou.connect(interface.hud.mostrar_objetivo)
	(%Horda as Horda).montar(jogador)
	abertura.iniciar()


func _ao_sair(corpo: Node3D) -> void:
	if corpo == jogador and not objetivos.feitos.has(&"escapar"):
		objetivos.registrar_evento(&"saiu_do_hospital")
		interface.mostrar_fim()
