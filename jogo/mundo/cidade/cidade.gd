class_name Cidade
extends Node3D
## O mundo inteiro do jogo: quarteirões, hospital, tempo, mortos, eventos e mapa. Também salva e devolve a partida.

const LIMITE: float = 34.0
## Segundos entre um salvamento sozinho e outro.
const ENTRE_SALVAMENTOS: float = 20.0
## Sair do hospital é passar desta distância do portão (m).
const JA_NA_RUA: float = 3.0

var perto_do_fim: bool = false

var _lugar: StringName = &""
var _ate_bicho: float = 12.0
var _vento: AudioStreamPlayer
var _grilos: AudioStreamPlayer
var _zumbido: AudioStreamPlayer
var _ate_salvar: float = ENTRE_SALVAMENTOS
var _estava_dentro: bool = false

@onready var jogador: Jogador = $Jogador
@onready var interface: InterfaceJogo = $InterfaceJogo
@onready var carregador: Carregador = %Carregador
@onready var hospital: Hospital = %Hospital
@onready var clima: ClimaCidade = %Clima
@onready var luzes: LuzesDaRua = %LuzesDaRua
@onready var horda: HordaCidade = %Horda
@onready var eventos: EventosCidade = %Eventos
@onready var objetivos: Objetivos = $Objetivos
@onready var mapa: TelaMapa = interface.mapa


func _ready() -> void:
	if Partida.tem_salvo():
		_restaurar(Partida.agora)
	else:
		TempoJogo.reiniciar()
		clima.definir(clima.tempos[-1], true)
		hospital.acordar(jogador, interface)
	jogador.fixar_inicio()
	carregador.iniciar(jogador)
	_olhar_pela_porta()
	horda.povoar(jogador, carregador, hospital.mortos.get_children(), Partida.agora.get("mortos", {}) as Dictionary)
	eventos.iniciar(jogador, horda, carregador)
	eventos.aconteceu.connect(_ao_acontecer)
	mapa.jogador = jogador
	mapa.eventos = eventos
	interface.acompanhar_objetivos(objetivos)
	interface.acordou.connect(_ao_acordar)
	interface.menu.pausou.connect(salvar)
	hospital.gerador.ligou.connect(objetivos.registrar_evento.bind(&"gerador_ligado"))
	hospital.abertura.terminou.connect(_ao_levantar)
	jogador.documento_aberto.connect(func(_papel: DadosDocumento) -> void:
		objetivos.registrar_evento(&"documento_lido"))
	clima.mudou.connect(func(tempo: DadosTempo) -> void:
		interface.hud.mostrar_aviso(StringName("AVISO_" + String(tempo.nome))))
	(%Graficos as Graficos).qualidade_reduzida.connect(interface.hud.mostrar_aviso.bind(&"AVISO_QUALIDADE"))
	_vento = _criar_som(&"vento")
	_grilos = _criar_som(&"grilos")
	_zumbido = _criar_som(&"ambiente")
	_estava_dentro = hospital.dentro(jogador.global_position)
	if Partida.tem_salvo():
		interface.hud.mostrar_objetivo()
	if Partida.caminho != "" and not Partida.dura():
		interface.hud.mostrar_aviso.call_deferred(&"AVISO_SEM_SALVAR")


func _olhar_pela_porta() -> void:
	var vao: VaoDaPorta = VaoDaPorta.new()
	vao.hospital = hospital
	vao.cidade = carregador
	add_child(vao)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"noite", 0.0)
	BlocoCidade.esquecer()


func _process(delta: float) -> void:
	_vento.volume_db = lerpf(-30.0, -13.0, clima.fora) + clima.nuvens * 5.0
	_grilos.volume_db = lerpf(-60.0, lerpf(-22.0, -12.0, clima.fora), (1.0 - clima.dia) * (1.0 - clima.chuva))
	_zumbido.volume_db = -10.0 if _estava_dentro else -60.0
	var rua: bool = hospital.visibilidade.rua_a_vista
	clima.rua_a_vista = rua
	carregador.visible = rua
	luzes.visible = rua
	var fundo: float = hospital.penumbra(get_viewport().get_camera_3d())
	if fundo != clima.no_fundo:
		clima.no_fundo = move_toward(clima.no_fundo, fundo, delta * 1.5)
		clima.ajustar_ja()
	luzes.acender(clampf(1.0 - clima.dia * 1.6, 0.0, 1.0))
	_ate_salvar -= delta
	if _ate_salvar <= 0.0:
		salvar()
	_ate_bicho -= delta
	if _ate_bicho <= 0.0:
		_ate_bicho = randf_range(25.0, 70.0)
		if clima.chuva < 0.2:
			var longe: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 14.0 + Vector3.UP * 7.0
			Sons.tocar_em(&"corvo" if clima.dia > 0.5 else &"coruja", jogador.global_position + longe, -2.0)


