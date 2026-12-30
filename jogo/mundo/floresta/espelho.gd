class_name Espelho
extends Node
## Reflexo de verdade nas poças: outra câmera, de cabeça para baixo sob o chão, filma a cena.
##
## Custa caro, porque desenha a cena de novo. Por isso a imagem é pequena, vê só até perto
## e some na qualidade baixa, em que a poça usa apenas a cor do céu.

## Parte da resolução da tela por nível de qualidade. Zero desliga.
const ESCALA: Array[float] = [0.0, 0.3, 0.5]

@export var chao: ShaderMaterial
@export var ambiente: WorldEnvironment

var _tela: SubViewport
var _camera: Camera3D


func _ready() -> void:
	_tela = SubViewport.new()
	_tela.positional_shadow_atlas_size = 0
	_tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_tela)
	_camera = Camera3D.new()
	# Segue a câmera do jogo quadro a quadro, fora da física.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 32.0
	_camera.cull_mask = 1
	_tela.add_child(_camera)
	# Sem acabamento aqui: a imagem ainda vai passar por ele junto com a tela.
	var simples: Environment = ambiente.environment.duplicate()
	simples.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	simples.glow_enabled = false
	simples.adjustment_enabled = false
	_camera.environment = simples
	chao.set_shader_parameter(&"reflexo", _tela.get_texture())
	Configuracoes.mudou.connect(_ajustar)
	get_viewport().size_changed.connect(_ajustar)
	_ajustar()
	# Depois de todos: copia a câmera do jogador já no lugar final do quadro.
	process_priority = 1000


func _exit_tree() -> void:
	chao.set_shader_parameter(&"reflexo", null)


func ligado() -> bool:
	return _tela.render_target_update_mode == SubViewport.UPDATE_ALWAYS


func _process(_delta: float) -> void:
	var olho: Camera3D = get_viewport().get_camera_3d()
	if olho == null or not ligado():
		return
	var lugar: Vector3 = olho.global_position
	var frente: Vector3 = -olho.global_basis.z
	lugar.y = -lugar.y
	frente.y = -frente.y
	_camera.look_at_from_position(lugar, lugar + frente, Vector3.UP)
	_camera.fov = olho.fov
	_camera.keep_aspect = olho.keep_aspect


func _ajustar() -> void:
	var escala: float = ESCALA[clampi(Configuracoes.obter_int(&"qualidade"), 0, ESCALA.size() - 1)]
	var usar: bool = escala > 0.0
	_tela.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if usar else SubViewport.UPDATE_DISABLED)
	if usar:
		_tela.size = Vector2i(get_viewport().get_visible_rect().size * escala)
	chao.set_shader_parameter(&"espelha", 1.0 if usar else 0.0)
