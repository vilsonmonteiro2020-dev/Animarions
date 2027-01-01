class_name Zumbi
extends Alvo
## Morto-vivo: vaga, come, desconfia, investiga, persegue e ataca.
##
## Percebe pela visão (cone, luz e postura da presa), pelo barulho e pelo cheiro de sangue.
## Os números de cada tipo ficam em DadosZumbi.

signal acertou(mordeu: bool)
signal morreu

enum Estado {PARADO, VAGANDO, PERSEGUINDO, ATACANDO, CAIDO, ATORDOADO, MORTO, INVESTIGANDO, COMENDO,
	AGARRANDO, GRITANDO}

const INTERVALO_SENTIDOS: float = 0.25
const CALMOS: Array[Estado] = [Estado.PARADO, Estado.VAGANDO, Estado.COMENDO, Estado.INVESTIGANDO]
const OCUPADOS: Array[Estado] = [Estado.CAIDO, Estado.ATACANDO, Estado.ATORDOADO, Estado.AGARRANDO, Estado.GRITANDO]
const DESCONFIA: float = 0.4
## Alguém de pé bem atrás: o tempo que leva para sentir a presença.
const TEMPO_PELAS_COSTAS: float = 0.9
const TEMPO_PROCURANDO: float = 3.5
const TEMPO_GRITO: float = 1.7
## À noite enxergam menos, ouvem mais longe e correm mais.
const NOITE_VISAO: float = 0.65
const NOITE_OUVIDO: float = 1.35
const NOITE_RAPIDEZ: float = 1.15
## Gente a esta distância é notada mesmo pelas costas (m).
const SENTE_GENTE: float = 2.2
## Segundos para se arrastar por uma janela.
const TEMPO_NA_JANELA: float = 2.2

@export var dados: DadosZumbi
@export var aparencia: StringName = &"faminto"

var jogador: Jogador
var jipe: Jipe
## Gente que ele escolheu atacar. null = a presa é o jogador.
var presa: Humano
var estado: Estado = Estado.PARADO
var vida: float = 100.0
## 0 = nem imagina, 1 = tem certeza de que há gente.
var suspeita: float = 0.0

var _tempo: float = 0.0
var _sentidos: float = 0.0
var _sem_ver: float = 0.0
## Andando com um bando, a passo firme.
var _marcha: bool = false
## Sabe que há gente lá dentro: tenta portas e janelas mesmo sem ver ninguém.
var _cercando: bool = false
## Passando por uma janela: de onde, pelo peitoril, até onde. Vazio = não está.
var _travessia: PackedVector3Array = []
var _passou: float = 0.0
var _golpeou: bool = false
var _procurando: float = 0.0
var _viu_esconder: bool = false
var _descanso_grito: float = 0.0
var _desvio: float = 0.0
var _tempo_desvio: float = 0.0
var _preso: float = 0.0
var _batida: float = 0.0
var _proximo_gemido: float = 0.0
var _voz: AudioStreamPlayer3D

@onready var _colisao: CollisionShape3D = $Colisao


func _ready() -> void:
	add_to_group(&"zumbi")
	add_to_group(&"alvo")
	var novo: CorpoZumbi = CorpoZumbi.new()
	_corpo = novo
	add_child(novo)
	novo.iniciar(self, aparencia)
	_voz = AudioStreamPlayer3D.new()
	_voz.bus = &"Mundo"
	_voz.max_distance = 32.0
	_voz.unit_size = 3.5
	_voz.position.y = 1.55
	add_child(_voz)
	Barulho.aconteceu.connect(ouvir)
	renascer(dados, global_position, Estado.PARADO)


