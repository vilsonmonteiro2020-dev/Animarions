class_name Cuidados
extends Node3D
## O que aparece nas mãos ao se tratar, comer e beber: o rolo de faixa que dá voltas no braço,
## os comprimidos que caem na palma, a garrafa que vai à boca.
##
## As poses saem daqui; quem dobra os braços é MaosPrimeiraPessoa.

const FORMA_FAIXA: Shader = preload("res://camera/faixa.gdshader")
const MANCHAS: Texture2D = preload("res://mundo/materiais/manchas_clima.png")
const VOLTAS: float = 5.0
## Trecho do antebraço coberto: do lado do relógio até perto do cotovelo.
const DO_PULSO: float = 0.74
const AO_COTOVELO: float = 0.24
## Onde fica o corte: x dá a volta no braço, y vai do pulso ao cotovelo.
const CORTE: Vector2 = Vector2(0.92, 0.45)
## Altura em que começa a tampa da garrafa: sem ela para beber.
const TAMPA: float = 0.875
const LARGURA: float = 0.046
const ANEIS: int = 14
const GOMOS: int = 24
## Parte do gesto em que a faixa gira.
const COMECA: float = 0.16
const TERMINA: float = 0.82

## O braço já está enfaixado.
var enfaixado: bool = false
## 0 limpa, 1 ensopada.
var sangue_na_faixa: float = 0.0

var _ossos: EsqueletoHumano
var _raios: Array[PackedFloat32Array] = []
var _eixo_x: Vector3
var _eixo_y: Vector3
var _pulso: Vector3
var _cotovelo: Vector3
var _manga: MeshInstance3D
var _tira: MeshInstance3D
var _rolo: MeshInstance3D
var _pilulas: Array[MeshInstance3D] = []
var _objeto: MeshInstance3D
var _item: DadosItem
var _pegadas: Array[Pegada] = [null, null]
## Do modelo do item para o espaço da pegada.
var _no_objeto: Transform3D
var _mao: int = 0
var _engoliu: bool = false
var _tinta: ShaderMaterial
var _tinta_solta: ShaderMaterial


func iniciar(ossos: EsqueletoHumano, bracos: MeshInstance3D) -> void:
	_ossos = ossos
	_cotovelo = ossos.repouso("antebraco_L")
	_pulso = ossos.repouso("mao_L")
	var eixo: Vector3 = (_pulso - _cotovelo).normalized()
	_eixo_x = eixo.cross(Vector3.UP if absf(eixo.y) < 0.8 else Vector3.BACK).normalized()
	_eixo_y = eixo.cross(_eixo_x)
	_medir_braco(bracos)
	_tinta = _criar_tinta(0.0)
	_tinta_solta = _criar_tinta(-1.0)
	var preso: BoneAttachment3D = BoneAttachment3D.new()
	ossos.esqueleto.add_child(preso)
	preso.bone_name = "antebraco_L"
	_manga = _criar_peca(_malha_da_manga(), _tinta)
	preso.add_child(_manga)
	_manga.transform = ossos.esqueleto.get_bone_global_rest(ossos.osso("antebraco_L")).affine_inverse()
	var folha: QuadMesh = QuadMesh.new()
	_tira = _criar_peca(folha, _tinta_solta)
	add_child(_tira)
	var cilindro: CylinderMesh = CylinderMesh.new()
	cilindro.height = LARGURA
	cilindro.top_radius = 1.0
	cilindro.bottom_radius = 1.0
	cilindro.radial_segments = 20
	cilindro.rings = 1
	_rolo = _criar_peca(cilindro, _tinta_solta)
	add_child(_rolo)
	var comprimido: CapsuleMesh = CapsuleMesh.new()
	comprimido.radius = 0.0042
	comprimido.height = 0.015
	comprimido.radial_segments = 10
	comprimido.rings = 3
	var branco: StandardMaterial3D = StandardMaterial3D.new()
	branco.albedo_color = Color(0.93, 0.91, 0.86)
	branco.roughness = 0.28
	branco.metallic_specular = 0.6
	for i: int in 2:
		var pilula: MeshInstance3D = _criar_peca(comprimido, MaosPrimeiraPessoa.de_perto(branco))
		_pilulas.append(pilula)
		add_child(pilula)
	esconder()


