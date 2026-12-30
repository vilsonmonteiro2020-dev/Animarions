class_name ClimaCidade
extends Clima
## Dia, noite e tempo que muda sozinho: limpo, nublado, neblina, chuva e tempestade.
##
## Um só DirectionalLight3D faz o papel do sol e, à noite, o da lua.

signal mudou(tempo: DadosTempo)

const NASCER: float = 6.0
const POR: float = 18.6
## Segundos que o tempo leva para virar.
const VIRADA: float = 45.0
const MAX_TETOS: int = 8
const INTERVALO: float = 0.5
## Cores do céu por hora: hora, alto, horizonte, luz do sol ou da lua, energia dela, ambiente, energia dele.
const HORAS: Array[Array] = [
	[0.0, Color(0.032, 0.05, 0.095), Color(0.1, 0.135, 0.19), Color(0.58, 0.7, 1.0), 0.55, Color(0.46, 0.57, 0.82), 0.85],
	[5.0, Color(0.037, 0.055, 0.105), Color(0.12, 0.145, 0.2), Color(0.58, 0.7, 1.0), 0.48, Color(0.46, 0.57, 0.82), 0.82],
	[5.9, Color(0.07, 0.1, 0.19), Color(0.36, 0.27, 0.25), Color(1.0, 0.72, 0.5), 0.0, Color(0.5, 0.54, 0.7), 0.55],
	[7.0, Color(0.16, 0.27, 0.44), Color(0.68, 0.57, 0.47), Color(1.0, 0.77, 0.53), 1.25, Color(0.56, 0.62, 0.76), 0.42],
	[10.0, Color(0.14, 0.29, 0.55), Color(0.6, 0.68, 0.73), Color(1.0, 0.91, 0.77), 1.5, Color(0.6, 0.7, 0.86), 0.43],
	[15.0, Color(0.15, 0.29, 0.53), Color(0.64, 0.68, 0.68), Color(1.0, 0.89, 0.73), 1.45, Color(0.6, 0.69, 0.84), 0.43],
	[17.3, Color(0.17, 0.22, 0.38), Color(0.78, 0.53, 0.34), Color(1.0, 0.66, 0.38), 1.3, Color(0.58, 0.57, 0.68), 0.42],
	[18.6, Color(0.06, 0.08, 0.17), Color(0.36, 0.22, 0.2), Color(1.0, 0.5, 0.3), 0.0, Color(0.48, 0.53, 0.72), 0.7],
	[19.6, Color(0.037, 0.055, 0.106), Color(0.12, 0.145, 0.2), Color(0.58, 0.7, 1.0), 0.48, Color(0.46, 0.57, 0.82), 0.82],
	[24.0, Color(0.032, 0.05, 0.095), Color(0.1, 0.135, 0.19), Color(0.58, 0.7, 1.0), 0.55, Color(0.46, 0.57, 0.82), 0.85],
]

@export var tempos: Array[DadosTempo] = []
## Quem sabe onde há telhado.
@export var carregador: Carregador
@export var corpo: Sobrevivencia
## Terra e mato, que também molham.
@export var terras: Array[ShaderMaterial] = []

var tempo: DadosTempo
## Horas de jogo até o próximo tempo.
var falta: float = 3.0
## Valores de agora, já no meio da virada.
var nuvens: float = 0.3
var chuva: float = 0.0
var neblina: float = 0.01
var visao: float = 1.0
var som: float = 1.0
var frio: float = 0.0
## Chão molhado: enche com a chuva e seca devagar.
var agua: float = 0.0
## Luz do dia, de 0 (noite) a 1.
var dia: float = 1.0
## Quanto a câmera está no fundo do hospital, longe da claridade do portão, de 0 a 1.
var no_fundo: float = 0.0
## A câmera vê a rua? De dentro do hospital, com portas fechadas, o sol nem é calculado.
var rua_a_vista: bool = true
## Está debaixo de um teto?
var abrigado: bool = false

var _ceu: ShaderMaterial
var _ate_ajustar: float = 0.0
var _ultima_hora: float = 0.0
var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
var _sem_chuva: bool = false


