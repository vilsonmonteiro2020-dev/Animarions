class_name Jogador
extends CharacterBody3D
## Movimento do jogador. Lê ações, nunca teclas ou toques diretamente.

## Avisa a interface para acender os botões de agachar, correr e mirar.
signal estado_mudou
## Pede para a HUD mostrar um texto. Recebe a chave de tradução.
signal aviso(chave: StringName)

const LIMITE_QUEDA: float = -30.0
const VELOCIDADE_PARADO: float = 0.15

@export var dados: DadosMovimento

var agachado: bool = false
var correndo: bool = false
var mirando: bool = false

var _quer_correr: bool = false
var _tempo_no_ar: float = 0.0
var _tempo_pulo_pedido: float = INF
var _ponto_inicial: Vector3

@onready var camera: CameraJogador = $CameraJogador
@onready var corpo: CorpoProvisorio = $Corpo
@onready var _colisao: CollisionShape3D = $Colisao
@onready var _capsula: CapsuleShape3D = _colisao.shape


func _ready() -> void:
	_ponto_inicial = global_position
	_ajustar_capsula(dados.altura_em_pe)
	# O corpo começa virado para onde o cenário mandou; a câmera assume esse ângulo.
	camera.iniciar(self, rotation.y)
	corpo.iniciar(self, rotation.y)
	rotation.y = 0.0


func _physics_process(delta: float) -> void:
	var entrada: Vector2 = Entrada.mover()
	_atualizar_estados(entrada)
	_mover(entrada, delta)
	_pular(delta)
	var queda: float = -velocity.y
	var estava_no_ar: bool = not is_on_floor()
	move_and_slide()
	if estava_no_ar and is_on_floor() and queda > 4.0:
		camera.impacto_queda(queda)
		Entrada.vibrar(40, 0.5)
	if global_position.y < LIMITE_QUEDA:
		voltar_ao_inicio()


func voltar_ao_inicio() -> void:
	global_position = _ponto_inicial
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func velocidade_no_chao() -> float:
	return Vector2(velocity.x, velocity.z).length()


func altura_dos_olhos() -> float:
	return dados.olhos_agachado if agachado else dados.olhos_em_pe


func tem_espaco_para_levantar() -> bool:
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	# Um pouco mais fina e alta que o chão, para paredes e piso não contarem como teto.
	capsula.radius = _capsula.radius - 0.04
	capsula.height = dados.altura_em_pe - 0.1
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = capsula
	consulta.transform = Transform3D(
		Basis.IDENTITY, global_position + Vector3.UP * (dados.altura_em_pe * 0.5 + 0.05))
	consulta.collision_mask = collision_mask
	consulta.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _atualizar_estados(entrada: Vector2) -> void:
	var antes: Array[bool] = [agachado, correndo, mirando]

	if Input.is_action_just_pressed(&"trocar_camera"):
		camera.alternar()
	if Input.is_action_just_pressed(&"agachar"):
		if agachado:
			_levantar()
		else:
			agachado = true
			_quer_correr = false
			_ajustar_capsula(dados.altura_agachado)

	mirando = _ler_botao(&"mirar", mirando)
	_quer_correr = _ler_botao(&"correr", _quer_correr)
	if Entrada.usa_alternancia() and entrada.length() < 0.2:
		_quer_correr = false

	var pode_correr: bool = entrada.length() > 0.6 and entrada.y < 0.2 and not mirando
	correndo = pode_correr and (_quer_correr or Entrada.correr_forcado)
	if correndo and agachado and not _levantar():
		correndo = false

	# Ainda não existem armas nem objetos: os botões respondem com a verdade.
	if Input.is_action_just_pressed(&"atacar"):
		aviso.emit(&"AVISO_SEM_ARMA")
	if Input.is_action_just_pressed(&"recarregar"):
		aviso.emit(&"AVISO_NADA_RECARREGAR")
	if Input.is_action_just_pressed(&"interagir"):
		aviso.emit(&"AVISO_NADA_INTERAGIR")

	if antes != [agachado, correndo, mirando]:
		estado_mudou.emit()


func _ler_botao(acao: StringName, valor_atual: bool) -> bool:
	if not Entrada.usa_alternancia():
		return Input.is_action_pressed(acao)
	return not valor_atual if Input.is_action_just_pressed(acao) else valor_atual


func _levantar() -> bool:
	if not tem_espaco_para_levantar():
		aviso.emit(&"AVISO_SEM_ESPACO")
		return false
	agachado = false
	_ajustar_capsula(dados.altura_em_pe)
	return true


func _ajustar_capsula(altura: float) -> void:
	_capsula.height = altura
	_colisao.position.y = altura * 0.5


func _mover(entrada: Vector2, delta: float) -> void:
	var rapidez: float = dados.velocidade_andar
	if agachado:
		rapidez = dados.velocidade_agachado
	elif mirando:
		rapidez = dados.velocidade_mirando
	elif correndo:
		rapidez = dados.velocidade_correr
	if entrada.y > 0.0:
		rapidez *= lerpf(1.0, dados.fator_para_tras, entrada.y)

	var direcao: Vector3 = (Basis(Vector3.UP, camera.guinada)
		* Vector3(entrada.x, 0.0, entrada.y))
	var alvo: Vector3 = direcao * rapidez
	var taxa: float = dados.aceleracao if entrada != Vector2.ZERO else dados.desaceleracao
	if not is_on_floor():
		taxa = dados.aceleracao_no_ar
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(alvo, taxa * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _pular(delta: float) -> void:
	if is_on_floor():
		_tempo_no_ar = 0.0
	else:
		_tempo_no_ar += delta
		velocity.y -= dados.gravidade * delta

	_tempo_pulo_pedido += delta
	if Input.is_action_just_pressed(&"pular"):
		# Agachado, o botão de pulo só levanta, como a maioria dos jogadores espera.
		if agachado:
			_levantar()
			estado_mudou.emit()
			return
		_tempo_pulo_pedido = 0.0

	if (_tempo_pulo_pedido <= dados.memoria_pulo
			and _tempo_no_ar <= dados.tolerancia_beirada and not agachado):
		velocity.y = sqrt(2.0 * dados.gravidade * dados.altura_pulo)
		_tempo_pulo_pedido = INF
		_tempo_no_ar = INF
