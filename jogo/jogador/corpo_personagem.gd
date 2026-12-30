class_name CorpoPersonagem
extends Node3D
## Corpo do protagonista em terceira pessoa: modelo com esqueleto, animado por cálculo.
##
## A malha e as texturas saem de ferramentas/gerar_personagem.py.

const VELOCIDADE_GIRO: float = 12.0
const LARGURA_PASSO: float = 0.1

var _jogador: Jogador
var _ossos: EsqueletoHumano
var _fase: float = 0.0
var _agachamento: float = 0.0
var _guarda: float = 0.0
var _intensidade: float = 0.0
var _ar: float = 0.0
var _olhar: float = 0.0
var _piscada: float = 3.0
var _visivel: bool = true
var _malhas: Array[MeshInstance3D] = []
var _arma: ArmaNaMao = ArmaNaMao.new()
## Do olho até a chapa da coronha encaixada no ombro.
const CORONHA_NO_OMBRO: float = 0.20

var _fogo: MaosNaArma
var _tem_fogo: bool = false
## Arma de fogo erguida até o olho, de 0 a 1.
var _ergue: float = 0.0
var _traje: Traje
## Vista de dentro da própria cabeça: ela não pode aparecer.
var sem_cabeca: bool = false
var _no_volante: MaosNaArma
var _pegadas: Array[Pegada] = []
## Grossura do aro do volante e quanto ele enche a mão (m).
const ARO: float = 0.016
var _agua: Molhavel = Molhavel.new()


func iniciar(jogador: Jogador, guinada: float) -> void:
	_jogador = jogador
	rotation.y = guinada


## Em primeira pessoa o corpo some, mas a sombra continua no chão.
func definir_visivel(visivel: bool) -> void:
	if visivel == _visivel:
		return
	_visivel = visivel
	_mostrar_malhas()


func _mostrar_malhas() -> void:
	var visivel: bool = _visivel
	_arma.visible = visivel
	var todas: Array[MeshInstance3D] = _malhas + _traje.malhas()
	for malha: MeshInstance3D in todas:
		malha.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if visivel
			else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var modelo: Node = (load(EsqueletoHumano.CENA) as PackedScene).instantiate()
	add_child(modelo)
	var malhas: Dictionary[String, MeshInstance3D] = EsqueletoHumano.vestir(modelo)
	_malhas.assign(malhas.values())
	for nome: String in ["cabeca", "bracos", "roupa", "botas", "cabelo"]:
		if malhas.has(nome):
			malhas[nome].material_override = _agua.juntar(malhas[nome].material_override.duplicate() as StandardMaterial3D)
	# Olhos e relógio são pequenos demais para a sombra fazer diferença.
	for nome: String in ["olhos", "relogio"]:
		malhas[nome].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_arma.iniciar(_ossos)
	_fogo = MaosNaArma.new(_ossos, false)
	_traje = Traje.new(_ossos, malhas["bracos"], malhas["roupa"])


func _process(delta: float) -> void:
	_ossos.esqueleto.set_bone_pose_scale(_ossos.osso("cabeca"), Vector3.ONE * (0.001 if sem_cabeca else 1.0))
	if _jogador.dirigindo != null:
		_dirigir(_jogador.dirigindo)
		_piscar(delta)
		return
	if top_level:
		top_level = false
		transform = Transform3D(Basis(Vector3.UP, _jogador.camera.guinada), Vector3.ZERO)
	_girar(delta)
	var suave: float = 1.0 - exp(-10.0 * delta)
	_agachamento = lerpf(_agachamento, 1.0 if _jogador.agachado else 0.0, suave)
	_guarda = lerpf(_guarda, 1.0 if _jogador.mirando else 0.0, suave)
	_ar = lerpf(_ar, 0.0 if _jogador.is_on_floor() else 1.0, suave)
	_andar(delta, suave)
	_animar_tronco(suave)
	_animar_pernas()
	_arma.mostrar(_jogador.inventario.na_mao())
	_tem_fogo = _fogo.mostrar(_jogador.inventario.na_mao())
	if _traje.atualizar(_jogador.inventario, _jogador.molhado):
		_mostrar_malhas()
	_arma.molhar(_jogador.molhado)
	_agua.molhar(_jogador.molhado)
	_animar_bracos()
	_segurar_arma_de_fogo(suave)
	_piscar(delta)