func _ready() -> void:
	super()
	_ceu = ambiente.environment.sky.sky_material
	for camada: MeshInstance3D in [_chuva, _respingos]:
		var tinta: ShaderMaterial = camada.material_override
		tinta.set_shader_parameter(&"no_vale", true)
		tinta.set_shader_parameter(&"relevo", preload("res://mundo/cidade/vale/alturas.res"))
		camada.custom_aabb = AABB(Vector3(-200.0, -20.0, -200.0), Vector3(400.0, 80.0, 400.0))
	(_respingos.material_override as ShaderMaterial).set_shader_parameter(&"altura", 0.03)
	_ultima_hora = TempoJogo.minutos / 60.0
	if tempo == null:
		tempo = tempos[0]
	definir(tempo, true)


func ajustar_ja() -> void:
	_ajustar_luz()


func retrato() -> Dictionary:
	return {"tempo": String(tempo.nome), "falta": falta, "agua": agua}


func restaurar(antes: Dictionary) -> void:
	_ultima_hora = TempoJogo.minutos / 60.0
	for opcao: DadosTempo in tempos:
		if String(opcao.nome) == antes["tempo"]:
			definir(opcao, true)
	falta = antes["falta"]
	agua = antes["agua"]


## Troca o tempo. agora = sem virada.
func definir(novo: DadosTempo, agora: bool = false) -> void:
	tempo = novo
	falta = _sorte.randf_range(novo.horas_minimas, novo.horas_maximas)
	if agora:
		_virar(1.0)
		agua = 1.0 if chuva > 0.1 else 0.0
		_ajustar_luz()
	mudou.emit(novo)


func hora() -> float:
	return fposmod(TempoJogo.minutos / 60.0, 24.0)


func chovendo() -> bool:
	return chuva > 0.08


func claridade() -> float:
	return lerpf(0.13, 0.75, dia) * lerpf(1.0, 0.75, nuvens)


func fator_visao() -> float:
	return lerpf(1.0, visao, fora)


func fator_som() -> float:
	return som


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var agora: float = TempoJogo.minutos / 60.0
	var passou: float = maxf(agora - _ultima_hora, 0.0)
	_ultima_hora = agora
	falta -= passou
	if falta <= 0.0:
		_sortear()
	# Dormir passa horas de uma vez: a virada acompanha.
	_virar(delta / VIRADA + passou * 0.4)
	agua = move_toward(agua, 1.0 if chuva > 0.1 else 0.0, delta / (20.0 if chuva > 0.1 else 150.0) + passou * 0.3)
	fora = move_toward(fora, _quanto_fora(camera.global_position), delta * 1.6)
	_som.volume_db = lerpf(-24.0, -3.0, sqrt(fora)) + linear_to_db(clampf(chuva, 0.01, 1.0))
	_chuva.visible = chuva > 0.02 and not _sem_chuva
	_respingos.visible = _chuva.visible and fora > 0.2 and _respingos.mesh != null
	if _chuva.visible and not _som.playing:
		_som.play()
	elif not _chuva.visible and _som.playing:
		_som.stop()
	sol.visible = rua_a_vista and sol.light_energy > 0.01
	_ate_ajustar -= delta
	if _ate_ajustar <= 0.0 or _clarao > 0.01 or passou > 0.2:
		_ate_ajustar = INTERVALO
		_ajustar_luz()
		_ajustar_chuva(camera.global_position)
	_relampejar(delta)
	Sons.ambientar(fora, no_fundo)


## Névoa cheia quando o tempo pede; um resto dela de madrugada, ao amanhecer e ao cair da noite.
func quanta_nevoa() -> float:
	return clampf(inverse_lerp(0.011, 0.04, neblina), 0.0, 1.0) * 0.6 + 0.1 + 0.14 * (1.0 - dia) + 0.5 * dia * (1.0 - dia)


func _relampejar(delta: float) -> void:
	if tempo.raios and chuva > 0.6 or _clarao > 0.0:
		super(delta)
	elif raio.visible:
		raio.visible = false


func _sortear() -> void:
	var total: float = 0.0
	for opcao: DadosTempo in tempos:
		total += opcao.peso if opcao != tempo else 0.0
	var alvo: float = _sorte.randf() * total
	for opcao: DadosTempo in tempos:
		if opcao == tempo:
			continue
		alvo -= opcao.peso
		if alvo <= 0.0:
			definir(opcao)
			return