## Começa do zero em outro lugar. O mesmo corpo serve a vários zumbis ao longo da partida.
func renascer(novos: DadosZumbi, lugar: Vector3, como: Estado) -> void:
	dados = novos
	vida = dados.vida
	global_position = lugar
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	estado = como
	suspeita = 0.0
	presa = null
	_casa = lugar
	_destino = lugar
	_tempo = randf_range(1.0, 5.0)
	_sentidos = randf() * INTERVALO_SENTIDOS
	_proximo_gemido = randf_range(1.0, 9.0)
	_rota = []
	_viu_esconder = false
	_marcha = false
	_cercando = false
	_travessia = []
	_jogado = false
	_rolagem = 0.0
	_descanso_grito = 0.0
	_voz.pitch_scale = randf_range(0.92, 1.06) * dados.tom_da_voz * (1.2 if aparencia == &"mulher" else 1.0)
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = 0.28
	capsula.height = 0.62 if dados.rasteja else 1.7
	_colisao.shape = capsula
	_colisao.position.y = capsula.height * 0.5
	_colisao.disabled = como == Estado.MORTO
	(_corpo as CorpoZumbi).vestir(dados)
	if como == Estado.MORTO:
		_tempo = -1.9
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_tempo -= delta
	_descanso_grito -= delta
	if _jogado:
		_voar(delta)
	if estado == Estado.MORTO:
		# Depois de cair, o corpo só fica ali.
		set_physics_process(_tempo > -2.0 or _jogado)
		return
	_gemer(delta)
	if not _travessia.is_empty():
		_atravessar(delta)
		return
	if estado != Estado.CAIDO and jipe != null and jipe.atropela(global_position):
		derrubar(jipe.global_position)
	_perceber(delta)
	var rapidez: float = 0.0
	match estado:
		Estado.PARADO:
			if _tempo <= 0.0:
				_passear()
		Estado.VAGANDO:
			rapidez = dados.rapidez_investigando if _marcha else dados.rapidez_vagando
			if _tempo <= 0.0 or _falta(_destino) < 0.6:
				estado = Estado.PARADO
				_tempo = randf_range(2.0, 7.0)
		Estado.INVESTIGANDO:
			rapidez = _investigando(delta)
		Estado.PERSEGUINDO:
			rapidez = _perseguindo()
		Estado.ATACANDO:
			_golpear()
		Estado.AGARRANDO:
			_destino = jogador.global_position
			if jogador.agarrao.zumbi != self:
				estado = Estado.PERSEGUINDO
		Estado.GRITANDO, Estado.ATORDOADO:
			if _tempo <= 0.0:
				estado = Estado.PERSEGUINDO
				_sem_ver = 0.01
		Estado.CAIDO:
			if _jogado:
				# Só começa a se levantar depois que para de rolar.
				_tempo = maxf(_tempo, dados.tempo_para_levantar + 0.4)
			if _tempo <= 0.0:
				_colisao.disabled = false
				estado = Estado.PARADO
				_tempo = 0.5
				_rolagem = 0.0
	_mover(rapidez, delta)


func morto() -> bool:
	return estado == Estado.MORTO


## Já sabe do jogador e está atrás dele.
func cacando() -> bool:
	return estado in [Estado.PERSEGUINDO, Estado.ATACANDO, Estado.AGARRANDO, Estado.GRITANDO]


# --- Apanhar ---------------------------------------------------------------

func levar_golpe(dano: float, arma: DadosArma, de_onde: Vector3, parte: Parte = Parte.TRONCO, quem: Node3D = null) -> void:
	if morto():
		return
	vida -= dano * passa(parte)
	if quem is Humano and not cacando():
		presa = quem
	var derruba: float = arma.derruba + (arma.derruba_na_perna if parte == Parte.PERNAS else 0.0)
	if vida <= 0.0:
		_morrer(de_onde)
	elif estado == Estado.CAIDO:
		return
	elif randf() < derruba:
		derrubar(de_onde)
	elif randf() < arma.atordoa or estado == Estado.AGARRANDO:
		_atordoar(de_onde)
	elif estado != Estado.ATACANDO:
		# Quem apanha descobre de onde veio.
		_cacar()
		_sem_ver = 0.01
		_destino = de_onde


