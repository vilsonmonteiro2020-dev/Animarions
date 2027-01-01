class_name CorpoHumano
extends CorpoArticulado
## Corpo de gente viva: anda, corre, agacha, segura a arma com as duas mãos, conversa, pede ajuda e se rende.
##
## Usa o mesmo esqueleto do protagonista. As malhas saem de ferramentas/gerar_zumbis.py.

const PASTA: String = "res://humanos/modelos/"
const VISTO_ATE: float = 95.0
const LARGURA_PASSO: float = 0.10

var _humano: Humano
var _fase: float = 0.0
var _anda: float = 0.0
var _agacha: float = 0.0
var _mira: float = 0.0
## Mãos para o alto, de joelhos e sentado no chão, de 0 a 1.
var _maos: float = 0.0
var _joelhos: float = 0.0
var _sentado: float = 0.0
var _conversa: float = 0.0
var _semente: float = 0.0
var _piscada: float = 2.0
var _olha: Vector2 = Vector2.ZERO
var _fogo: MaosNaArma
var _tem_fogo: bool = false
var _branca: ArmaNaMao = ArmaNaMao.new()


func iniciar(humano: Humano, aparencia: StringName) -> void:
	_humano = humano
	_semente = randf() * 100.0
	some = VISTO_ATE
	montar(humano, PASTA, aparencia, randf_range(0.98, 1.03))
	_branca.iniciar(_ossos)
	_fogo = MaosNaArma.new(_ossos, false)
	_animar(0.016)


## Volta à pose de quem está de pé, sem feridas.
func limpar() -> void:
	_recolher_solto()
	_feridas.limpar()
	_empocou = false
	_maos = 0.0
	_joelhos = 0.0
	_sentado = 0.0
	_animar(0.5)


func _animar(delta: float) -> void:
	var suave: float = 1.0 - exp(-8.0 * delta)
	var estado: Humano.Estado = _humano.estado
	var rapidez: float = Vector2(_humano.velocity.x, _humano.velocity.z).length()
	_anda = lerpf(_anda, minf(rapidez / 1.0, 1.0), suave)
	_fase = fmod(_fase + rapidez * delta / _passada(rapidez), 1.0)
	_agacha = lerpf(_agacha, 1.0 if _humano.agachado else 0.0, suave)
	_mira = lerpf(_mira, 1.0 if _humano.mirando else 0.0, suave)
	_maos = lerpf(_maos, 1.0 if estado in [Humano.Estado.MAOS_AO_ALTO, Humano.Estado.RENDIDO] else 0.0, suave)
	_joelhos = lerpf(_joelhos, 1.0 if estado == Humano.Estado.RENDIDO else 0.0, suave * 0.7)
	_sentado = lerpf(_sentado, 1.0 if estado == Humano.Estado.PEDINDO else 0.0, suave * 0.6)
	_conversa = lerpf(_conversa, 1.0 if _humano.falando() else 0.0, suave)
	var caido: float = _humano.quanto_caido()
	basis = Basis(Vector3.RIGHT, caido * PI * 0.5) * Basis(Vector3.UP, _humano.rolagem()) * Basis.from_scale(Vector3.ONE * _tamanho)
	position.y = caido * 0.14
	if _humano.sendo_jogado():
		position.y += 0.10 * absf(sin(_humano.rolagem()))
	var de_pe: float = 1.0 - caido
	_animar_tronco(de_pe, rapidez, suave)
	_animar_pernas(de_pe, rapidez)
	for lado: int in 2:
		_animar_braco(lado, de_pe, rapidez)
	_segurar()
	_piscar(delta)


func _passada(rapidez: float) -> float:
	return clampf(0.75 + rapidez * 0.28, 0.7, 2.0)


func _lento(ritmo: float, parte: float = 0.0) -> float:
	return sin(Time.get_ticks_msec() * 0.001 * ritmo + _semente + parte)


