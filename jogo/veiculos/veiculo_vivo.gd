class_name VeiculoVivo
extends CharacterBody3D
## Um veículo que se dirige. O corpo anda flutuando e quatro raios, um por roda, acham o chão:
## barato no celular e sem carro capotando sozinho. A frente é -Z.

signal motor_mudou
signal motorista_mudou

const GRAVIDADE: float = 18.0
## A lataria começa nesta altura; abaixo dela só passam as rodas.
const VAO: float = 0.58
## As rodas sobem até esta altura sem bater (m).
const DEGRAU: float = 0.5
const FREIO: float = 11.0
const RE: float = 0.26
const PARTIDA: float = 1.1
const ALARME: float = 20.0
const ESPERA_DO_ALARME: float = 8.0
const ALCANCE_BUZINA: float = 60.0
const ALCANCE_RADIO: float = 30.0
const ALCANCE_ALARME: float = 55.0
const ALCANCE_FAROL: float = 48.0
## Daqui para cima quem está na frente é atropelado (m/s).
const ATROPELA: float = 1.6
## Batida que já machuca o carro e a que machuca quem dirige (m/s).
const BATE: float = 3.0
const BATE_FORTE: float = 9.0
## Água acima disto afoga o motor (m).
const FUNDO: float = 0.85

var estado: EstadoVeiculo
var dados: DadosVeiculo
var motorista: Jogador
var carregador: Carregador
## O filme do atropelamento, da Frota. Pode não haver.
var cena: CenaAtropelo
var ligado: bool = false
var farol: bool = false
var radio: bool = false
## Para a frente é positivo (m/s).
var rapidez: float = 0.0
var esterco: float = 0.0
var chassi: ChassiVeiculo
var portas: Array[PontoDoVeiculo] = []
var porta_malas: PortaMalas

var _lateral: float = 0.0
var _queda: float = 0.0
var _no_chao: bool = false
var _partida: float = 0.0
var _parado: float = 0.0
var _barulho: float = 0.0
var _luz: float = 0.0
var _luz_de_tras: float = 0.0
var _molhado: float = -1.0
var _alarme: float = 0.0
var _arma_alarme: float = 0.0
var _giros: float = 0.0
var _acelera: float = 0.0
var _molas: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
var _cansaco_da_batida: float = 0.0
var _avisou: bool = false
var _facho: SpotLight3D
var _painel: OmniLight3D
var _cone: MeshInstance3D
var _som_motor: AudioStreamPlayer3D
var _som_radio: AudioStreamPlayer3D
var _som_alarme: AudioStreamPlayer3D
var _som_freada: AudioStreamPlayer3D


func _init(novo: EstadoVeiculo) -> void:
	estado = novo
	dados = novo.dados
	collision_layer = 1 | 16
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.1
	max_slides = 4


func _ready() -> void:
	add_to_group(&"veiculo_vivo")
	global_transform = estado.onde
	chassi = ChassiVeiculo.new(dados, estado.barro)
	add_child(chassi)
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(dados.tamanho.x * 0.92, dados.tamanho.y - VAO, dados.tamanho.z * 0.96)
	forma.shape = caixa
	forma.position.y = VAO + caixa.size.y * 0.5
	add_child(forma)
	var meio: Vector3 = dados.tamanho * 0.5
	for lado: float in [-1.0, 1.0]:
		var porta: PontoDoVeiculo = PontoDoVeiculo.new(self, PontoDoVeiculo.Tipo.PORTA, Vector3(meio.x * lado, 1.05, dados.assento.z - 0.25))
		portas.append(porta)
		add_child(porta)
	add_child(PontoDoVeiculo.new(self, PontoDoVeiculo.Tipo.CAPO, Vector3(0.0, 1.05, -meio.z)))
	add_child(PontoDoVeiculo.new(self, PontoDoVeiculo.Tipo.TANQUE, Vector3(-meio.x, 1.05, meio.z * 0.62)))
	porta_malas = PortaMalas.new(estado)
	porta_malas.position = Vector3(0.0, 1.05, meio.z)
	add_child(porta_malas)
	_criar_luz()
	_som_motor = _criar_som(&"motor_carro", 70.0, 6.0)
	_som_radio = _criar_som(&"radio_carro", 45.0, 4.0)
	_som_alarme = _criar_som(&"alarme", 75.0, 7.0)
	_som_freada = _criar_som(&"freada", 40.0, 4.0)
	estado.mudou.connect(_mostrar_estado)
	_mostrar_estado()
	_assentar()
	reset_physics_interpolation()


