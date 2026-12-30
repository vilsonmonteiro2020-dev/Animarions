class_name MaosPrimeiraPessoa
extends Node3D
## Antebraços e mãos vistos em primeira pessoa: os mesmos do corpo do protagonista.
##
## A pose nasce em camadas: descanso, guarda, corrida, arma, golpe e gestos. Por cima vêm o peso
## (as mãos atrasam quando a cabeça vira), a respiração, o frio e o susto.

enum Gesto {NENHUM, ALCANCAR, BOCA, ENFAIXAR, COMPRIMIDO, TALA}

const DURACAO_GESTO: Array[float] = [0.0, 0.6, 2.0, 4.8, 3.8, 3.6]
## Ocupam as duas mãos: a arma é guardada enquanto isso.
const DUAS_MAOS: Array[Gesto] = [Gesto.ENFAIXAR, Gesto.COMPRIMIDO, Gesto.TALA]
const SUJA_POR_GOLPE: Array[float] = [0.16, 0.10, 0.14]
## Onde ficam os ombros, vistos dos olhos.
const OMBRO: Vector3 = Vector3(0.21, -0.34, 0.08)
## Abertura da lente que desenha as mãos, em graus.
const LENTE: float = 55.0
const LIMITE_ATRASO: float = 0.16
const PAREDE_LONGE: float = 0.85


## Pose de uma mão. Valores para a direita; a esquerda usa o espelho.
class Pose:
	var punho: Vector3
	## Para onde o antebraço aponta: x para cima, y para fora.
	var rumo: Vector2
	## 0 = palma para baixo, PI/2 = polegar para cima.
	var rolar: float
	## Dobra do pulso: x para cima, y para fora.
	var pulso: Vector2
	var dedos: float
	var polegar: float

	func _init(p: Vector3, r: Vector2, ro: float, pu: Vector2, d: float, po: float) -> void:
		punho = p
		rumo = r
		rolar = ro
		pulso = pu
		dedos = d
		polegar = po

	func rumo_a(outra: Pose, peso: float) -> Pose:
		return Pose.new(punho.lerp(outra.punho, peso), rumo.lerp(outra.rumo, peso),
			lerpf(rolar, outra.rolar, peso), pulso.lerp(outra.pulso, peso),
			lerpf(dedos, outra.dedos, peso), lerpf(polegar, outra.polegar, peso))


var _jogador: Jogador
var _lente: Camera3D
var _ossos: EsqueletoHumano
var _arma: ArmaNaMao = ArmaNaMao.new()
var _fogo: MaosNaArma
var _traje: Traje
var _mangas: Array[BoneAttachment3D] = []
var _tem_fogo: bool = false
## Mirando pela arma, de 0 a 1.
var _na_mira: float = 0.0
## Subindo com a arma recém-tirada, de 0 a 1.
var _saca: float = 0.0
## Camada só do que está nas mãos: a luz de contorno não alcança o cenário.
const CAMADA: int = 1 << 18

var _na_mao: PilhaItem
var _agua: Molhavel = Molhavel.new()
var _cuidados: Cuidados = Cuidados.new()
var _pele: Feridas
var _corte: Feridas.Ferida
## Sangue dos zumbis nas mãos e na arma, de 0 a 1.
var _sujeira: float = 0.0
var _sujeira_seca: float = 0.0

var _descanso: Pose = Pose.new(Vector3(0.215, -0.215, -0.42), Vector2(0.16, -0.20), 0.62, Vector2(-0.16, 0.04), 0.02, 0.0)
var _em_guarda: Pose = Pose.new(Vector3(0.125, -0.150, -0.37), Vector2(0.62, -0.24), 1.05, Vector2(0.0, 0.0), 1.0, 1.0)
var _correndo: Pose = Pose.new(Vector3(0.200, -0.205, -0.37), Vector2(0.52, -0.38), 1.25, Vector2(-0.08, 0.0), 0.62, 0.55)
var _agachado: Pose = Pose.new(Vector3(0.180, -0.205, -0.42), Vector2(0.22, -0.26), 0.45, Vector2(0.10, 0.05), 0.12, 0.05)
var _com_arma: Pose = Pose.new(Vector3(0.215, -0.205, -0.40), Vector2(0.30, -0.14), 1.25, Vector2(-0.18, 0.0), 0.80, 1.0)
var _na_parede: Pose = Pose.new(Vector3(0.200, -0.230, -0.24), Vector2(0.75, -0.30), 0.35, Vector2(0.55, 0.0), 0.10, 0.05)
var _susto: Pose = Pose.new(Vector3(0.120, -0.075, -0.30), Vector2(0.85, -0.45), 0.35, Vector2(0.45, 0.0), 0.18, 0.05)

