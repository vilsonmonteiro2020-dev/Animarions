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
const RAIO_DA_CABECA: float = 0.14
const AJUDA_DA_MIRA: float = 0.08
const ALTURA_DAS_PERNAS: float = 0.75

var arma: DadosArma = PUNHOS
## Mão que bate: 0 esquerda, 1 direita. Os socos se alternam.
var lado: int = 1

## O que aconteceu no último acerto.
var ultima_parte: Zumbi.Parte = Zumbi.Parte.TRONCO
var ultimo_furtivo: bool = false

var _sangue: CPUParticles3D
var _passou: float = 0.0
var _dura: float = 0.0
var _batendo: bool = false
var _bateu: bool = false
var _fator: float = 1.0
var _outro: bool = false

@onready var _jogador: Jogador = get_parent()


func _ready() -> void:
	_sangue = _criar_sangue()
	add_child(_sangue)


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
	var parte: Zumbi.Parte = parte_mirada(alvo)
	var dano: float = arma.dano * _fator
	var barulho: float = arma.barulho
	ultimo_furtivo = alvo.desprevenido(_jogador.global_position)
	if ultimo_furtivo:
		# Pelas costas o golpe vai no ponto fraco: a proteção não ajuda.
		dano *= arma.furtivo / minf(alvo.dados.dano_no_tronco, 1.0)
		parte = Zumbi.Parte.TRONCO
		barulho *= 0.5
	elif parte == Zumbi.Parte.CABECA:
		dano *= arma.na_cabeca
	elif parte == Zumbi.Parte.PERNAS:
		dano *= 0.7
	ultima_parte = parte
	alvo.levar_golpe(dano, arma, _jogador.global_position, parte)
	var ponto: Vector3 = alvo.ponto_da_cabeca() if parte == Zumbi.Parte.CABECA else (
		alvo.global_position + Vector3.UP * (0.5 if parte == Zumbi.Parte.PERNAS or alvo.dados.rasteja else 1.2))
	Sons.tocar_em(&"golpe_corte" if arma.movimento == DadosArma.Movimento.CORTE else &"golpe_corpo", ponto)
	Barulho.fazer(_jogador.global_position, barulho, _jogador)
	_respingar(ponto)
	Entrada.vibrar(70 if parte == Zumbi.Parte.CABECA else 45, 0.6)
	if ultimo_furtivo and alvo.morto():
		_jogador.aviso.emit(&"AVISO_GOLPE_FURTIVO")
	_jogador.inventario.gastar_arma(arma.desgaste)
	acertou.emit(alvo)


## Cabeça só quando a mira passa nela; abaixo do joelho, pernas; o resto é tronco.
func parte_mirada(alvo: Zumbi) -> Zumbi.Parte:
	var olhos: Vector3 = _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos()
	var rumo: Vector3 = Basis.from_euler(Vector3(_jogador.camera.inclinacao, _jogador.camera.guinada, 0.0)) * Vector3.FORWARD
	var folga: float = RAIO_DA_CABECA
	# A ajuda aumenta a cabeça, mas nunca mexe na câmera.
	if Configuracoes.obter_bool(&"assistencia_mira"):
		folga += AJUDA_DA_MIRA
	if (alvo.ponto_da_cabeca() - olhos).cross(rumo).length() < folga:
		return Zumbi.Parte.CABECA
	if alvo.dados.rasteja or alvo.estado == Zumbi.Estado.CAIDO:
		return Zumbi.Parte.TRONCO
	var ate: Vector2 = Vector2(alvo.global_position.x - olhos.x, alvo.global_position.z - olhos.z)
	var altura: float = olhos.y + tan(_jogador.camera.inclinacao) * ate.length() - alvo.global_position.y
	return Zumbi.Parte.PERNAS if altura < ALTURA_DAS_PERNAS else Zumbi.Parte.TRONCO


func _respingar(ponto: Vector3) -> void:
	_sangue.global_position = ponto
	var volta: Vector3 = (_jogador.global_position - ponto) * Vector3(1.0, 0.0, 1.0)
	_sangue.direction = (volta.normalized() + Vector3.UP * 0.6).normalized()
	_sangue.restart()


func _criar_sangue() -> CPUParticles3D:
	var gota: QuadMesh = QuadMesh.new()
	gota.size = Vector2.ONE * 0.035
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.albedo_color = Color(0.16, 0.015, 0.01)
	tinta.roughness = 0.3
	tinta.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gota.material = tinta
	var sangue: CPUParticles3D = CPUParticles3D.new()
	sangue.mesh = gota
	sangue.amount = 14
	sangue.lifetime = 0.55
	sangue.one_shot = true
	sangue.explosiveness = 1.0
	sangue.emitting = false
	sangue.spread = 38.0
	sangue.initial_velocity_min = 0.8
	sangue.initial_velocity_max = 2.4
	sangue.scale_amount_min = 0.4
	sangue.scale_amount_max = 1.3
	sangue.top_level = true
	return sangue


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
		zumbi.global_position + Vector3.UP * (0.3 if zumbi.estado == Zumbi.Estado.CAIDO or zumbi.dados.rasteja else 1.3), 1)
	return _jogador.get_world_3d().direct_space_state.intersect_ray(raio).is_empty()
