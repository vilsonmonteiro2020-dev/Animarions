class_name CorpoZumbi
extends Node3D
## Corpo do zumbi: anda mancando, pende a cabeça, estica os braços e dá o bote.
##
## Usa o mesmo esqueleto do protagonista. Malhas saem de ferramentas/gerar_zumbis.py.

const PASTA: String = "res://zumbis/modelos/"
const PASSADA: float = 0.95
## Depois disso a neblina esconde tudo (m).
const SOME: float = 46.0
const PERTO: float = 14.0
## Da base do crânio ao meio do rosto.
const CENTRO_DA_CABECA: Vector3 = Vector3(0.0, 0.09, -0.03)

var _zumbi: Zumbi
var _ossos: EsqueletoHumano
var _fase: float = 0.0
var _andar: float = 0.0
var _passada: float = PASSADA
var _caca: float = 0.0
var _semente: float = 0.0
## Lado da perna que arrasta: 0 esquerda, 1 direita.
var _manco: int = 0
var _pendor: float = 0.0
var _pulos: int = 0
var _acumulado: float = 0.0
## Torção do tronco que sobra de uma pancada.
var _pancada: float = 0.0
## 0 a 1: quanto está comendo agachado e quanto está gritando.
var _come: float = 0.0
var _grita: float = 0.0
var _armadura: Armadura
var _feridas: Feridas
var _pinga: float = 0.0
var _empocou: bool = false
var _tamanho: float = 1.0


func iniciar(zumbi: Zumbi, aparencia: StringName) -> void:
	_zumbi = zumbi
	_semente = randf() * 100.0
	_fase = randf()
	_manco = randi() % 2
	_pendor = randf_range(0.16, 0.34) * (1.0 if randf() < 0.5 else -1.0)
	var modelo: Node = (load(PASTA + aparencia + ".glb") as PackedScene).instantiate()
	add_child(modelo)
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no as MeshInstance3D
		var cabelo: bool = malha.name == &"malha_cabelo"
		malha.material_override = load(PASTA + aparencia + ("_cabelo.tres" if cabelo else ".tres")) as Material
		malha.visibility_range_end = SOME * (0.5 if cabelo else 1.0)
		# Celular: troca cedo pelas versões com menos triângulos.
		malha.lod_bias = 0.45
		if cabelo:
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# O corpo se estica para fora da caixa medida em repouso.
		malha.extra_cull_margin = 0.8
	var pele: Array[MeshInstance3D] = []
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		if no.name != &"malha_cabelo":
			pele.append(no as MeshInstance3D)
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_feridas = Feridas.new(_ossos.esqueleto, pele)
	_tamanho = randf_range(0.96, 1.05)
	scale = Vector3.ONE * _tamanho
	_animar(0.016)


## Troca o que muda de um tipo para outro no mesmo corpo.
func vestir(dados: DadosZumbi) -> void:
	if dados.veste_armadura and _armadura == null:
		_armadura = Armadura.new(_ossos)
	if _armadura != null:
		_armadura.mostrar(dados.veste_armadura)
	_feridas.limpar()
	_empocou = false
	_come = 0.0
	_animar(0.5)


## Marca a pele no osso mais perto do golpe. ponto está no mundo.
func abrir_ferida(ponto: Vector3, parte: Zumbi.Parte, forca: float) -> void:
	var nome: String = "cabeca"
	if parte != Zumbi.Parte.CABECA:
		var nomes: Array[String] = ["coluna2", "peito"]
		if parte == Zumbi.Parte.PERNAS:
			nomes = ["coxa_L", "coxa_R"]
		var esqueleto: Skeleton3D = _ossos.esqueleto
		var menor: float = INF
		for candidato: String in nomes:
			var longe: float = (esqueleto.global_transform * esqueleto.get_bone_global_pose(_ossos.osso(candidato))).origin.distance_to(ponto)
			if longe < menor:
				menor = longe
				nome = candidato
	var osso: int = _ossos.osso(nome)
	var volta: Transform3D = (_ossos.esqueleto.get_bone_global_rest(osso)
		* (_ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(osso)).affine_inverse())
	var lugar: Vector3 = volta * ponto + Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.05), 0.0)
	_feridas.abrir(osso, lugar, lerpf(0.04, 0.085, clampf(forca, 0.0, 1.0)) * (0.62 if nome == "cabeca" else 1.0))
	_pinga = 0.12


