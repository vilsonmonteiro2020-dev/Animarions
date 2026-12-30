class_name Combate
extends Node
## Golpes corpo a corpo do jogador: tempo, alcance e quem foi acertado.
##
## As mãos e o corpo leem preparo() e golpe() para se mexer; quem manda no dano é este script.

signal comecou
signal acertou(zumbi: Zumbi)

const PUNHOS: DadosArma = preload("res://combate/punhos.tres")
## Sem fôlego o golpe ainda sai, só que lento e fraco.
const CANSADO_DANO: float = 0.5
const CANSADO_TEMPO: float = 1.45

var arma: DadosArma = PUNHOS
## Mão que bate: 0 esquerda, 1 direita. Os socos se alternam.
var lado: int = 1

var _passou: float = 0.0
var _dura: float = 0.0
var _batendo: bool = false
var _bateu: bool = false
var _fator: float = 1.0
var _outro: bool = false

@onready var _jogador: Jogador = get_parent()


func atacar() -> bool:
	# Aceita o próximo toque um pouco antes do fim, para a sequência sair fluida.
	if _batendo and _passou < _dura * 0.85:
		return false
	arma = _jogador.inventario.arma()
	if arma == null:
		arma = PUNHOS
	_outro = not _outro
	lado = 0 if arma.movimento == DadosArma.Movimento.SOCO and _outro else 1
	var cansado: bool = _jogador.sobrevivencia.stamina < arma.folego
	_fator = CANSADO_DANO if cansado else 1.0
	_dura = arma.duracao * (CANSADO_TEMPO if cansado else 1.0)
	_jogador.sobrevivencia.gastar_stamina(arma.folego)
	_passou = 0.0
	_batendo = true
	_bateu = false
	comecou.emit()
	return true


func batendo() -> bool:
	return _batendo


func cancelar() -> void:
	_batendo = false


## Quanto o braço está recolhido, tomando impulso (0 a 1).
func preparo() -> float:
	if not _batendo:
		return 0.0
	var parte: float = _passou / _dura
	return smoothstep(0.0, arma.momento * 0.6, parte) * (1.0 - smoothstep(arma.momento * 0.65, arma.momento, parte))


## Quanto o golpe está estendido (0 a 1).
func golpe() -> float:
	if not _batendo:
		return 0.0
	var parte: float = _passou / _dura
	return smoothstep(arma.momento * 0.6, arma.momento, parte) * (1.0 - smoothstep(arma.momento + 0.12, 1.0, parte))


func _physics_process(delta: float) -> void:
	if not _batendo:
		return
	_passou += delta
	if not _bateu and _passou >= _dura * arma.momento:
		_bateu = true
		_acertar()
	if _passou >= _dura:
		_batendo = false


func _acertar() -> void:
	Sons.tocar(&"golpe_ar", -8.0)
	var alvo: Zumbi = _alvo()
	if alvo == null:
		return
	alvo.levar_golpe(arma.dano * _fator, arma, _jogador.global_position)
	Sons.tocar_em(&"golpe_corte" if arma.movimento == DadosArma.Movimento.CORTE else &"golpe_corpo",
		alvo.global_position + Vector3.UP * 1.3)
	Entrada.vibrar(45, 0.6)
	acertou.emit(alvo)


## O zumbi mais próximo do centro da visão, ao alcance e sem parede no meio.
func _alvo() -> Zumbi:
	var escolhido: Zumbi = null
	var menor: float = INF
	var frente: Vector3 = Basis(Vector3.UP, _jogador.camera.guinada) * Vector3.FORWARD
	for no: Node in get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		var ate: Vector3 = zumbi.global_position - _jogador.global_position
		if zumbi.morto() or absf(ate.y) > 1.4 or not zumbi.is_visible_in_tree():
			continue
		ate.y = 0.0
		var angulo: float = frente.angle_to(ate) if ate.length() > 0.2 else 0.0
		if ate.length() > arma.alcance or angulo > deg_to_rad(arma.abertura):
			continue
		var nota: float = ate.length() + angulo
		if nota < menor and _livre(zumbi):
			menor = nota
			escolhido = zumbi
	return escolhido


func _livre(zumbi: Zumbi) -> bool:
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos(),
		zumbi.global_position + Vector3.UP * (0.3 if zumbi.estado == Zumbi.Estado.CAIDO else 1.3), 1)
	return _jogador.get_world_3d().direct_space_state.intersect_ray(raio).is_empty()
