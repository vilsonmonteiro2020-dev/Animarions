class_name Cidade
extends Node3D
## O mundo inteiro do jogo: campo, cidade, hospital, tempo, mortos, eventos e mapa. Também salva e devolve a partida.

const LIMITE: float = 34.0
## O tempo em que o jogo começa, na lista do Clima.
const NEBLINA: int = 2
## Segundos entre um salvamento sozinho e outro.
const ENTRE_SALVAMENTOS: float = 20.0
## Uma partida salva em outro mapa continua com o jogador e a mochila, mas recomeça no acampamento.
const MAPA: String = "costa"

var perto_do_fim: bool = false
var trilha: Trilha

var _lugar: StringName = &""
var _ate_bicho: float = 12.0
var _vento: AudioStreamPlayer
var _grilos: AudioStreamPlayer
var _mar: AudioStreamPlayer
var _zumbido: AudioStreamPlayer
var _ate_salvar: float = ENTRE_SALVAMENTOS
var _estava_dentro: bool = false
## De 0 a 1.
var _perto_do_mar: float = 0.0
var _ate_olhar_o_mar: float = 0.0
var _no_fundo_do_mar: bool = false

@onready var jogador: Jogador = $Jogador
@onready var interface: InterfaceJogo = $InterfaceJogo
@onready var carregador: Carregador = %Carregador
@onready var hospital: Hospital = %Hospital
@onready var acampamento: Acampamento = %Acampamento
@onready var clima: ClimaCidade = %Clima
@onready var luzes: LuzesDaRua = %LuzesDaRua
@onready var horda: HordaCidade = %Horda
@onready var eventos: EventosCidade = %Eventos
@onready var frota: Frota = %Frota
@onready var gps: Gps = %Gps
@onready var gente: Gente = %Gente
@onready var missoes: Missoes = %Missoes
@onready var encontros: Encontros = %Encontros
@onready var abrigo: Abrigo = %Abrigo
@onready var objetivos: Objetivos = $Objetivos
@onready var mapa: TelaMapa = interface.mapa


func _ready() -> void:
	if Partida.tem_salvo():
		_restaurar(Partida.agora)
	else:
		TempoJogo.reiniciar()
		clima.definir(clima.tempos[NEBLINA], true)
		acampamento.receber(jogador, self)
		acampamento.acordar(jogador, interface)
	jogador.fixar_inicio()
	carregador.iniciar(jogador)
	_olhar_pela_porta()
	horda.povoar(jogador, carregador, hospital.mortos.get_children(), (Partida.agora["mortos"] if _deste_mapa(Partida.agora) else {}) as Dictionary)
	var deste_mapa: Dictionary = Partida.agora if _deste_mapa(Partida.agora) else {}
	gente.iniciar(jogador, carregador, missoes, deste_mapa.get("gente", {}) as Dictionary)
	missoes.restaurar(deste_mapa.get("missoes", {}) as Dictionary)
	encontros.iniciar(jogador, gente, horda)
	abrigo.iniciar(jogador, carregador, clima, gente, horda, deste_mapa.get("abrigo", []) as Array)
	eventos.encontros = encontros
	eventos.abrigo = abrigo
	eventos.iniciar(jogador, horda, carregador)
	interface.acompanhar_gente(gente, missoes, encontros, gps)
	interface.acompanhar_abrigo(abrigo)
	interface.menu.ao_salvar = salvar_aqui
	eventos.aconteceu.connect(_ao_acontecer)
	frota.iniciar(jogador, carregador, (Partida.agora.get("frota", {}) if _deste_mapa(Partida.agora) else {}) as Dictionary)
	frota.descobriu.connect(func(_id: String) -> void: interface.hud.mostrar_aviso(&"AVISO_CARRO_NO_MAPA"))
	mapa.jogador = jogador
	mapa.frota = frota
	gps.jogador = jogador
	mapa.gps = gps
	interface.mini_mapa.gps = gps
	interface.mini_mapa.frota = frota
	gps.chegou.connect(interface.hud.mostrar_aviso.bind(&"AVISO_CHEGOU"))
	if _deste_mapa(Partida.agora) and Partida.agora.has("gps"):
		gps.marcar(Partida.agora["gps"] as Vector2)
	mapa.eventos = eventos
	interface.acompanhar_objetivos(objetivos)
	interface.acordou.connect(_ao_acordar)
	interface.menu.pausou.connect(salvar)
	hospital.gerador.ligou.connect(objetivos.registrar_evento.bind(&"gerador_ligado"))
	acampamento.abertura.terminou.connect(_ao_levantar)
	jogador.documento_aberto.connect(func(_papel: DadosDocumento) -> void:
		objetivos.registrar_evento(&"documento_lido"))
	clima.mudou.connect(func(tempo: DadosTempo) -> void:
		interface.hud.mostrar_aviso(StringName("AVISO_" + String(tempo.nome))))
	(%Graficos as Graficos).qualidade_reduzida.connect(interface.hud.mostrar_aviso.bind(&"AVISO_QUALIDADE"))
	trilha = Trilha.new()
	trilha.sentir = Trilha.pelo_perigo.bind(jogador, horda, gente)
	add_child(trilha)
	_vento = _criar_som(&"vento")
	_mar = _criar_som(&"mar")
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
	# As ondas crescem perto da praia; dentro de casa chegam abafadas.
	_mar.volume_db = lerpf(-60.0, -9.0, sqrt(_perto_do_mar)) + lerpf(-9.0, 0.0, clima.fora)
	_zumbido.volume_db = -10.0 if _estava_dentro else -60.0
	var rua: bool = hospital.visibilidade.rua_a_vista
	clima.rua_a_vista = rua
	carregador.visible = rua
	luzes.visible = rua
	var fundo: float = hospital.penumbra(get_viewport().get_camera_3d())
	if fundo != clima.no_fundo:
		clima.no_fundo = move_toward(clima.no_fundo, fundo, delta * 1.5)
		clima.ajustar_ja()
	if pode_salvar():
		Partida.jogado += delta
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


