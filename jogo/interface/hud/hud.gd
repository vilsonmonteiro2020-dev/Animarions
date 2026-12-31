class_name Hud
extends Control
## Informações discretas durante o jogo: ponto de mira, avisos e FPS.

const DURACAO_AVISO: float = 2.2
const DURACAO_AJUDA: float = 14.0
const DURACAO_OBJETIVO: float = 9.0

var _animacao_aviso: Tween
var _animacao_objetivo: Tween
var _animacao_lugar: Tween
var _animacao_fala: Tween
var _objetivos: Objetivos
var _acao: StringName = &""
var _tempo_ajuda: float = 0.0
var _ensinou_a_dirigir: bool = false

@onready var _aviso: Label = $Aviso
@onready var _fps: Label = $Fps
@onready var _ajuda: Label = $Ajuda
@onready var _rotulo_acao: Label = $Acao
@onready var _objetivo: Label = $Objetivo
@onready var _lugar: Label = $Lugar
@onready var _fala: Label = $Fala
@onready var _indicadores: IndicadoresCorpo = $Indicadores
@onready var _ponto: PontoMira = %PontoMira
@onready var _balas: Label = $Balas

## Dirigindo, a contagem de balas sai da tela.
var no_carro: bool = false:
	set(valor):
		no_carro = valor
		_atualizar_balas()

var _jogador: Jogador
var _icone_municao: TextureRect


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
	_jogador = jogador
	_ponto.jogador = jogador
	jogador.inventario.mudou.connect(_atualizar_balas)
	jogador.tiro.mudou.connect(_atualizar_balas)
	_icone_municao = TextureRect.new()
	_icone_municao.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icone_municao.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icone_municao.size = Vector2(38.0, 38.0)
	_icone_municao.position = Vector2(-42.0, -4.0)
	_balas.add_child(_icone_municao)
	_atualizar_balas()


## Balas na arma e na mochila. Com objeto de arremesso, quantos ainda há.
func _atualizar_balas() -> void:
	var pilha: PilhaItem = _jogador.inventario.na_mao()
	var fogo: DadosArmaFogo = pilha.item.arma as DadosArmaFogo if pilha != null else null
	_balas.visible = fogo != null or (pilha != null and pilha.item.arma is DadosArremesso)
	_balas.visible = _balas.visible and not no_carro
	if not _balas.visible:
		return
	if fogo != null:
		_icone_municao.texture = fogo.municao.icone()
		_balas.text = "%d / %d" % [pilha.municao, _jogador.inventario.contar(fogo.municao.id)]
		_balas.modulate = Color(1.0, 0.45, 0.35) if pilha.municao == 0 or pilha.emperrada else Color.WHITE
	else:
		_icone_municao.texture = pilha.item.icone()
		_balas.text = "×%d" % (1 + _jogador.inventario.contar(pilha.item.id))
		_balas.modulate = Color.WHITE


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
	mostrar_recado(chave)


## O que uma pessoa por perto acabou de dizer.
func mostrar_fala(quem: StringName, frase: StringName) -> void:
	_fala.text = "%s: %s" % [tr(quem), tr(frase)]
	if _animacao_fala != null:
		_animacao_fala.kill()
	_fala.modulate.a = 1.0
	_animacao_fala = create_tween()
	_animacao_fala.tween_interval(1.6 + _fala.text.length() * 0.05)
	_animacao_fala.tween_property(_fala, ^"modulate:a", 0.0, 0.5)


func mostrar_recado(texto: String) -> void:
	_aviso.text = texto
	if _animacao_aviso != null:
		_animacao_aviso.kill()
	_aviso.modulate.a = 1.0
	_animacao_aviso = create_tween()
	_animacao_aviso.tween_interval(DURACAO_AVISO)
	_animacao_aviso.tween_property(_aviso, ^"modulate:a", 0.0, 0.4)


## Nome do lugar aonde se acaba de chegar.
func mostrar_lugar(chave: StringName) -> void:
	_lugar.text = chave
	if _animacao_lugar != null:
		_animacao_lugar.kill()
	_animacao_lugar = create_tween()
	_animacao_lugar.tween_property(_lugar, ^"modulate:a", 1.0, 0.8)
	_animacao_lugar.tween_interval(2.4)
	_animacao_lugar.tween_property(_lugar, ^"modulate:a", 0.0, 1.2)


## Os comandos do carro, uma vez por partida aberta.
func mostrar_ajuda_do_carro() -> void:
	if _ensinou_a_dirigir or Entrada.dispositivo == Entrada.Dispositivo.TOQUE:
		return
	_ensinou_a_dirigir = true
	# A ajuda de andar não serve ao volante.
	if is_instance_valid(_ajuda):
		_ajuda.queue_free()
	_objetivo.text = &"AJUDA_CARRO"
	if _animacao_objetivo != null:
		_animacao_objetivo.kill()
	_objetivo.modulate.a = 1.0
	_animacao_objetivo = create_tween()
	_animacao_objetivo.tween_interval(DURACAO_OBJETIVO)
	_animacao_objetivo.tween_property(_objetivo, ^"modulate:a", 0.0, 0.8)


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