func passa(parte: Parte) -> float:
	match parte:
		Parte.CABECA:
			return dados.dano_na_cabeca
		Parte.TRONCO:
			return dados.dano_no_tronco
	return 1.0


func no_chao() -> bool:
	return dados.rasteja or estado == Estado.CAIDO


func desprevenido(de_onde: Vector3) -> bool:
	var ate: Vector3 = de_onde - global_position
	ate.y = 0.0
	return estado in CALMOS and (-global_basis.z).angle_to(ate) > 1.75


## Fim do agarrão: o jogador o empurrou, ou ele mordeu e recuou.
func ser_empurrado(de_onde: Vector3, forte: bool = true) -> void:
	if morto():
		return
	if forte and not dados.rasteja and randf() < 0.6:
		derrubar(de_onde)
	else:
		_atordoar(de_onde)
		_tempo = dados.tempo_atordoado * 1.8


func _atordoar(de_onde: Vector3) -> void:
	estado = Estado.ATORDOADO
	_tempo = dados.tempo_atordoado
	suspeita = 1.0
	_destino = de_onde
	var longe: Vector3 = (global_position - de_onde).normalized() * 1.6
	velocity.x = longe.x
	velocity.z = longe.z


func _morrer(de_onde: Vector3) -> void:
	# Antes de virar o corpo para a queda calculada: a física parte da pose de agora.
	_corpo.soltar(de_onde, velocity * 0.7)
	if estado != Estado.CAIDO:
		_cair(de_onde)
		_tempo = 0.0
	else:
		# Já estava no chão: continua deitado, sem cair outra vez.
		_tempo = -1.0
	estado = Estado.MORTO
	suspeita = 0.0
	velocity = Vector3.ZERO
	morreu.emit()
	get_tree().call_group(&"missoes", &"ao_morrer", self)


## Vai ao chão, caindo para longe de quem bateu.
func derrubar(de_onde: Vector3) -> void:
	if morto():
		return
	_cair(de_onde)
	estado = Estado.CAIDO
	_tempo = dados.tempo_caido + dados.tempo_para_levantar


func _cair(de_onde: Vector3) -> void:
	_soltar_da_janela()
	var rumo: Vector3 = de_onde - global_position
	rotation.y = atan2(-rumo.x, -rumo.z)
	# O jipe passa por cima; ninguém tropeça em quem está no chão.
	_colisao.disabled = true
	Sons.tocar_em(&"zumbi_morre", global_position)


func atropelar(dano: float, de_onde: Vector3, impulso: Vector3) -> void:
	if morto():
		return
	vida -= dano
	abrir_ferida(global_position + Vector3.UP * 1.0, Parte.TRONCO, clampf(dano / 60.0, 0.3, 1.0))
	if vida <= 0.0:
		_morrer(de_onde)
	else:
		derrubar(de_onde)
	if not dados.rasteja:
		_ser_jogado(de_onde, impulso)


## Um farol aceso no escuro chama a atenção de longe.
func notar_luz(de_onde: Vector3) -> void:
	if estado in CALMOS:
		suspeita = minf(suspeita + 0.12, 0.8)
		_investigar(de_onde)


func quanto_caido() -> float:
	if _jogado:
		return clampf(absf(_rolagem) * 0.9, 0.0, 1.0)
	if estado == Estado.MORTO:
		return smoothstep(0.0, 0.6, -_tempo)
	if estado != Estado.CAIDO:
		return 0.0
	var passou: float = dados.tempo_caido + dados.tempo_para_levantar - _tempo
	return minf(smoothstep(0.0, 0.45, passou), smoothstep(0.0, dados.tempo_para_levantar, _tempo))


