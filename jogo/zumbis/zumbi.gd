class_name Zumbi
extends CharacterBody3D
## Morto-vivo lento: vaga, percebe o jogador pela visão e pelo barulho, persegue e ataca.

signal acertou(mordeu: bool)
signal morreu

enum Estado {PARADO, VAGANDO, PERSEGUINDO, ATACANDO, CAIDO, ATORDOADO, MORTO}

const APARENCIAS: Array[StringName] = [&"faminto", &"mulher", &"operario", &"colete"]
const GRAVIDADE: float = 18.0
const INTERVALO_SENTIDOS: float = 0.25

@export var dados: DadosZumbi
@export var aparencia: StringName = &"faminto"

var jogador: Jogador
var jipe: Jipe
var estado: Estado = Estado.PARADO
var vida: float = 100.0

var _casa: Vector3
var _destino: Vector3
var _tempo: float = 0.0
var _sentidos: float = 0.0
var _sem_ver: float = 0.0
var _golpeou: bool = false
var _desvio: float = 0.0
var _tempo_desvio: float = 0.0
var _proximo_gemido: float = 0.0
var _voz: AudioStreamPlayer3D
var _corpo: CorpoZumbi

@onready var _colisao: CollisionShape3D = $Colisao


func _ready() -> void:
	add_to_group(&"zumbi")
	vida = dados.vida
	_casa = global_position
	_tempo = randf_range(1.0, 5.0)
	_sentidos = randf() * INTERVALO_SENTIDOS
	_proximo_gemido = randf_range(1.0, 9.0)
	_corpo = CorpoZumbi.new()
	add_child(_corpo)
	_corpo.iniciar(self, aparencia)
	_voz = AudioStreamPlayer3D.new()
	_voz.bus = &"Mundo"
	_voz.max_distance = 32.0
	_voz.unit_size = 3.5
	_voz.position.y = 1.55
	_voz.pitch_scale = randf_range(0.88, 1.08) * (1.22 if aparencia == &"mulher" else 1.0)
	add_child(_voz)


func _physics_process(delta: float) -> void:
	_tempo -= delta
	if estado == Estado.MORTO:
		# Depois de cair, o corpo só fica ali.
		set_physics_process(_tempo > -2.0)
		return
	_gemer(delta)
	if estado != Estado.CAIDO and jipe != null and jipe.atropela(global_position):
		derrubar(jipe.global_position)
	_perceber(delta)
	var rapidez: float = 0.0
	match estado:
		Estado.PARADO:
			if _tempo <= 0.0:
				var passeio: Vector2 = Vector2.from_angle(randf() * TAU) * randf() * dados.raio_do_passeio
				_ir_para(_casa + Vector3(passeio.x, 0.0, passeio.y))
		Estado.VAGANDO:
			rapidez = dados.rapidez_vagando
			if _tempo <= 0.0 or _falta(_destino) < 0.6:
				estado = Estado.PARADO
				_tempo = randf_range(2.0, 7.0)
		Estado.PERSEGUINDO:
			rapidez = dados.rapidez_perseguindo
			if _sem_ver <= 0.0:
				_destino = jogador.global_position
				if _falta(_destino) < dados.alcance:
					_atacar()
			elif _sem_ver > dados.memoria or _falta(_destino) < 0.6:
				estado = Estado.PARADO
				_tempo = randf_range(1.0, 3.0)
		Estado.ATACANDO:
			_golpear()
		Estado.ATORDOADO:
			if _tempo <= 0.0:
				estado = Estado.PERSEGUINDO
				_sem_ver = 0.01
		Estado.CAIDO:
			if _tempo <= 0.0:
				_colisao.disabled = false
				estado = Estado.PARADO
				_tempo = 0.5
	_mover(rapidez, delta)


func morto() -> bool:
	return estado == Estado.MORTO


func levar_golpe(dano: float, arma: DadosArma, de_onde: Vector3) -> void:
	if morto():
		return
	vida -= dano
	if vida <= 0.0:
		_morrer(de_onde)
	elif estado == Estado.CAIDO:
		return
	elif randf() < arma.derruba:
		derrubar(de_onde)
	elif randf() < arma.atordoa:
		estado = Estado.ATORDOADO
		_tempo = dados.tempo_atordoado
		var longe: Vector3 = (global_position - de_onde).normalized() * 1.6
		velocity.x = longe.x
		velocity.z = longe.z
	elif estado != Estado.ATACANDO:
		# Quem apanha descobre de onde veio.
		estado = Estado.PERSEGUINDO
		_sem_ver = 0.01
		_destino = de_onde


func _morrer(de_onde: Vector3) -> void:
	if estado != Estado.CAIDO:
		_cair(de_onde)
		_tempo = 0.0
	else:
		# Já estava no chão: continua deitado, sem cair outra vez.
		_tempo = -1.0
	estado = Estado.MORTO
	velocity = Vector3.ZERO
	morreu.emit()


## Vai ao chão, caindo para longe de quem bateu.
func derrubar(de_onde: Vector3) -> void:
	if morto():
		return
	_cair(de_onde)
	estado = Estado.CAIDO
	_tempo = dados.tempo_caido + dados.tempo_para_levantar


func _cair(de_onde: Vector3) -> void:
	var rumo: Vector3 = de_onde - global_position
	rotation.y = atan2(-rumo.x, -rumo.z)
	# O jipe passa por cima; ninguém tropeça em quem está no chão.
	_colisao.disabled = true
	Sons.tocar_em(&"zumbi_ataque", global_position)