func _exit_tree() -> void:
	estado.onde = global_transform


func _criar_som(nome: StringName, longe: float, unidade: float) -> AudioStreamPlayer3D:
	var som: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	som.stream = Sons.obter(nome)
	som.bus = &"Mundo"
	som.max_distance = longe
	som.unit_size = unidade
	som.position = Vector3(0.0, 0.9, -dados.tamanho.z * 0.3)
	add_child(som)
	return som


func _criar_luz() -> void:
	_facho = SpotLight3D.new()
	_facho.spot_range = 58.0
	_facho.spot_angle = 36.0
	_facho.spot_attenuation = 0.7
	_facho.light_color = Color(1.0, 0.94, 0.82)
	_facho.position = Vector3(0.0, 1.05, -dados.tamanho.z * 0.5 - 0.1)
	_facho.rotation.x = -0.07
	_facho.visible = false
	add_child(_facho)
	_cone = MeshInstance3D.new()
	_cone.mesh = Jipe.criar_cone(12.0, 0.5, 4.2)
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = CameraJogador.FORMA_FACHO
	tinta.set_shader_parameter(&"cor", Color(1.0, 0.94, 0.82))
	tinta.set_shader_parameter(&"forca", 0.10)
	_cone.material_override = tinta
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_facho.add_child(_cone)
	# A luz fraca dos mostradores, só com alguém dentro.
	_painel = OmniLight3D.new()
	_painel.omni_range = 1.5
	_painel.light_energy = 0.35
	_painel.light_color = Color(1.0, 0.82, 0.6)
	_painel.position = dados.volante + Vector3(0.15, 0.32, 0.12)
	_painel.visible = false
	add_child(_painel)


# --- Entrar e sair -------------------------------------------------------------

func entrar(quem: Jogador, calado: bool = false) -> void:
	if motorista != null or quem.dirigindo != null or quem.agarrao.ativo():
		return
	motorista = quem
	quem.assumir_volante(self)
	acordar()
	if not calado:
		Sons.tocar_em(&"porta_carro_abre", portas[0].global_position, -6.0)
		Barulho.fazer(global_position, 7.0, quem)
		if not estado.pode_dar_partida() and estado.chave_no_quebra_sol:
			estado.com_chave = true
			estado.chave_no_quebra_sol = false
			quem.aviso.emit(&"AVISO_ACHOU_CHAVE")
		elif not ligado:
			quem.aviso.emit(&"AVISO_LIGUE_O_MOTOR" if estado.pode_dar_partida() else &"AVISO_SEM_CHAVE")
	motorista_mudou.emit()


## Sai pelo primeiro lado que estiver livre. Falso se o carro está preso entre paredes.
func sair() -> bool:
	if motorista == null:
		return true
	var lugar: Vector3 = _saida()
	if lugar == Vector3.INF:
		motorista.aviso.emit(&"AVISO_SEM_SAIDA")
		return false
	var quem: Jogador = motorista
	motorista = null
	buzinar(false)
	quem.largar_volante(lugar)
	Sons.tocar_em(&"porta_carro_fecha", global_position, -6.0)
	Barulho.fazer(global_position, 7.0, quem)
	if ligado:
		quem.aviso.emit(&"AVISO_MOTOR_LIGADO")
	motorista_mudou.emit()
	return true


