class_name Abertura
extends Node
## Cena inicial: o jogador acorda do coma, em primeira pessoa, e se levanta.

signal terminou

const PISCADAS: Array[Vector2] = [
	# (quanto o olho abre, por quantos segundos)
	Vector2(0.18, 0.9), Vector2(0.0, 0.7), Vector2(0.45, 1.3), Vector2(0.05, 0.4), Vector2(0.7, 1.4)]

@export var monitor: MonitorCardiaco
## Onde fica a cabeça no travesseiro, olhando para o teto.
@export var pose_deitado: Marker3D

var jogador: Jogador
var interface: InterfaceJogo

var _animacao: Tween
var _acabou: bool = true


func _ready() -> void:
	set_process(false)


func acontecendo() -> bool:
	return not _acabou


func iniciar(quem: Jogador, telas: InterfaceJogo) -> void:
	jogador = quem
	interface = telas
	_acabou = false
	set_process(true)
	jogador.bloqueado = true
	jogador.camera.impor_primeira_pessoa()
	jogador.camera.pose_cena = pose_deitado.global_transform
	jogador.camera.peso_cena = 1.0
	interface.modo_cena(true)
	interface.pular_cena.connect(pular)
	var visao: EfeitosVisao = interface.visao
	visao.palpebra = 1.0
	visao.desfoque = 1.0
	Sons.abafar(1.0)
	monitor.ligar()

	_animacao = create_tween()
	_animacao.tween_interval(2.6)
	for piscada: Vector2 in PISCADAS:
		_animacao.tween_property(visao, ^"palpebra", 1.0 - piscada.x, 0.45)
		_animacao.tween_interval(piscada.y)
	_animacao.tween_callback(interface.legenda.bind(&"LEGENDA_ACORDAR_1"))
	_animacao.tween_property(visao, ^"palpebra", 0.1, 0.8)
	_animacao.parallel().tween_property(visao, ^"desfoque", 0.55, 2.5)
	_animacao.parallel().tween_method(Sons.abafar, 1.0, 0.5, 2.5)
	_animacao.tween_interval(1.2)
	_animacao.tween_callback(monitor.queimar)
	_animacao.tween_interval(1.8)
	_animacao.tween_callback(interface.legenda.bind(&"LEGENDA_ACORDAR_2"))
	_animacao.tween_property(jogador.camera, ^"peso_cena", 0.0, 3.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_animacao.parallel().tween_property(visao, ^"palpebra", 0.0, 1.5)
	_animacao.parallel().tween_property(visao, ^"desfoque", 0.25, 3.2)
	_animacao.parallel().tween_method(Sons.abafar, 0.5, 0.0, 3.2)
	_animacao.tween_callback(_terminar)


func _process(_delta: float) -> void:
	if not _acabou and (Input.is_action_just_pressed(&"pular")
			or Input.is_action_just_pressed(&"interagir")):
		pular()


func pular() -> void:
	if _acabou:
		return
	_animacao.kill()
	monitor.queimar()
	interface.visao.desfoque = 0.25
	_terminar()


func _terminar() -> void:
	_acabou = true
	set_process(false)
	Sons.abafar(0.0)
	jogador.camera.peso_cena = 0.0
	jogador.camera.voltar_a_preferencia()
	interface.visao.palpebra = 0.0
	interface.modo_cena(false)
	jogador.bloqueado = false
	# A vista ainda demora a firmar, já com o jogador no controle.
	create_tween().tween_property(interface.visao, ^"desfoque", 0.0, 6.0)
	terminou.emit()
