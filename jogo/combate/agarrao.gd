class_name Agarrao
extends Node
## Disputa curta de toques quando um zumbi agarra o jogador. Perder é ser mordido.

signal comecou
signal acabou(venceu: bool)

const INICIO: float = 0.38
const POR_TOQUE: float = 0.115
const PERDA: float = 0.20
const LIMITE: float = 4.0
const FOLEGO: float = 2.5
const DANO_DA_MORDIDA: float = 14.0

var zumbi: Zumbi
## 0 = mordido, 1 = livre.
var progresso: float = 0.0

var _tempo: float = 0.0
## Depois de se soltar, um instante sem ser agarrado de novo.
var _folga: float = 0.0

@onready var _jogador: Jogador = get_parent()


func ativo() -> bool:
	return zumbi != null


func comecar(quem: Zumbi) -> bool:
	if ativo() or _folga > 0.0 or _jogador.bloqueado or _jogador.dirigindo != null or _jogador.sobrevivencia.morto():
		return false
	zumbi = quem
	progresso = INICIO
	_tempo = 0.0
	_jogador.combate.cancelar()
	Entrada.vibrar(250, 0.9)
	comecou.emit()
	return true


func _physics_process(delta: float) -> void:
	_folga -= delta
	if not ativo():
		return
	_tempo += delta
	if _jogador.sobrevivencia.morto() or zumbi.estado != Zumbi.Estado.AGARRANDO:
		_terminar(true)
		return
	if (Input.is_action_just_pressed(&"atacar") or Input.is_action_just_pressed(&"interagir")
			or Input.is_action_just_pressed(&"pular")):
		tocar()
	progresso -= PERDA * zumbi.dados.forca * delta
	if progresso >= 1.0:
		_soltar()
	elif progresso <= 0.0 or _tempo > LIMITE:
		_ser_mordido()


func tocar() -> void:
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	# Cansado, cada toque vale menos. Com arma na mão, vale mais.
	var forca: float = lerpf(0.6, 1.0, clampf(corpo.stamina / 40.0, 0.0, 1.0))
	if _jogador.inventario.arma() != null:
		forca *= 1.2
	corpo.gastar_stamina(FOLEGO)
	progresso += POR_TOQUE * forca
	Entrada.vibrar(20, 0.3)


func _soltar() -> void:
	var quem: Zumbi = zumbi
	_terminar(true)
	quem.ser_empurrado(_jogador.global_position)
	Sons.tocar(&"golpe_corpo", -4.0)


func _ser_mordido() -> void:
	var quem: Zumbi = zumbi
	_terminar(false)
	quem.ser_empurrado(_jogador.global_position, false)
	var passou: bool = _jogador.ser_mordido(quem.dados.rasteja, true)
	_jogador.sobrevivencia.ferir(DANO_DA_MORDIDA * (1.0 if passou else Protecao.DANO_QUE_PASSA), &"MORTE_ZUMBI")
	Sons.tocar(&"mordida")
	Sons.tocar(&"dor", -4.0)
	Entrada.vibrar(300, 1.0)


func _terminar(venceu: bool) -> void:
	zumbi = null
	_folga = 2.5
	acabou.emit(venceu)