## Passando por uma janela: 0 de pé, 1 deitado de barriga no peitoril.
func debrucado() -> float:
	if _travessia.is_empty():
		return 0.0
	var parte: float = clampf(_passou / TEMPO_NA_JANELA, 0.0, 1.0)
	return smoothstep(0.0, 0.38, parte) * smoothstep(1.0, 0.7, parte)


## 0 fora do ataque; cresce até 1 no momento do golpe e volta.
func bote() -> float:
	if estado == Estado.AGARRANDO:
		return 0.8
	if estado != Estado.ATACANDO:
		return 0.0
	var passou: float = dados.duracao - _tempo
	return smoothstep(0.0, dados.preparo, passou) * smoothstep(0.0, dados.duracao - dados.preparo, _tempo)


## 1 no instante do golpe, 0 quando se recompõe.
func abalo() -> float:
	return smoothstep(0.0, dados.tempo_atordoado, _tempo) if estado == Estado.ATORDOADO else 0.0


# --- Perceber --------------------------------------------------------------

## Onde está quem ele caça agora.
func _onde_a_presa() -> Vector3:
	return presa.global_position if presa != null else jogador.global_position


## A presa que escolheu ainda vale a pena? Senão, volta a pensar no jogador.
func _conferir_presa() -> void:
	if presa != null and (not is_instance_valid(presa) or presa.morto() or not presa.is_visible_in_tree() or not presa.can_process()):
		presa = null
		if cacando():
			estado = Estado.PARADO
			suspeita = 0.3
			_tempo = 1.0


## Gente à vista, a mais próxima. O jogador ganha a preferência se estiver mais perto.
func _gente_a_vista() -> Humano:
	var melhor: Humano = null
	var menor: float = dados.visao * (NOITE_VISAO if TempoJogo.noite() else 1.0)
	for no: Node in get_tree().get_nodes_in_group(&"humano"):
		var gente: Humano = no
		if gente.morto() or not gente.can_process() or not gente.is_visible_in_tree():
			continue
		var ate: Vector3 = gente.global_position - global_position
		var longe: float = ate.length()
		if longe >= menor or (longe > SENTE_GENTE and not cacando() and (-global_basis.z).angle_to(ate) > deg_to_rad(dados.cone)):
			continue
		var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * _altura_dos_olhos(), gente.global_position + Vector3.UP * 1.0, 1)
		if get_world_3d().direct_space_state.intersect_ray(raio).is_empty():
			menor = longe
			melhor = gente
	return melhor


func ve_o_jogador() -> bool:
	if jogador == null or jogador.sobrevivencia.morto() or jogador.escondido != null:
		return false
	var ate: Vector3 = jogador.global_position - global_position
	var distancia: float = ate.length()
	# Encostado, sente a presença. Agachado e devagar ainda dá para chegar pelas costas.
	if distancia < 1.4 and not jogador.agachado and estado != Estado.COMENDO:
		return true
	var alcance: float = dados.visao * jogador.furtividade.visibilidade() * (NOITE_VISAO if TempoJogo.noite() else 1.0)
	# Quem já está caçando não perde a presa por ela se abaixar.
	if cacando():
		alcance = dados.visao
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima != null:
		alcance *= clima.fator_visao()
	if distancia > alcance:
		return false
	# Quem caça vira junto com a presa; o cone só vale para descobrir. Comendo, olha para o chão.
	var cone: float = dados.cone * (0.6 if estado == Estado.COMENDO else 1.0)
	if not cacando() and (-global_basis.z).angle_to(ate) > deg_to_rad(cone):
		return false
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * _altura_dos_olhos(),
		jogador.global_position + Vector3.UP * jogador.altura_dos_olhos(), 1)
	if jogador.dirigindo != null:
		raio.exclude = [jogador.dirigindo.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(raio).is_empty()


func ouvir(origem: Vector3, alcance: float, de: Node) -> void:
	if de == self or not can_process() or cacando() or estado in OCUPADOS or morto():
		return
	# Quem já sabe onde está a gente não se distrai com outro morto esmurrando uma porta.
	if cercando() and de is Zumbi:
		return
	var distancia: float = origem.distance_to(global_position)
	alcance *= dados.ouvido * (NOITE_OUVIDO if TempoJogo.noite() else 1.0)
	if estado == Estado.COMENDO:
		alcance *= 0.55
	if distancia > alcance:
		return
	if distancia > alcance * Barulho.ABAFA_PAREDE and _tem_parede(origem):
		return
	suspeita = minf(suspeita + 0.2 + 0.4 * (1.0 - distancia / alcance), 0.95)
	_investigar(origem)


## O som contorna um tronco ou um poste: só conta como parede o que tapa os dois lados.
func _tem_parede(origem: Vector3) -> bool:
	var ouvido: Vector3 = global_position + Vector3.UP * _altura_dos_olhos()
	var lado: Vector3 = (ouvido - origem).cross(Vector3.UP).normalized() * 0.7
	for desvio: Vector3 in [lado, -lado]:
		var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origem + Vector3.UP * 1.2 + desvio, ouvido + desvio, 1)
		if get_world_3d().direct_space_state.intersect_ray(raio).is_empty():
			return false
	return true


