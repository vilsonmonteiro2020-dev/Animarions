class_name Cobertura
extends RefCounted
## Procura um lugar perto onde agachar esconde de um inimigo e levantar deixa atirar nele.
##
## Não há pontos marcados no mapa: carros, muros, pedras e quinas servem, e a escolha é feita com raios.

const OLHA: int = Balistica.MUNDO
const AGACHADO: float = 0.75
const EM_PE: float = 1.5
const VOLTAS: Array[float] = [2.5, 5.0, 8.5, 12.0]
const RUMOS: int = 9
const SAI_DE_LADO: float = 0.85


class Lugar:
	var onde: Vector3
	## Para onde sair para atirar. Igual a onde = basta levantar.
	var espia: Vector3


static func procurar(quem: Alvo, inimigo: Vector3, longe_de: Array[Vector3] = []) -> Lugar:
	var mapa: RID = quem.get_world_3d().navigation_map
	var aqui: Vector3 = quem.global_position
	var olho: Vector3 = inimigo + Vector3.UP * EM_PE
	var melhor: Lugar = null
	var menor: float = INF
	for raio: float in VOLTAS:
		var comeca: float = randf() * TAU
		for vez: int in RUMOS:
			var ponto: Vector3 = aqui + Vector3.FORWARD.rotated(Vector3.UP, comeca + vez * TAU / RUMOS) * raio
			ponto = _no_chao(quem, mapa, ponto)
			if ponto == Vector3.INF:
				continue
			var dali: float = ponto.distance_to(inimigo)
			if dali < 5.0 or longe_de.any(func(outro: Vector3) -> bool: return outro.distance_to(ponto) < 1.6):
				continue
			# Quanto anda, e se o caminho não chega perto demais do inimigo.
			var nota: float = ponto.distance_to(aqui) + absf(dali - 16.0) * 0.25
			if nota >= menor or livre(quem, olho, ponto + Vector3.UP * AGACHADO):
				continue
			var espia: Vector3 = _de_onde_atirar(quem, olho, ponto)
			if espia == Vector3.INF:
				continue
			menor = nota
			melhor = Lugar.new()
			melhor.onde = ponto
			melhor.espia = espia
		if melhor != null:
			return melhor
	return melhor


## Nada sólido entre os dois pontos?
static func livre(quem: Node3D, de: Vector3, ate: Vector3) -> bool:
	return quem.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, OLHA)).is_empty()


static func _de_onde_atirar(quem: Alvo, olho: Vector3, ponto: Vector3) -> Vector3:
	if livre(quem, olho, ponto + Vector3.UP * EM_PE):
		return ponto
	var lado: Vector3 = (olho - ponto).cross(Vector3.UP).normalized() * SAI_DE_LADO
	for tenta: Vector3 in [ponto + lado, ponto - lado]:
		if livre(quem, olho, tenta + Vector3.UP * EM_PE) and livre(quem, ponto + Vector3.UP * AGACHADO, tenta + Vector3.UP * AGACHADO):
			return tenta
	return Vector3.INF


## O chão de verdade ali perto. INF = parede, buraco ou fora do que está montado.
static func _no_chao(quem: Alvo, mapa: RID, ponto: Vector3) -> Vector3:
	var perto: Vector3 = NavigationServer3D.map_get_closest_point(mapa, ponto)
	if perto != Vector3.ZERO and Vector2(perto.x - ponto.x, perto.z - ponto.z).length() < 1.2:
		return perto
	var batida: Dictionary = quem.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(ponto + Vector3.UP * 1.6, ponto + Vector3.DOWN * 2.5, 1))
	if batida.is_empty() or (batida[&"normal"] as Vector3).y < 0.75:
		return Vector3.INF
	var chao: Vector3 = batida[&"position"]
	return chao if livre(quem, quem.global_position + Vector3.UP * 0.9, chao + Vector3.UP * 0.9) else Vector3.INF