## Braços esticados segurando quem agarrou.
var _empurrando: Pose = Pose.new(Vector3(0.150, -0.140, -0.50), Vector2(0.35, -0.12), 0.25, Vector2(0.75, 0.0), 0.30, 0.10)
var _empurra: float = 0.0
var _guarda: float = 0.0
var _corrida: float = 0.0
var _baixo: float = 0.0
var _armado: float = 0.0
var _parede: float = 0.0
var _dor: float = 0.0
## Negativo até a primeira leitura: chegar ferido a um lugar novo não é levar um golpe.
var _vida: float = -1.0
var _respiro: float = 0.0
var _parado: float = 0.0
## Molas: x e y são o atraso do olhar, z é o peso da subida e da queda.
var _atraso: Vector3 = Vector3.ZERO
var _rapidez_atraso: Vector3 = Vector3.ZERO
var _olhando: Vector2 = Vector2.ZERO
var _gesto: Gesto = Gesto.NENHUM
var _tempo_gesto: float = 0.0
var _mao_gesto: int = 1
var _alvo: Vector3 = Vector3.ZERO


func _ready() -> void:
	var modelo: Node = (load(EsqueletoHumano.CENA) as PackedScene).instantiate()
	add_child(modelo)
	var malhas: Dictionary[String, MeshInstance3D] = EsqueletoHumano.vestir(modelo)
	var bracos: MeshInstance3D = malhas["bracos"]
	for nome: String in malhas:
		if nome != "bracos" and nome != "relogio":
			malhas[nome].queue_free()
			continue
		var malha: MeshInstance3D = malhas[nome]
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# As mãos saem do lugar que têm no corpo; sem esta margem a Godot acharia que saíram da tela.
		malha.extra_cull_margin = 4.0
		malha.material_override = _agua.juntar(de_perto(malha.material_override as StandardMaterial3D))
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_arma.iniciar(_ossos, true)
	_fogo = MaosNaArma.new(_ossos, true)
	_traje = Traje.new(_ossos, bracos, null, true)
	add_child(_cuidados)
	_cuidados.iniciar(_ossos, bracos)
	_pele = Feridas.new(_ossos.esqueleto, [bracos])
	_pele.material.set_shader_parameter(&"lente", LENTE)
	for lado: int in 2:
		_vestir_manga(lado)
	_criar_luz()


## Um pouco da claridade do lugar batendo de lado, para dar volume a dedos, couro e metal.
func _criar_luz() -> void:
	var luz: OmniLight3D = OmniLight3D.new()
	luz.light_color = Color(0.86, 0.93, 1.0)
	luz.light_energy = 0.42
	luz.light_specular = 1.6
	luz.omni_range = 1.6
	luz.light_cull_mask = CAMADA
	luz.position = Vector3(-0.42, 0.34, -0.10)
	add_child(luz)
	_iluminar()


func _iluminar() -> void:
	for no: Node in find_children("*", "GeometryInstance3D", true, false):
		(no as GeometryInstance3D).layers |= CAMADA


## Manga dobrada acima do cotovelo. O modelo do braço acaba ali, e um golpe comprido mostraria o corte.
func _vestir_manga(lado: int) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var ombro: Vector3 = _ossos.repouso("braco_" + l)
	var cotovelo: Vector3 = _ossos.repouso("antebraco_" + l)
	var mao: Vector3 = _ossos.repouso("mao_" + l)
	var pano: StandardMaterial3D = _agua.juntar(de_perto(load("res://camera/manga.tres") as StandardMaterial3D))
	_pano(lado, "braco_", ombro, cotovelo + (cotovelo - ombro).normalized() * 0.02, 0.066, 0.058, pano)
	var baixo: Vector3 = (mao - cotovelo).normalized()
	_pano(lado, "antebraco_", cotovelo - baixo * 0.05, cotovelo + baixo * 0.055, 0.058, 0.056, pano)
	_pano(lado, "antebraco_", cotovelo + baixo * 0.030, cotovelo + baixo * 0.075, 0.061, 0.060, pano)


func _pano(lado: int, nome: String, de: Vector3, ate: Vector3, raio_de: float, raio_ate: float,
		pano: StandardMaterial3D) -> void:
	var osso: String = nome + EsqueletoHumano.LADOS[lado]
	var preso: BoneAttachment3D = BoneAttachment3D.new()
	_ossos.esqueleto.add_child(preso)
	preso.bone_name = osso
	_mangas.append(preso)
	var tubo: CylinderMesh = CylinderMesh.new()
	tubo.top_radius = raio_ate
	tubo.bottom_radius = raio_de
	tubo.height = de.distance_to(ate)
	tubo.radial_segments = 16
	tubo.rings = 1
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = tubo
	malha.material_override = pano
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.extra_cull_margin = 4.0
	preso.add_child(malha)
	var giro: Basis = Basis(Quaternion(Vector3.UP, (ate - de).normalized()))
	malha.transform = (_ossos.esqueleto.get_bone_global_rest(_ossos.osso(osso)).affine_inverse()
		* Transform3D(giro, (de + ate) * 0.5))