func _altura_dos_olhos() -> float:
	return 0.45 if dados.rasteja else 1.55


func _perceber(delta: float) -> void:
	_sentidos -= delta
	if estado == Estado.PERSEGUINDO:
		_sem_ver += delta
	elif not cacando():
		suspeita = move_toward(suspeita, 0.0, delta * 0.07)
	if _sentidos > 0.0 or estado in OCUPADOS:
		return
	_sentidos = INTERVALO_SENTIDOS
	_conferir_presa()
	var gente: Humano = _gente_a_vista()
	var ve_jogador: bool = ve_o_jogador()
	if gente != null and not (ve_jogador and _falta(jogador.global_position) < _falta(gente.global_position)):
		if estado == Estado.PERSEGUINDO:
			presa = gente
			_sem_ver = -INTERVALO_SENTIDOS * 1.5
		else:
			suspeita += INTERVALO_SENTIDOS / dados.tempo_para_notar * 1.6
			if suspeita >= 1.0:
				_cacar(gente)
			elif suspeita > DESCONFIA:
				_investigar(gente.global_position)
		return
	if ve_jogador and presa != null and estado == Estado.PERSEGUINDO:
		presa = null
	if ve_jogador:
		if estado == Estado.PERSEGUINDO:
			# Vale até a próxima olhada.
			_sem_ver = -INTERVALO_SENTIDOS * 1.5
			return
		var perto: float = clampf(global_position.distance_to(jogador.global_position) / dados.visao, 0.12, 1.0)
		var demora: float = dados.tempo_para_notar * perto
		if desprevenido(jogador.global_position):
			demora = maxf(demora, TEMPO_PELAS_COSTAS)
		suspeita += INTERVALO_SENTIDOS / demora
		if suspeita >= 1.0:
			_cacar()
		elif suspeita > DESCONFIA:
			_investigar(jogador.global_position)
	elif _sente_sangue():
		suspeita = maxf(suspeita, 0.5)
		_investigar(jogador.global_position)


func _sente_sangue() -> bool:
	if jogador == null or not jogador.sobrevivencia.sangrando or jogador.sobrevivencia.morto():
		return false
	# A chuva lava o cheiro.
	return global_position.distance_to(jogador.global_position) < dados.faro * lerpf(1.0, 0.5, jogador.molhado)


func _cacar(quem: Humano = presa) -> void:
	if cacando():
		return
	presa = quem
	suspeita = 1.0
	_proximo_gemido = minf(_proximo_gemido, 0.3)
	_sem_ver = -INTERVALO_SENTIDOS * 1.5
	_destino = _onde_a_presa()
	estado = Estado.PERSEGUINDO
	if dados.grito > 0.0 and _descanso_grito <= 0.0:
		_descanso_grito = 25.0
		estado = Estado.GRITANDO
		_tempo = TEMPO_GRITO
		_voz.stream = Sons.obter(&"grito")
		Sons.situar(_voz)
		_voz.play()
		_proximo_gemido = 5.0
		Barulho.fazer(global_position, dados.grito, self)