## 0 de pé, 1 deitado.
func quanto_caido() -> float:
	if estado == Estado.MORTO:
		return smoothstep(0.0, 0.6, -_tempo)
	if estado != Estado.CAIDO:
		return 0.0
	var passou: float = dados.tempo_caido + dados.tempo_para_levantar - _tempo
	return minf(smoothstep(0.0, 0.45, passou), smoothstep(0.0, dados.tempo_para_levantar, _tempo))


## 0 fora do ataque; cresce até 1 no momento do golpe e volta.
func bote() -> float:
	if estado != Estado.ATACANDO:
		return 0.0
	var passou: float = dados.duracao - _tempo
	return smoothstep(0.0, dados.preparo, passou) * smoothstep(0.0, dados.duracao - dados.preparo, _tempo)


## 1 no instante do golpe, 0 quando se recompõe.
func abalo() -> float:
	return smoothstep(0.0, dados.tempo_atordoado, _tempo) if estado == Estado.ATORDOADO else 0.0


func ve_o_jogador() -> bool:
	if jogador == null or jogador.sobrevivencia.morto():
		return false
	var ate: Vector3 = jogador.global_position - global_position
	var distancia: float = ate.length()
	if distancia < _alcance_do_ouvido():
		return true
	if distancia > dados.visao * (0.55 if jogador.agachado else 1.0):
		return false
	# Quem já está caçando vira junto com a presa; o cone só vale para descobrir.
	if estado != Estado.PERSEGUINDO and (-global_basis.z).angle_to(ate) > deg_to_rad(dados.cone):
		return false
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.55,
		jogador.global_position + Vector3.UP * jogador.altura_dos_olhos(), 1)
	return get_world_3d().direct_space_state.intersect_ray(raio).is_empty()


func _alcance_do_ouvido() -> float:
	if jogador.velocidade_no_chao() < 0.3:
		return 0.0
	if jogador.correndo:
		return dados.ouve_correr
	return dados.ouve_agachado if jogador.agachado else dados.ouve_andar


func _perceber(delta: float) -> void:
	_sentidos -= delta
	if estado == Estado.PERSEGUINDO:
		_sem_ver += delta
	if _sentidos > 0.0 or estado in [Estado.CAIDO, Estado.ATACANDO, Estado.ATORDOADO]:
		return
	_sentidos = INTERVALO_SENTIDOS
	if ve_o_jogador():
		if estado != Estado.PERSEGUINDO:
			estado = Estado.PERSEGUINDO
			_proximo_gemido = minf(_proximo_gemido, 0.3)
		# Vale até a próxima olhada.
		_sem_ver = -INTERVALO_SENTIDOS * 1.5


func _atacar() -> void:
	estado = Estado.ATACANDO
	_tempo = dados.duracao
	_golpeou = false
	_voz.stream = Sons.obter(&"zumbi_ataque")
	_voz.play()
	_proximo_gemido = randf_range(3.0, 7.0)


func _golpear() -> void:
	_destino = jogador.global_position
	if not _golpeou and _tempo <= dados.duracao - dados.preparo:
		_golpeou = true
		if _falta(_destino) < dados.alcance_do_golpe and not jogador.sobrevivencia.morto():
			var mordeu: bool = randf() < dados.chance_de_morder
			if mordeu:
				jogador.sobrevivencia.levar_mordida()
			jogador.sobrevivencia.ferir(dados.dano, &"MORTE_ZUMBI")
			Sons.tocar(&"dor", -4.0)
			Entrada.vibrar(120, 0.8)
			acertou.emit(mordeu)
	if _tempo <= 0.0:
		estado = Estado.PERSEGUINDO
		_sentidos = 0.0
		_sem_ver = 0.01


func _ir_para(lugar: Vector3) -> void:
	_destino = lugar
	estado = Estado.VAGANDO
	_tempo = 14.0


func _falta(lugar: Vector3) -> float:
	return Vector2(lugar.x - global_position.x, lugar.z - global_position.z).length()


func _mover(rapidez: float, delta: float) -> void:
	if estado == Estado.CAIDO:
		return
	var rumo: Vector3 = _destino - global_position
	if estado != Estado.PARADO and estado != Estado.ATORDOADO and _falta(_destino) > 0.05:
		_tempo_desvio -= delta
		var alvo: float = atan2(-rumo.x, -rumo.z) + (_desvio if _tempo_desvio > 0.0 else 0.0)
		rotation.y = rotate_toward(rotation.y, alvo, dados.giro * delta)
	var frente: Vector3 = -global_basis.z * rapidez
	velocity.x = move_toward(velocity.x, frente.x, 3.0 * delta)
	velocity.z = move_toward(velocity.z, frente.z, 3.0 * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVIDADE * delta
	move_and_slide()
	# Bateu em uma árvore: contorna por um lado durante um instante.
	if rapidez > 0.0 and is_on_wall() and _tempo_desvio <= 0.0:
		_desvio = signf((-global_basis.z).cross(get_wall_normal()).y) * -1.2
		if _desvio == 0.0:
			_desvio = 1.2
		_tempo_desvio = 1.1


func _gemer(delta: float) -> void:
	_proximo_gemido -= delta
	if _proximo_gemido <= 0.0 and estado != Estado.CAIDO:
		_proximo_gemido = randf_range(3.0, 6.0) if estado == Estado.PERSEGUINDO else randf_range(6.0, 15.0)
		_voz.stream = Sons.obter([&"gemido1", &"gemido2"].pick_random() as StringName)
		_voz.play()