func iniciar(jogador: Jogador, lente: Camera3D) -> void:
	_jogador = jogador
	_lente = lente
	_vida = -1.0
	jogador.pegou.connect(_ao_pegar)
	jogador.consumiu.connect(_ao_consumir)
	jogador.combate.comecou.connect(_parar_gesto)
	jogador.combate.acertou.connect(_ao_acertar)


## Quanto a cabeça virou neste quadro, em radianos.
func olhar(giro: Vector2, delta: float) -> void:
	_olhando = giro / maxf(delta, 0.001)


func fazer(gesto: Gesto, mao: int, alvo: Vector3 = Vector3.ZERO, item: DadosItem = null) -> void:
	if _gesto != Gesto.NENHUM:
		_cuidados.terminar(_gesto)
	if gesto >= Gesto.BOCA:
		_cuidados.comecar(gesto, item, mao)
		_iluminar.call_deferred()
	_gesto = gesto
	_tempo_gesto = 0.0
	_mao_gesto = mao
	_alvo = alvo


func gesto_atual() -> Gesto:
	return _gesto


func animar(fase: float, forca: float, delta: float) -> void:
	_atualizar_estado(delta)
	_atualizar_molas(delta)
	for lado: int in 2:
		_por_na_tela(lado, _pose(lado, fase, forca))
		if lado == 1 and not _tem_fogo:
			_arma.fechar_dedos(smoothstep(0.5, 1.0, _armado))
		_cuidados.fechar_mao(_gesto, lado, _parte_do_gesto())
	_cuidados.arrumar(_gesto, _parte_do_gesto())
	if _tem_fogo:
		_segurar_arma_de_fogo(fase, forca)
	_atualizar_sangue(delta)


func _atualizar_estado(delta: float) -> void:
	var pilha: PilhaItem = _jogador.inventario.na_mao()
	_arma.mostrar(pilha)
	_tem_fogo = _fogo.mostrar(pilha)
	if pilha != _na_mao:
		_na_mao = pilha
		_saca = 0.0
		_iluminar.call_deferred()
	_saca = move_toward(_saca, 1.0, delta / 0.45)
	if _tem_fogo:
		_fogo.modelo.molhar(_jogador.molhado)
	if _traje.atualizar(_jogador.inventario, _jogador.molhado, _sujeira if Sangue.ligado() else 0.0):
		for manga: BoneAttachment3D in _mangas:
			manga.visible = not _traje.cobre_cotovelo()
		_iluminar.call_deferred()
	_arma.molhar(_jogador.molhado)
	_agua.molhar(_jogador.molhado)
	_cuidados.molhar(_jogador.molhado)
	var duas_maos: bool = _gesto in DUAS_MAOS
	_arma.visible = not duas_maos or _parte_do_gesto() < 0.05 or _parte_do_gesto() > 0.95
	if duas_maos and _jogador.agarrao.ativo():
		_parar_gesto()
	var suave: float = 1.0 - exp(-9.0 * delta)
	_guarda = lerpf(_guarda, 1.0 if _jogador.mirando else 0.0, suave)
	var alinha: bool = _jogador.mirando and _tem_fogo and not _jogador.tiro.recarregando() and not _jogador.combate.batendo()
	_na_mira = lerpf(_na_mira, 1.0 if alinha else 0.0, 1.0 - exp(-13.0 * delta))
	_corrida = lerpf(_corrida, 1.0 if _jogador.correndo else 0.0, suave * 0.8)
	_empurra = lerpf(_empurra, 1.0 if _jogador.agarrao.ativo() else 0.0, suave)
	_baixo = lerpf(_baixo, 1.0 if _jogador.agachado else 0.0, suave * 0.7)
	_armado = lerpf(_armado, 1.0 if pilha != null and not _tem_fogo else 0.0, suave)
	_parede = lerpf(_parede, _perto_da_parede(), suave)
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	if corpo.vida < _vida - 3.0:
		_dor = 1.0
	_vida = corpo.vida
	_dor = move_toward(_dor, 0.0, delta * 1.6)
	# Cansado, respira depressa e fundo.
	var cansaco: float = 1.0 - corpo.stamina / 100.0
	_respiro = fmod(_respiro + delta * lerpf(1.6, 5.2, cansaco), TAU * 10.0)
	_parado = _parado + delta if _jogador.velocidade_no_chao() < 0.2 else 0.0
	if _gesto != Gesto.NENHUM:
		_tempo_gesto += delta
		if _tempo_gesto >= DURACAO_GESTO[_gesto]:
			_parar_gesto()


