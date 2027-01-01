class_name Humano
extends Alvo
## Gente viva: vigia, conversa, avisa, luta com cobertura e flanco, foge ferida e se rende.
##
## Os números de cada tipo ficam em DadosHumano. Quem cria e guarda as pessoas é Gente.

signal morreu

enum Estado {PARADO, ANDANDO, ALERTA, AVISANDO, LUTANDO, FUGINDO, RENDIDO, MAOS_AO_ALTO, PEDINDO, CAIDO, ATORDOADO, MORTO, ESPREITA}
enum Tatica {ABERTO, COBERTURA, FLANCO, CORPO_A_CORPO}

const INTERVALO_SENTIDOS: float = 0.25
const PUNHOS: DadosArma = preload("res://combate/punhos.tres")
const CALMOS: Array[Estado] = [Estado.PARADO, Estado.ANDANDO, Estado.ALERTA]
const NOITE_VISAO: float = 0.6
const OLHOS_EM_PE: float = 1.55
const OLHOS_AGACHADO: float = 0.95
## Zumbi mais perto que isto vira assunto urgente (m).
const ZUMBI_PERTO: float = 15.0
const ZUMBI_COLADO: float = 3.2
## Até onde percebe uma arma apontada para si (m) e quanto a mira pode errar o corpo (radianos).
const VE_A_MIRA: float = 14.0
const MIRA_NELE: float = 0.11
## Segundos com a arma na cara até reagir, e até perder a paciência e atirar.
const REAGE_A_MIRA: float = 0.45
const PACIENCIA: float = 5.0
## Tempo que os saqueadores dão para pagar ou sumir (s), e distância em que se dão por satisfeitos (m).
const PRAZO: float = 14.0
const FOI_EMBORA: float = 32.0
## Mais longe que isto só vigiam, sem gritar (m).
const GRITA_ATE: float = 27.0
const TEMPO_CAIDO: float = 3.5
const TEMPO_PARA_LEVANTAR: float = 1.4
const TEMPO_ATORDOADO: float = 0.6
## Rendido e sem ninguém por perto, aproveita e foge.
const VIGIA_O_RENDIDO: float = 16.0
const ENTRE_FALAS: float = 3.5
const OUVE_FALA: float = 22.0

var dados: DadosHumano
var aparencia: StringName
var jogador: Jogador
var gente: Gente
var ficha: Gente.Ficha

var estado: Estado = Estado.PARADO
var tatica: Tatica = Tatica.ABERTO
var vida: float = 100.0
var agachado: bool = false
var mirando: bool = false
## Para onde olha, no mundo. INF = à toa.
var olhar: Vector3 = Vector3.INF
var arma: ArmaDeGente
## De quem se defende agora: zumbi, pessoa ou o jogador.
var inimigo: Node3D
## 0 a 1: certeza de que há alguém ali.
var suspeita: float = 0.0
## O jogador fez algo que não se perdoa.
var provocado: bool = false
## Já pagaram o pedágio ou fizeram as pazes.
var em_paz: bool = false
## Finge estar ferido: é isca de emboscada.
var fingindo: bool = false
var bolsos: Bolsos

var _tempo: float = 0.0
var _sentidos: float = 0.0
var _sem_ver: float = 0.0
var _ve: bool = false
var _ultimo_lugar: Vector3
var _abrigo: Cobertura.Lugar
var _ponto_de_flanco: Vector3 = Vector3.INF
var _ate_decidir: float = 0.0
var _espiando: bool = false
var _tempo_do_abrigo: float = 0.0
var _reage: float = 0.0
var _tiros: int = 0
var _descansa: float = 0.0
var _murro: float = -1.0
var _bateu: bool = false
var _na_mira: float = 0.0
var _fora_da_mira: float = 0.0
var _reclamou_da_mira: float = -100.0
var _calado: float = 0.0
var _falando: float = 0.0
var _preso: float = 0.0
var _desvio: float = 0.0
var _tempo_desvio: float = 0.0
var _voz: AudioStreamPlayer3D

@onready var _colisao: CollisionShape3D = $Colisao


func _ready() -> void:
	add_to_group(&"humano")
	add_to_group(&"alvo")
	arma = ArmaDeGente.new()
	add_child(arma)
	bolsos = Bolsos.new()
	bolsos.dono = self
	add_child(bolsos)
	_voz = AudioStreamPlayer3D.new()
	_voz.bus = &"Mundo"
	_voz.unit_size = 6.0
	_voz.position.y = 1.55
	add_child(_voz)
	Barulho.aconteceu.connect(ouvir)