func comecar(gesto: MaosPrimeiraPessoa.Gesto, item: DadosItem, mao: int) -> void:
	esconder()
	_item = item
	_engoliu = false
	_mao = 0 if gesto != MaosPrimeiraPessoa.Gesto.BOCA else mao
	if gesto == MaosPrimeiraPessoa.Gesto.ENFAIXAR:
		enfaixado = false
		sangue_na_faixa = 0.0
		_pegadas = [null, Pegada.new(_ossos, 1, Pegada.Forma.CILINDRO, Vector3(LARGURA * 0.5, 0.024, 0.024), -0.012)]
		return
	if item == null or not VisualItem.tem(item):
		return
	_objeto = VisualItem.criar(item)
	var tinta: ShaderMaterial = VisualItem.MATERIAL.duplicate() as ShaderMaterial
	tinta.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE)
	_objeto.set_surface_override_material(0, tinta)
	if _objeto.mesh.get_surface_count() > 1:
		_objeto.set_surface_override_material(1, MaosPrimeiraPessoa.de_perto(VisualItem.VIDRO))
	_preparar(_objeto)
	add_child(_objeto)
	_escolher_pegada(gesto)
	if item.categoria == DadosItem.Categoria.BEBIDA:
		tinta.set_shader_parameter(&"corta", item.tamanho.y * TAMPA)


func terminar(gesto: MaosPrimeiraPessoa.Gesto) -> void:
	if gesto == MaosPrimeiraPessoa.Gesto.ENFAIXAR:
		enfaixado = true
	esconder()


func esconder() -> void:
	_pegadas = [null, null]
	_tira.hide()
	_rolo.hide()
	for pilula: MeshInstance3D in _pilulas:
		pilula.hide()
	if _objeto != null:
		# Solta os materiais antes da malha: os dois são destruídos juntos e o desenho reclamaria.
		for face: int in _objeto.get_surface_override_material_count():
			_objeto.set_surface_override_material(face, null)
		_objeto.queue_free()
		_objeto = null


## Quanto as mãos já estão na posição do gesto comprido (0 a 1).
static func peso(parte: float) -> float:
	return smoothstep(0.0, 0.11, parte) * (1.0 - smoothstep(0.89, 1.0, parte))


# --- Poses -----------------------------------------------------------------

func pose(gesto: MaosPrimeiraPessoa.Gesto, lado: int, parte: float) -> MaosPrimeiraPessoa.Pose:
	match gesto:
		MaosPrimeiraPessoa.Gesto.ENFAIXAR:
			return _enfaixar(lado, parte)
		MaosPrimeiraPessoa.Gesto.TALA:
			return _por_tala(lado, parte)
	return _tomar(lado, parte)


func _nova(punho: Vector3, rumo: Vector2, rolar: float, pulso: Vector2, dedos: float, polegar: float) -> MaosPrimeiraPessoa.Pose:
	return MaosPrimeiraPessoa.Pose.new(punho, rumo, rolar, pulso, dedos, polegar)


func _enfaixar(lado: int, parte: float) -> MaosPrimeiraPessoa.Pose:
	var volta: float = _voltas_dadas(parte)
	if lado == 0:
		# O braço ferido atravessa a visão, gira um pouco para ajudar e fecha a mão no aperto final.
		var ajuda: float = sin(volta * TAU)
		var aperta: float = smoothstep(0.82, 0.86, parte) * (1.0 - smoothstep(0.88, 0.94, parte))
		return _nova(Vector3(-0.045, -0.105 + 0.006 * ajuda, -0.44), Vector2(0.20, -0.95), 0.55 + 0.16 * ajuda,
			Vector2(-0.05, 0.0), 0.18 + 0.6 * aperta, 0.1 + 0.6 * aperta)
	# A outra mão leva o rolo em volta do braço.
	var ponto: Vector3 = _centro_do_rolo(parte)
	var rumo: Vector2 = Vector2(0.42, -0.62)
	var frente: Vector3 = Basis.from_euler(Vector3(rumo.x, -rumo.y, 0.0)) * Vector3.FORWARD
	return _nova(ponto - frente * 0.105 + Vector3(0.018, -0.012, 0.012), rumo, 1.15 + 0.25 * sin(volta * TAU),
		Vector2(-0.12 + 0.2 * cos(volta * TAU), 0.0), 0.50, 0.55)