## As mãos têm peso: ficam para trás no giro, passam um pouco do ponto e voltam.
func _atualizar_molas(delta: float) -> void:
	var queda: float = 0.0 if _jogador.is_on_floor() else clampf(-_jogador.velocity.y * 0.02, -0.07, 0.10)
	var alvo: Vector3 = Vector3(
		clampf(_olhando.x * 0.045, -LIMITE_ATRASO, LIMITE_ATRASO),
		clampf(_olhando.y * 0.045, -LIMITE_ATRASO, LIMITE_ATRASO), queda)
	# Passos curtos: em celular lento a mola não pode explodir.
	var resta: float = minf(delta, 0.1)
	while resta > 0.0:
		var passo: float = minf(resta, 0.008)
		resta -= passo
		_rapidez_atraso += ((alvo - _atraso) * 130.0 - _rapidez_atraso * 14.0) * passo
		_atraso += _rapidez_atraso * passo
	_olhando = Vector2.ZERO


func _pose(lado: int, fase: float, forca: float) -> Pose:
	var x: float = -1.0 if lado == 0 else 1.0
	var pose: Pose = _descanso.rumo_a(_agachado, _baixo)
	# Os braços seguem os passos, um de cada vez.
	var passo: float = sin(fase * 0.5) * x * forca
	if lado == 1:
		pose = pose.rumo_a(_com_arma, _armado)
	pose = pose.rumo_a(_correndo, _corrida * (0.55 if lado == 1 and _armado > 0.5 else 1.0))
	var guarda: Pose = _em_guarda
	if lado == 1 and _armado > 0.5:
		guarda = _com_arma.rumo_a(_em_guarda, 0.55)
		guarda.dedos = EsqueletoHumano.FECHO_CABO
	pose = pose.rumo_a(guarda, _guarda)
	pose = pose.rumo_a(_na_parede, _parede * (1.0 - 0.6 * _guarda) * (0.5 if lado == 1 and _armado > 0.5 else 1.0))

	var solto: float = 1.0 - 0.75 * _guarda
	pose.punho += Vector3(
		cos(fase * 0.5) * 0.012 * forca * solto,
		-absf(cos(fase * 0.5)) * lerpf(0.012, 0.03, _corrida) * forca + passo * lerpf(0.010, 0.045, _corrida) * solto,
		-passo * lerpf(0.055, 0.12, _corrida) * solto)
	pose.rumo.x += passo * lerpf(0.10, 0.32, _corrida) * solto
	pose.pulso.x -= passo * 0.16 * solto

	if lado == 1 and _armado > 0.5:
		# Correndo ou com susto, a mão não larga o cabo.
		pose.dedos = EsqueletoHumano.FECHO_CABO
		pose.polegar = 1.0
	if _empurra > 0.01:
		var esforco: Pose = _empurrando.rumo_a(_empurrando, 0.0)
		# Vai e volta conforme a disputa, com os braços tremendo.
		esforco.punho.z += 0.13 * (0.6 - _jogador.agarrao.progresso) + 0.008 * sin(Time.get_ticks_msec() * 0.045 + lado * 1.3)
		if lado == 1 and _armado > 0.5:
			esforco.dedos = EsqueletoHumano.FECHO_CABO
			esforco.polegar = 1.0
		pose = pose.rumo_a(esforco, _empurra)
	pose = _aplicar_golpe(lado, pose)
	pose = _aplicar_gesto(lado, pose)
	pose = pose.rumo_a(_susto, smoothstep(0.0, 0.7, _dor) * (0.3 if lado == 1 and _armado > 0.5 else 0.8))
	_dar_vida(lado, x, pose)
	return pose


