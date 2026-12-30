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
## Quanto sangue sai com soco, pancada e corte.
const FORCA_DO_SANGUE: Array[float] = [0.3, 0.65, 1.0]
const RAIO_DA_CABECA: float = 0.14
const AJUDA_DA_MIRA: float = 0.08
const ALTURA_DAS_PERNAS: float = 0.75

var arma: DadosArma = PUNHOS
## Mão que bate: 0 esquerda, 1 direita. Os socos se alternam.
var lado: int = 1

## O que aconteceu no último acerto.
var ultima_parte: Zumbi.Parte = Zumbi.Parte.TRONCO
var ultimo_furtivo: bool = false

var _passou: float = 0.0
var _dura: float = 0.0
var _batendo: bool = false
var _bateu: bool = false
var _fator: float = 1.0
var _outro: bool = false

@onready var _jogador: Jogador = get_parent()


## com: golpe imposto, como a coronhada. Vazio = o da arma na mão.
func atacar(com: DadosArma = null) -> bool:
	# Aceita o próximo toque um pouco antes do fim, para a sequência sair fluida.
	if _batendo and _passou < _dura * 0.85:
		return false
	arma = com if com != null else _jogador.inventario.arma()
	if arma is DadosArmaFogo:
		arma = (arma as DadosArmaFogo).coronhada
	elif arma == null:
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


## Há alguém ao alcance deste golpe?
func tem_alvo(dados: DadosArma) -> bool:
	return _alvo(dados) != null


func _acertar() -> void:
	Sons.tocar(&"golpe_ar", -8.0)
	if arma is DadosArremesso:
		_jogador.arremesso.soltar()
		return
	var alvo: Zumbi = _alvo(arma)
	if alvo == null:
		return
	var parte: Zumbi.Parte = parte_mirada(alvo)
	var pilha: PilhaItem = _jogador.inventario.na_mao()
	# Peças de arma de fogo não ajudam na coronhada; a lâmina ajuda no corte.
	var dano: float = arma.dano * _fator * (pilha.fator(&"dano") if pilha != null else 1.0)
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
	_respingar(alvo, ponto, parte)
	Entrada.vibrar(70 if parte == Zumbi.Parte.CABECA else 45, 0.6)
	if ultimo_furtivo and alvo.morto():
		_jogador.aviso.emit(&"AVISO_GOLPE_FURTIVO")
	if pilha != null:
		var gasto: float = arma.desgaste * pilha.fator(&"desgaste")
		if pilha.peca(DadosPeca.Tipo.LAMINA) != null and pilha.gastar_pecas():
			_jogador.aviso.emit(&"AVISO_PECA_ACABOU")
		_jogador.inventario.gastar_arma(gasto)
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


## O corte jorra; o soco só respinga. Bater em armadura quase não tira sangue.
func _respingar(alvo: Zumbi, ponto: Vector3, parte: Zumbi.Parte) -> void:
	var forca: float = FORCA_DO_SANGUE[arma.movimento] * (1.0 if _fator >= 1.0 else 0.7)
	if parte == Zumbi.Parte.CABECA:
		forca *= 1.25
	var protegido: bool = not ultimo_furtivo and ((parte == Zumbi.Parte.TRONCO and alvo.dados.dano_no_tronco < 0.7)
		or (parte == Zumbi.Parte.CABECA and alvo.dados.dano_na_cabeca < 0.7))
	var olhos: Vector3 = _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos()
	var volta: Vector3 = (olhos - ponto).normalized()
	var pele: Vector3 = ponto + volta * (0.10 if parte == Zumbi.Parte.CABECA else 0.14)
	if protegido:
		forca *= 0.3
	else:
		alvo.abrir_ferida(pele, parte, forca)
	# O sangue sai para o lado do golpe e um pouco para quem bateu.
	var de_lado: Vector3 = volta.cross(Vector3.UP).normalized() * (1.0 if lado == 0 else -1.0)
	Sangue.de(self).jorrar(pele, volta * 0.55 + de_lado * 0.9 + Vector3.UP * 0.35, forca)
	if Sangue.ligado() and forca > 0.2:
		Sons.tocar_em(&"respingo", ponto, lerpf(-14.0, -4.0, clampf(forca, 0.0, 1.0)))


## O zumbi mais próximo do centro da visão, ao alcance e sem parede no meio.
func _alvo(golpe_: DadosArma) -> Zumbi:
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
		if ate.length() > golpe_.alcance or angulo > deg_to_rad(golpe_.abertura):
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
