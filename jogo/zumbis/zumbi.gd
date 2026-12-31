class_name Zumbi
extends CharacterBody3D
## Morto-vivo: vaga, come, desconfia, investiga, persegue e ataca.
##
## Percebe pela visão (cone, luz e postura da presa), pelo barulho e pelo cheiro de sangue.
## Os números de cada tipo ficam em DadosZumbi.

signal acertou(mordeu: bool)
signal morreu

enum Estado {PARADO, VAGANDO, PERSEGUINDO, ATACANDO, CAIDO, ATORDOADO, MORTO, INVESTIGANDO, COMENDO,
	AGARRANDO, GRITANDO}
enum Parte {CABECA, TRONCO, PERNAS}

const GRAVIDADE: float = 18.0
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
## Camadas do mapa de navegação: 1 = livre, 2 = porta fechada que dá para arrombar.
const CAMINHO_LIVRE: int = 1
const CAMINHO_COM_PORTAS: int = 3

@export var dados: DadosZumbi
@export var aparencia: StringName = &"faminto"

var jogador: Jogador
var jipe: Jipe
var estado: Estado = Estado.PARADO
var vida: float = 100.0
## 0 = nem imagina, 1 = tem certeza de que há gente.
var suspeita: float = 0.0

var _casa: Vector3
var _destino: Vector3
var _tempo: float = 0.0
var _sentidos: float = 0.0
var _sem_ver: float = 0.0
## Andando com um bando, a passo firme.
var _marcha: bool = false
var _golpeou: bool = false
var _procurando: float = 0.0
var _viu_esconder: bool = false
var _descanso_grito: float = 0.0
var _desvio: float = 0.0
var _tempo_desvio: float = 0.0
var _preso: float = 0.0
var _batida: float = 0.0
var _rota: PackedVector3Array = []
var _passo: int = 0
var _tempo_rota: float = 0.0
var _fim_da_rota: Vector3 = Vector3.INF
var _proximo_gemido: float = 0.0
## Jogado por um carro: voa, quica e rola até parar.
var _jogado: bool = false
var _rolagem: float = 0.0
var _giro_no_ar: float = 0.0
var _voz: AudioStreamPlayer3D
var _corpo: CorpoZumbi

@onready var _colisao: CollisionShape3D = $Colisao


func _ready() -> void:
	add_to_group(&"zumbi")
	_corpo = CorpoZumbi.new()
	add_child(_corpo)
	_corpo.iniciar(self, aparencia)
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
	_casa = lugar
	_destino = lugar
	_tempo = randf_range(1.0, 5.0)
	_sentidos = randf() * INTERVALO_SENTIDOS
	_proximo_gemido = randf_range(1.0, 9.0)
	_rota = []
	_viu_esconder = false
	_marcha = false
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
	_corpo.vestir(dados)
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

func levar_golpe(dano: float, arma: DadosArma, de_onde: Vector3, parte: Parte = Parte.TRONCO) -> void:
	if morto():
		return
	match parte:
		Parte.CABECA:
			dano *= dados.dano_na_cabeca
		Parte.TRONCO:
			dano *= dados.dano_no_tronco
	vida -= dano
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


## ponto é o lugar da pele que o golpe acertou, no mundo.
func abrir_ferida(ponto: Vector3, parte: Parte, forca: float) -> void:
	_corpo.abrir_ferida(ponto, parte, forca)


## De costas e sem desconfiar: dá para acabar com ele em silêncio.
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


## Um carro passou por cima. dano já vem da rapidez dele.
## impulso é a velocidade do carro.
func atropelar(dano: float, de_onde: Vector3, impulso: Vector3) -> void:
	if morto():
		return
	vida -= dano
	abrir_ferida(global_position + Vector3.UP * 1.0, Parte.TRONCO, clampf(dano / 60.0, 0.3, 1.0))
	if vida <= 0.0:
		_morrer(de_onde)
	else:
		derrubar(de_onde)
	_ser_jogado(de_onde, impulso)