## Dá vida a uma ficha. O mesmo corpo serve a várias pessoas com a mesma aparência.
func encarnar(nova: Gente.Ficha) -> void:
	ficha = nova
	dados = nova.dados
	if _corpo == null:
		var novo: CorpoHumano = CorpoHumano.new()
		_corpo = novo
		add_child(novo)
		novo.iniciar(self, aparencia)
	vida = nova.vida
	estado = nova.estado
	provocado = nova.provocado
	em_paz = nova.em_paz
	fingindo = nova.fingindo
	arma.cancelar()
	arma.pilha = nova.arma
	arma.reserva = nova.municao
	bolsos.inventario = nova.itens
	global_position = nova.lugar
	rotation.y = nova.giro
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	inimigo = null
	suspeita = 0.0
	agachado = false
	mirando = false
	olhar = Vector3.INF
	tatica = Tatica.ABERTO
	_casa = nova.casa
	_destino = nova.lugar
	_rota = []
	_tempo = randf_range(1.0, 5.0)
	_sentidos = randf() * INTERVALO_SENTIDOS
	_abrigo = null
	_murro = -1.0
	_na_mira = 0.0
	_calado = 0.0
	_falando = 0.0
	_jogado = false
	_rolagem = 0.0
	_colisao.disabled = estado == Estado.MORTO
	(_corpo as CorpoHumano).limpar()
	if estado == Estado.MORTO:
		_tempo = -1.9
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_tempo -= delta
	_calado -= delta
	_falando -= delta
	if _jogado:
		_voar(delta)
	if estado == Estado.MORTO:
		set_physics_process(_tempo > -2.0 or _jogado)
		return
	_perceber(delta)
	_sentir_a_mira(delta)
	var rapidez: float = 0.0
	match estado:
		Estado.PARADO:
			if _tempo <= 0.0:
				_passear()
		Estado.ANDANDO:
			rapidez = dados.andando
			if _falta(_destino) < 0.6 or _sem_saida() or _tempo <= 0.0:
				estado = Estado.PARADO
				_tempo = randf_range(4.0, 12.0)
		Estado.ALERTA:
			rapidez = _procurar()
		Estado.AVISANDO:
			_avisar()
		Estado.LUTANDO:
			rapidez = _lutar(delta)
		Estado.FUGINDO:
			rapidez = _fugir()
		Estado.RENDIDO:
			olhar = jogador.global_position + Vector3.UP * 1.4
			if _falta(jogador.global_position) > VIGIA_O_RENDIDO:
				if _tempo <= 0.0:
					comecar_a_fugir(jogador)
			else:
				_tempo = 6.0
		Estado.MAOS_AO_ALTO:
			olhar = jogador.global_position + Vector3.UP * 1.4
			if _fora_da_mira > 1.6:
				estado = Estado.PARADO
				_tempo = 3.0
				olhar = Vector3.INF
		Estado.PEDINDO:
			_pedir()
		Estado.ESPREITA:
			agachado = true
			olhar = jogador.global_position + Vector3.UP
		Estado.ATORDOADO:
			if _tempo <= 0.0:
				_retomar()
		Estado.CAIDO:
			if _jogado:
				_tempo = maxf(_tempo, TEMPO_PARA_LEVANTAR + 0.4)
			if _tempo <= 0.0:
				_colisao.disabled = false
				_rolagem = 0.0
				_retomar()
	_mover(rapidez, delta)


# --- O que os outros perguntam ----------------------------------------------

func morto() -> bool:
	return estado == Estado.MORTO


## Segundos de jogo, parados na pausa.
static func _agora() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


func lutando() -> bool:
	return estado in [Estado.LUTANDO, Estado.FUGINDO]


func passa(_parte: Parte) -> float:
	return 1.0


func no_chao() -> bool:
	return estado in [Estado.CAIDO, Estado.PEDINDO]


func olhos() -> Vector3:
	return global_position + Vector3.UP * (OLHOS_AGACHADO if agachado else OLHOS_EM_PE)


func falando() -> bool:
	return _falando > 0.0


## O quanto a vida que falta o faz curvar, de 0 a 1.
func dor() -> float:
	return 1.0 if estado == Estado.PEDINDO else clampf(1.0 - vida / dados.vida * 1.8, 0.0, 1.0)


func abalo() -> float:
	return smoothstep(0.0, TEMPO_ATORDOADO, _tempo) if estado == Estado.ATORDOADO else 0.0


## Preparo e golpe da mão direita, de 0 a 1.
func murro() -> Vector2:
	if _murro < 0.0:
		return Vector2.ZERO
	return Vector2(smoothstep(0.0, 0.25, _murro) * (1.0 - smoothstep(0.28, 0.42, _murro)),
		smoothstep(0.28, 0.42, _murro) * (1.0 - smoothstep(0.55, 1.0, _murro)))


func arma_branca() -> PilhaItem:
	return arma.pilha if arma.pilha != null and arma.arma() == null else null


func maos_ocupadas() -> bool:
	return estado in [Estado.RENDIDO, Estado.MAOS_AO_ALTO, Estado.PEDINDO, Estado.CAIDO, Estado.MORTO]


## Inclinação da arma até o inimigo, em radianos.
func altura_da_mira() -> float:
	if olhar == Vector3.INF:
		return 0.0
	var ate: Vector3 = olhar - olhos()
	return clampf(atan2(ate.y, Vector2(ate.x, ate.z).length()), -0.8, 0.8)


func quanto_caido() -> float:
	if _jogado:
		return clampf(absf(_rolagem) * 0.9, 0.0, 1.0)
	if estado == Estado.MORTO:
		return smoothstep(0.0, 0.6, -_tempo)
	if estado != Estado.CAIDO:
		return 0.0
	var passou: float = TEMPO_CAIDO + TEMPO_PARA_LEVANTAR - _tempo
	return minf(smoothstep(0.0, 0.45, passou), smoothstep(0.0, TEMPO_PARA_LEVANTAR, _tempo))


func desprevenido(de_onde: Vector3) -> bool:
	var ate: Vector3 = de_onde - global_position
	ate.y = 0.0
	return estado in CALMOS and suspeita < 0.6 and (-global_basis.z).angle_to(ate) > 1.75