func _por_tala(lado: int, parte: float) -> MaosPrimeiraPessoa.Pose:
	# Encosta a tala na perna e dá dois puxões para apertar as tiras.
	var desce: float = smoothstep(0.18, 0.36, parte)
	var puxa: float = maxf(sin(clampf((parte - 0.42) / 0.2, 0.0, 1.0) * PI), sin(clampf((parte - 0.66) / 0.2, 0.0, 1.0) * PI))
	if lado == 0:
		return _nova(Vector3(0.135, lerpf(-0.15, -0.20, desce) - 0.012 * puxa, -0.43), Vector2(0.10, -0.25), 1.15,
			Vector2(-0.15, 0.0), 0.72, 0.9)
	# A direita segura a outra ponta e puxa a tira de pano.
	_segurar(parte)
	var ponta: Vector3 = _objeto.transform * Vector3(_item.tamanho.x * 0.30, _item.tamanho.y * 0.5, 0.0)
	var rumo: Vector2 = Vector2(0.30 + 0.25 * puxa, -0.70)
	var frente: Vector3 = Basis.from_euler(Vector3(rumo.x, -rumo.y, 0.0)) * Vector3.FORWARD
	return _nova(ponta - frente * 0.095 + Vector3(0.012, 0.012, 0.012) + Vector3(0.035, 0.050, 0.030) * puxa,
		rumo, 0.85, Vector2(-0.20, 0.0), 0.62, 0.8)


func _tomar(lado: int, parte: float) -> MaosPrimeiraPessoa.Pose:
	var vira: float = _virada(parte)
	if lado == 0:
		var sacode: float = sin(parte * 95.0) * 0.007 * vira
		var some: float = smoothstep(0.50, 0.62, parte)
		return _nova(Vector3(0.115 - 0.035 * vira + 0.05 * some, -0.135 + 0.050 * vira + sacode - 0.06 * some, -0.42),
			Vector2(0.45, -0.55), 1.25 - 0.55 * vira, Vector2(-0.10 - 0.30 * vira, 0.0), 0.52, 0.62)
	var boca: float = smoothstep(0.48, 0.60, parte) * (1.0 - smoothstep(0.70, 0.82, parte))
	var palma: MaosPrimeiraPessoa.Pose = _nova(Vector3(0.095, -0.215, -0.36), Vector2(0.10, -0.50), 2.80, Vector2(-0.12, 0.0),
		0.24 + 0.2 * smoothstep(0.44, 0.50, parte), 0.15)
	return palma.rumo_a(_nova(Vector3(0.055, -0.115, -0.23), Vector2(1.0, -0.70), 2.1, Vector2(0.55, -0.2), 0.50, 0.4), boca)


## Quanto a caixa está virada sobre a palma.
func _virada(parte: float) -> float:
	return smoothstep(0.17, 0.25, parte) * (1.0 - smoothstep(0.42, 0.50, parte))


# --- Objetos ---------------------------------------------------------------

## Chamado depois de os braços estarem no lugar.
func arrumar(gesto: MaosPrimeiraPessoa.Gesto, parte: float) -> void:
	var enrolando: bool = gesto == MaosPrimeiraPessoa.Gesto.ENFAIXAR
	_manga.visible = enfaixado or enrolando
	_tinta.set_shader_parameter(&"enrolado", _voltas_dadas(parte) if enrolando else VOLTAS + 1.0)
	_tinta.set_shader_parameter(&"sangue", sangue_na_faixa)
	if enrolando:
		_por_rolo(parte)
	elif _objeto != null:
		_segurar(parte)
	if gesto == MaosPrimeiraPessoa.Gesto.COMPRIMIDO:
		_soltar_pilulas(parte)
		if parte > 0.62 and not _engoliu:
			_engoliu = true
			Sons.tocar(&"engolir")


func ensopar(quanto: float) -> void:
	sangue_na_faixa = clampf(sangue_na_faixa + quanto, 0.0, 1.0)


func molhar(quanto: float) -> void:
	_tinta.set_shader_parameter(&"molhado", quanto)


func _voltas_dadas(parte: float) -> float:
	return clampf(inverse_lerp(COMECA, TERMINA, parte), 0.0, 1.0) * VOLTAS


## Ponto do pano, com o braço em repouso: v vai do pulso ao cotovelo, u dá a volta.
func _no_braco(u: float, v: float, folga: float) -> Vector3:
	var anel: float = clampf(v, 0.0, 1.0) * (ANEIS - 1)
	var gomo: int = roundi(fposmod(u, 1.0) * GOMOS) % GOMOS
	var raio: float = lerpf(_raios[floori(anel)][gomo], _raios[ceili(anel)][gomo], fmod(anel, 1.0))
	var angulo: float = u * TAU
	return _cotovelo.lerp(_pulso, lerpf(DO_PULSO, AO_COTOVELO, v)) + (
		_eixo_x * cos(angulo) + _eixo_y * sin(angulo)) * (raio + folga)


