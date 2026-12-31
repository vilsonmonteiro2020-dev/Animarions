class_name SaltoJanela
extends Node
## Passar por uma janela: quebra o vidro com o braço, apoia as mãos no peitoril, passa as pernas e cai do outro lado.

signal terminou

const QUEBRA: float = 0.42
const SOBE: float = 0.42
const PASSA: float = 0.30
const ENTRE: float = 0.05
## Corpo encolhido em cima do peitoril (m acima dele).
const VAO: float = 0.03

var ativo: bool = false

var _janela: Janela
var _meio: Vector3
var _pouso: Vector3
var _de: Vector3
var _tempo: float = 0.0
var _espera: float = 0.0
var _apoiou: bool = false
var _agachado_antes: bool = false
@onready var _jogador: Jogador = get_parent()


## A janela mais perto e bem à frente, para quem aperta o botão de pular. null se não há.
func na_frente() -> Janela:
	var frente: Vector3 = Basis(Vector3.UP, _jogador.camera.guinada) * Vector3.FORWARD
	var melhor: Janela = null
	var menor: float = 1.25
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		var janela: Janela = no
		if janela.texto_acao(_jogador) == &"" or janela.tabuas.forca > 0 or (janela.pregada and not janela.aberta):
			continue
		var ate: Vector3 = janela.travessia(_jogador) - _jogador.global_position
		ate.y = 0.0
		if ate.length() < menor and ate.normalized().dot(frente) > 0.6:
			menor = ate.length()
			melhor = janela
	return melhor


func comecar(janela: Janela, meio: Vector3, pouso: Vector3) -> void:
	if ativo:
		return
	if _jogador.sobrevivencia.fratura:
		_jogador.aviso.emit(&"AVISO_SEM_FORCA")
		return
	ativo = true
	_janela = janela
	_meio = meio
	_pouso = pouso
	_de = _jogador.global_position
	_tempo = 0.0
	_apoiou = false
	_espera = 0.0 if janela.aberta else QUEBRA
	_agachado_antes = _jogador.agachado
	_jogador.velocity = Vector3.ZERO
	_jogador.sobrevivencia.gastar_stamina(_jogador.sobrevivencia.dados.custo_pulo * 0.6)
	# O braço vai primeiro: no vidro, ou já no peitoril.
	_jogador.pegou.emit(meio + Vector3.UP * (0.28 if _espera > 0.0 else 0.05))


## Um passo do movimento. O jogador chama no lugar do próprio andar.
func mover(delta: float) -> void:
	_tempo += delta
	if _espera > 0.0:
		if _tempo < _espera * 0.55:
			return
		if not _janela.aberta:
			_janela.abrir(_jogador)
			_jogador.camera.abalar(0.3, -1.0)
			Entrada.vibrar(90, 0.8)
		if _tempo < _espera:
			return
		_tempo -= _espera
		_espera = 0.0
	if not _apoiou:
		_apoiou = true
		_jogador.pegou.emit(_meio + Vector3.UP * 0.05)
		_jogador.encolher()
		Sons.tocar(&"roupa", -4.0)
	var em_cima: Vector3 = _meio + Vector3.UP * VAO
	# Encosta na parede antes de subir: as pernas não atravessam o peitoril.
	var antes: Vector3 = em_cima + (_de - em_cima) * Vector3(1.0, 0.0, 1.0)
	antes = em_cima + (antes - em_cima).limit_length(0.42)
	var depois: Vector3 = Vector3(_pouso.x, em_cima.y, _pouso.z)
	depois = em_cima + (depois - em_cima).limit_length(0.5)
	if _tempo < SOBE:
		var parte: float = _tempo / SOBE
		_jogador.global_position = _de.lerp(Vector3(antes.x, _de.y, antes.z), smoothstep(0.0, 0.5, parte))
		_jogador.global_position.y = lerpf(_de.y, em_cima.y, smoothstep(0.15, 1.0, parte))
	elif _tempo < SOBE + ENTRE + PASSA:
		_jogador.global_position = antes.lerp(depois, smoothstep(0.0, 1.0, (_tempo - SOBE) / (ENTRE + PASSA)))
	else:
		_acabar(depois)


## Daqui em diante é queda de verdade: do segundo andar, machuca.
func _acabar(solta: Vector3) -> void:
	var rumo: Vector3 = (_pouso - solta) * Vector3(1.0, 0.0, 1.0)
	_jogador.global_position = solta
	_jogador.velocity = rumo.limit_length(1.0) * 3.0
	ativo = false
	_janela = null
	_jogador.desencolher(_agachado_antes)
	Barulho.fazer(_jogador.global_position, Janela.BARULHO_PULO, _jogador)
	terminou.emit()


## O jogador morreu ou foi levado para outro lugar no meio do caminho.
func cancelar() -> void:
	if ativo:
		ativo = false
		_janela = null
		_jogador.desencolher(_agachado_antes)