func _virar(quanto: float) -> void:
	var p: float = clampf(quanto, 0.0, 1.0)
	nuvens = move_toward(nuvens, tempo.nuvens, p)
	chuva = move_toward(chuva, 0.0 if _sem_chuva else tempo.chuva, p)
	neblina = move_toward(neblina, tempo.neblina, p * 0.05)
	visao = move_toward(visao, tempo.visao, p)
	som = move_toward(som, tempo.som, p)
	frio = move_toward(frio, tempo.frio, p * 6.0)


func _ajustar_luz() -> void:
	var h: float = hora()
	var a: Array = HORAS[0]
	var b: Array = HORAS[-1]
	for indice: int in HORAS.size() - 1:
		if h >= HORAS[indice][0] and h <= HORAS[indice + 1][0]:
			a = HORAS[indice]
			b = HORAS[indice + 1]
			break
	var t: float = inverse_lerp(a[0], b[0], h)
	var cor: Array[Color] = []
	for qual: int in [1, 2, 3, 5]:
		cor.append((a[qual] as Color).lerp(b[qual], t))
	var energia: float = lerpf(a[4], b[4], t)
	var energia_ambiente: float = lerpf(a[6], b[6], t)
	dia = smoothstep(NASCER - 0.6, NASCER + 1.4, h) * (1.0 - smoothstep(POR - 1.2, POR + 0.7, h))
	# Nuvens apagam o azul e o sol.
	var cinza: float = cor[1].get_luminance()
	var tampado: Color = Color(cinza, cinza * 1.03, cinza * 1.07) * lerpf(1.0, 0.72, chuva)
	var alto: Color = cor[0].lerp(tampado * 0.7, nuvens * 0.85)
	var horizonte: Color = cor[1].lerp(tampado, nuvens * 0.8)
	_por_no_ceu(h, alto, horizonte, cor[2], tampado)
	RenderingServer.global_shader_parameter_set(&"ceu_alto", alto)
	RenderingServer.global_shader_parameter_set(&"ceu_baixo", horizonte)
	RenderingServer.global_shader_parameter_set(&"noite", 1.0 - dia)
	var ar: Environment = ambiente.environment
	ar.ambient_light_color = cor[3].lerp(Color(0.6, 0.66, 0.72) * cor[3].get_luminance() * 1.5, nuvens * 0.5)
	# Dentro de casa entra menos luz; de noite, quase nada, mas sem ficar um breu.
	ar.ambient_light_energy = energia_ambiente * lerpf(lerpf(0.72, 0.95, dia), lerpf(1.75, 1.45, nuvens * dia) * (1.0 + 0.3 * dia), fora) * (1.0 + 3.2 * dia * (1.0 - dia) * fora) + _clarao * 0.9 * fora
	# Lá dentro não há janela: a mesma penumbra verde de dia e de noite.
	ar.ambient_light_color = ar.ambient_light_color.lerp(Color(0.5, 0.58, 0.62), no_fundo)
	ar.ambient_light_energy = lerpf(ar.ambient_light_energy, 0.28, no_fundo)
	ar.fog_light_color = horizonte
	ar.fog_density = lerpf(minf(0.004, neblina), neblina, 0.35 + 0.65 * fora)
	ar.fog_height_density = 0.0
	# Névoa fechada engole o céu também; no tempo limpo, só um véu.
	ar.fog_sky_affect = lerpf(0.2, 1.0, smoothstep(0.012, 0.03, neblina))
	# No escuro, o asfalto molhado ainda guarda o clarão do céu: sem ele a rua vira um buraco preto.
	chao.set_shader_parameter(&"reflexo_ceu", horizonte * 0.8 + Color(0.05, 0.07, 0.1) * (1.0 - dia))
	chao.set_shader_parameter(&"molhado", 0.08 + 0.92 * agua)
	for terra: ShaderMaterial in terras:
		terra.set_shader_parameter(&"reflexo_ceu", horizonte * 0.8)
		terra.set_shader_parameter(&"molhado", agua)
	sol.light_color = cor[2]
	# Acabamento de cinema: noite fria e lavada, sol baixo mais quente e contrastado.
	var sol_baixo: float = clampf(4.0 * dia * (1.0 - dia), 0.0, 1.0)
	ar.adjustment_saturation = lerpf(0.82, 0.97, dia) + 0.1 * sol_baixo - 0.12 * nuvens
	ar.adjustment_contrast = lerpf(1.09, 1.05, dia) + 0.03 * sol_baixo
	var forca: float = energia * lerpf(1.0, 0.16, nuvens)
	sol.light_energy = forca * (1.0 if sol.shadow_enabled else fora)
	# Frio de madrugada, ameno à tarde. Um teto segura uns graus.
	corpo.temperatura_ambiente = 9.0 + 13.0 * smoothstep(5.0, 14.0, h) * (1.0 - smoothstep(16.0, 24.0, h) * 0.9) + frio + (4.0 if abrigado else 0.0)