## Dá para parar e trocar palavra?
func conversa_agora() -> bool:
	return estado in [Estado.PARADO, Estado.ANDANDO, Estado.ALERTA, Estado.AVISANDO, Estado.RENDIDO, Estado.MAOS_AO_ALTO, Estado.PEDINDO]


func hostil_ao_jogador() -> bool:
	return provocado or (not em_paz and gente.reputacao.hostil(dados.grupo))


# --- Falar -------------------------------------------------------------------

## parte: OI, MIRA, LUTA... A frase aparece na tela de quem está perto o bastante para ouvir.
func falar(parte: String, com_pressa: bool = false) -> void:
	if _calado > 0.0 and not com_pressa:
		return
	_calado = ENTRE_FALAS
	_falando = 2.2
	if global_position.distance_to(jogador.global_position) < OUVE_FALA:
		jogador.ouviu_fala.emit(dados.nome, StringName("FALA_%s_%s" % [dados.falas, parte]))


func soar(nome: StringName, volume_db: float = 0.0, alcance: float = 40.0) -> void:
	_voz.stream = Sons.obter(nome)
	_voz.max_distance = alcance
	Sons.situar(_voz, volume_db)
	_voz.pitch_scale = randf_range(0.95, 1.05)
	_voz.play()


# --- Perceber ----------------------------------------------------------------

func _perceber(delta: float) -> void:
	_sem_ver += delta
	_sentidos -= delta
	if estado in CALMOS:
		suspeita = move_toward(suspeita, 0.0, delta * 0.08)
	if _sentidos > 0.0 or estado in [Estado.CAIDO, Estado.ATORDOADO, Estado.RENDIDO, Estado.FUGINDO]:
		return
	_sentidos = INTERVALO_SENTIDOS
	var zumbi: Zumbi = _zumbi_por_perto()
	if estado in [Estado.PEDINDO, Estado.ESPREITA]:
		return
	if zumbi != null and (inimigo == null or inimigo is Zumbi or _falta(zumbi.global_position) < ZUMBI_COLADO * 1.6):
		_enfrentar(zumbi)
		return
	if estado == Estado.LUTANDO:
		_conferir_inimigo()
		return
	var rival: Humano = _rival_a_vista()
	if rival != null:
		_enfrentar(rival)
		return
	if not _ve_o_jogador():
		return
	if not hostil_ao_jogador():
		if _falta(jogador.global_position) < 7.0 and estado != Estado.AVISANDO:
			olhar = jogador.global_position + Vector3.UP * 1.4
			if not ficha.cumprimentou:
				ficha.cumprimentou = true
				falar("OI")
		return
	var perto: float = clampf(global_position.distance_to(jogador.global_position) / dados.visao, 0.12, 1.0)
	suspeita += INTERVALO_SENTIDOS / (dados.tempo_para_notar * perto)
	if suspeita < 1.0:
		if suspeita > 0.5 and estado in CALMOS:
			_ir_olhar(jogador.global_position)
		return
	if provocado or dados.grupo != &"corvos":
		_enfrentar(jogador)
	elif _falta(jogador.global_position) > GRITA_ATE:
		suspeita = 0.9
		_ir_olhar(jogador.global_position)
		_destino = global_position
	elif estado != Estado.AVISANDO:
		estado = Estado.AVISANDO
		prazo_do_pedagio()
		gente.avisar_do_pedagio(self)
		falar("AVISO", true)


func _zumbi_por_perto() -> Zumbi:
	var melhor: Zumbi = null
	var menor: float = ZUMBI_PERTO
	for no: Node in get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		if zumbi.morto() or not zumbi.can_process() or not zumbi.is_visible_in_tree():
			continue
		var ate: Vector3 = zumbi.global_position - global_position
		var longe: float = ate.length() * (0.6 if zumbi.presa == self else 1.0)
		if longe >= menor or (longe > 5.0 and zumbi.presa != self and (-global_basis.z).angle_to(ate) > deg_to_rad(dados.cone)):
			continue
		if Cobertura.livre(self, olhos(), zumbi.global_position + Vector3.UP * (0.4 if zumbi.no_chao() else 1.2)):
			menor = longe
			melhor = zumbi
	return melhor


func _rival_a_vista() -> Humano:
	for no: Node in get_tree().get_nodes_in_group(&"humano"):
		var outro: Humano = no
		if outro == self or outro.morto() or not outro.can_process() or not Reputacao.rivais(dados.grupo, outro.dados.grupo):
			continue
		if outro.fingindo or fingindo or outro.estado == Estado.RENDIDO or outro.estado == Estado.PEDINDO:
			continue
		var ate: Vector3 = outro.global_position - global_position
		if ate.length() < dados.visao * 0.8 and (-global_basis.z).angle_to(ate) < deg_to_rad(dados.cone) and Cobertura.livre(self, olhos(), outro.olhos()):
			return outro
	return null


