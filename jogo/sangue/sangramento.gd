class_name Sangramento
extends Node
## Rastro de sangue do jogador: respinga ao ser ferido e pinga enquanto a ferida está aberta.

## Segundos entre um pingo e outro.
const PARADO: float = 0.55
const ANDANDO: float = 0.34

## Negativo até a primeira leitura: chegar ferido a um lugar novo não é levar um golpe.
var _vida: float = -1.0
var _falta: float = 0.0

@onready var _jogador: Jogador = get_parent()


func _physics_process(delta: float) -> void:
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	var perdeu: float = _vida - corpo.vida
	_vida = corpo.vida
	if perdeu > 3.0:
		var frente: Vector3 = Basis(Vector3.UP, _jogador.camera.guinada) * Vector3(randf_range(-0.3, 0.3), 0.0, -1.0)
		Sangue.de(self).jorrar(_ponto() + frente * 0.12, frente, clampf(perdeu / 25.0, 0.25, 0.7))
	if not corpo.sangrando or corpo.morto():
		_falta = 0.0
		return
	_falta -= delta
	if _falta <= 0.0:
		var parado: bool = _jogador.velocidade_no_chao() < 0.3
		_falta = (PARADO if parado else ANDANDO) * randf_range(0.6, 1.4)
		Sangue.de(self).pingar(_ponto(), randf_range(0.0055, 0.0085), _jogador.velocity * 0.6)


## O antebraço esquerdo, onde as mãos em primeira pessoa mostram o corte.
func _ponto() -> Vector3:
	var altura: float = _jogador.altura_dos_olhos() - 0.42
	return _jogador.global_position + Basis(Vector3.UP, _jogador.camera.guinada) * Vector3(-0.20, altura, -0.34)