func _saida() -> Vector3:
	var meio: Vector3 = dados.tamanho * 0.5
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var corpo: CapsuleShape3D = CapsuleShape3D.new()
	corpo.radius = 0.28
	corpo.height = 1.7
	for ponto: Vector3 in [Vector3(-meio.x - 0.45, 0.0, dados.assento.z), Vector3(meio.x + 0.45, 0.0, dados.assento.z),
			Vector3(0.0, 0.0, meio.z + 0.7), Vector3(0.0, 0.0, -meio.z - 0.6)]:
		var ali: Vector3 = global_transform * ponto
		var chao: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(ali + Vector3.UP * 1.5, ali + Vector3.DOWN * 2.0, 1, [get_rid()]))
		if chao.is_empty():
			continue
		var pe: Vector3 = chao[&"position"]
		var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		consulta.shape = corpo
		consulta.transform = Transform3D(Basis.IDENTITY, pe + Vector3.UP * 0.98)
		consulta.collision_mask = 1
		# Entre o banco e o lugar também não pode haver parede.
		var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_transform * Vector3(0.0, 1.3, ponto.z), pe + Vector3.UP * 1.2, 1, [get_rid()])
		if espaco.intersect_shape(consulta, 1).is_empty() and espaco.intersect_ray(raio).is_empty():
			return pe + Vector3.UP * 0.05
	return Vector3.INF


# --- Motor e barulho -----------------------------------------------------------

func alternar_motor() -> void:
	if ligado:
		_desligar()
		Sons.tocar_em(&"destranca", global_position, -10.0)
		return
	if _partida > 0.0:
		return
	var problema: StringName = estado.problema()
	if problema == &"" and _agua() > FUNDO:
		problema = &"AVISO_MOTOR_AFOGADO"
	if problema != &"":
		_avisar(problema)
		if problema == &"AVISO_SEM_CHAVE" and motorista != null:
			motorista.fiacao_aberta.emit(self)
		elif estado.pode_dar_partida():
			Sons.tocar_em(&"motor_falha", global_position, -8.0)
		return
	estado.gastar(&"bateria", EstadoVeiculo.PARTIDA_GASTA)
	_partida = PARTIDA
	acordar()
	# Motor ruim ou bateria no fim engasga de vez em quando; é só tentar de novo.
	var chance: float = 1.0
	if estado.pecas[&"motor"] < EstadoVeiculo.MOTOR_FRACO or estado.pecas[&"bateria"] < 20.0:
		chance = 0.55
	var pega: bool = randf() < chance
	Sons.tocar_em(&"motor_partida" if pega else &"motor_falha", global_position, 0.0)
	Barulho.fazer(global_position, 24.0, self)
	await get_tree().create_timer(PARTIDA, false).timeout
	if pega and is_inside_tree() and estado.problema() == &"":
		ligado = true
		_som_motor.play()
		motor_mudou.emit()
	elif not pega:
		_avisar(&"AVISO_MOTOR_ENGASGOU")


func _desligar() -> void:
	ligado = false
	_som_motor.stop()
	motor_mudou.emit()


func alternar_farol() -> void:
	if not farol and estado.pecas[&"bateria"] <= 5.0:
		_avisar(&"AVISO_SEM_BATERIA")
		return
	farol = not farol
	acordar()
	Sons.tocar_em(&"destranca", global_position, -16.0)
	motor_mudou.emit()


func alternar_radio() -> void:
	if not radio and estado.pecas[&"bateria"] <= 5.0:
		_avisar(&"AVISO_SEM_BATERIA")
		return
	radio = not radio
	_som_radio.playing = radio
	acordar()
	motor_mudou.emit()


func buzinar(aperta: bool) -> void:
	if aperta and estado.pecas[&"bateria"] > 5.0:
		Sons.tocar_em(&"buzina", global_position, 4.0)
		Barulho.fazer(global_position, ALCANCE_BUZINA, self)
		estado.gastar(&"bateria", 0.2)


