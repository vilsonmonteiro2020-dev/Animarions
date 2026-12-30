extends Node
## Junta toque, teclado, mouse e controle numa coisa só. Autoload "Entrada".
##
## O resto do jogo pergunta apenas "para onde andar", "quanto girar a câmera"
## e quais ações estão apertadas, sem saber de onde veio o comando.

signal dispositivo_mudou(dispositivo: Dispositivo)

enum Dispositivo { TOQUE, TECLADO_MOUSE, CONTROLE }

const RAD_POR_PIXEL_MOUSE: float = 0.0022
const RAD_POR_PIXEL_TOQUE: float = 0.0055
const RAD_POR_SEGUNDO_CONTROLE: float = 3.2
const ZONA_MORTA_TROCA: float = 0.4

const BOTOES_MOUSE: Dictionary[MouseButton, StringName] = {
	MOUSE_BUTTON_LEFT: &"atacar",
	MOUSE_BUTTON_RIGHT: &"mirar",
}

## Aplicativo de celular ou navegador aberto em um celular.
var no_celular: bool = (OS.has_feature("mobile") or OS.has_feature("web_android")
	or OS.has_feature("web_ios"))
var dispositivo: Dispositivo = Dispositivo.TECLADO_MOUSE
## No PC, mostra os controles de toque e usa o mouse como se fosse um dedo.
var toque_simulado: bool = false
## Verdadeiro durante uma cena: o ponteiro fica livre para clicar em "Pular cena".
var em_cena: bool = false
## Verdadeiro quando o analógico virtual foi empurrado além da borda.
var correr_forcado: bool = false

var _mover_toque: Vector2 = Vector2.ZERO
var _olhar_pendente: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var argumentos: PackedStringArray = OS.get_cmdline_user_args()
	if no_celular:
		dispositivo = Dispositivo.TOQUE
	elif argumentos.has("--toque"):
		simular_toque(true)
	# No navegador, prender o ponteiro demora: um pedido aqui chegaria no meio da abertura.
	if not OS.has_feature("web"):
		atualizar_mouse()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		soltar_tudo()


func _input(evento: InputEvent) -> void:
	if evento is InputEventScreenTouch or evento is InputEventScreenDrag:
		_trocar_dispositivo(Dispositivo.TOQUE)
	elif evento is InputEventKey:
		if evento.is_action_pressed(&"simular_toque"):
			simular_toque(not toque_simulado)
		elif not no_celular and not toque_simulado:
			_trocar_dispositivo(Dispositivo.TECLADO_MOUSE)
	elif evento is InputEventJoypadButton:
		_trocar_dispositivo(Dispositivo.CONTROLE)
	elif evento is InputEventJoypadMotion:
		var eixo: InputEventJoypadMotion = evento
		if absf(eixo.axis_value) > ZONA_MORTA_TROCA:
			_trocar_dispositivo(Dispositivo.CONTROLE)
	elif evento is InputEventMouse and evento.device != InputEvent.DEVICE_ID_EMULATION:
		_tratar_mouse(evento as InputEventMouse)


## Direção de andar: x = lado, y = frente (negativo) e trás (positivo). Tamanho de 0 a 1.
func mover() -> Vector2:
	var direcao: Vector2 = Input.get_vector(
		&"mover_esquerda", &"mover_direita", &"mover_frente", &"mover_tras")
	return _mover_toque if _mover_toque.length_squared() > direcao.length_squared() else direcao


func definir_mover_toque(direcao: Vector2) -> void:
	_mover_toque = direcao.limit_length(1.0)


## Recebe o arrasto do dedo, em pixels da interface.
func somar_olhar_toque(pixels: Vector2) -> void:
	_somar_olhar(pixels * RAD_POR_PIXEL_TOQUE
		* Configuracoes.obter_float(&"sensibilidade_toque"))


## Quanto girar a câmera neste quadro, em radianos. Zera o acumulado.
func consumir_olhar(delta: float) -> Vector2:
	var alavanca: Vector2 = Input.get_vector(
		&"olhar_esquerda", &"olhar_direita", &"olhar_cima", &"olhar_baixo")
	# Curva: movimentos pequenos da alavanca ficam precisos, os grandes, rápidos.
	_somar_olhar(alavanca * alavanca.length() * RAD_POR_SEGUNDO_CONTROLE * delta
		* Configuracoes.obter_float(&"sensibilidade_controle"))
	var total: Vector2 = _olhar_pendente
	_olhar_pendente = Vector2.ZERO
	return total


## No teclado se segura o botão; no toque e no controle, um toque liga e outro desliga.
func usa_alternancia() -> bool:
	return dispositivo != Dispositivo.TECLADO_MOUSE


func vibrar(milissegundos: int, forca: float) -> void:
	if not Configuracoes.obter_bool(&"vibracao"):
		return
	if dispositivo == Dispositivo.CONTROLE:
		for controle: int in Input.get_connected_joypads():
			Input.start_joy_vibration(controle, forca, forca * 0.5, milissegundos / 1000.0)
	elif no_celular:
		Input.vibrate_handheld(milissegundos, forca)


func simular_toque(ligado: bool) -> void:
	toque_simulado = ligado
	Input.emulate_touch_from_mouse = ligado
	_trocar_dispositivo(Dispositivo.TOQUE if ligado else Dispositivo.TECLADO_MOUSE)
	atualizar_mouse()


## Prende o ponteiro ao jogar com mouse e solta em menus ou no modo de toque.
func atualizar_mouse() -> void:
	var prender: bool = (dispositivo != Dispositivo.TOQUE and not get_tree().paused and not em_cena
		and not no_celular)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if prender else Input.MOUSE_MODE_VISIBLE


## Evita que o personagem continue andando sozinho após pausar ou sair do aplicativo.
func soltar_tudo() -> void:
	_mover_toque = Vector2.ZERO
	_olhar_pendente = Vector2.ZERO
	correr_forcado = false
	for acao: StringName in BOTOES_MOUSE.values():
		Input.action_release(acao)


func _tratar_mouse(evento: InputEventMouse) -> void:
	# O navegador só prende o ponteiro depois de um clique.
	if OS.has_feature("web") and evento is InputEventMouseButton and evento.is_pressed():
		atualizar_mouse()
	if toque_simulado or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_trocar_dispositivo(Dispositivo.TECLADO_MOUSE)
	if evento is InputEventMouseMotion:
		var movimento: InputEventMouseMotion = evento
		_somar_olhar(movimento.screen_relative * RAD_POR_PIXEL_MOUSE
			* Configuracoes.obter_float(&"sensibilidade_mouse"))
	elif evento is InputEventMouseButton:
		var clique: InputEventMouseButton = evento
		if BOTOES_MOUSE.has(clique.button_index):
			var acao: StringName = BOTOES_MOUSE[clique.button_index]
			if clique.pressed:
				Input.action_press(acao)
			else:
				Input.action_release(acao)


func _somar_olhar(radianos: Vector2) -> void:
	if get_tree().paused:
		return
	if Configuracoes.obter_bool(&"inverter_vertical"):
		radianos.y = -radianos.y
	_olhar_pendente += radianos


func _trocar_dispositivo(novo: Dispositivo) -> void:
	if dispositivo == novo:
		return
	dispositivo = novo
	atualizar_mouse()
	dispositivo_mudou.emit(novo)