## Corte do jogador: no alto do antebraço, no meio do trecho que a faixa cobre.
func lugar_do_corte() -> Vector3:
	return _no_braco(CORTE.x, CORTE.y, 0.0)


func _agora(repouso: Vector3) -> Vector3:
	var osso: int = _ossos.osso("antebraco_L")
	return _ossos.esqueleto.get_bone_global_pose(osso) * (
		_ossos.esqueleto.get_bone_global_rest(osso).affine_inverse() * repouso)


func _centro_do_rolo(parte: float) -> Vector3:
	var volta: float = _voltas_dadas(parte)
	# O rolo vai um quarto de volta à frente da ponta, com a tira esticada.
	return _agora(_no_braco(volta + 0.11, volta / VOLTAS, 0.052))


func _por_rolo(parte: float) -> void:
	var volta: float = _voltas_dadas(parte)
	var ponta: Vector3 = _agora(_no_braco(volta, volta / VOLTAS, 0.0035))
	# O rolo fica dentro da mão, e a tira vai dele até o braço.
	var centro: Vector3 = _pegadas[1].agora().origin
	var eixo: Vector3 = (_agora(_cotovelo) - _agora(_pulso)).normalized()
	var visivel: bool = parte > 0.05 and parte < 0.90
	var raio: float = lerpf(0.030, 0.014, volta / VOLTAS)
	_rolo.visible = visivel
	var x: Vector3 = (Vector3.UP - eixo * eixo.y).normalized()
	var giro: Basis = Basis(eixo, volta * TAU * 1.6)
	_rolo.transform = Transform3D(giro * Basis(x * raio, eixo, x.cross(eixo) * raio), centro)
	var ate: Vector3 = centro - ponta
	var fora: Vector3 = ate.cross(eixo).normalized()
	# A tira sai da beirada do rolo, não do centro.
	ate += fora * raio * 0.9
	_tira.visible = visivel and parte > COMECA and parte < TERMINA + 0.04
	_tira.transform = Transform3D(Basis(eixo * LARGURA, ate, eixo.cross(ate).normalized()), ponta + ate * 0.5)


## O tamanho e o jeito de segurar saem do próprio modelo.
func _escolher_pegada(gesto: MaosPrimeiraPessoa.Gesto) -> void:
	var caixa: AABB = _objeto.mesh.get_aabb()
	var meio: Vector3 = caixa.size * 0.5
	var forma: Pegada.Forma = Pegada.Forma.CAIXA
	var giro: Basis = Basis.IDENTITY
	var recuo: float = 0.0
	var onde: Vector3 = caixa.get_center()
	if caixa.size.y > maxf(caixa.size.x, caixa.size.z) * 0.95 or _item.id == &"maca":
		# Garrafas, latas e frascos: em pé, com a mão fechada em volta, abaixo do gargalo.
		forma = Pegada.Forma.CILINDRO
		meio = Vector3(caixa.size.y, caixa.size.x, caixa.size.z) * 0.5
		giro = Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)
		onde.y = caixa.size.y * (0.38 if caixa.size.y > caixa.size.x * 1.5 else 0.46)
		recuo = 0.006
	elif gesto == MaosPrimeiraPessoa.Gesto.TALA:
		recuo = -0.004
	_pegadas[_mao] = Pegada.new(_ossos, _mao, forma, meio, recuo)
	_no_objeto = Transform3D(giro.inverse(), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -onde)


func fechar_mao(gesto: MaosPrimeiraPessoa.Gesto, lado: int, parte: float) -> void:
	if _pegadas[lado] == null or gesto == MaosPrimeiraPessoa.Gesto.NENHUM:
		return
	_pegadas[lado].aplicar(smoothstep(0.0, 0.10, parte) * (1.0 - smoothstep(0.90, 1.0, parte)))


func _segurar(parte: float) -> void:
	_objeto.visible = parte > 0.04 and parte < 0.96
	_objeto.transform = _pegadas[_mao].agora() * _no_objeto