## A ferida nova espirra em pulsos; depois só pinga. Morto, o sangue empoça embaixo dele.
func _sangrar(delta: float) -> void:
	if _feridas.lista.is_empty():
		return
	_feridas.atualizar(delta)
	var ferida: Feridas.Ferida = _feridas.lista.back()
	if _zumbi.morto() and not _empocou and _zumbi.quanto_caido() >= 1.0:
		_empocou = true
		Sangue.de(self).empocar(_feridas.ponto(ferida), randf_range(1.15, 1.6), 16.0)
	_pinga -= delta
	if _pinga > 0.0 or ferida.idade > 25.0 or _zumbi.quanto_caido() > 0.5:
		return
	var fresca: bool = ferida.idade < 2.6
	_pinga = randf_range(0.28, 0.42) if fresca else randf_range(0.7, 1.6)
	var lugar: Vector3 = _feridas.ponto(ferida)
	var fora: Vector3 = (lugar - global_position) * Vector3(1.0, 0.0, 1.0)
	fora = fora.normalized() if fora.length() > 0.02 else -global_basis.z
	for i: int in (3 if fresca else 1):
		Sangue.de(self).pingar(lugar + fora * 0.03, randf_range(0.004, 0.008), fora * (randf_range(0.5, 1.3) if fresca else 0.1)
			+ Vector3.UP * (0.5 if fresca else 0.0))


func ponto_da_cabeca() -> Vector3:
	var osso: Transform3D = _ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(_ossos.osso("cabeca"))
	return osso * (_ossos.esqueleto.get_bone_global_rest(_ossos.osso("cabeca")).basis.inverse() * CENTRO_DA_CABECA)


func ponto_do_osso(nome: String) -> Vector3:
	return _ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(_ossos.osso(nome)).origin


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var longe: float = 0.0 if camera == null else camera.global_position.distance_to(global_position)
	_acumulado += delta
	_pulos += 1
	# De longe, metade dos quadros basta; atrás da neblina, nenhum.
	if longe > SOME or (longe > PERTO and _pulos % 2 == 0):
		return
	_animar(minf(_acumulado, 0.1))
	if longe < PERTO:
		_sangrar(_acumulado)
	_acumulado = 0.0


func _animar(delta: float) -> void:
	var rapidez: float = Vector2(_zumbi.velocity.x, _zumbi.velocity.z).length()
	var suave: float = 1.0 - exp(-4.0 * delta)
	_andar = lerpf(_andar, minf(rapidez / 0.4, 1.0), suave)
	_caca = lerpf(_caca, 1.0 if _zumbi.cacando() else 0.0, suave)
	_come = lerpf(_come, 1.0 if _zumbi.estado == Zumbi.Estado.COMENDO else 0.0, suave)
	_grita = lerpf(_grita, 1.0 if _zumbi.estado == Zumbi.Estado.GRITANDO else 0.0, 1.0 - exp(-9.0 * delta))
	# Quem corre dá passadas mais largas.
	_passada = lerpf(PASSADA, 2.3, clampf((rapidez - 1.3) / 2.5, 0.0, 1.0))
	_fase = fmod(_fase + rapidez * delta / _passada, 1.0)
	var caido: float = _zumbi.quanto_caido()
	if _zumbi.dados.rasteja:
		_rastejar(caido)
		return
	position.z = 0.0
	basis = Basis(Vector3.RIGHT, caido * PI * 0.5) * Basis(Vector3.UP, _zumbi.rolagem()) * Basis.from_scale(Vector3.ONE * _tamanho)
	position.y = caido * 0.14
	if _zumbi.sendo_jogado():
		# Deitado, o corpo fica todo para um lado da origem: puxa para o meio dele girar em volta de si.
		position.y += 0.10 * absf(sin(_zumbi.rolagem()))
	_animar_tronco(caido)
	_animar_pernas(caido)
	_animar_bracos(caido)


func _lento(ritmo: float, parte: float = 0.0) -> float:
	return sin(Time.get_ticks_msec() * 0.001 * ritmo + _semente + parte)