## O alarme espera um pouco para dar tempo de fugir para o outro lado.
func armar_alarme() -> bool:
	if estado.pecas[&"bateria"] <= 5.0 or _arma_alarme > 0.0 or apitando():
		return false
	_arma_alarme = ESPERA_DO_ALARME
	acordar()
	return true


func apitando() -> bool:
	return _alarme > 0.0


func barulho_do_motor() -> float:
	return 14.0 + 30.0 * _giros if ligado else 0.0


func _fazer_barulho(delta: float) -> void:
	if _arma_alarme > 0.0:
		_arma_alarme -= delta
		if _arma_alarme <= 0.0:
			_alarme = ALARME
			estado.gastar(&"bateria", 3.0)
			_som_alarme.play()
	if _alarme > 0.0:
		_alarme -= delta
		if _alarme <= 0.0:
			_som_alarme.stop()
	_barulho -= delta
	if _barulho > 0.0:
		return
	_barulho = 0.8
	var alcance: float = maxf(barulho_do_motor(), maxf(ALCANCE_RADIO if radio else 0.0, ALCANCE_ALARME if apitando() else 0.0))
	Barulho.fazer(global_position, alcance, self)
	if farol and TempoJogo.noite():
		_chamar_com_luz()


## No escuro, quem está na frente do farol vê a luz de longe e vem olhar.
func _chamar_com_luz() -> void:
	var frente: Vector3 = -global_basis.z
	for no: Node in get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		var ate: Vector3 = zumbi.global_position - global_position
		if zumbi.can_process() and ate.length() < ALCANCE_FAROL and frente.angle_to(ate) < 0.75:
			zumbi.notar_luz(global_position)


func _avisar(texto: StringName) -> void:
	if motorista != null:
		motorista.aviso.emit(texto)


# --- Andar ---------------------------------------------------------------------

## Dormindo, o carro parado não custa nada.
func acordar() -> void:
	_parado = 0.0
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var gas: float = 0.0
	var vira: float = 0.0
	var mao: bool = motorista == null
	if cena != null and cena.ativa and motorista != null:
		# Durante a cena ninguém vê a pista: o carro segue reto, sem acelerar.
		mao = false
	elif motorista != null and not get_tree().paused:
		gas = _ler_pedais()
		vira = Entrada.mover().x
		mao = Input.is_action_pressed(&"freio_de_mao")
		_ler_botoes()
	_andar(gas, vira, mao, delta)
	_atropelar()
	_fazer_barulho(delta)
	_gastar(gas, delta)
	_soar(gas, delta)
	_iluminar(gas)
	if motorista != null:
		motorista.global_position = global_transform * Vector3(dados.assento.x, 0.05, dados.assento.z)
	var quieto: bool = absf(rapidez) < 0.05 and absf(_lateral) < 0.05 and _no_chao and motorista == null
	_parado = _parado + delta if quieto else 0.0
	if _parado > 1.5 and not (ligado or radio or farol or apitando() or _arma_alarme > 0.0 or _partida > 0.0):
		estado.onde = global_transform
		set_physics_process(false)


func _ler_pedais() -> float:
	var gas: float = Input.get_action_strength(&"acelerar") - Input.get_action_strength(&"frear")
	if gas == 0.0 and Entrada.dispositivo == Entrada.Dispositivo.TECLADO_MOUSE:
		gas = -Entrada.mover().y
	return clampf(gas, -1.0, 1.0)


func _ler_botoes() -> void:
	if Input.is_action_just_pressed(&"ligar_motor"):
		alternar_motor()
	if Input.is_action_just_pressed(&"farol"):
		alternar_farol()
	if Input.is_action_just_pressed(&"radio"):
		alternar_radio()
	if Input.is_action_just_pressed(&"buzina"):
		buzinar(true)