## O para-choque o joga de lado, para fora do caminho, e ele vai rolando no comprido do próprio corpo.
func _ser_jogado(de_onde: Vector3, impulso: Vector3) -> void:
	impulso.y = 0.0
	var forca: float = impulso.length()
	if forca < 3.0 or dados.rasteja:
		return
	var frente: Vector3 = impulso / forca
	var de_lado: Vector3 = Vector3(-frente.z, 0.0, frente.x)
	var desvio: float = (global_position - de_onde).dot(de_lado)
	var lado: float = signf(desvio) if absf(desvio) > 0.12 else (1.0 if randf() < 0.5 else -1.0)
	velocity = frente * forca * 0.8 + de_lado * lado * (3.4 + forca * 0.24) + Vector3.UP * minf(2.4 + forca * 0.17, 5.2)
	# Deitado ao longo da pista, rolar é ir para o lado.
	rotation.y = atan2(-frente.x, -frente.z) + lado * randf_range(0.1, 0.5)
	_jogado = true
	_rolagem = 0.0
	_giro_no_ar = -lado * clampf(forca * 0.75, 4.0, 11.0)
	set_physics_process(true)


func _voar(delta: float) -> void:
	velocity.y -= GRAVIDADE * 0.8 * delta
	var anda: Vector3 = velocity * delta
	var meio: Vector3 = global_position + Vector3.UP * 0.35
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var parede: Vector3 = Vector3(anda.x, 0.0, anda.z)
	var batida: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(meio, meio + parede + parede.normalized() * 0.4, 1))
	if not batida.is_empty() and (batida[&"normal"] as Vector3).y < 0.5:
		# Contra a parede o corpo para e escorrega até o chão.
		velocity = velocity.bounce(batida[&"normal"] as Vector3) * Vector3(0.15, 1.0, 0.15)
		anda = velocity * delta
	global_position += anda
	_rolagem += _giro_no_ar * delta
	var chao: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 0.06, 1))
	if chao.is_empty() or (velocity.y > 0.0 and global_position.y > (chao[&"position"] as Vector3).y + 0.01):
		if global_position.y < -20.0:
			_jogado = false
		return
	global_position.y = (chao[&"position"] as Vector3).y
	if velocity.y < -1.5:
		Sons.tocar_em(&"corpo_cai", global_position, clampf(-velocity.y - 5.0, -8.0, 2.0))
	velocity.y = -velocity.y * 0.22 if velocity.y < -2.0 else 0.0
	var no_chao: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 11.0 * delta)
	velocity.x = no_chao.x
	velocity.z = no_chao.z
	# No chão ele rola conforme desliza, e termina de costas ou de bruços, nunca de quina.
	_giro_no_ar = signf(_giro_no_ar) * minf(absf(_giro_no_ar), no_chao.length() * 2.6)
	if no_chao.length() < 0.35:
		_giro_no_ar = 0.0
		var pousa: float = roundf(_rolagem / PI) * PI
		_rolagem = move_toward(_rolagem, pousa, delta * 5.0)
		velocity = Vector3.ZERO
		if is_equal_approx(_rolagem, pousa):
			_jogado = false
			_casa = global_position


## Quanto o corpo rolou no comprido, em radianos. Volta a zero quando ele se levanta.
func rolagem() -> float:
	return _rolagem


## Altura do corpo jogado acima do chão (m).
func altura_do_voo() -> float:
	return maxf(global_position.y - PlantaCidade.altura(global_position), 0.0) if _jogado else 0.0


func sendo_jogado() -> bool:
	return _jogado


## Um farol aceso no escuro chama a atenção de longe.
func notar_luz(de_onde: Vector3) -> void:
	if estado in CALMOS:
		suspeita = minf(suspeita + 0.12, 0.8)
		_investigar(de_onde)


## 0 de pé, 1 deitado.
func quanto_caido() -> float:
	if _jogado:
		return clampf(absf(_rolagem) * 0.9, 0.0, 1.0)
	if estado == Estado.MORTO:
		return smoothstep(0.0, 0.6, -_tempo)
	if estado != Estado.CAIDO:
		return 0.0
	var passou: float = dados.tempo_caido + dados.tempo_para_levantar - _tempo
	return minf(smoothstep(0.0, 0.45, passou), smoothstep(0.0, dados.tempo_para_levantar, _tempo))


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


func ponto_da_cabeca() -> Vector3:
	return _corpo.ponto_da_cabeca()