## Sentado no banco, com os pés nos pedais e as mãos no volante.
func _dirigir(carro: VeiculoVivo) -> void:
	var dados: DadosVeiculo = carro.dados
	top_level = true
	global_transform = carro.chassi.get_global_transform_interpolated() * Transform3D(Basis.IDENTITY, Vector3(dados.assento.x, 0.0, dados.assento.z))
	_arma.mostrar(null)
	_tem_fogo = _fogo.mostrar(null)
	if _traje.atualizar(_jogador.inventario, _jogador.molhado):
		_mostrar_malhas()
	_ossos.esqueleto.set_bone_pose_position(_ossos.osso("quadril"), Vector3(0.0, dados.assento.y, 0.0))
	_ossos.girar("quadril", Basis(Vector3.RIGHT, 0.12))
	for parte: String in ["coluna1", "coluna2", "peito"]:
		_ossos.girar(parte, Basis(Vector3.RIGHT, 0.10))
	var olha: float = clampf(angle_difference(global_rotation.y, _jogador.camera.guinada), -1.1, 1.1)
	_ossos.girar("pescoco", Basis.from_euler(Vector3(0.0, olha * 0.4, 0.0)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(clampf(_jogador.camera.inclinacao, -0.5, 0.4) * 0.6, olha, 0.0)))
	var gas: float = Input.get_action_strength(&"acelerar")
	for lado: int in 2:
		var x: float = -0.13 if lado == 0 else 0.10
		_ossos.dobrar_perna(lado, Vector3(x, dados.pedais.y + _ossos.tornozelo, dados.pedais.z), 0.45 - (0.25 * gas if lado == 1 else 0.0), 0.10)
	_por_maos_no_volante(carro, olha)


func _por_maos_no_volante(carro: VeiculoVivo, _olha: float) -> void:
	if _no_volante == null:
		_no_volante = MaosNaArma.new(_ossos, false)
		for lado: int in 2:
			_pegadas.append(Pegada.new(_ossos, lado, Pegada.Forma.CILINDRO, Vector3(0.05, ARO, ARO), 0.004))
	var esqueleto: Skeleton3D = _ossos.esqueleto
	var coluna: Transform3D = carro.chassi.get_global_transform_interpolated() * Transform3D(Basis(Vector3.RIGHT, ChassiVeiculo.COLUNA), carro.dados.volante)
	var aqui: Transform3D = esqueleto.global_transform.affine_inverse() * coluna
	# As mãos vão com o volante até onde os braços deixam; depois o aro corre por dentro delas.
	var giro: float = clampf(carro.esterco * ChassiVeiculo.VOLTAS, -0.9, 0.9)
	for lado: int in 2:
		var l: String = EsqueletoHumano.LADOS[lado]
		esqueleto.set_bone_pose_rotation(_ossos.osso("ombro_" + l), Quaternion.IDENTITY)
		_ossos.girar("ombro_" + l, _ossos.giro_de("peito"))
		var angulo: float = giro + (PI - 0.18 if lado == 0 else 0.18)
		var fora: Vector3 = Vector3(cos(angulo), sin(angulo), 0.0)
		var ao_longo: Vector3 = Vector3(-sin(angulo), cos(angulo), 0.0) * (-1.0 if lado == 0 else 1.0)
		# A palma vem de trás e de fora do aro, e os dedos fecham pela frente.
		var palma: Vector3 = (Vector3(0.0, 0.0, -0.55) - fora * 0.83).normalized()
		var pega: Transform3D = Transform3D(Basis(ao_longo, palma, ao_longo.cross(palma)), fora * carro.dados.aro)
		var mao: Transform3D = aqui * pega * _pegadas[lado].lugar.affine_inverse() * esqueleto.get_bone_global_rest(_ossos.osso("mao_" + l))
		var ombro: Vector3 = esqueleto.get_bone_global_pose(_ossos.osso("braco_" + l)).origin
		_no_volante.levar_braco(lado, ombro, mao)
		_pegadas[lado].aplicar(1.0)


func _girar(delta: float) -> void:
	var camera: CameraJogador = _jogador.camera
	var alvo: float = rotation.y
	if camera.em_primeira_pessoa() or _jogador.mirando or _jogador.combate.batendo() or _atirando():
		alvo = camera.guinada
	elif _jogador.velocidade_no_chao() > 0.3:
		alvo = atan2(-_jogador.velocity.x, -_jogador.velocity.z)
	rotation.y = lerp_angle(rotation.y, alvo, 1.0 - exp(-VELOCIDADE_GIRO * delta))


