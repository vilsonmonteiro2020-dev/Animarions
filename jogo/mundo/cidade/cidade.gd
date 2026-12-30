class_name Cidade
extends Node3D
## O mapa aberto: junta quarteirões, tempo, mortos, eventos, mapa e a passagem vinda do hospital.

## Diante da porta do hospital, para quem chega a pé.
const CHEGADA: Vector3 = Vector3(0.0, 0.0, 6.5)
const LIMITE: float = 34.0

var perto_do_fim: bool = false

var _lugar: StringName = &""
var _ate_bicho: float = 12.0
var _vento: AudioStreamPlayer
var _grilos: AudioStreamPlayer

@onready var jogador: Jogador = $Jogador
@onready var interface: InterfaceJogo = $InterfaceJogo
@onready var carregador: Carregador = %Carregador
@onready var clima: ClimaCidade = %Clima
@onready var horda: HordaCidade = %Horda
@onready var eventos: EventosCidade = %Eventos
@onready var objetivos: Objetivos = $Objetivos
@onready var mapa: TelaMapa = interface.mapa


func _ready() -> void:
	if Partida.guardada:
		Partida.devolver(jogador)
	else:
		TempoJogo.reiniciar()
		Partida.nova()
	if Partida.lugar != Vector3.INF:
		jogador.global_position = Partida.lugar
		carregador.memoria = Partida.copiar_mundo(Partida.mundo)
	else:
		var hospital: Transform3D = PlantaCidade.procurar("l")[0]
		jogador.global_position = hospital * CHEGADA
		jogador.camera.guinada = hospital.basis.get_euler().y + PI
	jogador.fixar_inicio()
	Partida.guardar_na_cidade(jogador, carregador.memoria)
	carregador.iniciar(jogador)
	horda.povoar(jogador, carregador)
	eventos.iniciar(jogador, horda, carregador)
	eventos.aconteceu.connect(_ao_acontecer)
	mapa.jogador = jogador
	mapa.eventos = eventos
	interface.acompanhar_objetivos(objetivos)
	interface.acordou.connect(_ao_acordar)
	clima.mudou.connect(func(tempo: DadosTempo) -> void:
		interface.hud.mostrar_aviso(StringName("AVISO_" + String(tempo.nome))))
	(%Graficos as Graficos).qualidade_reduzida.connect(interface.hud.mostrar_aviso.bind(&"AVISO_QUALIDADE"))
	_vento = _criar_som(&"vento")
	_grilos = _criar_som(&"grilos")
	interface.hud.mostrar_objetivo()


func _exit_tree() -> void:
	BlocoCidade.esquecer()


func _process(delta: float) -> void:
	_vento.volume_db = lerpf(-30.0, -13.0, clima.fora) + clima.nuvens * 5.0
	_grilos.volume_db = lerpf(-60.0, lerpf(-22.0, -12.0, clima.fora), (1.0 - clima.dia) * (1.0 - clima.chuva))
	_ate_bicho -= delta
	if _ate_bicho <= 0.0:
		_ate_bicho = randf_range(25.0, 70.0)
		if clima.chuva < 0.2:
			var longe: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 14.0 + Vector3.UP * 7.0
			Sons.tocar_em(&"corvo" if clima.dia > 0.5 else &"coruja", jogador.global_position + longe, -2.0)


func _physics_process(_delta: float) -> void:
	var aqui: Vector3 = jogador.global_position
	mapa.vistos[PlantaCidade.casa_de(aqui)] = true
	var lugar: StringName = PlantaCidade.nome_do_lugar(aqui)
	if lugar != _lugar:
		_lugar = lugar
		interface.hud.mostrar_lugar(lugar)
		objetivos.registrar_evento(lugar)
	# Quem cair para fora do chão volta para a superfície.
	if aqui.y < -3.0:
		jogador.global_position.y = 0.5
	var beirada: bool = PlantaCidade.ate_a_borda(aqui) < LIMITE
	if beirada and not perto_do_fim:
		interface.hud.mostrar_aviso(&"AVISO_FIM_DO_MAPA")
	perto_do_fim = beirada


func _ao_acordar() -> void:
	Partida.guardar_na_cidade(jogador, carregador.memoria)
	objetivos.registrar_evento(&"dormiu")


func _ao_acontecer(qual: StringName, _onde: Vector3) -> void:
	interface.hud.mostrar_aviso(StringName("EVENTO_" + String(qual).to_upper()))


func _criar_som(nome: StringName) -> AudioStreamPlayer:
	var som: AudioStreamPlayer = AudioStreamPlayer.new()
	som.stream = Sons.obter(nome)
	som.bus = &"Mundo"
	som.volume_db = -60.0
	som.autoplay = true
	add_child(som)
	return som