## Alguém entrou num esconderijo. Quem estava vendo vai até lá e tira a pessoa de dentro.
func viu_esconder() -> void:
	if cacando() and _sem_ver <= 0.4:
		_viu_esconder = true


# --- Agir ------------------------------------------------------------------

func _passear() -> void:
	_marcha = false
	var passeio: Vector2 = Vector2.from_angle(randf() * TAU) * randf() * dados.raio_do_passeio
	_destino = _casa + Vector3(passeio.x, 0.0, passeio.y)
	estado = Estado.VAGANDO
	_tempo = 14.0


## Alguém dentro daquela casa: vai até lá e tenta entrar por onde der.
func cercar(lugar: Vector3) -> void:
	if estado in CALMOS:
		suspeita = 0.95
		_destino = lugar
		_cercando = true
		_investigar(lugar)


## Mesmo caído ou atordoado, ele volta a tentar.
func cercando() -> bool:
	return _cercando and estado not in [Estado.PARADO, Estado.VAGANDO, Estado.COMENDO, Estado.MORTO]


## Vai andando com o bando até lá, a menos que já esteja ocupado com alguém.
func rumar(lugar: Vector3) -> void:
	if estado not in [Estado.PARADO, Estado.VAGANDO]:
		return
	_casa = lugar
	_destino = lugar
	_marcha = true
	estado = Estado.VAGANDO
	_tempo = 20.0


func _investigar(lugar: Vector3) -> void:
	if estado not in CALMOS:
		return
	_cercando = _cercando and lugar.distance_to(_destino) < 6.0
	estado = Estado.INVESTIGANDO
	_destino = lugar
	_tempo = 90.0 if _cercando else 30.0
	_procurando = 0.0


func _investigando(delta: float) -> float:
	if _procurando <= 0.0 and _falta(_destino) > 1.0 and _tempo > TEMPO_PROCURANDO and not _sem_saida():
		return dados.rapidez_investigando
	# Chegou: para e olha em volta.
	_procurando += delta
	rotation.y += sin(_procurando * 1.9) * 1.1 * delta
	if _procurando > TEMPO_PROCURANDO:
		_destino = _casa
		estado = Estado.VAGANDO
		_tempo = 14.0
	return 0.0


func _perseguindo() -> float:
	if _sem_ver <= 0.0:
		_destino = _onde_a_presa()
		if _ate_a_presa() < dados.alcance and absf(_destino.y - global_position.y) < 1.2:
			_atacar()
	elif _viu_esconder and jogador.escondido != null:
		_destino = jogador.global_position
		if _falta(_destino) < dados.alcance + 0.4:
			_viu_esconder = false
			jogador.escondido.arrancar(self)
	elif _sem_ver > dados.memoria or _falta(_destino) < 0.6 or _sem_saida():
		# Perdeu de vista: procura em volta do último lugar.
		estado = Estado.PARADO
		suspeita = 0.7
		presa = null
		_viu_esconder = false
		_investigar(_destino)
	return dados.rapidez_perseguindo * (NOITE_RAPIDEZ if TempoJogo.noite() else 1.0)


func _atacar() -> void:
	estado = Estado.ATACANDO
	_tempo = dados.duracao
	_golpeou = false
	_voz.stream = Sons.obter(&"zumbi_ataque")
	Sons.situar(_voz)
	_voz.play()
	_proximo_gemido = randf_range(3.0, 7.0)