func _andar(gas: float, vira: float, mao: bool, delta: float) -> void:
	_partida = maxf(_partida - delta, 0.0)
	var chuva: float = 1.0
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima != null and clima.chovendo():
		chuva = 0.8
	var fora_da_rua: bool = carregador != null and PlantaCidade.solo_em(global_position) not in [1, 2]
	var piso: float = dados.na_terra if fora_da_rua else 1.0
	var aderencia: float = 9.0 * estado.aderencia() * chuva * (0.8 if fora_da_rua else 1.0)
	var maxima: float = dados.maxima * piso * (0.72 if fora_da_rua else 1.0) * (0.55 + 0.45 * estado.aderencia())
	var agua: float = _agua()
	if agua > 0.3:
		maxima *= lerpf(1.0, 0.25, clampf(agua / FUNDO, 0.0, 1.0))
	if agua > FUNDO and ligado:
		_desligar()
		estado.gastar(&"motor", 12.0)
		_avisar(&"AVISO_MOTOR_AFOGADO")
	# O mapa à frente ainda não foi montado: segura o carro, em vez de cair no vazio.
	if carregador != null and absf(rapidez) > 6.0 and not carregador.pronto_em(global_position - global_basis.z * rapidez * 1.4):
		maxima = 6.0

	# A roda da frente vira menos quanto mais rápido, e pneu vazio puxa o volante.
	var aberto: float = lerpf(0.62, 0.10, clampf(absf(rapidez) / 24.0, 0.0, 1.0) ** 0.6)
	var alvo: float = -(vira + estado.puxa() * 0.22 * clampf(absf(rapidez) / 6.0, 0.0, 1.0)) * aberto
	esterco = move_toward(esterco, alvo, delta * (1.9 if absf(vira) > 0.05 else 2.6))

	_acelera = 0.0
	if _no_chao:
		if ligado and gas > 0.0 and rapidez >= -0.3:
			_acelera = dados.motor * estado.forca() * gas * maxf(1.0 - (rapidez / maxima) ** 2, 0.0) * (0.7 + 0.3 * piso)
		elif gas < 0.0 and rapidez > 0.3:
			_acelera = FREIO * gas * minf(aderencia / 8.0, 1.0)
		elif gas > 0.0 and rapidez < -0.3:
			_acelera = FREIO * gas
		elif ligado and gas < 0.0:
			_acelera = dados.motor * 0.7 * gas * maxf(1.0 - (rapidez / (maxima * RE)) ** 2, 0.0)
		# Rampa: puxa para baixo, a não ser que as rodas estejam travadas.
		var rampa: float = -GRAVIDADE * 0.5 * (-global_basis.z).y
		if absf(rapidez) < 0.4 and is_zero_approx(_acelera):
			rapidez = 0.0
		else:
			_acelera += rampa
		var arrasto: float = 0.7 + absf(rapidez) * 0.05 + (0.0 if ligado else 0.6) + (8.0 if mao else 0.0) + maxf(absf(rapidez) - maxima, 0.0) * 1.5
		rapidez += _acelera * delta
		rapidez = move_toward(rapidez, 0.0, arrasto * delta)

	var antes: Basis = global_basis
	var entre_eixos: float = absf(dados.rodas[0].z) + absf(dados.rodas[-1].z)
	var giro: float = rapidez * tan(esterco) / entre_eixos
	var maximo: float = aderencia / maxf(absf(rapidez), 1.0)
	giro = clampf(giro, -maximo, maximo) * (1.45 if mao and absf(rapidez) > 5.0 else 1.0)
	if not _no_chao:
		giro = 0.0
	# O corpo vira e o embalo continua: a diferença é a derrapada, que os pneus seguram.
	var embalo: Vector3 = -antes.z * rapidez + antes.x * _lateral
	var virado: Basis = antes.rotated(Vector3.UP, giro * delta)
	rapidez = -embalo.dot(virado.z)
	_lateral = embalo.dot(virado.x)
	if _no_chao:
		_lateral = move_toward(_lateral, 0.0, aderencia * (0.35 if mao else 1.0) * delta)
	global_basis = virado.orthonormalized()
	_achar_o_chao(delta)
	var indo: Vector3 = -global_basis.z * rapidez + global_basis.x * _lateral
	indo.y = _queda
	velocity = indo
	move_and_slide()
	_bater(indo, delta)
	chassi.rodar(rapidez * delta, esterco, _molas)
	# A carroceria mergulha ao frear e se inclina na curva.
	var peso: float = 1.0 - exp(-7.0 * delta)
	chassi.rotation.x = lerpf(chassi.rotation.x, clampf(_acelera, -8.0, 5.0) * 0.0045, peso)
	chassi.rotation.z = lerpf(chassi.rotation.z, clampf(-giro * rapidez, -9.0, 9.0) * -0.0045, peso)