## Onde a arma está agora, vista do olho. As mãos vão atrás dela.
func _lugar_da_arma(fase: float, forca: float) -> Transform3D:
	var dados: DadosArmaFogo = _fogo.modelo.dados
	var pose: PoseArmaFogo = _fogo.pose
	var curta: bool = pose.curta()
	var mira: Vector3 = _fogo.modelo.linha_de_mira()
	# Descanso: à direita e abaixo, com o cano convergindo para o meio da tela.
	var lugar: Vector3 = Vector3(0.080, -0.150, -0.47) if curta else Vector3(0.105, -0.150, -0.37)
	var giro: Vector3 = Vector3(0.05, 0.09, -0.04) if curta else Vector3(0.03, 0.09, -0.06)
	var na_mira: Vector3 = Vector3(-mira.z, -mira.y, dados.mira.x - dados.olho)
	var alinhada: float = _na_mira * (1.0 - pose.baixa)
	lugar = lugar.lerp(na_mira, alinhada)
	giro *= 1.0 - alinhada
	# Correndo, a arma cruza na frente do peito; perto da parede, recolhe.
	var corre: float = _corrida * (1.0 - _na_mira)
	lugar += Vector3(-0.03, -0.045, 0.05) * corre
	giro += Vector3(-0.30 if curta else -0.22, 0.55, 0.20) * corre
	var recolhe: float = _parede * (0.35 if curta else 1.0)
	lugar += Vector3(0.0, -0.05, 0.10) * recolhe
	giro += Vector3(0.75, 0.0, 0.0) * recolhe
	var solto: float = lerpf(1.0, 0.10, _na_mira)
	lugar += Vector3(cos(fase * 0.5) * 0.010, -absf(cos(fase * 0.5)) * lerpf(0.008, 0.026, _corrida), 0.0) * forca * solto
	giro.z += sin(fase * 0.5) * 0.035 * forca * solto
	# Respiração e o atraso do giro da cabeça: é o peso da arma.
	var cansaco: float = 1.0 - _jogador.sobrevivencia.stamina / 100.0
	var ar: float = sin(_respiro)
	lugar.y += ar * lerpf(0.003, 0.010, cansaco) * solto
	giro.x += ar * lerpf(0.004, 0.018, cansaco) * solto
	lugar += Vector3(_atraso.x * 0.40, _atraso.y * 0.40 + _atraso.z, 0.0) * lerpf(1.0, 0.18, _na_mira)
	giro += Vector3(_atraso.y * 0.9 + _atraso.z, _atraso.x * 1.1, -_atraso.x * 0.8) * lerpf(1.0, 0.12, _na_mira)
	var frio: float = clampf((Sobrevivencia.FRIO - _jogador.sobrevivencia.temperatura) / 1.5, 0.0, 1.0) + _dor * 0.6
	var agora: float = Time.get_ticks_msec() * 0.001
	lugar += Vector3(sin(agora * 61.0), sin(agora * 73.0), 0.0) * 0.0018 * frio
	# Coice: volta na direção do ombro e o cano sobe.
	var bate: float = _jogador.tiro.coice() * _fogo.modelo.pilha.fator(&"coice")
	# Com o olho colado na arma comprida, ela quase não recua: sobe, senão entraria no rosto.
	var recua: float = bate * (0.02 + 0.30 * dados.coice) * (1.0 if curta else lerpf(1.0, 0.0, alinhada))
	lugar.z += recua
	giro.x += bate * dados.coice * (2.6 if curta else 1.0) * lerpf(1.0, 0.55, _na_mira)
	giro.z += bate * dados.coice * 0.5
	# Recarga: a arma vira para mostrar onde a mão trabalha.
	lugar += Vector3(pose.desloca.z, pose.desloca.y, -pose.desloca.x)
	giro += Vector3(pose.vira.x, pose.vira.y, -pose.vira.z)
	if _jogador.combate.batendo():
		# Coronhada: puxa para trás com a coronha à frente e empurra.
		var antes: float = _jogador.combate.preparo()
		var depois: float = _jogador.combate.golpe()
		lugar += Vector3(0.03, 0.04, 0.10) * antes + Vector3(-0.12, 0.10, -0.24) * depois
		giro += Vector3(0.35, 0.5, 0.3) * antes + Vector3(0.45, 1.15, 0.55) * depois
	if _empurra > 0.01:
		# Agarrado, a arma atravessada segura o zumbi longe.
		lugar = lugar.lerp(Vector3(0.10, -0.13, -0.44 + 0.10 * (0.6 - _jogador.agarrao.progresso)), _empurra)
		giro = giro.lerp(Vector3(0.10, 1.05, 0.15), _empurra)
	var baixa: float = 1.0 - smoothstep(0.0, 1.0, _saca)
	lugar += Vector3(0.03, -0.26, 0.06) * baixa
	giro.x -= 0.9 * baixa
	return Transform3D(Basis.from_euler(giro) * MaosNaArma.VIRADA, lugar)


func _segurar_arma_de_fogo(fase: float, forca: float) -> void:
	_fogo.calcular(_jogador.tiro, _na_mira)
	var parte: float = _parte_do_gesto()
	var guardada: float = Cuidados.peso(parte) if _gesto in DUAS_MAOS else 0.0
	_fogo.modelo.visible = guardada < 0.95
	var onde: Transform3D = _lugar_da_arma(fase, forca)
	onde.origin.y -= 0.35 * smoothstep(0.0, 1.0, guardada)
	_fogo.modelo.transform = onde
	_fogo.modelo.sujar(_sujeira if Sangue.ligado() else 0.0)
	var uma_mao: float = 0.0
	if _gesto in [Gesto.ALCANCAR, Gesto.BOCA]:
		uma_mao = smoothstep(0.0, 0.2, parte) * (1.0 - smoothstep(0.75, 1.0, parte))
	for lado: int in 2:
		var solta: float = maxf(guardada, uma_mao if lado == _mao_gesto else 0.0)
		if solta > 0.98:
			continue
		var osso: int = _ossos.osso("mao_" + EsqueletoHumano.LADOS[lado])
		var livre: Transform3D = _ossos.esqueleto.get_bone_global_pose(osso)
		var x: float = -1.0 if lado == 0 else 1.0
		var segura: Transform3D = _fogo.lugar_da_mao(lado, onde)
		if lado == 1 and not _fogo.pose.curta():
			# Com o olho colado na coronha, a mão do gatilho fica abaixo da vista.
			segura.origin += onde.basis * Vector3(-0.016, -0.010, 0.0) * _na_mira * (1.0 - _fogo.pose.baixa)
		_fogo.levar_braco(lado, Vector3(OMBRO.x * x, OMBRO.y, OMBRO.z), segura.interpolate_with(livre, solta))
		_fogo.fechar_dedos(lado, 1.0 - solta)