func _ve_o_jogador() -> bool:
	if jogador.sobrevivencia.morto() or jogador.escondido != null:
		return false
	var ate: Vector3 = jogador.global_position - global_position
	var alcance: float = dados.visao * (NOITE_VISAO if TempoJogo.noite() else 1.0)
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima != null:
		alcance *= clima.fator_visao()
	if inimigo != jogador:
		alcance *= jogador.furtividade.visibilidade()
		if ate.length() > 1.6 and (-global_basis.z).angle_to(ate) > deg_to_rad(dados.cone):
			return false
	if ate.length() > maxf(alcance, 4.0):
		return false
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		olhos(), jogador.global_position + Vector3.UP * jogador.altura_dos_olhos(), Cobertura.OLHA)
	if jogador.dirigindo != null:
		raio.exclude = [jogador.dirigindo.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(raio).is_empty()


func ouvir(origem: Vector3, alcance: float, de: Node) -> void:
	if de == self or not can_process() or estado not in CALMOS or morto() or de is Humano and (de as Humano).dados.grupo == dados.grupo and alcance < 30.0:
		return
	var distancia: float = origem.distance_to(global_position)
	if distancia > alcance * dados.ouvido:
		return
	if distancia > alcance * Barulho.ABAFA_PAREDE and not Cobertura.livre(self, origem + Vector3.UP * 1.2, olhos()):
		return
	# Gente comum só se vira para olhar; quem vive de saque vai ver o que é.
	suspeita = minf(suspeita + 0.3, 0.9)
	_ir_olhar(origem)


func _ir_olhar(lugar: Vector3) -> void:
	if estado != Estado.ALERTA:
		_tempo = 9.0
	estado = Estado.ALERTA
	_ultimo_lugar = lugar
	olhar = lugar + Vector3.UP * 1.2
	_destino = lugar if dados.grupo == &"corvos" and lugar.distance_to(_casa) < 40.0 else global_position


func _procurar() -> float:
	if _tempo <= 0.0:
		olhar = Vector3.INF
		_voltar()
		return 0.0
	if _falta(_destino) < 3.0 or _sem_saida():
		return 0.0
	return dados.andando


## A arma do jogador apontada para a cara: cada um reage de um jeito.
func _sentir_a_mira(delta: float) -> void:
	_fora_da_mira += delta
	if not _esta_na_mira():
		_na_mira = maxf(_na_mira - delta * 2.0, 0.0)
		return
	_na_mira += delta
	_fora_da_mira = 0.0
	olhar = jogador.global_position + Vector3.UP * 1.4
	if _na_mira < REAGE_A_MIRA:
		return
	if dados.grupo == &"corvos":
		if fingindo or estado in [Estado.AVISANDO, Estado.ESPREITA] or estado in CALMOS:
			gente.provocar(self)
			provocado = true
			fingindo = false
			_enfrentar(jogador)
		return
	if estado == Estado.PEDINDO:
		falar("MIRA")
		return
	var valente: bool = arma.tem_tiro() and gente.reputacao.com(dados.grupo) < 0
	if estado != Estado.MAOS_AO_ALTO and estado != Estado.AVISANDO:
		falar("MIRA", true)
		if _agora() - _reclamou_da_mira > 30.0:
			_reclamou_da_mira = _agora()
			gente.reputacao.mudar(dados.grupo, -3)
		estado = Estado.AVISANDO if valente else Estado.MAOS_AO_ALTO
		_tempo = PACIENCIA
	elif estado == Estado.AVISANDO and _na_mira > PACIENCIA:
		provocado = true
		_enfrentar(jogador)


func _esta_na_mira() -> bool:
	if not jogador.mirando or jogador.tiro.arma() == null or jogador.bloqueado or estado in [Estado.LUTANDO, Estado.FUGINDO, Estado.CAIDO]:
		return false
	var de: Vector3 = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	var ate: Vector3 = global_position + Vector3.UP * 1.1 - de
	if ate.length() > VE_A_MIRA:
		return false
	var rumo: Vector3 = Basis.from_euler(Vector3(jogador.camera.inclinacao, jogador.camera.guinada, 0.0)) * Vector3.FORWARD
	return Vector2(rumo.x, rumo.z).angle_to(Vector2(ate.x, ate.z)) < MIRA_NELE + 0.3 / ate.length() \
		and Vector2(rumo.x, rumo.z).angle_to(Vector2(ate.x, ate.z)) > -MIRA_NELE - 0.3 / ate.length() and Cobertura.livre(self, de, olhos())


# --- Lutar -------------------------------------------------------------------

func _enfrentar(quem: Node3D) -> void:
	if quem == jogador and em_paz and not provocado:
		return
	if estado == Estado.LUTANDO and inimigo == quem:
		_ve = true
		_sem_ver = 0.0
		return
	# Sem arma que preste contra gente armada, o melhor é correr.
	if arma.pilha == null and (quem is not Zumbi or _falta(quem.global_position) > 1.6):
		comecar_a_fugir(quem)
		return
	if estado != Estado.LUTANDO:
		falar("LUTA")
	inimigo = quem
	estado = Estado.LUTANDO
	_ve = true
	_sem_ver = 0.0
	_ultimo_lugar = quem.global_position
	_reage = dados.reacao * randf_range(0.8, 1.4)
	_tiros = 0
	_ate_decidir = 0.0
	_abrigo = null


func _inimigo_vale() -> bool:
	if not is_instance_valid(inimigo) or not inimigo.is_visible_in_tree():
		return false
	if inimigo is Alvo:
		return not (inimigo as Alvo).morto() and (inimigo as Alvo).can_process() \
			and not (inimigo is Humano and (inimigo as Humano).estado == Estado.RENDIDO)
	return not jogador.sobrevivencia.morto()


func _conferir_inimigo() -> void:
	if not _inimigo_vale():
		inimigo = null
		var outro: Humano = _rival_a_vista()
		if outro != null:
			_enfrentar(outro)
		elif provocado and _ve_o_jogador():
			_enfrentar(jogador)
		else:
			_retomar()
		return
	_ve = _ve_o_jogador() if inimigo == jogador else Cobertura.livre(self, olhos(), _peito_de(inimigo))
	if _ve:
		_sem_ver = 0.0
		_ultimo_lugar = inimigo.global_position


func _peito_de(quem: Node3D) -> Vector3:
	if quem == jogador:
		return jogador.global_position + Vector3.UP * jogador.altura_dos_olhos() * 0.8
	var alvo: Alvo = quem as Alvo
	if alvo is Zumbi:
		# Zumbi só cai depressa com tiro na cabeça, e quem está vivo até hoje aprendeu isso.
		return alvo.ponto_da_cabeca()
	return alvo.global_position + Vector3.UP * (0.4 if alvo.no_chao() else 1.15)


func _lutar(delta: float) -> float:
	if not _inimigo_vale():
		_conferir_inimigo()
		return 0.0
	if _murro >= 0.0:
		_bater(delta)
		return 0.0
	olhar = _peito_de(inimigo) if _ve else _ultimo_lugar + Vector3.UP * 1.2
	if _sem_ver > dados.memoria:
		inimigo = null
		falar("PERDEU")
		_ir_olhar(_ultimo_lugar)
		mirando = false
		agachado = false
		return 0.0
	_ate_decidir -= delta
	if _ate_decidir <= 0.0:
		_decidir()
	var colado: bool = _falta(inimigo.global_position) < 1.5 and absf(inimigo.global_position.y - global_position.y) < 1.2
	if colado and _ve and _descansa <= 0.0 and not arma.pronta():
		_comecar_murro()
		return 0.0
	match tatica:
		Tatica.CORPO_A_CORPO:
			agachado = false
			mirando = false
			_descansa -= delta
			_destino = inimigo.global_position if _ve else _ultimo_lugar
			if colado:
				if _descansa <= 0.0:
					_comecar_murro()
				elif _falta(inimigo.global_position) < 1.0:
					_destino = global_position + (global_position - inimigo.global_position)
					return dados.andando
				return 0.0
			return dados.correndo
		Tatica.COBERTURA:
			return _na_cobertura(delta)
		Tatica.FLANCO:
			agachado = false
			_destino = _ponto_de_flanco
			if _falta(_ponto_de_flanco) < 1.2 or _sem_saida():
				_ate_decidir = 0.0
				_ponto_de_flanco = Vector3.INF
				return 0.0
			mirando = _ve and _falta(inimigo.global_position) < 9.0
			if mirando:
				_atirar_se_der(delta)
			return dados.correndo * (0.5 if mirando else 1.0)
	return _em_campo_aberto(delta)


func _decidir() -> void:
	_ate_decidir = randf_range(3.5, 6.0)
	if arma.acabou():
		tatica = Tatica.CORPO_A_CORPO
		if arma.pilha == null and inimigo is not Zumbi:
			comecar_a_fugir(inimigo)
		return
	if inimigo is Zumbi:
		tatica = Tatica.ABERTO
		return
	var longe: float = _falta(_ultimo_lugar)
	if longe > 8.0 and longe < 40.0 and randf() < dados.flanqueia and gente.pode_flanquear(self):
		var lado: float = 1.0 if randf() < 0.5 else -1.0
		var volta: Vector3 = (global_position - _ultimo_lugar).normalized().rotated(Vector3.UP, lado * randf_range(1.2, 1.7))
		var ponto: Vector3 = _ultimo_lugar + volta * clampf(longe * 0.8, 7.0, 16.0)
		var perto: Vector3 = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, ponto)
		if perto.distance_to(ponto) < 4.0:
			_ponto_de_flanco = perto
			tatica = Tatica.FLANCO
			_ate_decidir = 9.0
			falar("FLANCO")
			return
	_abrigo = Cobertura.procurar(self, _ultimo_lugar, gente.abrigos_ocupados(self))
	if _abrigo != null:
		tatica = Tatica.COBERTURA
		_espiando = false
		_tempo_do_abrigo = randf_range(0.5, 1.2)
		_ate_decidir = randf_range(9.0, 15.0)
	else:
		tatica = Tatica.ABERTO