## Um raio por roda. A altura média e a inclinação dos quatro apoios dão o lugar do carro.
func _achar_o_chao(delta: float) -> void:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var apoios: Array[Vector3] = []
	var tocam: int = 0
	for roda: Vector3 in dados.rodas:
		var topo: Vector3 = global_transform * Vector3(roda.x, DEGRAU + 0.1, roda.z)
		var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(topo, topo + Vector3.DOWN * (DEGRAU + 0.75), 1, [get_rid()])
		var chao: Dictionary = espaco.intersect_ray(raio)
		if chao.is_empty():
			apoios.append(global_transform * Vector3(roda.x, -0.3, roda.z))
		else:
			tocam += 1
			apoios.append(chao[&"position"] as Vector3)
	var altura: float = (apoios[0].y + apoios[1].y + apoios[2].y + apoios[3].y) * 0.25
	var falta: float = altura - global_position.y
	_no_chao = tocam >= 2 and falta > -0.35
	if _no_chao:
		_queda = clampf(falta * 14.0, -9.0, 9.0)
	else:
		_queda = maxf(_queda - GRAVIDADE * delta, -28.0)
	if tocam >= 2:
		var frente: Vector3 = (apoios[0] + apoios[1] - apoios[2] - apoios[3]).normalized()
		var direita: Vector3 = (apoios[1] + apoios[3] - apoios[0] - apoios[2]).normalized()
		var cima: Vector3 = direita.cross(frente).normalized()
		if cima.y > 0.6:
			var plano: Basis = Basis.looking_at(-global_basis.z - cima * (-global_basis.z).dot(cima), cima)
			global_basis = global_basis.slerp(plano, 1.0 - exp(-11.0 * delta)).orthonormalized()
	for qual: int in 4:
		var solo: float = (global_transform.affine_inverse() * apoios[qual]).y
		_molas[qual] = lerpf(_molas[qual], clampf(solo, -0.17, 0.17), 1.0 - exp(-18.0 * delta))


## Põe as rodas no chão na hora, sem esperar a queda.
func _assentar() -> void:
	for vez: int in 20:
		_achar_o_chao(0.1)
		if _no_chao:
			global_position.y += _queda / 14.0
	_queda = 0.0


func _agua() -> float:
	if carregador == null:
		return 0.0
	return PlantaCidade.MAR - PlantaCidade.altura(global_position) if global_position.y < PlantaCidade.MAR + 0.4 else 0.0


