class_name ArVisivel
extends Node3D
## O ar que se vê: névoa em véus na altura do chão e poeira flutuando. Criado pelo Graficos em cada mapa.

const FORMA_NEVOA: Shader = preload("res://mundo/clima/bancos_nevoa.gdshader")
const FORMA_POEIRA: Shader = preload("res://mundo/clima/poeira.gdshader")
const MANCHAS: Texture2D = preload("res://mundo/materiais/manchas_clima.png")
## Por qualidade.
const VEUS: Array[int] = [0, 26, 44]
const GRAOS: Array[int] = [60, 160, 260]
const INTERVALO: float = 0.2
const SEMPRE_A_VISTA: AABB = AABB(Vector3(-2000.0, -50.0, -2000.0), Vector3(4000.0, 200.0, 4000.0))

var ambiente: WorldEnvironment
## A floresta tem a própria bruma.
var com_nevoa: bool = true

var _nevoa: MeshInstance3D
var _poeira: MeshInstance3D
var _forca: float = 0.0
var _espera: float = 0.0


func _ready() -> void:
	_nevoa = _camada(FORMA_NEVOA)
	(_nevoa.material_override as ShaderMaterial).set_shader_parameter(&"manchas", MANCHAS)
	_poeira = _camada(FORMA_POEIRA)
	aplicar()


func aplicar() -> void:
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, 2)
	var veus: int = VEUS[qualidade] if com_nevoa and Configuracoes.obter_bool(&"neblina_volumetrica") and Configuracoes.obter_bool(&"neblina") else 0
	_nevoa.mesh = Clima.criar_gotas(veus, Vector3(52.0, 1.0, 52.0)) if veus > 0 else null
	_poeira.mesh = Clima.criar_gotas(GRAOS[qualidade], Vector3(9.0, 4.5, 9.0)) if Configuracoes.obter_bool(&"poeira") else null
	_espera = 0.0


func _process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0:
		return
	_espera = INTERVALO
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima == null:
		return
	var alvo: float = clima.quanta_nevoa() * clima.fora
	_forca = lerpf(_forca, alvo, 0.25)
	_nevoa.visible = _nevoa.mesh != null and _forca > 0.015
	var tinta: ShaderMaterial = _nevoa.material_override
	tinta.set_shader_parameter(&"forca", _forca)
	tinta.set_shader_parameter(&"cor", ambiente.environment.fog_light_color)
	# A chuva lava o ar; debaixo de um teto a poeira continua.
	var limpa: float = clima.fora if clima.chovendo() else 0.0
	_poeira.visible = _poeira.mesh != null and limpa < 0.9
	(_poeira.material_override as ShaderMaterial).set_shader_parameter(&"forca", (1.0 - limpa) * lerpf(1.0, 0.6, clima.fora))


func _camada(forma: Shader) -> MeshInstance3D:
	var no: MeshInstance3D = MeshInstance3D.new()
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = forma
	no.material_override = tinta
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.custom_aabb = SEMPRE_A_VISTA
	no.layers = 2
	add_child(no)
	return no
