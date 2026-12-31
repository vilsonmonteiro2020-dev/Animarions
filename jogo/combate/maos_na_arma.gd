class_name MaosNaArma
extends RefCounted
## Segura uma arma de fogo com as duas mãos: monta o modelo, calcula os dedos e leva cada braço até
## o lugar certo. Serve à primeira pessoa e ao corpo inteiro.
##
## O modelo da arma tem a ponta do cano em +X; o personagem olha para -Z.
const VIRADA: Basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
## Onde a ponta do indicador pousa, medido do gatilho: reto ao lado da arma, no gatilho e puxando.
const PONTA_DO_DEDO: Array[Vector3] = [Vector3(0.034, 0.024, 0.021), Vector3(0.006, 0.0, -0.002), Vector3(-0.004, -0.001, -0.003)]
## Que parte da torção da mão cada pedaço do braço acompanha. O resto fica no pulso.
const TORCE_BRACO: float = 0.30
const TORCE_ANTEBRACO: float = 0.80
## Quanto a madeira fica para dentro da mão, a partir da base dos dedos da mão de apoio.
const RECUO_DO_APOIO: float = 0.010
const QUINA: float = 0.012
## Força com que o cotovelo se desloca para o pulso ficar reto.
const PULSO_RETO: float = 1.0
## De corpo inteiro o ombro não sai do lugar: puxar mais que isto levantaria o cotovelo acima dele.
const PULSO_RETO_NO_CORPO: float = 0.15
const MEDIDA_BALA: Vector3 = Vector3(0.022, 0.0075, 0.0075)

var modelo: ModeloArma
var pose: PoseArmaFogo

var _ossos: EsqueletoHumano
var _perto: bool
var _pegadas: Array[Pegada] = []
var _bala: MeshInstance3D
var _bracos: Array[float] = []
## As três posições do indicador, junta por junta.
var _indicador: Array[Array] = []


func _init(ossos: EsqueletoHumano, perto: bool) -> void:
	_ossos = ossos
	_perto = perto
	_bracos = [ossos.repouso("braco_L").distance_to(ossos.repouso("antebraco_L")),
		ossos.repouso("antebraco_L").distance_to(ossos.repouso("mao_L"))]


## Mostra a arma da mão, ou nada se ela não for de fogo. Devolve se há arma de fogo.
func mostrar(pilha: PilhaItem) -> bool:
	var fogo: bool = pilha != null and pilha.item.arma is DadosArmaFogo
	if modelo != null and (not fogo or modelo.mudou(pilha)):
		modelo.queue_free()
		modelo = null
		_bala = null
	if not fogo:
		return false
	if modelo == null:
		modelo = ModeloArma.new(pilha, _perto)
		_ossos.esqueleto.add_child(modelo)
		pose = PoseArmaFogo.new(modelo.dados)
		if pose.curta():
			_pegadas = [Pegada.new(_ossos, 0, Pegada.Forma.CAIXA, modelo.dados.apoio_medidas, 0.014),
				Pegada.new(_ossos, 1, Pegada.Forma.CAIXA, _de_lado(modelo.dados.punho_medidas), modelo.dados.punho_recuo)]
		else:
			_pegadas = [Pegada.new(_ossos, 0, Pegada.Forma.CAIXA, modelo.dados.apoio_medidas, RECUO_DO_APOIO,
					pose.madeira_na_palma(0), QUINA, true),
				Pegada.new(_ossos, 1, Pegada.Forma.CAIXA, _de_lado(modelo.dados.punho_medidas), modelo.dados.punho_recuo,
					pose.madeira_na_palma(1), QUINA, true)]
		_indicador.clear()
		var arma_na_mao: Transform3D = _pegadas[1].lugar * pose.direita_parada().affine_inverse()
		for ponta: Vector3 in PONTA_DO_DEDO:
			_indicador.append(_ossos.levar_dedo(1, 2, arma_na_mao * (modelo.dados.gatilho + ponta)))
		_bala = VisualItem.criar_malha(
			&"parte_cartucho" if modelo.dados.familia == DadosArmaFogo.Familia.BOMBA else &"parte_bala")
		_bala.set_surface_override_material(0, modelo.material)
		_bala.extra_cull_margin = 4.0 if _perto else 0.0
		_bala.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		modelo.add_child(_bala)
	modelo.montar()
	return true


## Medidas do punho vistas pela palma que encosta no lado: altura, lado e frente.
static func _de_lado(medidas: Vector3) -> Vector3:
	return Vector3(medidas.x, medidas.z, medidas.y)


## Conta o tempo dos gestos. Chame antes de decidir onde a arma fica.
func calcular(tiro: GestoDeTiro, mirando: float) -> void:
	pose.mirando = mirando
	pose.calcular(tiro, modelo.pilha.peca(DadosPeca.Tipo.EMPUNHADURA) != null)
	modelo.animar(pose)
	modelo.iluminar(tiro.lanterna_acesa())
	modelo.disparar(tiro.desde_o_tiro)
	_bala.visible = pose.leva >= 0
	if _bala.visible:
		var mao: Transform3D = pose.esquerda if pose.leva == 0 else pose.direita
		# A munição fica na ponta dos dedos, com a ponta para a frente.
		_bala.transform = Transform3D(Basis.IDENTITY, mao.origin + mao.basis.y * 0.012 + Vector3(0.018, 0.006, 0.0))


## Onde fica o osso da mão, no espaço do esqueleto, com a arma em onde.
func lugar_da_mao(lado: int, onde: Transform3D) -> Transform3D:
	var pega: Transform3D = pose.esquerda if lado == 0 else pose.direita
	var osso: int = _ossos.osso("mao_" + EsqueletoHumano.LADOS[lado])
	return onde * pega * _pegadas[lado].lugar.affine_inverse() * _ossos.esqueleto.get_bone_global_rest(osso)