func _bater(indo: Vector3, delta: float) -> void:
	_cansaco_da_batida -= delta
	var forca: float = 0.0
	var de_frente: bool = true
	for qual: int in get_slide_collision_count():
		var toque: KinematicCollision3D = get_slide_collision(qual)
		for ponto: int in toque.get_collision_count():
			var normal: Vector3 = toque.get_normal(ponto)
			if absf(normal.y) > 0.6:
				continue
			var golpe: float = -indo.dot(normal)
			if golpe > forca:
				forca = golpe
				de_frente = normal.dot(global_basis.z) * signf(rapidez) > 0.5 and rapidez > 0.0
				var outro: Node = toque.get_collider(ponto) as Node
				if golpe > BATE and outro != null and outro.get_parent() is Veiculo:
					(outro.get_parent() as Veiculo).disparar()
	if forca <= 0.3:
		return
	# O que andou de fato: de frente na parede, velocity não zera sozinha.
	var sobrou: Vector3 = get_real_velocity()
	sobrou.y = 0.0
	sobrou = sobrou.limit_length(Vector2(indo.x, indo.z).length())
	rapidez = -sobrou.dot(global_basis.z)
	_lateral = sobrou.dot(global_basis.x)
	if forca < BATE or _cansaco_da_batida > 0.0:
		return
	_cansaco_da_batida = 0.35
	estado.bater((forca - BATE + 1.0) ** 2 * 0.75, de_frente)
	Sons.tocar_em(&"batida_carro", global_position, clampf(forca - 12.0, -10.0, 4.0))
	Barulho.fazer(global_position, 12.0 + forca * 2.2, self)
	if estado.pecas[&"motor"] <= 0.0 and ligado:
		_desligar()
		_avisar(&"AVISO_MOTOR_QUEBRADO")
	if motorista != null:
		motorista.camera.abalar(clampf(forca * 0.07, 0.2, 1.0), -2.0)
		Entrada.vibrar(200, clampf(forca * 0.08, 0.2, 1.0))
		if forca > BATE_FORTE:
			motorista.sobrevivencia.ferir((forca - BATE_FORTE) * 3.5, &"MORTE_BATIDA")


# --- Zumbis ----------------------------------------------------------------------

## Do ponto até a lataria, no chão (m). Zero = encostado ou dentro.
func distancia_ate(ponto: Vector3) -> float:
	var aqui: Vector3 = global_transform.affine_inverse() * ponto
	return Vector2(maxf(absf(aqui.x) - dados.tamanho.x * 0.5, 0.0), maxf(absf(aqui.z) - dados.tamanho.z * 0.5, 0.0)).length()


func _atropelar() -> void:
	if absf(rapidez) < ATROPELA:
		return
	for no: Node in get_tree().get_nodes_in_group(&"alvo"):
		var alvo: Alvo = no
		if alvo.morto() or alvo.quanto_caido() > 0.0 or absf(alvo.global_position.y - global_position.y) > 1.6:
			continue
		if distancia_ate(alvo.global_position) > 0.38:
			continue
		# Só apanha quem está do lado para onde o carro vai.
		var ate: Vector3 = alvo.global_position - global_position
		if ate.dot(-global_basis.z) * signf(rapidez) < 0.0:
			continue
		var grade: bool = estado.melhorias.has(&"grade") and rapidez > 0.0
		var filme: bool = alvo is Zumbi and cena != null and cena.cabe(self)
		alvo.atropelar(rapidez * rapidez * (2.0 if grade else 1.5), global_position, -global_basis.z * rapidez)
		estado.gastar(&"lataria", (0.3 if grade else 0.9) * clampf(absf(rapidez) / 8.0, 0.3, 2.0))
		rapidez *= 0.96 if grade else 0.9
		Sons.tocar_em(&"batida_corpo", alvo.global_position, 2.0)
		Barulho.fazer(global_position, 14.0, self)
		if motorista != null:
			motorista.camera.abalar(0.22, -0.6)
			Entrada.vibrar(60, 0.5)
		if filme:
			cena.comecar(self, alvo as Zumbi, alvo.velocity)


## Um zumbi bateu no carro. Devolve a parte do golpe que chega a quem dirige.
func apanhar(dano: float, de_onde: Vector3) -> float:
	var protegido: bool = estado.melhorias.has(&"vidros")
	estado.gastar(&"lataria", dano * (0.10 if protegido else 0.18))
	Sons.tocar_em(&"batida_carro", de_onde + Vector3.UP, -16.0)
	Barulho.fazer(global_position, 9.0, self)
	# Com os vidros estourados, as mãos entram.
	if estado.pecas[&"lataria"] > 30.0:
		return 0.0
	return 0.12 if protegido else 0.5


