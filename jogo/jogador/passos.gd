class_name Passos
extends Node
## Som e barulho de cada pisada, conforme o piso e o jeito de andar.

enum Piso {AZULEJO, CONCRETO, LAMA, MATO, AGUA, MADEIRA}

const SONS: Array[StringName] = [&"passo_azulejo", &"passo_concreto", &"passo_lama", &"passo_mato", &"passo_agua", &"passo_madeira"]
## Quanto cada piso aumenta ou diminui o barulho.
const FATOR: Array[float] = [1.1, 1.0, 0.85, 1.25, 1.35, 1.15]
const FATOR_VIDRO: float = 2.2
const PASSADA_ANDANDO: float = 0.78
const PASSADA_CORRENDO: float = 1.15
const PASSADA_AGACHADO: float = 0.62

## Até onde se ouve, em metros, no concreto.
@export var alcance_andando: float = 5.5
@export var alcance_correndo: float = 14.0
@export var alcance_agachado: float = 1.3

var piso: Piso = Piso.CONCRETO
## Alcance do último passo, para a tela e os testes.
var ultimo_alcance: float = 0.0

var _andado: float = 0.0

@onready var _jogador: Jogador = get_parent()


func _physics_process(delta: float) -> void:
	if not _jogador.is_on_floor():
		return
	_andado += _jogador.velocidade_no_chao() * delta
	var passada: float = PASSADA_ANDANDO
	if _jogador.agachado:
		passada = PASSADA_AGACHADO
	elif _jogador.correndo:
		passada = PASSADA_CORRENDO
	if _andado >= passada:
		_andado = 0.0
		pisar()


func pisar() -> void:
	piso = _descobrir_piso()
	var alcance: float = alcance_andando
	var volume: float = -15.0
	if _jogador.agachado:
		alcance = alcance_agachado
		volume = -27.0
	elif _jogador.correndo:
		alcance = alcance_correndo
		volume = -8.0
	alcance *= FATOR[piso] * (1.0 + _jogador.inventario.barulho_do_traje())
	Sons.tocar(SONS[piso], volume)
	if _no_vidro():
		alcance *= FATOR_VIDRO
		Sons.tocar(&"vidro", volume)
	ultimo_alcance = alcance
	Barulho.fazer(_jogador.global_position, alcance, _jogador)


func cair(rapidez: float) -> void:
	Sons.tocar(SONS[_descobrir_piso()], -4.0)
	Barulho.fazer(_jogador.global_position, rapidez * 1.4, _jogador)


func _descobrir_piso() -> Piso:
	var de: Vector3 = _jogador.global_position + Vector3.UP * 0.3
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 0.8, 1)
	var batida: Dictionary = _jogador.get_world_3d().direct_space_state.intersect_ray(raio)
	if batida.is_empty():
		return piso
	if batida[&"collider"] is Terreno:
		return Piso.LAMA if (batida[&"collider"] as Terreno).perto_da_estrada(_jogador.global_position) else Piso.MATO
	var chao: Object = batida[&"collider"]
	if chao.has_meta(&"piso"):
		return chao.get_meta(&"piso")
	if chao.has_meta(&"quarteirao"):
		return PlantaCidade.piso_em(_jogador.global_position)
	if batida[&"collider"] is Bloco:
		var nome: String = (batida[&"collider"] as Bloco).material.resource_path.get_file().get_basename()
		if nome == "chao_molhado":
			return Piso.AGUA
		if nome.begins_with("piso") or nome.begins_with("azulejo"):
			return Piso.AZULEJO
		if nome.begins_with("madeira"):
			return Piso.MADEIRA
	return Piso.CONCRETO


func _no_vidro() -> bool:
	for no: Node in get_tree().get_nodes_in_group(&"vidro"):
		if (no as VidroQuebrado).cobre(_jogador.global_position):
			return true
	return false
