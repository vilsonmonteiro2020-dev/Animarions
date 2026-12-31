class_name CenaAtropelo
extends CanvasLayer
## Atropelou com força: o tempo quase para, a vista vai para o acostamento e se vê o morto ser jogado de lado.
##
## Dura uns dois segundos e meio. Qualquer toque ou botão corta. Só acontece com a pista livre à frente,
## e nunca duas seguidas, para não atrapalhar quem está fugindo.

const RAPIDEZ_MINIMA: float = 7.0
const DESCANSO: float = 25.0
## Segundos de relógio, não do jogo.
const DURACAO: float = 2.6
const LENTO: float = 0.22
const MEIO_LENTO: float = 0.6
const VIRADA: float = 1.35
## Livre à frente, em segundos na rapidez de agora.
const PISTA_LIVRE: float = 1.8
const FAIXA: float = 0.11

var ativa: bool = false

var _descanso: float = 0.0
var _tempo: float = 0.0
var _zumbi: Zumbi
var _jogador: Jogador
var _olho: Vector3
var _alvo: Vector3
var _faixas: Array[ColorRect] = []


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for lado: int in 2:
		var faixa: ColorRect = ColorRect.new()
		faixa.color = Color.BLACK
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faixa.anchor_right = 1.0
		faixa.anchor_top = float(lado)
		faixa.anchor_bottom = float(lado)
		add_child(faixa)
		_faixas.append(faixa)
	visible = false


## Pode haver cena agora? de é o carro que bateu.
func cabe(carro: VeiculoVivo) -> bool:
	if ativa or _descanso > 0.0 or carro.motorista == null or not Configuracoes.obter_bool(&"cena_atropelo"):
		return false
	if absf(carro.rapidez) < RAPIDEZ_MINIMA or carro.motorista.sobrevivencia.morto():
		return false
	var frente: Vector3 = -carro.global_basis.z * signf(carro.rapidez)
	var de: Vector3 = carro.global_position + Vector3.UP * 0.9
	for lado: float in [-0.9, 0.9]:
		var canto: Vector3 = de + carro.global_basis.x * lado
		if _bate(carro, canto, canto + frente * (absf(carro.rapidez) * PISTA_LIVRE + 3.0)):
			return false
	return true


## voa é a velocidade com que o morto foi jogado.
func comecar(carro: VeiculoVivo, zumbi: Zumbi, voa: Vector3) -> void:
	_zumbi = zumbi
	_jogador = carro.motorista
	var rumo: Vector3 = Vector3(voa.x, 0.0, voa.z)
	var frente: Vector3 = -carro.global_basis.z * signf(carro.rapidez)
	var lado: Vector3 = (rumo - frente * rumo.dot(frente)).normalized()
	_alvo = zumbi.global_position + Vector3.UP * 0.9
	# Do lado para onde o corpo voa, adiante e rente ao chão: ele vem na direção de quem assiste.
	_olho = Vector3.INF
	for tentativa: Vector2 in [Vector2(8.0, 5.4), Vector2(9.5, 4.2), Vector2(6.0, 6.2), Vector2(8.0, -4.4), Vector2(5.0, -5.5)]:
		var ponto: Vector3 = zumbi.global_position + frente * tentativa.x + lado * tentativa.y
		ponto.y = _chao(ponto) + 0.6
		if absf(ponto.y - zumbi.global_position.y) < 3.0 and not _bate(carro, _alvo, ponto):
			_olho = ponto
			break
	if _olho == Vector3.INF:
		return
	ativa = true
	visible = true
	_tempo = 0.0
	Engine.time_scale = LENTO
	_jogador.camera.de_fora = true
	_enquadrar(1.0)
	_interface(true)
	Sons.tocar(&"batida_corpo", -1.0)


func _process(delta: float) -> void:
	if not ativa:
		_descanso = maxf(_descanso - delta, 0.0)
		return
	# Conta em tempo de relógio: o do jogo está arrastado.
	var real: float = delta / maxf(Engine.time_scale, 0.01)
	_tempo += real
	if _tempo > DURACAO or not is_instance_valid(_zumbi) or _jogador.dirigindo == null or _jogador.sobrevivencia.morto():
		terminar()
		return
	Engine.time_scale = LENTO if _tempo < VIRADA else lerpf(LENTO, MEIO_LENTO, smoothstep(VIRADA, VIRADA + 0.4, _tempo))
	_enquadrar(1.0 - exp(-7.0 * real))
	var alto: float = get_viewport().get_visible_rect().size.y * FAIXA * smoothstep(0.0, 0.25, _tempo)
	_faixas[0].offset_bottom = alto
	_faixas[1].offset_top = -alto


func _unhandled_input(evento: InputEvent) -> void:
	if ativa and _tempo > 0.35 and evento.is_pressed() and not evento.is_echo() and (evento is InputEventScreenTouch
			or evento is InputEventMouseButton or evento is InputEventJoypadButton or evento is InputEventKey and (evento as InputEventKey).physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER, KEY_ESCAPE]):
		terminar()


func _exit_tree() -> void:
	if ativa:
		Engine.time_scale = 1.0


func terminar() -> void:
	if not ativa:
		return
	ativa = false
	visible = false
	_descanso = DESCANSO
	Engine.time_scale = 1.0
	_zumbi = null
	if is_instance_valid(_jogador):
		_jogador.camera.de_fora = false
		_jogador.camera.peso_cena = 0.0
	_interface(false)


## A câmera segue o corpo com um pequeno atraso e se aproxima devagar, como num filme.
func _enquadrar(suave: float) -> void:
	_alvo = _alvo.lerp(_zumbi.get_global_transform_interpolated().origin + Vector3.UP * (0.45 + _zumbi.altura_do_voo() * 0.5), suave)
	var de: Vector3 = _olho + (_alvo - _olho) * Vector3(1.0, 0.0, 1.0) * 0.2 * smoothstep(0.0, DURACAO, _tempo)
	if de.distance_to(_alvo) < 0.5:
		return
	_jogador.camera.pose_cena = Transform3D(Basis.looking_at(_alvo - de).rotated((_alvo - de).normalized(), 0.05), de)
	_jogador.camera.peso_cena = 1.0


func _chao(ponto: Vector3) -> float:
	return maxf(PlantaCidade.altura(ponto), -1.6)


func _bate(carro: VeiculoVivo, de: Vector3, ate: Vector3) -> bool:
	return not carro.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, 1, [carro.get_rid()])).is_empty()


func _interface(some: bool) -> void:
	var tela: InterfaceJogo = get_tree().get_first_node_in_group(&"interface_jogo") as InterfaceJogo
	if tela != null:
		tela.visible = not some
