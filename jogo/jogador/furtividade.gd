class_name Furtividade
extends Node
## Quanto o jogador aparece: luz no lugar, postura e movimento. Também resume quem já desconfia.

const INTERVALO: float = 0.2
const LUZ_MINIMA: float = 0.12
const FATOR_AGACHADO: float = 0.55
## No meio do milho alto: de pé e abaixado.
const NO_MILHO: Vector2 = Vector2(0.6, 0.18)

## 0 = breu, 1 = bem iluminado.
var luz: float = 1.0
## Maior desconfiança entre os zumbis por perto, de 0 a 1.
var suspeita: float = 0.0
var cacado: bool = false
## Quanto as plantas em volta escondem, de 0 a 1.
var coberto: float = 0.0

var _espera: float = 0.0

@onready var _jogador: Jogador = get_parent()


func _physics_process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0:
		return
	_espera = INTERVALO
	# Lanterna acesa entrega quem a segura.
	luz = maxf(_medir_luz(), 0.75 if _jogador.tiro.lanterna_acesa() else 0.0)
	# Só o mapa aberto tem roça.
	coberto = PlantaCidade.escondido_no_milho(_jogador.global_position) if get_tree().get_first_node_in_group(&"clima") is ClimaCidade else 0.0
	suspeita = 0.0
	cacado = false
	for no: Node in get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		if zumbi.can_process() and not zumbi.morto() and zumbi.presa == null:
			suspeita = maxf(suspeita, zumbi.suspeita)
			cacado = cacado or zumbi.cacando()


## Multiplica o alcance da visão de quem procura. 1 = de pé e na claridade.
func visibilidade() -> float:
	var valor: float = lerpf(0.35, 1.0, luz)
	if _jogador.dirigindo != null:
		# Encolhido em um carro desligado quase ninguém repara; andando ou de farol aceso, todos.
		var carro: VeiculoVivo = _jogador.dirigindo
		return 1.2 if carro.ligado or carro.farol or absf(carro.rapidez) > 1.0 else valor * 0.4
	if _jogador.agachado:
		valor *= FATOR_AGACHADO
	valor *= lerpf(1.0, NO_MILHO.y if _jogador.agachado else NO_MILHO.x, coberto)
	return valor * (1.15 if _jogador.correndo else 1.0)


func _medir_luz() -> float:
	var ponto: Vector3 = _jogador.global_position + Vector3.UP * 1.0
	var total: float = LUZ_MINIMA
	var clima: Clima = get_tree().get_first_node_in_group(&"clima") as Clima
	if clima == null:
		return 1.0
	total += clima.fora * clima.claridade()
	var postes: LuzesDaRua = get_tree().get_first_node_in_group(&"luzes_da_rua") as LuzesDaRua
	if postes != null:
		total += clima.fora * postes.clareia(ponto)
	var espaco: PhysicsDirectSpaceState3D = _jogador.get_world_3d().direct_space_state
	for no: Node in get_tree().get_nodes_in_group(&"lampadas"):
		var clareia: float = (no as Lampada).clareia(ponto)
		if clareia < 0.03 or total >= 1.0:
			continue
		var de: Vector3 = (no as Lampada).global_position + Vector3.DOWN * 0.3
		if espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ponto, 1)).is_empty():
			total += clareia
	return clampf(total, 0.0, 1.0)