func _physics_process(delta: float) -> void:
	var aqui: Vector3 = jogador.global_position
	mapa.vistos[PlantaCidade.casa_de(aqui)] = true
	_estava_dentro = hospital.dentro(aqui)
	var lugar: StringName = &"LUGAR_HOSPITAL" if _estava_dentro else PlantaCidade.nome_do_lugar(aqui)
	if lugar != _lugar:
		_lugar = lugar
		interface.hud.mostrar_lugar(lugar)
		objetivos.registrar_evento(lugar)
		var terra: String = PlantaCidade.zona(PlantaCidade.casa_de(aqui))
		if terra != PlantaCidade.PARTIDA:
			# Quem já saiu da mata não precisa mais procurar o bilhete.
			objetivos.registrar_evento(&"documento_lido")
			objetivos.registrar_evento(&"saiu_da_mata")
		if terra in PlantaCidade.FAZENDAS:
			objetivos.registrar_evento(&"chegou_na_fazenda")
	# Quem cair para fora do chão volta para a superfície.
	var chao: float = PlantaCidade.altura(aqui)
	if aqui.y < chao - 3.0:
		jogador.global_position.y = chao + 0.5
		jogador.velocity = Vector3.ZERO
		jogador.reset_physics_interpolation()
	_olhar_o_mar(aqui, delta)
	var beirada: bool = PlantaCidade.ate_a_borda(aqui) < LIMITE
	if beirada and not perto_do_fim:
		interface.hud.mostrar_aviso(&"AVISO_FIM_DO_MAPA")
	perto_do_fim = beirada