func _andar(delta: float, suave: float) -> void:
	var velocidade: float = _jogador.velocidade_no_chao()
	_intensidade = lerpf(_intensidade, minf(velocidade / 1.2, 1.0), suave)
	# Passada mais longa ao correr; a fase segue a distância, então o pé não patina.
	_fase = fmod(_fase + velocidade * delta / _passada(), 1.0)


func _passada() -> float:
	return clampf(0.75 + _jogador.velocidade_no_chao() * 0.28, 0.7, 2.2)


## 0 parado ou andando devagar, 1 correndo.
func _esforco() -> float:
	return clampf((_jogador.velocidade_no_chao() - 1.0) / 4.4, 0.0, 1.0) * _intensidade


func _animar_tronco(suave: float) -> void:
	var ritmo: float = sin(_fase * TAU) * _intensidade
	var respiracao: float = sin(Time.get_ticks_msec() * 0.0016)
	var esforco: float = _esforco()
	var altura: float = _ossos.quadril_solo - 0.02
	altura = lerpf(altura, 0.56, _agachamento) - 0.05 * esforco
	altura -= 0.022 * _intensidade * (1.0 + cos(_fase * TAU * 2.0))
	# O peso passa para a perna de apoio, que no lado esquerdo é a primeira metade do passo.
	var gingado: float = -0.018 * ritmo * (1.0 - 0.6 * esforco)
	var quadril: int = _ossos.osso("quadril")
	_ossos.esqueleto.set_bone_pose_position(quadril, Vector3(gingado, altura, 0.05 * _agachamento))
	_ossos.girar("quadril", Basis.from_euler(Vector3(
		-0.05 * esforco - 0.3 * _agachamento, -0.10 * cos(_fase * TAU) * _intensidade, 0.035 * ritmo)))

	var curva: float = -0.03 - 0.2 * esforco - 0.62 * _agachamento - 0.06 * _guarda
	var contra: float = 0.12 * cos(_fase * TAU) * _intensidade
	var partes: Array[String] = ["coluna1", "coluna2", "peito"]
	for i: int in 3:
		var peso: float = (i + 1) / 3.0
		_ossos.girar(partes[i], Basis.from_euler(Vector3(
			curva * peso + respiracao * 0.006 * i, contra * peso, 0.035 * ritmo * (1.0 - peso))))

	var camera: CameraJogador = _jogador.camera
	var para_o_lado: float = angle_difference(rotation.y, camera.guinada)
	# Olha para onde a câmera aponta, até onde o pescoço alcança.
	_olhar = lerpf(_olhar, clampf(para_o_lado, -0.9, 0.9) if absf(para_o_lado) < 2.0 else 0.0, suave * 0.5)
	var inclinacao: float = clampf(camera.inclinacao, -0.7, 0.6) * 0.6
	_ossos.girar("pescoco", Basis.from_euler(Vector3(curva * 0.5 + inclinacao * 0.4, _olhar * 0.4, 0.0)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(inclinacao - 0.03, _olhar, 0.0)))


