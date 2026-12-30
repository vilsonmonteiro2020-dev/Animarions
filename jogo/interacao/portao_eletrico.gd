class_name PortaoEletrico
extends Interagivel
## Portão de enrolar. Só sobe com energia. A origem fica no centro da base.

signal abriu

const DURACAO: float = 3.0

@export var tamanho: Vector3 = Vector3(3.0, 2.4, 0.08)
@export var material: Material

var aberto: bool = false
var _folha: Bloco


func _ready() -> void:
	foco = Vector3(0.0, 1.2, -0.1)
	_folha = Bloco.new()
	_folha.tamanho = tamanho
	_folha.material = material
	add_child(_folha)


func texto_acao(_jogador: Jogador) -> StringName:
	return &"" if aberto else &"ACAO_ABRIR_PORTAO"


func interagir(jogador: Jogador) -> void:
	if aberto:
		return
	if not RedeEletrica.de(self).ligada:
		Sons.tocar_em(&"porta_trancada", ponto_foco())
		jogador.aviso.emit(&"AVISO_PORTAO_SEM_ENERGIA")
		return
	aberto = true
	Sons.tocar_em(&"portao", ponto_foco(), 3.0)
	var animacao: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# Achata para cima, como se enrolasse, em vez de atravessar o teto.
	animacao.tween_method(_enrolar, 0.0, 1.0, DURACAO)
	animacao.tween_callback(abriu.emit)


func _enrolar(parte: float) -> void:
	_folha.tamanho.y = maxf(tamanho.y * (1.0 - parte), 0.12)
	_folha.position.y = tamanho.y - _folha.tamanho.y
