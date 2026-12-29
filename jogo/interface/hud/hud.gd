class_name Hud
extends Control
## Informações discretas durante o jogo: ponto de mira, avisos e FPS.

const DURACAO_AVISO: float = 2.2
const DURACAO_AJUDA: float = 14.0

var _animacao_aviso: Tween

@onready var _aviso: Label = $Aviso
@onready var _fps: Label = $Fps
@onready var _ajuda: Label = $Ajuda
@onready var _ponto: PontoMira = %PontoMira


func _ready() -> void:
	_aviso.modulate.a = 0.0
	Configuracoes.mudou.connect(_ao_mudar_opcoes)
	Entrada.dispositivo_mudou.connect(func(_novo: int) -> void: _atualizar_ajuda())
	_ao_mudar_opcoes()
	_atualizar_ajuda()
	get_tree().create_timer(DURACAO_AJUDA).timeout.connect(_ajuda.queue_free)


func _process(_delta: float) -> void:
	if _fps.visible:
		_fps.text = tr(&"HUD_FPS") % int(Engine.get_frames_per_second())


func mostrar_aviso(chave: StringName) -> void:
	_aviso.text = chave
	if _animacao_aviso != null:
		_animacao_aviso.kill()
	_aviso.modulate.a = 1.0
	_animacao_aviso = create_tween()
	_animacao_aviso.tween_interval(DURACAO_AVISO)
	_animacao_aviso.tween_property(_aviso, ^"modulate:a", 0.0, 0.4)


func marcar_mirando(mirando: bool) -> void:
	_ponto.mirando = mirando


func _ao_mudar_opcoes() -> void:
	_fps.visible = Configuracoes.obter_bool(&"mostrar_fps")


func _atualizar_ajuda() -> void:
	if is_instance_valid(_ajuda):
		match Entrada.dispositivo:
			Entrada.Dispositivo.TOQUE:
				_ajuda.text = &"AJUDA_TOQUE"
			Entrada.Dispositivo.CONTROLE:
				_ajuda.text = &"AJUDA_CONTROLE"
			_:
				_ajuda.text = &"AJUDA_TECLADO"