func _animar_tronco(de_pe: float, rapidez: float, suave: float) -> void:
	var esforco: float = clampf((rapidez - 1.4) / 2.8, 0.0, 1.0)
	var ritmo: float = sin(_fase * TAU) * _anda
	var altura: float = _ossos.quadril_solo - 0.02 - 0.05 * esforco - 0.022 * _anda * (1.0 + cos(_fase * TAU * 2.0))
	altura = lerpf(altura, 0.56, _agacha)
	altura = lerpf(altura, 0.47, _joelhos)
	altura = lerpf(altura, 0.13, _sentado)
	altura = lerpf(_ossos.quadril_solo, altura, de_pe)
	# Parado, o peso passa devagar de uma perna para a outra.
	var descanso: float = 0.022 * _lento(0.45) * (1.0 - _anda) * (1.0 - _agacha) * (1.0 - maxf(_sentado, _joelhos))
	_ossos.esqueleto.set_bone_pose_position(_ossos.osso("quadril"), Vector3(descanso - 0.018 * ritmo, altura, 0.05 * _agacha))
	var abalo: float = _humano.abalo()
	_ossos.girar("quadril", Basis.from_euler(Vector3((-0.05 * esforco - 0.3 * _agacha + 0.34 * _sentado) * de_pe,
		-0.10 * cos(_fase * TAU) * _anda, 0.035 * ritmo - descanso * 1.6)))
	var ferido: float = _humano.dor()
	var curva: float = (-0.02 - 0.2 * esforco - 0.55 * _agacha - 0.06 * _mira + 0.45 * abalo - 0.22 * ferido * (1.0 - _sentado)
		- 0.20 * _sentado + 0.008 * _lento(1.5)) * de_pe
	var torce: float = 0.12 * cos(_fase * TAU) * _anda + 0.05 * _lento(0.31, 2.0) * (1.0 - _mira)
	var partes: Array[String] = ["coluna1", "coluna2", "peito"]
	for i: int in 3:
		var peso: float = (i + 1) / 3.0
		_ossos.girar(partes[i], Basis.from_euler(Vector3(curva * peso + 0.006 * i * _lento(1.6), torce * peso, 0.035 * ritmo * (1.0 - peso) + 0.10 * _sentado * peso)))
	# Olha para quem interessa, até onde o pescoço alcança; senão passeia os olhos em volta.
	var alvo: Vector2 = Vector2(0.45 * _lento(0.23, 1.0), 0.05 * _lento(0.4))
	if _humano.olhar != Vector3.INF:
		var ate: Vector3 = _humano.global_basis.inverse() * (_humano.olhar - _humano.olhos())
		alvo = Vector2(clampf(atan2(-ate.x, -ate.z), -1.1, 1.1), clampf(atan2(ate.y, Vector2(ate.x, ate.z).length()), -0.6, 0.6))
	_olha = _olha.lerp(alvo * de_pe, suave * 0.6)
	var fala: float = 0.05 * _lento(3.1) * _conversa
	_ossos.girar("pescoco", Basis.from_euler(Vector3(curva * 0.5 + _olha.y * 0.4, _olha.x * 0.4, 0.0)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(_olha.y - 0.03 + fala + 0.35 * abalo, _olha.x, 0.03 * _lento(0.5, 4.0))))
	_ossos.girar("queixo", _ossos.giro_de("cabeca") * Basis(Vector3.RIGHT,
		-0.02 - 0.12 * _conversa * absf(_lento(9.0)) * (0.5 + 0.5 * _lento(2.3)) - 0.16 * maxf(ferido * _sentado * 0.4, abalo) - 0.12 * (1.0 - de_pe)))