func _animar_tronco(caido: float) -> void:
	var bote: float = _zumbi.bote()
	var de_pe: float = 1.0 - caido
	var lado: float = -1.0 if _manco == 0 else 1.0
	# O tronco despenca para o lado da perna boa enquanto a outra arrasta.
	var arrasto: float = sin((_fase + 0.5 * _manco) * TAU) * _andar
	var altura: float = _ossos.quadril_solo - (0.055 + 0.025 * absf(arrasto) + 0.05 * bote + 0.42 * _come) * de_pe
	_ossos.esqueleto.set_bone_pose_position(_ossos.osso("quadril"),
		Vector3(0.035 * lado * arrasto + 0.012 * _lento(0.7), altura, -0.05 * bote))
	_ossos.girar("quadril", Basis.from_euler(Vector3(
		(-0.08 - 0.12 * bote) * de_pe, 0.16 * cos(_fase * TAU) * _andar, 0.07 * lado * arrasto)))
	var abalo: float = _zumbi.abalo()
	var curva: float = (-0.30 - 0.10 * _caca - 0.2 * bote + 0.55 * abalo + 0.35 * _grita - 0.75 * _come + 0.03 * _lento(0.9)) * de_pe
	var tomba: float = (0.10 * signf(_pendor) + 0.10 * lado * arrasto + 0.03 * _lento(0.6, 2.0)) * de_pe
	_pancada = lerpf(_pancada, 0.0, 0.1) if abalo <= 0.0 else abalo * 0.5 * signf(_pendor)
	var torce: float = _pancada + 0.14 * _lento(0.45, 1.0) * (1.0 - _caca) - 0.12 * cos(_fase * TAU) * _andar
	var partes: Array[String] = ["coluna1", "coluna2", "peito"]
	for i: int in 3:
		var peso: float = (i + 1) / 3.0
		_ossos.girar(partes[i], Basis.from_euler(Vector3(curva * peso, torce * peso, tomba * peso)))
	# Vagando, a cabeça pende para a frente; caçando, ergue e encara, ainda torta.
	var ergue: float = 0.5 * abalo + 0.55 * _grita - 0.35 * _come + 0.12 * _come * _lento(6.0) + lerpf(-0.42, 0.1, maxf(_caca, bote)) + 0.05 * _lento(1.1, 4.0)
	var pende: float = _pendor * lerpf(1.2, 0.75, _caca) + 0.07 * _lento(0.8, 5.0)
	var vira: float = 0.35 * _lento(0.37, 3.0) * (1.0 - _caca)
	_ossos.girar("pescoco", Basis.from_euler(Vector3(lerpf(curva * 0.8, ergue, 0.45), vira * 0.4, pende * 0.4)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(ergue, vira, pende)))
	var mastiga: float = 0.05 * _lento(5.0) * _caca
	_ossos.girar("queixo", _ossos.giro_de("cabeca") * Basis(
		Vector3.RIGHT, -0.13 - 0.10 * _caca - 0.24 * bote - 0.42 * _grita - mastiga - 0.12 * _come * absf(_lento(7.0))))


func _animar_pernas(caido: float) -> void:
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var manca: bool = lado == _manco
		var fase_pe: float = fmod(_fase + 0.5 * lado, 1.0)
		var alcance: float = 0.30 if manca else 0.5
		var avanco: float
		var sobe: float = 0.0
		var sola: float = 0.0
		if fase_pe < 0.5:
			avanco = lerpf(alcance, -alcance, fase_pe * 2.0)
			sola = -0.35 * smoothstep(0.6, 1.0, fase_pe * 2.0)
		else:
			var voo: float = (fase_pe - 0.5) * 2.0
			avanco = lerpf(-alcance, alcance, smoothstep(0.0, 1.0, voo))
			# A perna ruim quase não sai do chão: arrasta a ponta do pé.
			sobe = sin(voo * PI) * (0.012 if manca else 0.07)
			sola = lerpf(-0.55 if manca else -0.35, 0.0 if manca else 0.15, voo)
		sola *= _andar
		var alvo: Vector3 = Vector3(
			0.115 * x, _ossos.tornozelo + sobe * _andar + maxf(-sin(sola), 0.0) * 0.12,
			-avanco * _passada * 0.5 * _andar - (0.09 * x * (1.0 - _andar)))
		var deitado: Vector3 = Vector3(0.2 * x, _ossos.tornozelo + (0.12 if manca else 0.02), 0.02)
		_ossos.dobrar_perna(lado, alvo.lerp(deitado, caido), sola, 0.5 if manca else 0.16)


