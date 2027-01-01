class_name Medidor
extends PanelContainer
## Mede o jogo no aparelho de quem joga: roda a câmera uma volta em cada qualidade e conta quadros, desenhos e memória.
##
## Mede de onde o jogador está, com zumbis, clima e tudo ligado. Sem limite de quadros, para saber a folga que sobra.

signal terminou(relatorio: String, melhor: int)
signal interrompida

## Tempo para a qualidade nova assentar e depois a volta medida, em segundos.
const ASSENTA: float = 1.6
const VOLTA: float = 8.0
## Média e piores quadros que uma qualidade precisa ter para ser recomendada.
const MEDIA_BOA: float = 38.0
const PIORES_BONS: float = 24.0
const NOMES: Array[StringName] = [&"OPCAO_BAIXA", &"OPCAO_MEDIA", &"OPCAO_ALTA"]

var jogador: Jogador
var ativo: bool = false
## Um por qualidade: media, piores, desenhos, faces.
var medidas: Array[Dictionary] = []

var _rotulo: Label
var _tempos: PackedFloat32Array = []
var _desenhos: int = 0
var _faces: int = 0
var _passou: float = 0.0
var _antes: int = 0
var _vida: float = 0.0
var _guinada: float = 0.0
var _qualidade_antes: int = 0
var _automatico_antes: bool = true
var _espera_tela: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED


func _init() -> void:
	visible = false
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override(&"separation", 16)
	add_child(linha)
	_rotulo = Label.new()
	_rotulo.custom_minimum_size.x = 360.0
	linha.add_child(_rotulo)
	var parar: Button = Button.new()
	parar.text = &"MEDIDOR_PARAR"
	parar.custom_minimum_size = Vector2(120.0, 48.0)
	parar.pressed.connect(interromper)
	linha.add_child(parar)


func _ready() -> void:
	# Aqui, e não no _init: a Godot liga o _process ao entrar na árvore.
	set_process(false)


func comecar() -> void:
	if ativo or jogador.bloqueado or jogador.sobrevivencia.morto():
		return
	ativo = true
	visible = true
	medidas.clear()
	jogador.bloqueado = true
	_vida = jogador.sobrevivencia.vida
	_guinada = jogador.camera.guinada
	_qualidade_antes = Configuracoes.obter_int(&"qualidade")
	_automatico_antes = Configuracoes.obter_bool(&"ajuste_automatico")
	_espera_tela = DisplayServer.window_get_vsync_mode()
	Configuracoes.definir(&"ajuste_automatico", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_preparar_volta()
	set_process(true)


func interromper() -> void:
	if ativo:
		_guardar()
		interrompida.emit()


func _exit_tree() -> void:
	# Sair da partida no meio não pode deixar as opções trocadas.
	if ativo:
		_guardar()


func _notification(what: int) -> void:
	# O jogo foi pausado ou mandado para trás: os tempos não valem mais.
	if what == NOTIFICATION_PAUSED:
		interromper()


func _preparar_volta() -> void:
	Configuracoes.definir(&"qualidade", medidas.size())
	Engine.max_fps = 0
	_tempos.clear()
	_desenhos = 0
	_faces = 0
	_passou = 0.0
	_antes = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if jogador.sobrevivencia.vida < _vida - 0.5:
		interromper()
		return
	var agora: int = Time.get_ticks_usec()
	var levou: float = float(agora - _antes) / 1000000.0
	_antes = agora
	_passou += delta
	var andou: float = clampf((_passou - ASSENTA) / VOLTA, 0.0, 1.0)
	_rotulo.text = "%s  %d%%" % [tr(&"MEDIDOR_MEDINDO") % tr(NOMES[medidas.size()]),
		int((medidas.size() + andou) / NOMES.size() * 100.0)]
	if _passou < ASSENTA:
		return
	jogador.camera.guinada = _guinada + andou * TAU
	_tempos.append(levou)
	_desenhos = maxi(_desenhos, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_faces = maxi(_faces, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	if andou < 1.0:
		return
	var conta: Vector2 = resumir(_tempos)
	medidas.append({&"media": conta.x, &"piores": conta.y, &"desenhos": _desenhos, &"faces": _faces})
	if medidas.size() < NOMES.size():
		_preparar_volta()
		return
	_guardar()
	terminou.emit(relatorio(), recomendada(medidas))


func _guardar() -> void:
	ativo = false
	visible = false
	set_process(false)
	jogador.bloqueado = false
	jogador.camera.guinada = _guinada
	DisplayServer.window_set_vsync_mode(_espera_tela)
	Configuracoes.definir(&"qualidade", _qualidade_antes)
	Configuracoes.definir(&"ajuste_automatico", _automatico_antes)
	Engine.max_fps = Configuracoes.obter_int(&"limite_fps")


## Quadros por segundo: x na média, y só no 1% de quadros mais demorados, que é o que se sente como travada.
static func resumir(tempos: PackedFloat32Array) -> Vector2:
	if tempos.is_empty():
		return Vector2.ZERO
	var ordem: PackedFloat32Array = tempos.duplicate()
	ordem.sort()
	var soma: float = 0.0
	for tempo: float in ordem:
		soma += tempo
	var quantos: int = maxi(ordem.size() / 100, 1)
	var ruins: float = 0.0
	for tempo: float in ordem.slice(ordem.size() - quantos):
		ruins += tempo
	return Vector2(ordem.size() / maxf(soma, 0.000001), quantos / maxf(ruins, 0.000001))


## A melhor qualidade que ainda roda bem. Menos um: nem a baixa roda.
static func recomendada(de: Array[Dictionary]) -> int:
	for qual: int in range(de.size() - 1, -1, -1):
		if (de[qual][&"media"] as float) >= MEDIA_BOA and (de[qual][&"piores"] as float) >= PIORES_BONS:
			return qual
	return -1


func relatorio() -> String:
	var tela: Vector2i = DisplayServer.window_get_size()
	var linhas: PackedStringArray = [
		"Último Despertar %s" % ProjectSettings.get_setting("application/config/version"),
		"%s, %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()],
		"%s, %d x %d" % [RenderingServer.get_current_rendering_method(), tela.x, tela.y]]
	for qual: int in medidas.size():
		linhas.append(tr(&"MEDIDOR_LINHA") % [tr(NOMES[qual]), medidas[qual][&"media"], medidas[qual][&"piores"],
			medidas[qual][&"desenhos"], (medidas[qual][&"faces"] as int) / 1000])
	linhas.append(tr(&"MEDIDOR_MEMORIA") % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	return "\n".join(linhas)