## Corre até o abrigo, espera agachado, levanta (ou sai de lado), atira e volta.
func _na_cobertura(delta: float) -> float:
	if _abrigo == null:
		_ate_decidir = 0.0
		return 0.0
	var ponto: Vector3 = _abrigo.espia if _espiando else _abrigo.onde
	_destino = ponto
	var falta: float = _falta(ponto)
	if not _espiando and falta > 0.7:
		agachado = false
		mirando = false
		if _sem_saida():
			_ate_decidir = 0.0
		return dados.correndo
	_tempo_do_abrigo -= delta
	if not _espiando:
		agachado = true
		mirando = false
		if arma.pilha.municao <= 0 or (arma.pilha.municao <= 2 and _tempo_do_abrigo > 0.6):
			arma.recarregar()
		if _tempo_do_abrigo <= 0.0 and not arma.recarregando():
			_espiando = true
			_tempo_do_abrigo = randf_range(1.8, 3.2)
			_reage = dados.reacao * randf_range(0.5, 0.9)
			_tiros = 0
			_descansa = 0.0
		return dados.andando if falta > 0.25 else 0.0
	agachado = false
	mirando = true
	_atirar_se_der(delta)
	if _tempo_do_abrigo <= 0.0 or not arma.tem_tiro() or _descansa > 0.0:
		_espiando = false
		_tempo_do_abrigo = randf_range(1.0, 2.4)
	return dados.andando if falta > 0.25 else 0.0