func _animar_bracos(caido: float) -> void:
	var bote: float = _zumbi.bote()
	var peito: Basis = _ossos.giro_de("peito")
	for lado: int in 2:
		var l: String = EsqueletoHumano.LADOS[lado]
		var x: float = -1.0 if lado == 0 else 1.0
		var ruim: bool = lado != _manco
		var solto: float = 0.22 + 0.10 * _lento(0.9, lado * 2.0) + 0.12 * cos((_fase + 0.5 * lado) * TAU) * _andar
		# Um braço sobe mais que o outro; no bote, os dois agarram.
		var esticado: float = (1.12 if ruim else 1.62) + 0.10 * _lento(1.7, lado * 3.0)
		var frente: float = lerpf(lerpf(solto, esticado, _caca), 1.85, bote)
		frente = lerpf(frente, 1.25 + 0.25 * _lento(3.0, lado * 2.5), _come)
		frente = lerpf(frente, -0.55, _grita)
		frente = lerpf(frente, -0.1, caido)
		var abre: float = lerpf(lerpf(0.13, 0.05, _caca) + 0.35 * _grita, 1.05, caido)
		var cotovelo: float = lerpf(lerpf(0.30, 0.55 if ruim else 0.18, _caca), 0.75, bote) + 1.1 * _come + 0.3 * _grita
		var giro: Basis = peito * Basis(Vector3.BACK, abre * x) * Basis(Vector3.UP, 0.2 * x)
		var dobra: Vector3 = giro * Vector3.RIGHT
		var braco: Vector3 = (giro * Vector3.DOWN).rotated(dobra, frente)
		var ombro: Vector3 = _ossos.repouso("braco_" + l)
		var dobra_repouso: Vector3 = (_ossos.repouso("antebraco_" + l) - ombro).cross(
			_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
		_ossos.girar("ombro_" + l, peito * Basis(Vector3.BACK, -0.12 * x) * Basis(Vector3.UP, 0.18 * x))
		_ossos.apontar("braco_" + l, "antebraco_" + l, braco, dobra, dobra_repouso)
		_ossos.apontar("antebraco_" + l, "mao_" + l, braco.rotated(dobra, cotovelo), dobra, dobra_repouso)
		# Pulso mole quando vaga, garra quando caça.
		_ossos.girar("mao_" + l, _ossos.giro_de("antebraco_" + l) * Basis(
			Vector3.RIGHT, lerpf(-0.35, 0.25, _caca)))
		_ossos.fechar_mao(lado, lerpf(0.30, 0.42 + 0.1 * _lento(2.3, lado), _caca))


## De bruços, puxando o corpo com um braço de cada vez. As pernas só arrastam.
func _rastejar(morto: float) -> void:
	var vivo: float = 1.0 - morto
	var bote: float = _zumbi.bote()
	rotation.x = -PI * 0.5
	position = Vector3(0.0, 0.13, 0.95 - 0.25 * bote)
	var puxa: float = sin(_fase * TAU * 1.6)
	_ossos.esqueleto.set_bone_pose_position(_ossos.osso("quadril"), Vector3(0.03 * puxa * _andar, _ossos.quadril_solo, 0.0))
	_ossos.girar("quadril", Basis.from_euler(Vector3(0.0, 0.10 * puxa * _andar, 0.08 * puxa * _andar)))
	# O peito se ergue do chão e a cabeça encara.
	var arco: float = (0.42 + 0.12 * _caca + 0.2 * bote + 0.02 * _lento(0.9)) * vivo
	var partes: Array[String] = ["coluna1", "coluna2", "peito"]
	for i: int in 3:
		var peso: float = (i + 1) / 3.0
		_ossos.girar(partes[i], Basis.from_euler(Vector3(arco * peso, 0.14 * puxa * _andar * peso, 0.12 * puxa * _andar * peso)))
	var ergue: float = lerpf(0.25, 1.15 + 0.1 * _caca + 0.04 * _lento(1.1), vivo)
	_ossos.girar("pescoco", Basis.from_euler(Vector3(ergue * 0.75, 0.0, _pendor * 0.4)))
	_ossos.girar("cabeca", Basis.from_euler(Vector3(ergue, 0.2 * _lento(0.5, 3.0) * (1.0 - _caca), _pendor)))
	_ossos.girar("queixo", _ossos.giro_de("cabeca") * Basis(Vector3.RIGHT, -0.16 - 0.24 * bote - 0.05 * _lento(5.0)))
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		_ossos.dobrar_perna(lado, Vector3(0.13 * x + 0.05 * puxa * _andar, _ossos.tornozelo + 0.03 * (1.0 + x * puxa) * _andar, 0.03), -0.9, 0.35 * x)
		var l: String = EsqueletoHumano.LADOS[lado]
		var peito: Basis = _ossos.giro_de("peito")
		# Fase de cada braço: estica à frente, crava e puxa até o ombro.
		var alcance: float = 0.5 + 0.5 * puxa * x * _andar
		var frente: float = lerpf(lerpf(1.9, 2.75, alcance), 2.7, bote)
		frente = lerpf(2.3, frente, vivo)
		var giro: Basis = Basis(Vector3.BACK, 0.35 * x) * Basis(Vector3.UP, 0.25 * x)
		var dobra: Vector3 = giro * Vector3.RIGHT
		var braco: Vector3 = (giro * Vector3.DOWN).rotated(dobra, frente)
		var ombro: Vector3 = _ossos.repouso("braco_" + l)
		var dobra_repouso: Vector3 = (_ossos.repouso("antebraco_" + l) - ombro).cross(
			_ossos.repouso("mao_" + l) - _ossos.repouso("antebraco_" + l)).normalized()
		_ossos.girar("ombro_" + l, peito)
		_ossos.apontar("braco_" + l, "antebraco_" + l, braco, dobra, dobra_repouso)
		_ossos.apontar("antebraco_" + l, "mao_" + l, braco.rotated(dobra, lerpf(0.9, 0.15, alcance)), dobra, dobra_repouso)
		_ossos.girar("mao_" + l, _ossos.giro_de("antebraco_" + l) * Basis(Vector3.RIGHT, 0.3))
		_ossos.fechar_mao(lado, lerpf(0.55, 0.2, alcance))