func _golpear() -> void:
	_conferir_presa()
	if estado != Estado.ATACANDO:
		return
	_destino = _onde_a_presa()
	if not _golpeou and _tempo <= dados.duracao - dados.preparo:
		_golpeou = true
		if presa != null:
			if _ate_a_presa() < dados.alcance_do_golpe:
				presa.ser_atacado(dados.dano, self)
			return
		if _ate_a_presa() < dados.alcance_do_golpe and not jogador.sobrevivencia.morto():
			if jogador.dirigindo != null:
				_bater_no_carro(jogador.dirigindo)
				return
			if randf() < dados.chance_de_agarrar and agarrar():
				return
			if jogador.agarrao.ativo():
				# Um de cada vez: quem está de fora não bate em quem já está preso.
				return
			var mordeu: bool = randf() < dados.chance_de_morder
			var segurou: bool = mordeu and not jogador.ser_mordido(dados.rasteja, false)
			if segurou:
				mordeu = false
			jogador.sobrevivencia.ferir(dados.dano * (Protecao.DANO_QUE_PASSA if segurou else 1.0), &"MORTE_ZUMBI")
			Sons.tocar(&"dor", -4.0)
			Entrada.vibrar(120, 0.8)
			acertou.emit(mordeu)
	if _tempo <= 0.0:
		estado = Estado.PERSEGUINDO
		_sentidos = 0.0
		_sem_ver = 0.01


## Quem dirige está atrás da lataria: conta a distância até ela.
func _ate_a_presa() -> float:
	if presa != null:
		return _falta(presa.global_position)
	if jogador.dirigindo != null:
		return jogador.dirigindo.distancia_ate(global_position)
	return _falta(jogador.global_position)


func _bater_no_carro(carro: VeiculoVivo) -> void:
	var passa: float = carro.apanhar(dados.dano, global_position)
	if passa > 0.0:
		jogador.sobrevivencia.ferir(dados.dano * passa, &"MORTE_ZUMBI")
		Sons.tocar(&"dor", -4.0)
		acertou.emit(false)
	Entrada.vibrar(60, 0.4)


func agarrar() -> bool:
	presa = null
	if not jogador.agarrao.comecar(self):
		return false
	estado = Estado.AGARRANDO
	suspeita = 1.0
	return true


# --- Andar -----------------------------------------------------------------