func levar_tiro() -> void:
	estado.gastar(&"lataria", 2.0)


# --- Gastar, som e luz -------------------------------------------------------------

func _gastar(gas: float, delta: float) -> void:
	if ligado:
		estado.andar(absf(rapidez) * delta, delta, clampf(maxf(gas, 0.0), 0.0, 1.0))
		if estado.gasolina <= 0.0 or estado.pecas[&"motor"] <= 0.0:
			_desligar()
			_avisar(&"AVISO_TANQUE_VAZIO" if estado.gasolina <= 0.0 else &"AVISO_MOTOR_QUEBRADO")
		if estado.gasolina < dados.tanque * 0.08 and not _avisou:
			_avisou = true
			_avisar(&"AVISO_RESERVA")
		elif estado.gasolina > dados.tanque * 0.12:
			_avisou = false
	else:
		estado.rodou += absf(rapidez) * delta
		var puxa: float = (0.16 if farol else 0.0) + (0.08 if radio else 0.0)
		if puxa > 0.0:
			estado.gastar(&"bateria", puxa * delta)
			if estado.pecas[&"bateria"] <= 3.0:
				farol = false
				radio = false
				_som_radio.stop()
				motor_mudou.emit()


func _soar(gas: float, delta: float) -> void:
	# Marchas de mentira: o giro sobe, cai e sobe de novo, como num carro de verdade.
	var troca: float = absf(rapidez) / 6.5
	var marcha: float = minf(floorf(troca), 3.0)
	var alvo: float = clampf((troca - marcha) * 0.62 + 0.18 + 0.05 * marcha + maxf(gas, 0.0) * 0.18, 0.0, 1.0) if absf(rapidez) > 0.5 else absf(gas) * 0.25
	_giros = lerpf(_giros, alvo, 1.0 - exp(-6.0 * delta))
	if ligado:
		_som_motor.pitch_scale = 0.78 + _giros * 0.95
		_som_motor.volume_db = lerpf(-9.0, 1.0, _giros)
	var canta: bool = _no_chao and absf(_lateral) > 2.2
	if canta and not _som_freada.playing:
		_som_freada.play()
	_som_freada.volume_db = lerpf(_som_freada.volume_db, -6.0 if canta else -60.0, 1.0 - exp(-9.0 * delta))
	if not canta and _som_freada.volume_db < -45.0:
		_som_freada.stop()


func _iluminar(gas: float) -> void:
	var forca: float = 2.2 if farol else 0.0
	var pisca: float = 1.0 if apitando() and fmod(_alarme, 0.9) < 0.45 else 0.0
	var traseira: float = 2.0 if gas < 0.0 and rapidez > 0.3 else (0.9 if farol else 0.0)
	var agora: float = maxf(forca, pisca * 1.6)
	var tras: float = maxf(traseira, pisca * 1.6)
	if agora != _luz or tras != _luz_de_tras:
		_luz = agora
		_luz_de_tras = tras
		chassi.acender(agora, tras)
	_facho.visible = agora > 0.0
	_painel.visible = farol and motorista != null and TempoJogo.noite()
	_facho.light_energy = 22.0 if farol else 5.0
	_cone.visible = Configuracoes.obter_bool(&"neblina_volumetrica")
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	var agua: float = 1.0 if clima != null and clima.chovendo() else 0.0
	if agua != _molhado:
		_molhado = agua
		chassi.molhar(agua)


func _mostrar_estado() -> void:
	chassi.estragar(estado.pecas[&"lataria"] / 100.0, estado.barro)
	chassi.mostrar_melhorias(estado.melhorias)
	for qual: int in EstadoVeiculo.PNEUS.size():
		chassi.mostrar_pneu(qual, estado.pecas[EstadoVeiculo.PNEUS[qual]])