func _animar_pernas(de_pe: float, rapidez: float) -> void:
	var direcao: Vector3 = (_humano.global_basis.inverse() * Vector3(_humano.velocity.x, 0.0, _humano.velocity.z)).normalized()
	var esforco: float = clampf((rapidez - 1.4) / 2.8, 0.0, 1.0)
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var fase_pe: float = fmod(_fase + 0.5 * lado, 1.0)
		var avanco: float
		var sobe: float = 0.0
		var sola: float
		if fase_pe < 0.5:
			var apoio: float = fase_pe * 2.0
			avanco = lerpf(0.5, -0.5, apoio)
			sola = 0.3 * (1.0 - smoothstep(0.0, 0.25, apoio)) - 0.6 * smoothstep(0.6, 1.0, apoio)
		else:
			var voo: float = (fase_pe - 0.5) * 2.0
			avanco = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, voo))
			sobe = sin(voo * PI) * (0.05 + 0.05 * rapidez)
			sola = lerpf(-0.6 - 0.5 * esforco, 0.3, smoothstep(0.0, 0.8, voo))
		sola *= _anda * clampf(-direcao.z, -0.4, 1.0)
		var alvo: Vector3 = direcao * avanco * _passada(rapidez) * 0.5 * _anda
		alvo.x += LARGURA_PASSO * x * (1.0 - 0.45 * _anda + 0.5 * _agacha)
		alvo.y = _ossos.tornozelo + sobe * _anda + maxf(-sin(sola), 0.0) * 0.13
		var firme: float = _agacha * (1.0 - _anda)
		# Agachado, um pé à frente do outro; mirando de pé, os pés se abrem.
		alvo.z += firme * (0.2 if lado == 1 else -0.16) + (1.0 - _agacha) * (1.0 - _anda) * _mira * 0.12 * x
		if lado == 1:
			sola -= 0.75 * firme
			alvo.y += 0.08 * firme
		var abre: float = 0.14 * (1.0 + _agacha)
		# De joelhos: a canela deitada para trás e a ponta do pé no chão.
		alvo = alvo.lerp(Vector3(0.11 * x, _ossos.tornozelo + 0.03, 0.38), _joelhos)
		sola = lerpf(sola, -1.25, _joelhos)
		# Sentado: uma perna esticada e a outra meio dobrada.
		alvo = alvo.lerp(Vector3(0.15 * x, _ossos.tornozelo * 0.9, -0.80 if lado == 1 else -0.56), _sentado)
		sola = lerpf(sola, 0.55 if lado == 1 else 0.1, _sentado)
		abre = lerpf(abre, 0.3, _sentado)
		alvo = Vector3(0.17 * x, _ossos.tornozelo + (0.10 if lado == 0 else 0.0), 0.0).lerp(alvo, de_pe)
		_ossos.dobrar_perna(lado, alvo, sola * de_pe, abre)