func fechar_dedos(lado: int, peso: float) -> void:
	_pegadas[lado].aplicar(peso * (pose.fecha_esquerda if lado == 0 else pose.fecha_direita))
	if lado == 0 or pose.fecha_direita < 0.99:
		return
	for junta: int in 3:
		var solto: Quaternion = _indicador[0][junta]
		var pousado: Quaternion = _indicador[1][junta]
		var puxa: Quaternion = _indicador[2][junta]
		var osso: int = _ossos.osso("dedo2%d_R" % (junta + 1))
		_ossos.esqueleto.set_bone_pose_rotation(osso, _ossos.esqueleto.get_bone_pose_rotation(osso).slerp(
			solto.slerp(pousado, maxf(pose.no_gatilho, pose.aperta)).slerp(puxa, pose.aperta), peso))


## Do ombro ao pulso com o braço quase esticado.
func alcance() -> float:
	return (_bracos[0] + _bracos[1]) * 0.985


## Leva a mão até um lugar, dobrando o cotovelo para baixo e para fora.
## Na primeira pessoa o ombro é livre; no corpo inteiro ele fica onde o tronco mandar.
func levar_braco(lado: int, ombro: Vector3, mao: Transform3D) -> void:
	var l: String = EsqueletoHumano.LADOS[lado]
	var x: float = -1.0 if lado == 0 else 1.0
	# Arma comprida: o cotovelo direito sobe para o lado, e o pulso fica reto atrás da mão.
	var abre: float = 0.55 if lado == 0 or pose == null or pose.curta() else lerpf(1.1, 1.8, pose.mirando) if _perto else lerpf(0.6, 1.0, pose.mirando)
	var ate: Vector3 = mao.origin - ombro
	var inteiro: float = alcance()
	if ate.length() > inteiro:
		if _perto:
			ombro = mao.origin - ate.normalized() * inteiro
		ate = ate.normalized() * inteiro
	var longe: float = ate.length()
	var rumo: Vector3 = ate / longe
	var fora: Vector3 = Vector3(abre * x, -1.0, 0.25)
	if pose != null and not pose.curta():
		# O cotovelo procura o lugar em que o pulso dobra menos.
		var osso_da_mao: int = _ossos.osso("mao_" + l)
		var virou: Basis = mao.basis * _ossos.esqueleto.get_bone_global_rest(osso_da_mao).basis.inverse()
		var reto: Vector3 = virou * (_ossos.repouso("antebraco_" + l) - _ossos.repouso("mao_" + l))
		var livre: Vector3 = ate + reto
		livre -= rumo * livre.dot(rumo)
		fora = fora.normalized() + livre.normalized() * (PULSO_RETO if _perto else PULSO_RETO_NO_CORPO)
	fora = (fora - rumo * fora.dot(rumo)).normalized()
	var cosseno: float = clampf((_bracos[0] * _bracos[0] + longe * longe - _bracos[1] * _bracos[1]) / (2.0 * _bracos[0] * longe), -1.0, 1.0)
	var cotovelo: Vector3 = ombro + rumo * _bracos[0] * cosseno + fora * _bracos[0] * sqrt(1.0 - cosseno * cosseno)
	var r_braco: Vector3 = _ossos.repouso("braco_" + l)
	var r_antebraco: Vector3 = _ossos.repouso("antebraco_" + l)
	var r_mao: Vector3 = _ossos.repouso("mao_" + l)
	var r_minimo: Vector3 = _ossos.repouso("dedo51_" + l) - _ossos.repouso("dedo21_" + l)
	var osso_mao: int = _ossos.osso("mao_" + l)
	var giro_mao: Basis = mao.basis * _ossos.esqueleto.get_bone_global_rest(osso_mao).basis.inverse()
	var minimo: Vector3 = giro_mao * r_minimo
	var rumo_baixo: Vector3 = (ombro + ate - cotovelo).normalized()
	var rumo_alto: Vector3 = (cotovelo - ombro).normalized()
	var com_a_mao: Basis = (EsqueletoHumano.quadro(rumo_baixo, minimo)
		* EsqueletoHumano.quadro(r_mao - r_antebraco, r_minimo).inverse())
	# Sem torcer nada, só apontando. O que falta de giro até a mão é repartido pelo braço inteiro:
	# em uma junta só, a manga fecharia como papel de bala.
	var braco: Basis = Basis(Quaternion((r_antebraco - r_braco).normalized(), rumo_alto))
	var antebraco: Basis = Basis(Quaternion((braco * (r_mao - r_antebraco)).normalized(), rumo_baixo)) * braco
	var lateral: Vector3 = rumo_baixo.cross(rumo_alto).normalized()
	var torce: float = lateral.signed_angle_to(com_a_mao * antebraco.inverse() * lateral, rumo_baixo)
	braco = Basis(rumo_alto, torce * TORCE_BRACO) * braco
	antebraco = Basis(rumo_baixo, torce * TORCE_ANTEBRACO) * antebraco
	if _perto:
		var esqueleto: Skeleton3D = _ossos.esqueleto
		esqueleto.set_bone_global_pose(_ossos.osso("braco_" + l), Transform3D(braco, ombro))
		esqueleto.set_bone_global_pose(_ossos.osso("antebraco_" + l), Transform3D(antebraco, cotovelo))
		esqueleto.set_bone_global_pose(osso_mao, mao)
	else:
		_ossos.girar("braco_" + l, braco)
		_ossos.girar("antebraco_" + l, antebraco)
		_ossos.girar("mao_" + l, giro_mao)