## Respiração, atraso, frio e pequenos movimentos de quem está vivo.
func _dar_vida(lado: int, x: float, pose: Pose) -> void:
	var cansaco: float = 1.0 - _jogador.sobrevivencia.stamina / 100.0
	var ar: float = sin(_respiro + lado * 0.35)
	pose.punho.y += ar * lerpf(0.004, 0.013, cansaco)
	pose.punho.z += cos(_respiro) * lerpf(0.002, 0.006, cansaco)
	pose.pulso.x += ar * lerpf(0.02, 0.07, cansaco)
	pose.punho += Vector3(_atraso.x * 0.55 * x, _atraso.y * 0.5 + _atraso.z, absf(_atraso.x) * 0.12)
	# O pulso atrasa mais que o braço: é o que dá sensação de peso.
	pose.rumo += Vector2(_atraso.y * 0.6 + _atraso.z * 1.5, _atraso.x * 0.7 * x)
	pose.pulso += Vector2(_atraso.y * 1.2 + _atraso.z * 2.0, _atraso.x * 1.5 * x)
	pose.rolar += _atraso.x * 1.1 * x
	var agora: float = Time.get_ticks_msec() * 0.001
	var frio: float = clampf((Sobrevivencia.FRIO - _jogador.sobrevivencia.temperatura) / 1.5, 0.0, 1.0)
	pose.punho += Vector3(sin(agora * 61.0 + lado), sin(agora * 73.0 + lado * 2.0), 0.0) * 0.0022 * frio
	# Parado há um tempo, mexe os dedos e ajeita os pulsos.
	var ocio: float = smoothstep(4.0, 7.0, _parado) * (1.0 - _guarda)
	pose.rolar += sin(agora * 0.55 + lado * 1.7) * 0.16 * ocio
	pose.pulso.x += sin(agora * 0.8 + lado * 2.4) * 0.10 * ocio


func _aplicar_golpe(lado: int, pose: Pose) -> Pose:
	var combate: Combate = _jogador.combate
	if not combate.batendo() or _tem_fogo:
		return pose
	var antes: float = combate.preparo()
	var depois: float = combate.golpe()
	if lado != combate.lado:
		# A outra mão protege o rosto.
		if _armado < 0.5:
			return pose.rumo_a(_em_guarda, maxf(antes, depois) * 0.8)
		# Com arma, sai da frente dela.
		pose.punho += Vector3(0.05, -0.07, 0.06) * maxf(antes, depois)
		return pose
	var recuo: Pose
	var bate: Pose
	match combate.arma.movimento:
		DadosArma.Movimento.PANCADA:
			recuo = Pose.new(Vector3(0.27, 0.02, -0.27), Vector2(1.15, 0.20), 1.45, Vector2(0.55, 0.0), 0.80, 1.0)
			bate = Pose.new(Vector3(-0.02, -0.20, -0.50), Vector2(0.12, -0.38), 1.15, Vector2(-0.75, 0.0), 0.80, 1.0)
		DadosArma.Movimento.CORTE:
			recuo = Pose.new(Vector3(0.31, -0.10, -0.31), Vector2(0.42, 0.45), 0.85, Vector2(-0.1, 0.45), 0.80, 1.0)
			bate = Pose.new(Vector3(-0.07, -0.15, -0.49), Vector2(0.24, -0.62), 0.55, Vector2(-0.35, -0.35), 0.80, 1.0)
		_:
			recuo = Pose.new(Vector3(0.20, -0.16, -0.25), Vector2(0.40, -0.18), 1.10, Vector2.ZERO, 1.0, 1.0)
			bate = Pose.new(Vector3(0.035, -0.120, -0.60), Vector2(0.34, -0.22), 0.10, Vector2.ZERO, 1.0, 1.0)
	return pose.rumo_a(recuo, antes).rumo_a(bate, depois)