func _animar_pernas() -> void:
	var velocidade: float = _jogador.velocidade_no_chao()
	var direcao: Vector3 = (global_basis.inverse() * Vector3(
		_jogador.velocity.x, 0.0, _jogador.velocity.z)).normalized()
	var esforco: float = _esforco()
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var fase_pe: float = fmod(_fase + 0.5 * lado, 1.0)
		var avanco: float
		var elevacao: float = 0.0
		# Inclinação da sola: positiva levanta a ponta, negativa levanta o calcanhar.
		var sola: float
		if fase_pe < 0.5:
			var apoio: float = fase_pe * 2.0
			avanco = lerpf(0.5, -0.5, apoio)
			sola = 0.3 * (1.0 - smoothstep(0.0, 0.25, apoio)) - 0.6 * smoothstep(0.6, 1.0, apoio)
		else:
			var voo: float = (fase_pe - 0.5) * 2.0
			avanco = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, voo))
			elevacao = sin(voo * PI) * (0.05 + 0.05 * velocidade)
			sola = lerpf(-0.6 - 0.5 * esforco, 0.3, smoothstep(0.0, 0.8, voo))
		# Andando para trás, o pé pisa pela ponta.
		sola *= _intensidade * clampf(-direcao.z, -0.4, 1.0)
		var alvo: Vector3 = direcao * avanco * _passada() * 0.5 * _intensidade
		alvo.x += LARGURA_PASSO * x * (1.0 - 0.45 * _intensidade + 0.5 * _agachamento)
		# Com o calcanhar no ar o tornozelo sobe junto.
		alvo.y = _ossos.tornozelo + elevacao * _intensidade + maxf(-sin(sola), 0.0) * 0.13
		# Agachado, um pé fica à frente do outro.
		alvo.z += _agachamento * (0.2 if lado == 1 else -0.16) * (1.0 - _intensidade)
		if lado == 1:
			sola -= 0.75 * _agachamento * (1.0 - _intensidade)
			alvo.y += 0.08 * _agachamento * (1.0 - _intensidade)
		var pulo: Vector3 = Vector3(0.1 * x, 0.32 - 0.12 * lado, -0.18 + 0.36 * lado)
		_ossos.dobrar_perna(lado, alvo.lerp(pulo, _ar), lerpf(sola, -0.5, _ar), 0.12 * (1.0 + _agachamento))


