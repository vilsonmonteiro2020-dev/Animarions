class_name DetectorInteracao
extends Node
## Descobre qual objeto o jogador pode usar: perto, à frente e sem parede no meio.

signal foco_mudou(alvo: Interagivel)

const ALCANCE: float = 2.1
## No celular é difícil mirar em coisas pequenas, então o cone é largo.
const ANGULO_LATERAL: float = 0.6
## Olhar um pouco acima ou abaixo do objeto quase não atrapalha.
const PESO_VERTICAL: float = 0.35
const FOLGA_PAREDE: float = 0.35
const TICKS_ENTRE_BUSCAS: int = 4

var alvo: Interagivel
var texto: StringName = &""

@onready var _jogador: Jogador = get_parent()


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % TICKS_ENTRE_BUSCAS == 0:
		procurar()


func procurar() -> void:
	var novo: Interagivel = _jogador.escondido
	if _jogador.dirigindo != null:
		novo = _jogador.dirigindo.portas[0]
	elif novo == null and not _jogador.bloqueado and not _jogador.construindo and not _jogador.agarrao.ativo():
		novo = _melhor()
	var novo_texto: StringName = novo.texto_acao(_jogador) if novo != null else &""
	if novo != alvo or novo_texto != texto:
		alvo = novo
		texto = novo_texto
		foco_mudou.emit(alvo)


func _melhor() -> Interagivel:
	var olhos: Vector3 = _jogador.global_position + Vector3.UP * _jogador.altura_dos_olhos()
	var escolhido: Interagivel = null
	var menor: float = INF
	for no: Node in get_tree().get_nodes_in_group(&"interagivel"):
		var candidato: Interagivel = no
		var ponto: Vector3 = candidato.ponto_foco()
		var ate: Vector3 = ponto - olhos
		if ate.length_squared() > ALCANCE * ALCANCE or not candidato.is_visible_in_tree():
			continue
		var nota: float = _nota(ate)
		if (nota < menor and candidato.texto_acao(_jogador) != &""
				and _tem_visao(olhos, ponto, candidato)):
			menor = nota
			escolhido = candidato
	return escolhido


## Quanto menor, mais centralizado na visão. INF = fora do cone.
func _nota(ate: Vector3) -> float:
	var plano: Vector2 = Vector2(ate.x, ate.z)
	var lateral: float = 0.0
	if plano.length() > 0.45:
		lateral = absf(angle_difference(_jogador.camera.guinada, atan2(-ate.x, -ate.z)))
	if lateral > ANGULO_LATERAL:
		return INF
	var vertical: float = absf(atan2(ate.y, plano.length()) - _jogador.camera.inclinacao)
	return lateral + vertical * PESO_VERTICAL + ate.length() * 0.08


func _tem_visao(olhos: Vector3, ponto: Vector3, candidato: Interagivel) -> bool:
	var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		olhos, ponto, 1, [_jogador.get_rid()])
	var batida: Dictionary = _jogador.get_world_3d().direct_space_state.intersect_ray(raio)
	if batida.is_empty():
		return true
	var corpo: Node = batida[&"collider"]
	return (candidato.is_ancestor_of(corpo)
		or ponto.distance_to(batida[&"position"] as Vector3) < FOLGA_PAREDE)