func _aplicar_gesto(lado: int, pose: Pose) -> Pose:
	if _gesto == Gesto.NENHUM:
		return pose
	var parte: float = _parte_do_gesto()
	if _gesto in DUAS_MAOS:
		# Baixa as mãos, guarda a arma e volta com o curativo.
		var largo: float = Cuidados.peso(parte)
		var baixa: float = maxf(1.0 - absf(parte - 0.045) / 0.05, 0.0) + maxf(1.0 - absf(parte - 0.955) / 0.05, 0.0)
		var tratando: Pose = pose.rumo_a(_cuidados.pose(_gesto, lado, parte), largo)
		tratando.punho.y -= 0.16 * minf(baixa, 1.0) * _armado
		return tratando
	if lado != _mao_gesto:
		return pose
	var peso: float = smoothstep(0.0, 0.3, parte) * (1.0 - smoothstep(0.62, 1.0, parte))
	var x: float = -1.0 if lado == 0 else 1.0
	if _gesto == Gesto.ALCANCAR:
		var ate: Vector3 = _lente.global_transform.affine_inverse() * _alvo
		# Estica na direção do objeto, sem o braço crescer.
		var ponto: Vector3 = ate.normalized() * 0.58
		ponto.x = clampf(ponto.x * x, -0.05, 0.30)
		ponto.y = clampf(ponto.y, -0.26, 0.06)
		ponto.z = clampf(ponto.z, -0.58, -0.42)
		var pega: float = smoothstep(0.35, 0.6, parte)
		return pose.rumo_a(Pose.new(ponto, Vector2(0.15, -0.15), 0.75, Vector2(-0.1, 0.0),
			lerpf(0.05, 0.7, pega), lerpf(0.0, 0.6, pega)), peso)
	# Traz para a frente, leva à boca e inclina a cada gole ou mordida.
	var perto: float = smoothstep(0.24, 0.42, parte) * (1.0 - smoothstep(0.72, 0.84, parte))
	var gole: float = absf(sin(clampf((parte - 0.36) / 0.38, 0.0, 1.0) * PI * 2.0))
	var mostra: Pose = Pose.new(Vector3(0.10, -0.165, -0.38), Vector2(0.55, -0.45), 1.35, Vector2(0.0, 0.0), 0.50, 0.6)
	var bebe: Pose = Pose.new(Vector3(0.150, -0.110 + 0.020 * gole, -0.31), Vector2(0.38, -1.15),
		0.45 - 0.80 * gole, Vector2(0.05, 0.0), 0.50, 0.6)
	return pose.rumo_a(mostra.rumo_a(bebe, perto), smoothstep(0.0, 0.16, parte) * (1.0 - smoothstep(0.82, 1.0, parte)))


func _parte_do_gesto() -> float:
	return 0.0 if _gesto == Gesto.NENHUM else clampf(_tempo_gesto / DURACAO_GESTO[_gesto], 0.0, 1.0)


func _parar_gesto() -> void:
	if _gesto != Gesto.NENHUM:
		_cuidados.terminar(_gesto)
		_gesto = Gesto.NENHUM


## Corte aberto no braço, faixa que ensopa e sangue dos zumbis que a chuva lava.
func _atualizar_sangue(delta: float) -> void:
	var sangrando: bool = _jogador.sobrevivencia.sangrando
	if sangrando and _corte == null:
		_corte = _pele.abrir(_ossos.osso("antebraco_L"), _cuidados.lugar_do_corte(), 0.026)
		# Machucou de novo por baixo da faixa velha: ela não segura mais.
		_cuidados.sangue_na_faixa = maxf(_cuidados.sangue_na_faixa, 0.3)
	elif not sangrando and _corte != null and _gesto != Gesto.ENFAIXAR:
		_pele.limpar()
		_corte = null
	if _corte != null:
		_corte.idade = minf(_corte.idade, 11.0)
	if _gesto == Gesto.ENFAIXAR and _corte != null:
		# O pano puxa o sangue enquanto aperta.
		_cuidados.sangue_na_faixa = 0.34 * smoothstep(0.2, 0.9, _parte_do_gesto())
	elif sangrando:
		_cuidados.ensopar(delta * 0.02)
	_sujeira = maxf(_sujeira - delta * (0.03 * _jogador.molhado + 0.0006), 0.0)
	_sujeira_seca = minf(_sujeira_seca + delta / 60.0, 1.0)
	_pele.atualizar(delta)
	_pele.material.set_shader_parameter(&"sujeira", _sujeira)
	_pele.material.set_shader_parameter(&"sujeira_seca", _sujeira_seca)
	_pele.mostrar(_corte != null or _sujeira > 0.02)
	_arma.sujar(_sujeira if Sangue.ligado() else 0.0)


