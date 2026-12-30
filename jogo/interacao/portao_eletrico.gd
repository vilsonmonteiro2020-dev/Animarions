class_name PortaoEletrico
extends Interagivel
## Portão de enrolar. Sobe e desce no motor, com energia, ou na corrente, à mão. A origem fica no centro da base.
##
## Fechado, nenhum zumbi passa: serve de abrigo.

signal abriu

const DURACAO: float = 3.0
const DURACAO_NA_MAO: float = 4.5
## Até onde se ouve, no motor e na corrente (m).
const BARULHO: float = 24.0
const BARULHO_NA_MAO: float = 13.0

@export var tamanho: Vector3 = Vector3(3.0, 2.4, 0.08)
@export var material: Material
## Já começa levantado.
@export var aberto: bool = false

var _folha: Bloco
var _passagem: NavigationLink3D
var _movendo: bool = false
## Quanto está enrolado, de 0 (fechado) a 1.
var _parte: float = 0.0


func _ready() -> void:
	add_to_group(&"portoes")
	_folha = Bloco.new()
	_folha.tamanho = tamanho
	_folha.material = material
	add_child(_folha)
	_passagem = NavigationLink3D.new()
	_passagem.start_position = Vector3(0.0, 0.0, -0.8)
	_passagem.end_position = Vector3(0.0, 0.0, 1.3)
	add_child(_passagem)
	por(aberto)


## Muda de uma vez, sem som nem espera.
func por(levantado: bool) -> void:
	aberto = levantado
	_enrolar(1.0 if levantado else 0.0)
	_passagem.enabled = levantado


## Embaixo e parado: nada do outro lado pode ser visto.
func fechado() -> bool:
	return not aberto and not _movendo


## A corrente fica no batente, do lado em que o jogador está.
func ponto_foco() -> Vector3:
	var jogador: Node3D = get_tree().get_first_node_in_group(&"jogador")
	var lado: float = 1.0 if jogador != null and to_local(jogador.global_position).z > 0.0 else -1.0
	return global_transform * Vector3(tamanho.x * 0.5 - 0.15, 1.2, 0.14 * lado)


func texto_acao(_jogador: Jogador) -> StringName:
	if _movendo:
		return &""
	return &"ACAO_FECHAR_PORTAO" if aberto else &"ACAO_ABRIR_PORTAO"


func interagir(jogador: Jogador) -> void:
	if _movendo:
		return
	if aberto and _alguem_embaixo():
		jogador.aviso.emit(&"AVISO_PORTAO_OCUPADO")
		return
	aberto = not aberto
	_movendo = true
	_passagem.enabled = false
	var motor: bool = RedeEletrica.de(self).ligada
	Barulho.fazer(global_position, BARULHO if motor else BARULHO_NA_MAO, self)
	Sons.tocar_em(&"portao", ponto_foco(), 3.0 if motor else -4.0)
	var dura: float = DURACAO if motor else DURACAO_NA_MAO
	var animacao: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# Achata para cima, como se enrolasse, em vez de atravessar o teto.
	animacao.tween_method(_enrolar, _parte, 1.0 if aberto else 0.0, dura)
	while animacao.is_running():
		await get_tree().physics_frame
		if not aberto and _alguem_embaixo():
			# Alguém passou por baixo: volta a subir.
			animacao.kill()
			aberto = true
			animacao = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			animacao.tween_method(_enrolar, _parte, 1.0, maxf(dura * (1.0 - _parte), 0.1))
	_movendo = false
	_passagem.enabled = aberto
	if aberto:
		abriu.emit()


func _alguem_embaixo() -> bool:
	for grupo: StringName in [&"jogador", &"zumbi"]:
		for no: Node in get_tree().get_nodes_in_group(grupo):
			var local: Vector3 = to_local((no as Node3D).global_position)
			if absf(local.x) < tamanho.x * 0.5 and absf(local.z) < 0.42 and absf(local.y) < 1.0:
				return true
	return false


func _enrolar(parte: float) -> void:
	_parte = parte
	_folha.tamanho.y = maxf(tamanho.y * (1.0 - parte), 0.12)
	_folha.position.y = tamanho.y - _folha.tamanho.y