func _animar_bracos() -> void:
	var esforco: float = _esforco()
	var peito: Basis = _ossos.giro_de("peito")
	for lado: int in 2:
		var l: String = EsqueletoHumano.LADOS[lado]
		var x: float = -1.0 if lado == 0 else 1.0
		# Cada braço acompanha a perna do lado oposto.
		var balanco: float = -cos((_fase + 0.5 * lado) * TAU) * _intensidade * lerpf(0.36, 0.8, esforco)
		var frente: float = lerpf(lerpf(0.04 + balanco - 0.1 * esforco, 0.75, _guarda), 0.5, _ar)
		var abre: float = lerpf(lerpf(0.17, 0.12, esforco), 0.3, maxf(_guarda, _ar))
		var cotovelo: float = lerpf(lerpf(0.28 + 0.25 * maxf(balanco, 0.0), 1.45, esforco), 1.75, _guarda)
		cotovelo += 0.35 * _agachamento * (1.0 - _guarda)
		frente += 0.35 * _agachamento * (1.0 - _guarda)
		var armada: bool = lado == 1 and _jogador.inventario.arma() != null
		if armada:
			# Carrega a arma com o antebraço erguido, sem arrastar no chão.
			cotovelo = maxf(cotovelo, 0.75)
		if _jogador.combate.batendo() and _jogador.combate.lado == lado:
			var alto: bool = _jogador.combate.arma.movimento == DadosArma.Movimento.PANCADA
			var antes: float = _jogador.combate.preparo()
			var depois: float = _jogador.combate.golpe()
			frente = lerpf(lerpf(frente, 2.5 if alto else 0.35, antes), 1.15 if alto else 1.5, depois)
			cotovelo = lerpf(lerpf(cotovelo, 1.6 if alto else 2.1, antes), 0.35 if alto else 0.1, depois)
		var giro: Basis = peito * Basis(Vector3.BACK, abre * x) * Basis(
			Vector3.UP, lerpf(0.12, 0.45, maxf(esforco, _guarda)) * x)
		var dobra: Vector3 = giro * Vector3.RIGHT
		var braco: Vector3 = (giro * Vector3.DOWN).rotated(dobra, frente)
		var antebraco: Vector3 = braco.rotated(dobra, cotovelo)
		var ombro: Vector3 = _ossos.repouso("braco_" + l)
		var dobra_repouso: Vector3 = (_ossos.repouso("antebraco_" + l) - ombro).cross(
			_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
		# O ombro desce um pouco: no modelo os braços estão abertos.
		_ossos.girar("ombro_" + l, peito * Basis(Vector3.BACK, (-0.10 + 0.12 * _guarda) * x))
		_ossos.apontar("braco_" + l, "antebraco_" + l, braco, dobra, dobra_repouso)
		_ossos.apontar("antebraco_" + l, "mao_" + l, antebraco, dobra, dobra_repouso)
		_ossos.girar("mao_" + l, _ossos.giro_de("antebraco_" + l))
		var punho: float = EsqueletoHumano.FECHO_CABO if armada else lerpf(
			0.22 + 0.4 * esforco, 0.95, maxf(_guarda, maxf(_jogador.combate.preparo(), _jogador.combate.golpe())))
		_ossos.fechar_mao(lado, punho)


## Acabou de atirar ou está recarregando: a arma fica erguida.
func _atirando() -> bool:
	return _tem_fogo and (_jogador.tiro.desde_o_tiro < 1.2 or _jogador.tiro.recarregando())


func _segurar_arma_de_fogo(suave: float) -> void:
	_ergue = lerpf(_ergue, 1.0 if _tem_fogo and (_jogador.mirando or _atirando()) else 0.0, suave)
	if not _tem_fogo:
		return
	_fogo.modelo.visible = _visivel
	_fogo.calcular(_jogador.tiro, _ergue)
	_fogo.modelo.molhar(_jogador.molhado)
	var esqueleto: Skeleton3D = _ossos.esqueleto
	var peito: Transform3D = esqueleto.get_bone_global_pose(_ossos.osso("peito"))
	var olhos: Vector3 = esqueleto.get_bone_global_pose(_ossos.osso("cabeca")) * Vector3(0.0, 0.045, -0.10)
	var curta: bool = _fogo.pose.curta()
	var pose: PoseArmaFogo = _fogo.pose
	# Baixa: a comprida atravessa o peito, a curta aponta para o chão.
	var baixo: Transform3D = peito * Transform3D(
		Basis.from_euler(Vector3(-0.95, 0.35, 0.0) if curta else Vector3(-0.55, 0.75, 0.25)),
		Vector3(0.05, -0.18, -0.36) if curta else Vector3(0.06, -0.05, -0.27))
	if not curta:
		# Coronha comprida: a arma vai mais à frente, para ela não sobrar atrás do braço.
		baixo.origin -= baixo.basis.z * (-0.36 - _fogo.modelo.fundo)
	var mira: Vector3 = _fogo.modelo.linha_de_mira()
	var giro: Vector3 = Vector3(_jogador.camera.inclinacao, angle_difference(rotation.y, _jogador.camera.guinada), 0.0)
	var bate: float = _jogador.tiro.coice()
	giro.x += bate * _fogo.modelo.dados.coice * 1.5
	var frente: Basis = Basis.from_euler(giro)
	var alto: Transform3D = Transform3D(frente * Basis.from_euler(Vector3(pose.vira.x, pose.vira.y, -pose.vira.z)),
		olhos + frente * Vector3(0.035, -mira.y - 0.03 - 0.06 * absf(pose.vira.z), (mira.x - 0.52 if curta else _fogo.modelo.fundo + CORONHA_NO_OMBRO) + bate * 0.05))
	var onde: Transform3D = baixo.interpolate_with(alto, _ergue)
	if _jogador.combate.batendo():
		var bateu: float = _jogador.combate.golpe()
		onde.origin += frente * Vector3(-0.05, 0.05, -0.18) * bateu
		onde.basis = Basis(Vector3.UP, 1.0 * bateu) * onde.basis
	onde.basis = onde.basis * MaosNaArma.VIRADA
	# O braço esticado não alcança mais longe: a arma recua até caber na mão.
	var ombro_direito: Vector3 = esqueleto.get_bone_global_pose(_ossos.osso("braco_R")).origin
	var ate: Vector3 = _fogo.lugar_da_mao(1, onde).origin - ombro_direito
	onde.origin -= ate.normalized() * maxf(ate.length() - _fogo.alcance(), 0.0)
	_fogo.modelo.transform = onde
	for lado: int in 2:
		var ombro: Vector3 = esqueleto.get_bone_global_pose(_ossos.osso("braco_" + EsqueletoHumano.LADOS[lado])).origin
		_fogo.levar_braco(lado, ombro, _fogo.lugar_da_mao(lado, onde))
		_fogo.fechar_dedos(lado, 1.0)


func _piscar(delta: float) -> void:
	_piscada -= delta
	if _piscada < -0.16:
		_piscada = randf_range(1.8, 5.5)
	var fechado: float = sin(clampf(-_piscada / 0.16, 0.0, 1.0) * PI)
	for l: String in EsqueletoHumano.LADOS:
		_ossos.esqueleto.set_bone_pose_rotation(_ossos.osso("palpebra_" + l),
			Quaternion(Vector3.RIGHT, -0.02 - 0.45 * fechado))