func _animar_braco(lado: int, de_pe: float, rapidez: float) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var x: float = -1.0 if lado == 0 else 1.0
	var esforco: float = clampf((rapidez - 1.4) / 2.8, 0.0, 1.0)
	var balanco: float = -cos((_fase + 0.5 * lado) * TAU) * _anda * lerpf(0.36, 0.8, esforco)
	var frente: float = 0.05 + balanco + 0.02 * _lento(0.8, lado)
	var abre: float = 0.15
	var cotovelo: float = lerpf(0.26 + 0.25 * maxf(balanco, 0.0), 1.45, esforco) + 0.35 * _agacha
	var torce: float = 0.15
	# Conversando, uma mão acompanha a fala.
	if lado == 1:
		frente += _conversa * (0.35 + 0.18 * _lento(2.7)) * (1.0 - _sentado)
		cotovelo += _conversa * (0.9 + 0.35 * _lento(3.7, 1.0)) * (1.0 - _sentado)
	var bate: Vector2 = _humano.murro()
	if lado == 1 and bate != Vector2.ZERO:
		frente = lerpf(lerpf(frente, 2.3, bate.x), 1.3, bate.y)
		cotovelo = lerpf(lerpf(cotovelo, 1.7, bate.x), 0.3, bate.y)
	# Sentado e ferido: a esquerda aperta a barriga, a direita se apoia ou chama.
	if lado == 0:
		frente = lerpf(frente, 0.42, _sentado)
		cotovelo = lerpf(cotovelo, 1.55, _sentado)
		torce = lerpf(torce, 1.05, _sentado)
	else:
		var chama: float = _sentado * _conversa
		frente = lerpf(lerpf(frente, -0.45, _sentado), 1.75 + 0.25 * _lento(4.0), chama)
		abre = lerpf(abre, 0.4, _sentado)
		cotovelo = lerpf(cotovelo, lerpf(0.12, 0.5, chama), _sentado)
	# Mãos ao alto, com os cotovelos dobrados e as palmas para a frente.
	frente = lerpf(frente, 2.05 + 0.03 * _lento(2.1, lado), _maos)
	abre = lerpf(abre, -0.42, _maos)
	cotovelo = lerpf(cotovelo, 0.95, _maos)
	torce = lerpf(torce, 0.1, _maos)
	frente = lerpf(-0.1, frente, de_pe)
	abre = lerpf(0.75, abre, de_pe)
	cotovelo = lerpf(0.25, cotovelo, de_pe)
	var peito: Basis = _ossos.giro_de("peito")
	var giro: Basis = peito * Basis(Vector3.BACK, abre * x) * Basis(Vector3.UP, torce * x)
	var dobra: Vector3 = giro * Vector3.RIGHT
	var braco: Vector3 = (giro * Vector3.DOWN).rotated(dobra, frente)
	var ombro: Vector3 = _ossos.repouso("braco_" + l)
	var dobra_repouso: Vector3 = (_ossos.repouso("antebraco_" + l) - ombro).cross(
		_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
	_ossos.girar("ombro_" + l, peito * Basis(Vector3.BACK, (-0.10 + 0.25 * _maos) * x))
	_ossos.apontar("braco_" + l, "antebraco_" + l, braco, dobra, dobra_repouso)
	_ossos.apontar("antebraco_" + l, "mao_" + l, braco.rotated(dobra, cotovelo), dobra, dobra_repouso)
	_ossos.girar("mao_" + l, _ossos.giro_de("antebraco_" + l))
	var fecha: float = lerpf(0.24 + 0.3 * esforco, 0.04, _maos)
	if lado == 1 and _humano.arma_branca() != null and _maos < 0.5:
		fecha = EsqueletoHumano.FECHO_CABO
	elif bate != Vector2.ZERO:
		fecha = 1.0
	_ossos.fechar_mao(lado, fecha)


## A arma que tem na mão. Rendido, caído ou pedindo ajuda, não segura nada.
func _segurar() -> void:
	var livre: bool = _humano.maos_ocupadas()
	_branca.mostrar(null if livre else _humano.arma_branca())
	_tem_fogo = _fogo.mostrar(null if livre else _humano.arma.arma())
	if not _tem_fogo:
		return
	var tiro: ArmaDeGente = _humano.arma
	var ergue: float = maxf(_mira, 0.75 if tiro.recarregando() else 0.0)
	_fogo.calcular(tiro, ergue)
	var esqueleto: Skeleton3D = _ossos.esqueleto
	var peito: Transform3D = esqueleto.get_bone_global_pose(_ossos.osso("peito"))
	var olhos: Vector3 = esqueleto.get_bone_global_pose(_ossos.osso("cabeca")) * Vector3(0.0, 0.045, -0.10)
	var pose: PoseArmaFogo = _fogo.pose
	var curta: bool = pose.curta()
	var baixo: Transform3D = peito * Transform3D(
		Basis.from_euler(Vector3(-0.95, 0.35, 0.0) if curta else Vector3(-0.55, 0.75, 0.25)),
		Vector3(0.05, -0.18, -0.36) if curta else Vector3(0.06, -0.05, -0.27))
	if not curta:
		baixo.origin -= baixo.basis.z * (-0.36 - _fogo.modelo.fundo)
	var mira: Vector3 = _fogo.modelo.linha_de_mira()
	var bate: float = tiro.coice()
	var frente: Basis = Basis.from_euler(Vector3(_humano.altura_da_mira() + bate * _fogo.modelo.dados.coice * 1.5, 0.0, 0.0))
	var alto: Transform3D = Transform3D(frente * Basis.from_euler(Vector3(pose.vira.x, pose.vira.y, -pose.vira.z)),
		olhos + frente * Vector3(0.035, -mira.y - 0.03 - 0.06 * absf(pose.vira.z),
			(mira.x - 0.52 if curta else _fogo.modelo.fundo + CorpoPersonagem.CORONHA_NO_OMBRO) + bate * 0.05))
	var onde: Transform3D = baixo.interpolate_with(alto, ergue)
	onde.basis = onde.basis * MaosNaArma.VIRADA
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
	var fechado: float = 1.0 if _humano.morto() else sin(clampf(-_piscada / 0.16, 0.0, 1.0) * PI)
	for l: String in EsqueletoHumano.LADOS:
		_ossos.esqueleto.set_bone_pose_rotation(_ossos.osso("palpebra_" + l), Quaternion(Vector3.RIGHT, -0.02 - 0.45 * fechado))