func _soltar_pilulas(parte: float) -> void:
	var osso: int = _ossos.osso("mao_R")
	var mao: Transform3D = (_ossos.esqueleto.get_bone_global_pose(osso)
		* _ossos.esqueleto.get_bone_global_rest(osso).affine_inverse())
	var cabo: Transform3D = _ossos.lugar_do_cabo(1)
	var meio: Vector3 = _ossos.repouso("mao_R").lerp(_ossos.repouso("dedo31_R"), 0.72)
	var palma_fora: Vector3 = (_ossos.repouso("dedo31_R") - _ossos.repouso("mao_R")).cross(cabo.basis.x).normalized()
	if palma_fora.dot(cabo.basis.y) > 0.0:
		palma_fora = -palma_fora
	for i: int in 2:
		var pilula: MeshInstance3D = _pilulas[i]
		var cai: float = clampf((parte - 0.27 - 0.06 * i) / 0.055, 0.0, 1.0)
		pilula.visible = cai > 0.0 and parte < 0.64 and _objeto != null
		if not pilula.visible:
			continue
		var palma: Transform3D = mao * Transform3D(Basis(cabo.basis.x, 0.6 + 1.3 * i),
			meio + palma_fora * 0.021 + cabo.basis.x * (0.010 * (i * 2 - 1)))
		var caixa: Vector3 = _objeto.transform * Vector3(-0.045, _item.tamanho.y * 0.5, 0.0)
		var lugar: Transform3D = palma
		lugar.origin = caixa.lerp(palma.origin, cai) + Vector3.UP * 0.012 * sin(cai * PI)
		lugar.basis = Basis(Vector3.RIGHT, (1.0 - cai) * 5.0) * palma.basis
		pilula.transform = lugar


# --- Montagem --------------------------------------------------------------

## Mede a grossura do antebraço em fatias, para o pano assentar na pele.
func _medir_braco(bracos: MeshInstance3D) -> void:
	var pontos: PackedVector3Array = bracos.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var eixo: Vector3 = _pulso - _cotovelo
	for anel: int in ANEIS:
		var altura: float = lerpf(DO_PULSO, AO_COTOVELO, float(anel) / (ANEIS - 1))
		var maior: PackedFloat32Array = []
		maior.resize(GOMOS)
		for ponto: Vector3 in pontos:
			var parte: float = (ponto - _cotovelo).dot(eixo) / eixo.length_squared()
			if absf(parte - altura) > 0.09:
				continue
			var fora: Vector3 = ponto - _cotovelo - eixo * parte
			if fora.length() > 0.09:
				continue
			var gomo: int = roundi(fposmod(atan2(fora.dot(_eixo_y), fora.dot(_eixo_x)), TAU) / TAU * GOMOS) % GOMOS
			maior[gomo] = maxf(maior[gomo], fora.length())
		var soma: float = 0.0
		var cheios: int = 0
		for raio: float in maior:
			soma += raio
			cheios += 1 if raio > 0.0 else 0
		var media: float = soma / maxi(cheios, 1) if cheios > 0 else 0.042
		var liso: PackedFloat32Array = []
		for gomo: int in GOMOS:
			var junto: float = 0.0
			for vizinho: int in range(-2, 3):
				var raio: float = maior[posmod(gomo + vizinho, GOMOS)]
				junto += raio if raio > 0.0 else media
			liso.append(maxf(junto / 5.0, maior[gomo] - 0.001))
		_raios.append(liso)


func _malha_da_manga() -> ArrayMesh:
	var forma: SurfaceTool = SurfaceTool.new()
	forma.begin(Mesh.PRIMITIVE_TRIANGLES)
	for anel: int in ANEIS:
		for gomo: int in GOMOS + 1:
			var u: float = float(gomo) / GOMOS
			var v: float = float(anel) / (ANEIS - 1)
			forma.set_uv(Vector2(u, v))
			# As pontas fecham na pele, sem parecer um cano solto.
			forma.add_vertex(_no_braco(u, v, 0.0012 if anel == 0 or anel == ANEIS - 1 else 0.0035))
	for anel: int in ANEIS - 1:
		for gomo: int in GOMOS:
			var a: int = anel * (GOMOS + 1) + gomo
			var b: int = a + GOMOS + 1
			for indice: int in [a, a + 1, b, a + 1, b + 1, b]:
				forma.add_index(indice)
	forma.generate_normals()
	forma.generate_tangents()
	return forma.commit()


func _criar_tinta(enrolado: float) -> ShaderMaterial:
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = FORMA_FAIXA
	tinta.set_shader_parameter(&"manchas", MANCHAS)
	tinta.set_shader_parameter(&"enrolado", enrolado)
	tinta.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE)
	tinta.set_shader_parameter(&"ferida", CORTE)
	if enrolado < 0.0:
		tinta.set_shader_parameter(&"fios", Vector2(36.0, 44.0))
	return tinta


func _criar_peca(malha: Mesh, tinta: Material) -> MeshInstance3D:
	var peca: MeshInstance3D = MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = tinta
	_preparar(peca)
	return peca


func _preparar(peca: MeshInstance3D) -> void:
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peca.extra_cull_margin = 4.0
	peca.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