## Sem onde se esconder, ou contra zumbis: atira parado e recua quando chegam perto.
func _em_campo_aberto(delta: float) -> float:
	mirando = not arma.recarregando()
	agachado = inimigo is not Zumbi and _falta(_ultimo_lugar) > 12.0
	if not arma.tem_tiro():
		arma.recarregar()
	_atirar_se_der(delta)
	var perto: float = _falta(inimigo.global_position)
	if inimigo is Zumbi and perto < ZUMBI_COLADO:
		var volta: Vector3 = (global_position - inimigo.global_position).normalized()
		_destino = global_position + volta.rotated(Vector3.UP, 0.4 * signf(sin(_agora() * 0.7))) * 3.0
		return dados.andando * 1.4
	if not _ve:
		_destino = _ultimo_lugar
		return dados.andando
	_destino = global_position
	return 0.0


func _atirar_se_der(delta: float) -> void:
	_descansa -= delta
	if not _ve or _descansa > 0.0 or not arma.pronta():
		return
	var ate: Vector3 = _peito_de(inimigo) - olhos()
	if absf(angle_difference(rotation.y, atan2(-ate.x, -ate.z))) > 0.2:
		return
	_reage -= delta
	if _reage > 0.0 or not gente.linha_livre(self, _peito_de(inimigo)):
		return
	arma.atirar(_peito_de(inimigo), _espalha(ate.length()))
	_tiros += 1
	_reage = arma.dados().duracao * randf_range(0.1, 0.7)
	if _tiros >= randi_range(dados.rajada.x, dados.rajada.y):
		_tiros = 0
		_descansa = randf_range(dados.pausa.x, dados.pausa.y)


## Quem corre, se abaixa, se esconde no escuro ou está longe é mais difícil de acertar.
func _espalha(longe: float) -> float:
	var graus: float = dados.pontaria * (1.0 + dor() * 0.8) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.4)
	if inimigo == jogador:
		graus *= 1.0 + jogador.velocidade_no_chao() * 0.22
		graus *= 1.25 if jogador.agachado else 1.0
		graus *= lerpf(1.7, 1.0, jogador.furtividade.luz)
		if jogador.dirigindo != null:
			graus *= 1.0 + absf(jogador.dirigindo.rapidez) * 0.12
	elif inimigo is Zumbi:
		graus *= 0.75
	# Colado, o susto não deixa ninguém errar por muito; nem acertar sempre.
	return deg_to_rad(graus * (1.0 + 2.0 / maxf(longe, 1.0)))


func _comecar_murro() -> void:
	_murro = 0.0
	_bateu = false


func _bater(delta: float) -> void:
	var golpe: DadosArma = PUNHOS
	if arma_branca() != null:
		golpe = arma.pilha.item.arma
	elif arma.arma() != null:
		golpe = arma.dados().coronhada
	olhar = _peito_de(inimigo)
	_murro += delta / maxf(golpe.duracao, 0.5)
	if not _bateu and _murro > 0.42:
		_bateu = true
		if _falta(inimigo.global_position) < golpe.alcance + 0.35:
			if inimigo == jogador:
				if jogador.dirigindo == null:
					jogador.sobrevivencia.ferir(golpe.dano * 0.45, &"MORTE_GENTE")
					Sons.tocar(&"dor", -4.0)
					jogador.camera.abalar(0.25, 0.8)
					jogador.ferido_de.emit(global_position)
			else:
				var alvo: Alvo = inimigo
				alvo.abrir_ferida(_peito_de(alvo), Parte.TRONCO, 0.5)
				alvo.levar_golpe(golpe.dano, golpe, global_position, Parte.CABECA, self)
			Sons.tocar_em(&"golpe_corte" if golpe.movimento == DadosArma.Movimento.CORTE else &"golpe_corpo", olhar)
	if _murro >= 1.0:
		_murro = -1.0
		_descansa = randf_range(0.4, 1.0)


func lugar_do_abrigo() -> Vector3:
	return _abrigo.onde if _abrigo != null and estado == Estado.LUTANDO else global_position


## Sai do esconderijo atirando.
func sair_da_tocaia() -> void:
	estado = Estado.PARADO
	agachado = false
	_enfrentar(jogador)


func prazo_do_pedagio() -> void:
	_tempo = PRAZO


# --- Avisar, pedir, fugir e se render ----------------------------------------

func _avisar() -> void:
	mirando = arma.tem_tiro()
	olhar = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos() * 0.8
	_destino = global_position
	if dados.grupo != &"corvos":
		if _fora_da_mira > 2.0:
			mirando = false
			_retomar()
		return
	# Quem chega perto para conversar ganha tempo.
	if _falta(jogador.global_position) < 4.5:
		_tempo = maxf(_tempo, 5.0)
	if em_paz or _falta(jogador.global_position) > FOI_EMBORA:
		mirando = false
		_retomar()
	elif _tempo <= 0.0:
		provocado = true
		_enfrentar(jogador)