func _por_no_ceu(h: float, alto: Color, horizonte: Color, luz: Color, nuvem: Color) -> void:
	var e_dia: bool = h > NASCER - 0.1 and h < POR
	var volta: float = inverse_lerp(NASCER - 0.1, POR, h) if e_dia else fposmod(h - POR, 24.0) / (24.0 - POR + NASCER - 0.1)
	var altura: float = sin(volta * PI) * (1.05 if e_dia else 0.85) + 0.1
	var rumo: Vector3 = Vector3(cos(volta * PI), altura, 0.45).normalized()
	sol.look_at_from_position(rumo, Vector3.ZERO)
	_ceu.set_shader_parameter(&"alto", alto)
	_ceu.set_shader_parameter(&"horizonte", horizonte)
	_ceu.set_shader_parameter(&"nuvem_clara", nuvem.lerp(horizonte, 0.3) * 1.12)
	_ceu.set_shader_parameter(&"astro", rumo)
	_ceu.set_shader_parameter(&"cor_astro", luz * (1.0 if e_dia else 0.5) * (1.0 - nuvens * 0.9))
	_ceu.set_shader_parameter(&"tamanho_astro", 0.9993 if e_dia else 0.9996)
	_ceu.set_shader_parameter(&"nuvens", nuvens)
	_ceu.set_shader_parameter(&"estrelas", maxf(1.0 - dia * 4.0, 0.0) * (1.0 - nuvens))
	_ceu.set_shader_parameter(&"vento", fposmod(TempoJogo.minutos * 0.0012, 1.0))


## Diz à chuva quais telhados perto da câmera a seguram.
func _ajustar_chuva(ponto: Vector3) -> void:
	var tetos: Array[Array] = carregador.telhados_perto(ponto, 24.0) if carregador != null else ([] as Array[Array])
	var areas: PackedVector4Array = []
	var alturas: PackedFloat32Array = []
	for indice: int in MAX_TETOS:
		var teto: Array = tetos[indice] if indice < tetos.size() else [Rect2(), 0.0]
		var area: Rect2 = teto[0]
		areas.append(Vector4(area.position.x, area.position.y, area.end.x, area.end.y))
		alturas.append(teto[1])
	for camada: MeshInstance3D in [_chuva, _respingos]:
		var tinta: ShaderMaterial = camada.material_override
		tinta.set_shader_parameter(&"quantos_tetos", mini(tetos.size(), MAX_TETOS))
		tinta.set_shader_parameter(&"tetos", areas)
		tinta.set_shader_parameter(&"quanto", clampf(chuva, 0.15, 1.0))
		tinta.set_shader_parameter(&"cor", Color(0.78, 0.84, 0.9) * lerpf(0.4, 1.0, dia))
	(_chuva.material_override as ShaderMaterial).set_shader_parameter(&"alturas", alturas)
	chao.set_shader_parameter(&"pingando", chuva if Configuracoes.obter_int(&"qualidade") > 0 else 0.0)
	_chuva.global_position = Vector3(ponto.x, 0.0, ponto.z)
	_respingos.global_position = _chuva.global_position


func _quanto_fora(ponto: Vector3) -> float:
	abrigado = carregador != null and carregador.coberto(ponto)
	return 0.0 if abrigado else 1.0


func _aplicar() -> void:
	_sem_chuva = not Configuracoes.obter_bool(&"chuva_forte")
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, dados.riscos.size() - 1)
	_chuva.mesh = criar_gotas(dados.riscos[qualidade], Vector3(22.0, 11.0, 22.0))
	_respingos.mesh = criar_gotas(dados.respingos[qualidade], Vector3(18.0, 1.0, 18.0)) if dados.respingos[qualidade] > 0 else null
	ambiente.environment.fog_enabled = Configuracoes.obter_bool(&"neblina")