func _mover(rapidez: float, delta: float) -> void:
	if estado == Estado.CAIDO:
		return
	var vira: bool = estado in [Estado.VAGANDO, Estado.PERSEGUINDO, Estado.ATACANDO, Estado.AGARRANDO] or (
		estado == Estado.INVESTIGANDO and _procurando <= 0.0)
	if vira and _falta(_destino) > 0.05:
		var ponto: Vector3 = _proximo_ponto(delta, _por_onde()) if rapidez > 0.0 else _destino
		var rumo: Vector3 = ponto - global_position
		_tempo_desvio -= delta
		if Vector2(rumo.x, rumo.z).length() > 0.05:
			var alvo: float = atan2(-rumo.x, -rumo.z) + (_desvio if _tempo_desvio > 0.0 else 0.0)
			rotation.y = rotate_toward(rotation.y, alvo, dados.giro * delta)
			# Em curva fechada diminui, para não raspar na quina.
			rapidez *= lerpf(1.0, 0.35, clampf(absf(angle_difference(rotation.y, alvo)) - 0.4, 0.0, 1.0))
		else:
			rapidez = 0.0
	var frente: Vector3 = -global_basis.z * rapidez
	var arranque: float = maxf(3.0, dados.rapidez_perseguindo * 2.0)
	velocity.x = move_toward(velocity.x, frente.x, arranque * delta)
	velocity.z = move_toward(velocity.z, frente.z, arranque * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVIDADE * delta
	var rumo_do_passo: Vector3 = velocity
	move_and_slide()
	if rapidez > 0.0 and is_on_wall():
		Degrau.subir(self, rumo_do_passo)
		_esbarrar(delta)


func _por_onde() -> int:
	if estado == Estado.VAGANDO:
		return CAMINHO_LIVRE
	return CAMINHO_POR_TUDO if (cacando() or _cercando) and not dados.rasteja else CAMINHO_COM_PORTAS


func _esbarrar(delta: float) -> void:
	_preso += delta
	if estado != Estado.VAGANDO and (_bater_na_porta(delta) or _bater_na_janela(delta)):
		# Insiste nesta entrada até ela ceder.
		_tempo_rota = maxf(_tempo_rota, 1.5)
		return
	# Bateu em uma árvore, ou emperrou numa quina: contorna por um lado durante um instante.
	if _tempo_desvio <= 0.0 and (_rota.is_empty() or _preso > 0.8):
		_preso = 0.0
		_desvio = signf((-global_basis.z).cross(get_wall_normal()).y) * -1.2
		if _desvio == 0.0:
			_desvio = 1.2
		_tempo_desvio = 1.1 if _rota.is_empty() else 0.5


func _bater_na_porta(delta: float) -> bool:
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		var porta: Porta = no
		if porta.fechada() and porta.ponto_foco().distance_to(global_position + Vector3.UP) < 1.5:
			_batida -= delta
			if _batida <= 0.0:
				_batida = randf_range(0.7, 1.1)
				porta.levar_batida(self)
			return true
	return false


## O caminho passa por uma janela e ele já está encostado nela: quebra o que houver e se arrasta para dentro.
func _bater_na_janela(delta: float) -> bool:
	if _por_onde() != CAMINHO_POR_TUDO or _passo >= _rota.size():
		return false
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		var janela: Janela = no
		if not janela.alcancavel or janela.lado_de(global_position) == janela.lado_de(_rota[_passo]):
			continue
		var vao: Vector3 = janela.travessia(self)
		if _falta(vao) > 0.95 or absf(vao.y - global_position.y) > Janela.SOBE_ATE + 0.3:
			continue
		_batida -= delta
		if _batida <= 0.0:
			_batida = randf_range(0.7, 1.1)
			if janela.levar_batida(self):
				_entrar_pela_janela(vao, _rota[_passo])
		return true
	return false


func _entrar_pela_janela(vao: Vector3, pouso: Vector3) -> void:
	_travessia = [global_position, vao, pouso]
	_passou = 0.0
	_rota = []
	_tempo_rota = 0.0
	velocity = Vector3.ZERO
	_colisao.disabled = true
	var rumo: Vector3 = pouso - global_position
	rotation.y = atan2(-rumo.x, -rumo.z)


func _atravessar(delta: float) -> void:
	_passou += delta
	var parte: float = clampf(_passou / TEMPO_NA_JANELA, 0.0, 1.0)
	var de: Vector3 = _travessia[0].lerp(_travessia[1], parte * 2.0) if parte < 0.5 else _travessia[1].lerp(_travessia[2], parte * 2.0 - 1.0)
	# Os pés sobem até o peitoril e descem do outro lado.
	var chao: float = lerpf(_travessia[0].y, _travessia[2].y, parte)
	de.y = chao + (_travessia[1].y - chao) * sin(parte * PI) * 0.92
	global_position = de
	if parte >= 1.0:
		_soltar_da_janela()


## Chegou, ou foi derrubado no meio: fica do lado de que está mais perto.
func _soltar_da_janela() -> void:
	if _travessia.is_empty():
		return
	global_position = _travessia[2] if _passou > TEMPO_NA_JANELA * 0.5 else _travessia[0]
	_travessia = []
	_colisao.disabled = false


func _gemer(delta: float) -> void:
	_proximo_gemido -= delta
	if _proximo_gemido <= 0.0 and estado != Estado.CAIDO:
		_proximo_gemido = randf_range(3.0, 6.0) if cacando() else randf_range(6.0, 15.0)
		_voz.stream = Sons.obter(&"gemido")
		Sons.situar(_voz)
		_voz.play()