func _pedir() -> void:
	if _falta(jogador.global_position) < 30.0:
		olhar = jogador.global_position + Vector3.UP * 1.4
		# A isca não resiste: de vez em quando confere se os amigos estão a postos.
		if fingindo and fmod(_agora(), 5.0) < 1.1 and ficha.cumplice != Vector3.INF:
			olhar = ficha.cumplice + Vector3.UP
		if _tempo <= 0.0:
			_tempo = randf_range(7.0, 11.0)
			falar("PEDE", true)
			soar(&"socorro_mulher" if dados.mulher else &"socorro_homem", 2.0, 90.0)
			Barulho.fazer(global_position, 18.0, self)


func comecar_a_fugir(de: Node3D) -> void:
	if estado != Estado.FUGINDO:
		falar("FOGE", true)
		if dados.grupo == &"corvos":
			gente.venceu(self)
	estado = Estado.FUGINDO
	inimigo = de
	mirando = false
	agachado = false
	olhar = Vector3.INF
	_murro = -1.0
	_tempo = 14.0
	_escolher_fuga()


func _escolher_fuga() -> void:
	var de: Vector3 = inimigo.global_position if is_instance_valid(inimigo) else _ultimo_lugar
	var volta: Vector3 = (global_position - de) * Vector3(1.0, 0.0, 1.0)
	volta = volta.normalized() if volta.length() > 0.1 else Vector3.FORWARD
	var melhor: float = -INF
	for vez: int in 7:
		var ponto: Vector3 = global_position + volta.rotated(Vector3.UP, (vez - 3) * 0.45) * 18.0
		ponto = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, ponto)
		var nota: float = ponto.distance_to(de) - absf(vez - 3.0) * 0.5
		if ponto != Vector3.ZERO and nota > melhor:
			melhor = nota
			_destino = ponto


func _fugir() -> float:
	if _falta(_destino) < 1.5 or _sem_saida():
		_escolher_fuga()
	if _tempo <= 0.0:
		if dados.grupo == &"corvos":
			ficha.sumiu = true
			_tempo = 5.0
		else:
			inimigo = null
			_retomar()
	return dados.correndo * lerpf(1.0, 0.72, dor())


func render_se() -> void:
	if estado == Estado.RENDIDO or morto():
		return
	estado = Estado.RENDIDO
	inimigo = null
	mirando = false
	agachado = false
	_murro = -1.0
	_tempo = 6.0
	if arma.pilha != null:
		var solta: PilhaItem = arma.pilha
		arma.cancelar()
		arma.pilha = null
		ItemNoChao.largar(solta, gente.get_parent(), global_position - global_basis.z * 0.8)
	falar("RENDE", true)
	gente.venceu(self)


## Volta ao que fazia, ou à luta se ainda houver motivo.
func _retomar() -> void:
	mirando = false
	agachado = false
	olhar = Vector3.INF
	if _inimigo_vale() if inimigo != null else false:
		estado = Estado.LUTANDO
		_ate_decidir = 0.0
		return
	inimigo = null
	_voltar()


func _voltar() -> void:
	estado = Estado.ANDANDO
	_tempo = 40.0
	_destino = _casa


func _passear() -> void:
	olhar = Vector3.INF
	estado = Estado.ANDANDO
	_tempo = 25.0
	if ficha.rota.is_empty():
		var passeio: Vector2 = Vector2.from_angle(randf() * TAU) * randf() * (minf(dados.raio_do_passeio, 0.9) if ficha.mora else dados.raio_do_passeio)
		_destino = _casa + Vector3(passeio.x, 0.0, passeio.y)
	else:
		_destino = ficha.proximo_ponto(global_position)
		_casa = _destino
		_tempo = 60.0


# --- Apanhar -----------------------------------------------------------------

func levar_golpe(dano: float, golpe: DadosArma, de_onde: Vector3, parte: Parte = Parte.TRONCO, quem: Node3D = null) -> void:
	if morto():
		return
	var rendido: bool = estado in [Estado.RENDIDO, Estado.MAOS_AO_ALTO, Estado.PEDINDO] and not fingindo
	var era_hostil: bool = dados.grupo == &"corvos" and not em_paz
	vida -= dano
	if quem == jogador:
		gente.apanhou_do_jogador(self, vida <= 0.0, rendido, era_hostil)
		provocado = true
		em_paz = false
		fingindo = false
	if vida <= 0.0:
		_morrer(de_onde)
		return
	soar(&"dor_mulher" if dados.mulher else &"dor_homem", 0.0)
	if estado == Estado.CAIDO:
		return
	if randf() < golpe.derruba + (golpe.derruba_na_perna if parte == Parte.PERNAS else 0.0):
		_derrubar(de_onde)
	elif golpe is not DadosArmaFogo and randf() < golpe.atordoa:
		_atordoar(de_onde)
	if quem != null:
		inimigo = quem
	_ultimo_lugar = de_onde
	_sem_ver = 0.0
	if vida < dados.vida * dados.desiste and quem is not Zumbi:
		if estado in [Estado.CAIDO, Estado.ATORDOADO]:
			return
		if randf() < dados.se_rende and _falta(de_onde) < 22.0:
			render_se()
		else:
			comecar_a_fugir(quem if quem != null else jogador)
	elif quem != null and quem != self and estado not in [Estado.CAIDO, Estado.ATORDOADO, Estado.LUTANDO, Estado.FUGINDO]:
		estado = Estado.PARADO
		_enfrentar(quem)
	elif estado == Estado.LUTANDO and tatica == Tatica.COBERTURA and not _espiando:
		# Acertado dentro do abrigo: ele não esconde deste lado.
		_ate_decidir = minf(_ate_decidir, 0.2)


