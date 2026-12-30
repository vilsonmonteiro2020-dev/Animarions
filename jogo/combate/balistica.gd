class_name Balistica
extends RefCounted
## O caminho de cada projétil: sai do olho, com o espalhamento da arma, e para no primeiro obstáculo.
##
## Zumbis são testados pelas partes do corpo (cabeça, tronco e pernas), e não pela cápsula de andar.

const MUNDO: int = 1 | 16
## Longe do alcance da arma o projétil ainda fere, mas perde força.
const FORCA_LONGE: float = 0.35


class Acerto:
	var zumbi: Zumbi
	var parte: Zumbi.Parte
	var ponto: Vector3
	var distancia: float


## Dispara um tiro inteiro (um projétil ou vários chumbos) e aplica o dano.
static func disparar(jogador: Jogador, pilha: PilhaItem, espalha: float) -> void:
	var dados: DadosArmaFogo = pilha.item.arma
	var olhos: Vector3 = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	var mira: Basis = _mira(jogador, olhos)
	var efeitos: EfeitosTiro = EfeitosTiro.de(jogador)
	var somas: Dictionary[Zumbi, float] = {}
	var piores: Dictionary[Zumbi, Acerto] = {}
	for chumbo: int in dados.chumbos:
		var desvio: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * tan(espalha)
		var rumo: Vector3 = (mira * Vector3(desvio.x, desvio.y, -1.0)).normalized()
		var fim: float = dados.alcance_do_tiro * 1.6
		var parede: Dictionary = jogador.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(olhos, olhos + rumo * fim, MUNDO, [jogador.get_rid()]))
		if not parede.is_empty():
			fim = olhos.distance_to(parede[&"position"] as Vector3)
		var acertos: Array[Acerto] = _no_caminho(jogador, olhos, rumo, fim)
		for i: int in mini(acertos.size(), dados.atravessa):
			var acerto: Acerto = acertos[i]
			var dano: float = dados.dano * _fator_da_parte(dados, acerto.parte) * (0.6 if i > 0 else 1.0)
			dano *= lerpf(1.0, FORCA_LONGE, clampf((acerto.distancia - dados.alcance_do_tiro * 0.5) / dados.alcance_do_tiro, 0.0, 1.0))
			somas[acerto.zumbi] = (somas.get(acerto.zumbi, 0.0) as float) + dano
			var pior: Acerto = piores.get(acerto.zumbi)
			if pior == null or acerto.parte < pior.parte:
				piores[acerto.zumbi] = acerto
			if chumbo < 4:
				Sangue.de(jogador).jorrar(acerto.ponto, rumo * 0.9 + Vector3.UP * 0.3, 0.9 if dados.chumbos == 1 else 0.4)
		if acertos.size() < dados.atravessa and not parede.is_empty():
			efeitos.bater(parede[&"position"] as Vector3, parede[&"normal"] as Vector3, parede[&"collider"] as Node3D)
	for zumbi: Zumbi in somas:
		var acerto: Acerto = piores[zumbi]
		zumbi.abrir_ferida(acerto.ponto, acerto.parte, 0.55 if dados.chumbos == 1 else 1.0)
		zumbi.levar_golpe(somas[zumbi], dados, jogador.global_position, acerto.parte)
		Sons.tocar_em(&"golpe_corpo", acerto.ponto, -4.0)
	efeitos.capsula(jogador, dados)


## Em terceira pessoa a câmera fica ao lado: o tiro vai para onde o centro da tela aponta.
static func _mira(jogador: Jogador, olhos: Vector3) -> Basis:
	var giro: Basis = Basis.from_euler(Vector3(jogador.camera.inclinacao, jogador.camera.guinada, 0.0))
	if jogador.camera.em_primeira_pessoa():
		return giro
	var frente: Vector3 = -giro.z
	var de: Vector3 = jogador.camera.global_position
	de += frente * maxf((olhos - de).dot(frente), 0.0)
	var alvo: Vector3 = de + frente * 80.0
	var batida: Dictionary = jogador.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(de, alvo, MUNDO, [jogador.get_rid()]))
	if not batida.is_empty():
		alvo = batida[&"position"]
	for acerto: Acerto in _no_caminho(jogador, de, frente, de.distance_to(alvo)):
		alvo = acerto.ponto
		break
	return Basis.looking_at(alvo - olhos) if alvo.distance_to(olhos) > 0.5 else giro


static func _fator_da_parte(dados: DadosArmaFogo, parte: Zumbi.Parte) -> float:
	match parte:
		Zumbi.Parte.CABECA:
			return dados.na_cabeca
		Zumbi.Parte.PERNAS:
			return 0.6
	return 1.0


static func _no_caminho(jogador: Jogador, de: Vector3, rumo: Vector3, fim: float) -> Array[Acerto]:
	var lista: Array[Acerto] = []
	for no: Node in jogador.get_tree().get_nodes_in_group(&"zumbi"):
		var zumbi: Zumbi = no
		if zumbi.morto() or not zumbi.is_visible_in_tree():
			continue
		# Descarta logo quem está longe da linha.
		var ate: Vector3 = zumbi.global_position + Vector3.UP * 0.9 - de
		if ate.dot(rumo) < -1.0 or ate.cross(rumo).length() > 1.6:
			continue
		var acerto: Acerto = no_corpo(zumbi, de, rumo)
		if acerto != null and acerto.distancia < fim:
			lista.append(acerto)
	lista.sort_custom(func(a: Acerto, b: Acerto) -> bool: return a.distancia < b.distancia)
	return lista


## Em que parte do corpo a reta entra primeiro, ou null.
static func no_corpo(zumbi: Zumbi, de: Vector3, rumo: Vector3) -> Acerto:
	var melhor: Acerto = null
	for volume: Array in zumbi.volumes():
		var a: Vector3 = volume[1]
		var b: Vector3 = volume[2]
		var raio: float = volume[3]
		var perto: PackedVector3Array = Geometry3D.get_closest_points_between_segments(de, de + rumo * 300.0, a, b)
		var longe: float = perto[0].distance_to(perto[1])
		if longe > raio:
			continue
		var distancia: float = de.distance_to(perto[0]) - sqrt(raio * raio - longe * longe)
		if melhor == null or distancia < melhor.distancia:
			melhor = Acerto.new()
			melhor.zumbi = zumbi
			melhor.parte = volume[0]
			melhor.distancia = distancia
			melhor.ponto = de + rumo * distancia
	return melhor