## O barulho das ondas, o passo pesado dentro da água e o aviso de que não dá pé.
func _olhar_o_mar(aqui: Vector3, delta: float) -> void:
	var chao: float = PlantaCidade.altura(aqui)
	var funda: float = PlantaCidade.MAR - chao if aqui.y < chao + 0.6 else 0.0
	jogador.na_agua = clampf(funda, 0.0, 1.0)
	var no_fundo: bool = funda > PlantaCidade.MAR - PlantaCidade.NAO_DA_PE - 0.2
	if no_fundo and not _no_fundo_do_mar:
		interface.hud.mostrar_aviso(&"AVISO_AGUA_FUNDA")
	_no_fundo_do_mar = no_fundo
	_ate_olhar_o_mar -= delta
	if _ate_olhar_o_mar > 0.0:
		return
	_ate_olhar_o_mar = 0.4
	var perto: float = 0.0
	for raio: float in [0.0, 25.0, 55.0, 95.0]:
		for vez: int in 8:
			if PlantaCidade.solo_em(aqui + Vector3.RIGHT.rotated(Vector3.UP, vez * TAU / 8.0) * raio) == 7:
				perto = maxf(perto, 1.0 - raio / 130.0)
	_perto_do_mar = lerpf(_perto_do_mar, perto, 0.3)


func _ao_levantar() -> void:
	interface.hud.mostrar_objetivo()
	# Até a primeira noite de sono, quem morre volta para cá.
	Partida.guardar_na_cama(_retrato())


func _ao_acordar() -> void:
	objetivos.registrar_evento(&"dormiu")
	Partida.guardar_na_cama(_retrato())


# --- Salvar e voltar ---------------------------------------------------------

func _notification(what: int) -> void:
	# Fechar a janela, trocar de aplicativo ou de aba: guarda tudo antes.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		salvar()


func pode_salvar() -> bool:
	return not jogador.sobrevivencia.morto() and not acampamento.abertura.acontecendo()


func salvar() -> void:
	_ate_salvar = ENTRE_SALVAMENTOS
	if pode_salvar():
		Partida.guardar(_retrato())


## O jogador pediu: além de gravar, este vira o ponto de volta de quem morre. Com perigo por perto, não.
func salvar_aqui() -> StringName:
	if not pode_salvar():
		return &"AVISO_SALVAR_AGORA_NAO"
	if em_perigo():
		return &"AVISO_SALVAR_PERIGO"
	Partida.guardar_na_cama(_retrato())
	_ate_salvar = ENTRE_SALVAMENTOS
	return &"AVISO_SALVO" if Partida.dura() or Partida.caminho == "" else &"AVISO_SEM_SALVAR"


## Alguém está atrás do jogador, ou ele está caindo, sangrando ou agarrado.
func em_perigo() -> bool:
	return horda.cacando(45.0) or gente.brigando_com_o_jogador() or jogador.sobrevivencia.sangrando or jogador.agarrao.ativo() \
		or (jogador.dirigindo == null and not jogador.is_on_floor())


## Tudo o que muda no mundo, só com números e textos: é o que vai para o arquivo.
func _retrato() -> Dictionary:
	var soltos: Array[Array] = []
	for no: Node in get_children():
		if no is ItemNoChao and not no.is_queued_for_deletion():
			soltos.append([(no as ItemNoChao).pilha.em_dados(), (no as ItemNoChao).position, (no as ItemNoChao).rotation.y])
	var tudo: Dictionary = {
		"mapa": MAPA,
		"minutos": TempoJogo.minutos,
		"jogador": Partida.retrato_do_jogador(jogador),
		"hospital": hospital.retrato(),
		"mundo": carregador.retrato(),
		"clima": clima.retrato(),
		"mortos": horda.caidos(),
		"frota": frota.retrato(),
		"gente": gente.retrato(),
		"missoes": missoes.retrato(),
		"abrigo": abrigo.retrato(),
		"soltos": soltos,
		"feitos": objetivos.feitos.keys().map(func(id: StringName) -> String: return String(id)),
		"vistos": mapa.vistos.keys(),
	}
	if gps.ativo:
		tudo["gps"] = gps.destino
	return tudo


static func _deste_mapa(antes: Dictionary) -> bool:
	return antes.get("mapa", "") == MAPA


func _restaurar(antes: Dictionary) -> void:
	TempoJogo.minutos = antes["minutos"]
	Partida.devolver_ao_jogador(jogador, antes["jogador"] as Dictionary)
	hospital.restaurar(antes["hospital"] as Dictionary)
	clima.restaurar(antes["clima"] as Dictionary)
	if not _deste_mapa(antes):
		acampamento.receber(jogador, self)
		return
	carregador.restaurar(antes["mundo"] as Dictionary)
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