## Cada parte que um tiro pode acertar: [parte, de, até, raio], no mundo.
func volumes() -> Array[Array]:
	var cabeca: Vector3 = _corpo.ponto_da_cabeca()
	var lista: Array[Array] = [
		[Parte.CABECA, cabeca - Vector3.UP * 0.02, cabeca + Vector3.UP * 0.03, 0.115],
		[Parte.TRONCO, _corpo.ponto_do_osso("quadril"), _corpo.ponto_do_osso("pescoco"), 0.185],
	]
	for l: String in EsqueletoHumano.LADOS:
		lista.append([Parte.PERNAS, _corpo.ponto_do_osso("coxa_" + l), _corpo.ponto_do_osso("canela_" + l), 0.095])
		lista.append([Parte.PERNAS, _corpo.ponto_do_osso("canela_" + l), _corpo.ponto_do_osso("pe_" + l), 0.075])
	return lista


# --- Perceber --------------------------------------------------------------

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
	if ve_o_jogador():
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


func _cacar() -> void:
	if cacando():
		return
	suspeita = 1.0
	_proximo_gemido = minf(_proximo_gemido, 0.3)
	_sem_ver = -INTERVALO_SENTIDOS * 1.5
	_destino = jogador.global_position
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
	estado = Estado.INVESTIGANDO
	_destino = lugar
	_tempo = 30.0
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
		_destino = jogador.global_position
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
	_destino = jogador.global_position
	if not _golpeou and _tempo <= dados.duracao - dados.preparo:
		_golpeou = true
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
	if not jogador.agarrao.comecar(self):
		return false
	estado = Estado.AGARRANDO
	suspeita = 1.0
	return true


# --- Andar -----------------------------------------------------------------

func _falta(lugar: Vector3) -> float:
	return Vector2(lugar.x - global_position.x, lugar.z - global_position.z).length()


## O caminho acabou antes do destino: porta trancada ou lugar fora do mapa.
func _sem_saida() -> bool:
	return not _rota.is_empty() and _passo >= _rota.size() and _rota[-1].distance_to(_destino) > 1.3


## Próximo ponto do caminho até o destino, contornando paredes quando há mapa de navegação.
func _proximo_ponto(delta: float) -> Vector3:
	_tempo_rota -= delta
	if _tempo_rota <= 0.0 or _fim_da_rota.distance_to(_destino) > 0.8:
		_tempo_rota = randf_range(0.6, 1.0)
		_fim_da_rota = _destino
		_rota = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, _destino, true,
			CAMINHO_LIVRE if estado == Estado.VAGANDO else CAMINHO_COM_PORTAS)
		_passo = 1
		# Quem já está no vão da porta não volta para o começo dela.
		while _passo + 1 < _rota.size() and _falta(_rota[_passo + 1]) < _rota[_passo].distance_to(_rota[_passo + 1]):
			_passo += 1
	while _passo < _rota.size() and _falta(_rota[_passo]) < 0.35:
		_passo += 1
	if _rota.is_empty():
		return _destino
	if _passo < _rota.size():
		return _rota[_passo]
	return global_position if _sem_saida() else _destino


func _mover(rapidez: float, delta: float) -> void:
	if estado == Estado.CAIDO:
		return
	var vira: bool = estado in [Estado.VAGANDO, Estado.PERSEGUINDO, Estado.ATACANDO, Estado.AGARRANDO] or (
		estado == Estado.INVESTIGANDO and _procurando <= 0.0)
	if vira and _falta(_destino) > 0.05:
		var ponto: Vector3 = _proximo_ponto(delta) if rapidez > 0.0 else _destino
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


func _esbarrar(delta: float) -> void:
	_preso += delta
	if estado != Estado.VAGANDO and _bater_na_porta(delta):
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


func _gemer(delta: float) -> void:
	_proximo_gemido -= delta
	if _proximo_gemido <= 0.0 and estado != Estado.CAIDO:
		_proximo_gemido = randf_range(3.0, 6.0) if cacando() else randf_range(6.0, 15.0)
		_voz.stream = Sons.obter([&"gemido1", &"gemido2"].pick_random() as StringName)
		Sons.situar(_voz)
		_voz.play()
