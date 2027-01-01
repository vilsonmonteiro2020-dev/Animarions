class_name EfeitosVisao
extends Control
## Acabamento de imagem, embaçado, pálpebras e bordas vermelhas, conforme a cena e a saúde.

const FORMA_DESFOQUE: Shader = preload("res://interface/efeitos/desfoque.gdshader")
const FORMA_ACABAMENTO: Shader = preload("res://interface/efeitos/acabamento.gdshader")
const FORMA_BORRAO: Shader = preload("res://interface/efeitos/borrao.gdshader")
## Parte do quadro em que o obturador ficaria aberto, como no cinema (s).
const OBTURADOR: float = 0.011
## Giro mais lento que isto não borra (fração da tela).
const MENOR_RASTRO: float = 0.006
const FORMA_VINHETA: Shader = preload("res://interface/efeitos/vinheta.gdshader")

## 0 = nítido, 1 = quase cego. Usado por cenas.
var desfoque: float = 0.0
## 0 = olhos abertos, 1 = fechados.
var palpebra: float = 0.0
var corpo: Sobrevivencia

var _camada_desfoque: ColorRect
var _camada_vinheta: ColorRect
var _camada_borrao: ColorRect
var _olhar_antes: Basis = Basis.IDENTITY
var _rastro: Vector2 = Vector2.ZERO
var _acabamento: ColorRect
var _batida: float = 0.0
var _folego: AudioStreamPlayer
var _sangue: SangueNaTela = SangueNaTela.new()
## Negativo até a primeira leitura: chegar ferido a um lugar novo não é levar um golpe.
var _vida: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada_desfoque = _criar(FORMA_DESFOQUE)
	_camada_borrao = _criar(FORMA_BORRAO)
	_camada_borrao.visible = false
	_acabamento = _criar(FORMA_ACABAMENTO)
	Configuracoes.mudou.connect(_ajustar)
	_ajustar()
	add_child(_sangue)
	_camada_vinheta = _criar(FORMA_VINHETA)


func _process(delta: float) -> void:
	_borrar(delta)
	_ofegar(delta)
	if corpo.vida < _vida - 3.0:
		_sangue.bater(_vida - corpo.vida)
	_vida = corpo.vida
	var sede: float = clampf(1.0 - corpo.sede / 12.0, 0.0, 1.0)
	var perigo: float = clampf(1.0 - corpo.vida / 40.0, 0.0, 1.0)
	_batida += delta * lerpf(0.8, 1.6, perigo)
	if _batida >= 1.0:
		_batida = 0.0
		if perigo > 0.35 and not corpo.morto():
			Sons.tocar(&"coracao", lerpf(-14.0, -2.0, perigo))
	_aplicar(_camada_desfoque, &"forca", maxf(desfoque, sede * 0.35))
	var material_vinheta: ShaderMaterial = _camada_vinheta.material
	var dor: float = perigo * (0.75 + 0.25 * sin(_batida * PI))
	material_vinheta.set_shader_parameter(&"palpebra", palpebra)
	material_vinheta.set_shader_parameter(&"dor", dor)
	_camada_vinheta.visible = palpebra > 0.0 or dor > 0.0


## Mede quanto a câmera girou neste quadro e arrasta a imagem na mesma direção.
func _borrar(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var agora: Basis = camera.global_basis.orthonormalized()
	var frente: Vector3 = agora.inverse() * -_olhar_antes.z
	_olhar_antes = agora
	var alvo: Vector2 = Vector2.ZERO
	# Virada de uma vez só é corte de cena, não movimento.
	if (Configuracoes.obter_bool(&"borrao_movimento") and Configuracoes.obter_int(&"qualidade") > 0
			and delta > 0.0 and frente.z < -0.8):
		var alto: float = 2.0 * tan(deg_to_rad(camera.fov) * 0.5)
		alvo = Vector2(frente.x / (alto * size.x / maxf(size.y, 1.0)), -frente.y / alto) / -frente.z * minf(OBTURADOR / delta, 1.0)
	_rastro = _rastro.lerp(alvo.limit_length(0.05), 0.6)
	_camada_borrao.visible = _rastro.length() > MENOR_RASTRO
	if _camada_borrao.visible:
		(_camada_borrao.material as ShaderMaterial).set_shader_parameter(&"rastro", _rastro)


func _ajustar() -> void:
	_acabamento.visible = Configuracoes.obter_bool(&"pos_processamento")


func _aplicar(camada: ColorRect, parametro: StringName, valor: float) -> void:
	camada.visible = valor > 0.01
	(camada.material as ShaderMaterial).set_shader_parameter(parametro, valor)


func _criar(forma: Shader) -> ColorRect:
	var camada: ColorRect = ColorRect.new()
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material_novo: ShaderMaterial = ShaderMaterial.new()
	material_novo.shader = forma
	camada.material = material_novo
	add_child(camada)
	return camada


## Sem fôlego, o peito do jogador se faz ouvir e vai se acalmando conforme ele descansa.
func _ofegar(delta: float) -> void:
	if _folego == null:
		_folego = AudioStreamPlayer.new()
		_folego.stream = Sons.obter(&"ofegante")
		_folego.bus = &"Interface"
		_folego.volume_db = -50.0
		add_child(_folego)
	var cansaco: float = 0.0 if corpo.morto() else smoothstep(0.45, 0.05, corpo.stamina / maxf(corpo.stamina_maxima(), 1.0))
	_folego.volume_db = move_toward(_folego.volume_db, lerpf(-50.0, -9.0, sqrt(cansaco)), 26.0 * delta)
	if _folego.playing != (_folego.volume_db > -46.0):
		_folego.playing = not _folego.playing
