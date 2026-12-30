class_name Hud
extends Control
## Informações discretas durante o jogo: ponto de mira, avisos e FPS.

const DURACAO_AVISO: float = 2.2
const DURACAO_AJUDA: float = 14.0
const DURACAO_OBJETIVO: float = 9.0

var _animacao_aviso: Tween
var _animacao_objetivo: Tween
var _objetivos: Objetivos
var _acao: StringName = &""
var _tempo_ajuda: float = 0.0

@onready var _aviso: Label = $Aviso
@onready var _fps: Label = $Fps
@onready var _ajuda: Label = $Ajuda
@onready var _rotulo_acao: Label = $Acao
@onready var _objetivo: Label = $Objetivo
@onready var _indicadores: IndicadoresCorpo = $Indicadores
@onready var _ponto: PontoMira = %PontoMira


func _ready() -> void:
	_aviso.modulate.a = 0.0
	Configuracoes.mudou.connect(_ao_mudar_opcoes)
	_objetivo.modulate.a = 0.0
	Entrada.dispositivo_mudou.connect(func(_novo: int) -> void:
		_atualizar_ajuda()
		mostrar_acao(_acao))
	_ao_mudar_opcoes()
	_atualizar_ajuda()


func _process(delta: float) -> void:
	# Só conta o tempo em que a dica esteve de fato na tela.
	if is_instance_valid(_ajuda) and is_visible_in_tree():
		_tempo_ajuda += delta
		if _tempo_ajuda > DURACAO_AJUDA:
			_ajuda.queue_free()
	if _fps.visible:
		_fps.text = tr(&"HUD_FPS") % int(Engine.get_frames_per_second())


func iniciar(jogador: Jogador) -> void:
	_indicadores.corpo = jogador.sobrevivencia
	($Olho as OlhoFurtivo).jogador = jogador


func acompanhar_objetivos(objetivos: Objetivos) -> void:
	_objetivos = objetivos
	objetivos.mudou.connect(mostrar_objetivo)


func mostrar_objetivo() -> void:
	var atual: DadosObjetivo = _objetivos.atual()
	if atual == null:
		return
	_objetivo.text = tr(&"HUD_OBJETIVO") % tr(atual.texto())
	if _animacao_objetivo != null:
		_animacao_objetivo.kill()
	_objetivo.modulate.a = 1.0
	_animacao_objetivo = create_tween()
	_animacao_objetivo.tween_interval(DURACAO_OBJETIVO)
	_animacao_objetivo.tween_property(_objetivo, ^"modulate:a", 0.0, 0.8)


## Mostra o que o botão de interagir fará agora.
func mostrar_acao(chave: StringName) -> void:
	_acao = chave
	_rotulo_acao.visible = chave != &""
	match Entrada.dispositivo:
		Entrada.Dispositivo.TOQUE:
			_rotulo_acao.text = tr(chave)
		Entrada.Dispositivo.CONTROLE:
			_rotulo_acao.text = "[Y] " + tr(chave)
		_:
			_rotulo_acao.text = "[E] " + tr(chave)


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
