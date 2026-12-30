class_name Graficos
extends Node
## Aplica a qualidade escolhida no menu e, se o jogo travar, baixa um nível sozinho.

signal qualidade_reduzida

enum Qualidade { BAIXA, MEDIA, ALTA }

## Parte da resolução da tela usada no 3D. A interface continua nítida.
const ESCALA: Array[float] = [0.55, 0.8, 1.0]
const ESCALA_NAVEGADOR: Array[float] = [0.5, 0.7, 1.0]
const FPS_RUIM: float = 24.0
## Tempo seguido travando antes de agir. Um engasgo ao abrir uma porta não conta.
const PACIENCIA: float = 6.0

@export var ambiente: WorldEnvironment
@export var sol: DirectionalLight3D
## A floresta tem a própria bruma.
@export var bancos_de_nevoa: bool = true

var _travado: float = 0.0
var _ar: ArVisivel


func _ready() -> void:
	_ar = ArVisivel.new()
	_ar.ambiente = ambiente
	_ar.com_nevoa = bancos_de_nevoa
	add_child(_ar)
	Configuracoes.mudou.connect(aplicar)
	aplicar()


func _process(delta: float) -> void:
	if (not Configuracoes.obter_bool(&"ajuste_automatico")
			or Configuracoes.obter_int(&"qualidade") == Qualidade.BAIXA):
		return
	conferir(Engine.get_frames_per_second(), delta)


func conferir(fps: float, delta: float) -> void:
	_travado = _travado + delta if fps > 0.0 and fps < FPS_RUIM else 0.0
	if _travado < PACIENCIA:
		return
	_travado = 0.0
	Configuracoes.definir(&"qualidade", Configuracoes.obter_int(&"qualidade") - 1)
	Configuracoes.salvar()
	qualidade_reduzida.emit()


func aplicar() -> void:
	var qualidade: int = clampi(Configuracoes.obter_int(&"qualidade"), 0, Qualidade.ALTA)
	var tela: Viewport = get_viewport()
	tela.scaling_3d_scale = (ESCALA_NAVEGADOR if OS.has_feature("web") else ESCALA)[qualidade]
	tela.msaa_3d = Viewport.MSAA_2X if qualidade == Qualidade.ALTA else Viewport.MSAA_DISABLED
	sol.shadow_enabled = qualidade != Qualidade.BAIXA and Configuracoes.obter_bool(&"sombras")
	RenderingServer.directional_shadow_atlas_set_size(2048 if qualidade == Qualidade.ALTA else 1024, true)
	MateriaisPbr.aplicar(Configuracoes.obter_bool(&"texturas_pbr"))
	_ar.aplicar()
	var ceu: Environment = ambiente.environment
	var acabamento: bool = Configuracoes.obter_bool(&"pos_processamento")
	ceu.glow_enabled = acabamento and qualidade != Qualidade.BAIXA
	ceu.tonemap_exposure = Configuracoes.obter_float(&"brilho")
	ceu.adjustment_enabled = acabamento