func _physics_process(_delta: float) -> void:
	var aqui: Vector3 = jogador.global_position
	mapa.vistos[PlantaCidade.casa_de(aqui)] = true
	_conferir_saida(aqui)
	var lugar: StringName = &"LUGAR_HOSPITAL" if _estava_dentro else PlantaCidade.nome_do_lugar(aqui)
	if lugar != _lugar:
		_lugar = lugar
		interface.hud.mostrar_lugar(lugar)
		objetivos.registrar_evento(lugar)
	# Quem cair para fora do chão volta para a superfície.
	if aqui.y < -3.0:
		jogador.global_position.y = 0.5
	_tirar_do_vao(aqui)
	var beirada: bool = PlantaCidade.ate_a_borda(aqui) < LIMITE
	if beirada and not perto_do_fim:
		interface.hud.mostrar_aviso(&"AVISO_FIM_DO_MAPA")
	perto_do_fim = beirada


## Quem foi parar dentro da parede de um prédio, até numa partida salva antiga, volta para a calçada.
func _tirar_do_vao(aqui: Vector3) -> void:
	if not PlantaCidade.no_oco(aqui) or hospital.dentro(aqui) or carregador.coberto(aqui):
		return
	jogador.global_position = PlantaCidade.chao_mais_perto(aqui)
	jogador.velocity = Vector3.ZERO
	jogador.reset_physics_interpolation()


## Entra-se e sai-se à vontade. Na primeira saída, o lugar vira ponto de volta para quem morrer antes de dormir.
func _conferir_saida(aqui: Vector3) -> void:
	if hospital.dentro(aqui):
		_estava_dentro = true
	elif _estava_dentro and hospital.portao.to_local(aqui).z > JA_NA_RUA:
		_estava_dentro = false
		# Quem já está na rua não precisa mais descobrir onde acordou.
		objetivos.registrar_evento(&"documento_lido")
		objetivos.registrar_evento(&"saiu_do_hospital")
		if Partida.cama.is_empty():
			Partida.guardar_na_cama(_retrato())


func _ao_levantar() -> void:
	interface.hud.mostrar_objetivo()
	salvar()


func _ao_acordar() -> void:
	objetivos.registrar_evento(&"dormiu")
	Partida.guardar_na_cama(_retrato())


# --- Salvar e voltar ---------------------------------------------------------

func _notification(what: int) -> void:
	# Fechar a janela, trocar de aplicativo ou de aba: guarda tudo antes.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		salvar()


func pode_salvar() -> bool:
	return not jogador.sobrevivencia.morto() and not hospital.abertura.acontecendo()


func salvar() -> void:
	_ate_salvar = ENTRE_SALVAMENTOS
	if pode_salvar():
		Partida.guardar(_retrato())


## Tudo o que muda no mundo, só com números e textos: é o que vai para o arquivo.
func _retrato() -> Dictionary:
	var soltos: Array[Array] = []
	for no: Node in get_children():
		if no is ItemNoChao and not no.is_queued_for_deletion():
			soltos.append([(no as ItemNoChao).pilha.em_dados(), (no as ItemNoChao).position, (no as ItemNoChao).rotation.y])
	return {
		"minutos": TempoJogo.minutos,
		"jogador": Partida.retrato_do_jogador(jogador),
		"hospital": hospital.retrato(),
		"mundo": carregador.retrato(),
		"clima": clima.retrato(),
		"mortos": horda.caidos(),
		"soltos": soltos,
		"feitos": objetivos.feitos.keys().map(func(id: StringName) -> String: return String(id)),
		"vistos": mapa.vistos.keys(),
	}


func _restaurar(antes: Dictionary) -> void:
	TempoJogo.minutos = antes["minutos"]
	Partida.devolver_ao_jogador(jogador, antes["jogador"] as Dictionary)
	hospital.restaurar(antes["hospital"] as Dictionary)
	carregador.restaurar(antes["mundo"] as Dictionary)
	clima.restaurar(antes["clima"] as Dictionary)
	for solto: Array in antes["soltos"]:
		var pilha: PilhaItem = PilhaItem.de_dados(solto[0] as Dictionary)
		if pilha != null:
			ItemNoChao.largar(pilha, self, solto[1] as Vector3)
			(get_child(-1) as Node3D).rotation.y = solto[2]
	for id: String in antes["feitos"]:
		objetivos.feitos[StringName(id)] = true
	for casa: Vector2i in antes["vistos"]:
		mapa.vistos[casa] = true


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