## Golpe de zumbi. Quem tem arma se solta; quem não tem corre.
func ser_atacado(dano: float, zumbi: Zumbi) -> void:
	abrir_ferida(global_position + Vector3.UP * randf_range(1.0, 1.4), Parte.TRONCO, 0.4)
	Sons.tocar_em(&"golpe_corpo", olhos(), -4.0)
	levar_golpe(dano, PUNHOS, zumbi.global_position, Parte.TRONCO, zumbi)


func atropelar(dano: float, de_onde: Vector3, impulso: Vector3) -> void:
	if morto():
		return
	vida -= dano
	abrir_ferida(global_position + Vector3.UP * 1.0, Parte.TRONCO, clampf(dano / 60.0, 0.3, 1.0))
	if jogador.dirigindo != null and jogador.dirigindo.global_position.distance_to(de_onde) < 1.0:
		gente.apanhou_do_jogador(self, vida <= 0.0, false, dados.grupo == &"corvos" and not em_paz)
		provocado = true
		inimigo = jogador
	if vida <= 0.0:
		_morrer(de_onde)
	else:
		_derrubar(de_onde)
	_ser_jogado(de_onde, impulso)


func _atordoar(de_onde: Vector3) -> void:
	estado = Estado.ATORDOADO
	_tempo = TEMPO_ATORDOADO
	mirando = false
	_murro = -1.0
	var longe: Vector3 = (global_position - de_onde).normalized() * 1.4
	velocity.x = longe.x
	velocity.z = longe.z


func _derrubar(de_onde: Vector3) -> void:
	_tombar(de_onde)
	estado = Estado.CAIDO
	_tempo = TEMPO_CAIDO + TEMPO_PARA_LEVANTAR


func _tombar(de_onde: Vector3) -> void:
	var rumo: Vector3 = de_onde - global_position
	rotation.y = atan2(-rumo.x, -rumo.z)
	_colisao.disabled = true
	mirando = false
	agachado = false
	olhar = Vector3.INF
	_murro = -1.0


func _morrer(de_onde: Vector3) -> void:
	_corpo.soltar(de_onde, velocity * 0.7)
	if estado != Estado.CAIDO:
		_tombar(de_onde)
		_tempo = 0.0
	else:
		_tempo = -1.0
	estado = Estado.MORTO
	velocity = Vector3.ZERO
	inimigo = null
	soar(&"morte_mulher" if dados.mulher else &"morte_homem", 2.0)
	_guardar_nos_bolsos()
	morreu.emit()
	gente.caiu(self)
	get_tree().call_group(&"missoes", &"ao_morrer", self)


## O que estava na mão fica com o corpo, para quem revistar.
func _guardar_nos_bolsos() -> void:
	arma.cancelar()
	if arma.pilha == null:
		return
	var fogo: DadosArmaFogo = arma.pilha.item.arma as DadosArmaFogo
	bolsos.inventario.adicionar(arma.pilha)
	if fogo != null and arma.reserva > 0:
		bolsos.inventario.adicionar(PilhaItem.new(fogo.municao, mini(arma.reserva, 14)))
	arma.pilha = null
	arma.reserva = 0


# --- Andar -------------------------------------------------------------------

func _mover(rapidez: float, delta: float) -> void:
	if estado == Estado.CAIDO:
		return
	var rumo: Vector3 = Vector3.ZERO
	if rapidez > 0.0 and _falta(_destino) > 0.12:
		rumo = _proximo_ponto(delta, CAMINHO_COM_PORTAS) - global_position
		rumo.y = 0.0
		_tempo_desvio -= delta
		if rumo.length() > 0.05:
			rumo = rumo.normalized().rotated(Vector3.UP, _desvio if _tempo_desvio > 0.0 else 0.0)
		else:
			rumo = Vector3.ZERO
	# Mirando ou conversando, o corpo vira para quem interessa e os pés andam de lado.
	var encara: Vector3 = rumo
	if olhar != Vector3.INF and (mirando or rumo == Vector3.ZERO) and estado != Estado.PEDINDO:
		encara = olhar - global_position
	if Vector2(encara.x, encara.z).length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-encara.x, -encara.z), dados.giro * delta)
	if agachado:
		rapidez *= 0.6
	var alvo: Vector3 = rumo * rapidez
	velocity.x = move_toward(velocity.x, alvo.x, 11.0 * delta)
	velocity.z = move_toward(velocity.z, alvo.z, 11.0 * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVIDADE * delta
	var passo: Vector3 = velocity
	move_and_slide()
	if rapidez > 0.0 and is_on_wall():
		Degrau.subir(self, passo)
		_esbarrar(delta)
	else:
		_preso = maxf(_preso - delta, 0.0)


func _esbarrar(delta: float) -> void:
	_preso += delta
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		var porta: Porta = no
		if porta.ponto_foco().distance_to(global_position + Vector3.UP) < 1.5:
			porta.empurrar(self)
	if _tempo_desvio <= 0.0 and (_rota.is_empty() or _preso > 0.6):
		_preso = 0.0
		_desvio = 1.2 if randf() < 0.5 else -1.2
		_tempo_desvio = 0.7