func _por_na_tela(lado: int, pose: Pose) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var x: float = -1.0 if lado == 0 else 1.0
	var punho: Vector3 = Vector3(pose.punho.x * x, pose.punho.y, pose.punho.z)
	var giro: Basis = Basis.from_euler(Vector3(pose.rumo.x, -pose.rumo.y * x, 0.0))
	var frente: Vector3 = giro * Vector3.FORWARD
	# Direção do indicador para o mínimo: é ela que diz como a mão está virada.
	var minimo: Vector3 = giro * Vector3(cos(pose.rolar) * x, -sin(pose.rolar), 0.0)

	var r_braco: Vector3 = _ossos.repouso("braco_" + l)
	var r_antebraco: Vector3 = _ossos.repouso("antebraco_" + l)
	var r_mao: Vector3 = _ossos.repouso("mao_" + l)
	var r_minimo: Vector3 = _ossos.repouso("dedo51_" + l) - _ossos.repouso("dedo21_" + l)
	var antebraco: Basis = (EsqueletoHumano.quadro(frente, minimo)
		* EsqueletoHumano.quadro(r_mao - r_antebraco, r_minimo).inverse())
	var cotovelo: Vector3 = punho - antebraco * (r_mao - r_antebraco)
	var ombro: Vector3 = Vector3(OMBRO.x * x, OMBRO.y, OMBRO.z)
	var braco: Basis = (EsqueletoHumano.quadro(cotovelo - ombro, minimo)
		* EsqueletoHumano.quadro(r_antebraco - r_braco, r_minimo).inverse())
	var pulso: Basis = (Basis(frente.cross(giro.y).normalized(), pose.pulso.x)
		* Basis(giro.y, -pose.pulso.y * x))
	var esqueleto: Skeleton3D = _ossos.esqueleto
	esqueleto.set_bone_global_pose(_ossos.osso("braco_" + l),
		Transform3D(braco, cotovelo - braco * (r_antebraco - r_braco)))
	esqueleto.set_bone_global_pose(_ossos.osso("antebraco_" + l), Transform3D(antebraco, cotovelo))
	esqueleto.set_bone_global_pose(_ossos.osso("mao_" + l), Transform3D(pulso * antebraco, punho))

	# Mão relaxada fecha mais do lado do mínimo, e nenhum dedo se mexe junto com o outro.
	var agora: float = Time.get_ticks_msec() * 0.001
	var frouxo: float = 1.0 - smoothstep(0.35, 0.8, pose.dedos)
	var dedos: Array[float] = []
	for dedo: int in 4:
		var onda: float = sin(agora * 0.9 - dedo * 0.55 + lado * 2.0) * lerpf(0.02, 0.06, smoothstep(4.0, 7.0, _parado))
		dedos.append(clampf(pose.dedos + (dedo * 0.055 + onda) * frouxo, -0.12, 1.0))
	_ossos.dobrar_dedos(lado, dedos, pose.polegar)


## 0 com espaço livre, 1 com a parede no nariz.
func _perto_da_parede() -> float:
	var origem: Vector3 = _lente.global_position
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origem, origem - _lente.global_basis.z * PAREDE_LONGE, 1, [_jogador.get_rid()])
	var batida: Dictionary = get_world_3d().direct_space_state.intersect_ray(raio)
	if batida.is_empty():
		return 0.0
	return 1.0 - smoothstep(0.35, PAREDE_LONGE, origem.distance_to(batida[&"position"] as Vector3))


## Com arma, é a esquerda que faz o resto.
func _mao_livre() -> int:
	return 0 if _jogador.inventario.arma() != null else 1


func _ao_pegar(ponto: Vector3) -> void:
	fazer(Gesto.ALCANCAR, _mao_livre(), ponto)


func _ao_acertar(_zumbi: Zumbi) -> void:
	_sujeira = minf(_sujeira + SUJA_POR_GOLPE[_jogador.combate.arma.movimento], 0.85)
	_sujeira_seca = 0.0


func _ao_consumir(item: DadosItem) -> void:
	var gesto: Gesto = Gesto.BOCA
	if item.estanca_sangramento:
		gesto = Gesto.ENFAIXAR
	elif item.imobiliza_fratura:
		gesto = Gesto.TALA
	elif item.horas_analgesico > 0.0 or item.horas_antibiotico > 0.0:
		gesto = Gesto.COMPRIMIDO
	fazer(gesto, _mao_livre(), Vector3.ZERO, item)


## Desenha "mais perto" do que está, para não entrar na parede, e com lente própria,
## para não esticar quando o zoom muda.
static func de_perto(material: StandardMaterial3D) -> StandardMaterial3D:
	var novo: StandardMaterial3D = material.duplicate() as StandardMaterial3D
	novo.use_z_clip_scale = true
	novo.z_clip_scale = 0.3
	novo.use_fov_override = true
	novo.fov_override = LENTE
	return novo
