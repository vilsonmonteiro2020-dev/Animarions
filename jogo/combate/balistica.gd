class_name Balistica
extends RefCounted
## O caminho de cada projétil: sai do olho, com o espalhamento da arma, e para no primeiro obstáculo.
##
## Zumbis e gente são testados pelas partes do corpo (cabeça, tronco e pernas), e não pela cápsula de andar.

const MUNDO: int = 1 | 16
## Longe do alcance da arma o projétil ainda fere, mas perde força.
const FORCA_LONGE: float = 0.35


## O projétil de outra pessoa tira menos do jogador: dois ou três tiros não podem acabar com a partida.
const NO_JOGADOR: float = 0.38
## Chance de um tiro na lataria chegar a quem dirige.
const ATRAVES_DO_CARRO: float = 0.2


class Acerto:
	## Zumbi ou pessoa. null = o jogador.
	var alvo: Alvo
	var jogador: Jogador
	var parte: Alvo.Parte
	var ponto: Vector3
	var distancia: float


static func do_jogador(jogador: Jogador, pilha: PilhaItem, espalha: float) -> void:
	var olhos: Vector3 = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	disparar(jogador, olhos, _mira(jogador, olhos), pilha, espalha)
	EfeitosTiro.de(jogador).capsula(olhos, Basis(Vector3.UP, jogador.camera.guinada), pilha.item.arma as DadosArmaFogo)


## Dispara um tiro inteiro (um projétil ou vários chumbos) e aplica o dano.
static func disparar(quem: CollisionObject3D, olhos: Vector3, mira: Basis, pilha: PilhaItem, espalha: float) -> void:
	var dados: DadosArmaFogo = pilha.item.arma
	var efeitos: EfeitosTiro = EfeitosTiro.de(quem)
	var somas: Dictionary[Node3D, float] = {}
	var piores: Dictionary[Node3D, Acerto] = {}
	for chumbo: int in dados.chumbos:
		var desvio: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * tan(espalha)
		var rumo: Vector3 = (mira * Vector3(desvio.x, desvio.y, -1.0)).normalized()
		var fim: float = dados.alcance_do_tiro * 1.6
		var parede: Dictionary = quem.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(olhos, olhos + rumo * fim, MUNDO, [quem.get_rid()]))
		if not parede.is_empty():
			fim = olhos.distance_to(parede[&"position"] as Vector3)
		var acertos: Array[Acerto] = _no_caminho(quem, olhos, rumo, fim)
		for i: int in mini(acertos.size(), dados.atravessa):
			var acerto: Acerto = acertos[i]
			var dano: float = dados.dano * _fator_da_parte(dados, acerto.parte) * (0.6 if i > 0 else 1.0)
			dano *= lerpf(1.0, FORCA_LONGE, clampf((acerto.distancia - dados.alcance_do_tiro * 0.5) / dados.alcance_do_tiro, 0.0, 1.0))
			var corpo: Node3D = acerto.alvo if acerto.alvo != null else acerto.jogador
			somas[corpo] = (somas.get(corpo, 0.0) as float) + dano
			var pior: Acerto = piores.get(corpo)
			if pior == null or acerto.parte < pior.parte:
				piores[corpo] = acerto
			if chumbo < 4 and acerto.alvo != null:
				Sangue.de(quem).jorrar(acerto.ponto, rumo * 0.9 + Vector3.UP * 0.3, 0.9 if dados.chumbos == 1 else 0.4)
		if acertos.size() < dados.atravessa and not parede.is_empty():
			efeitos.bater(parede[&"position"] as Vector3, parede[&"normal"] as Vector3, parede[&"collider"] as Node3D)
			var carro: VeiculoVivo = parede[&"collider"] as VeiculoVivo
			if carro != null and carro.motorista != null and quem != carro.motorista and randf() < ATRAVES_DO_CARRO:
				carro.motorista.levar_tiro(dados.dano * NO_JOGADOR * 0.6, Alvo.Parte.TRONCO, quem.global_position)
	for corpo: Node3D in somas:
		var acerto: Acerto = piores[corpo]
		if acerto.jogador != null:
			acerto.jogador.levar_tiro(somas[corpo] * NO_JOGADOR, acerto.parte, quem.global_position)
			continue
		acerto.alvo.abrir_ferida(acerto.ponto, acerto.parte, 0.55 if dados.chumbos == 1 else 1.0)
		acerto.alvo.levar_golpe(somas[corpo], dados, quem.global_position, acerto.parte, quem)
		Sons.tocar_em(&"golpe_corpo", acerto.ponto, -4.0)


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


static func _fator_da_parte(dados: DadosArmaFogo, parte: Alvo.Parte) -> float:
	match parte:
		Alvo.Parte.CABECA:
			return dados.na_cabeca
		Alvo.Parte.PERNAS:
			return 0.6
	return 1.0


## Quem está na linha do tiro, do mais perto ao mais longe. Pessoas do mesmo grupo não se acertam.
static func _no_caminho(quem: Node3D, de: Vector3, rumo: Vector3, fim: float) -> Array[Acerto]:
	var lista: Array[Acerto] = []
	var pessoa: Humano = quem as Humano
	for no: Node in quem.get_tree().get_nodes_in_group(&"alvo"):
		var alvo: Alvo = no
		if alvo == quem or alvo.morto() or not alvo.is_visible_in_tree():
			continue
		if pessoa != null and alvo is Humano and (alvo as Humano).dados.grupo == pessoa.dados.grupo:
			continue
		# Descarta logo quem está longe da linha.
		var ate: Vector3 = alvo.global_position + Vector3.UP * 0.9 - de
		if ate.dot(rumo) < -1.0 or ate.cross(rumo).length() > 1.6:
			continue
		var acerto: Acerto = no_corpo(alvo, de, rumo)
		if acerto != null and acerto.distancia < fim:
			lista.append(acerto)
	if pessoa != null:
		var acerto: Acerto = _no_jogador(pessoa.jogador, de, rumo)
		if acerto != null and acerto.distancia < fim:
			lista.append(acerto)
	lista.sort_custom(func(a: Acerto, b: Acerto) -> bool: return a.distancia < b.distancia)
	return lista


## Em que parte do corpo a reta entra primeiro, ou null.
static func no_corpo(alvo: Alvo, de: Vector3, rumo: Vector3) -> Acerto:
	var melhor: Acerto = _nos_volumes(alvo.volumes(), de, rumo)
	if melhor != null:
		melhor.alvo = alvo
	return melhor


static func _no_jogador(jogador: Jogador, de: Vector3, rumo: Vector3) -> Acerto:
	if jogador == null or jogador.sobrevivencia.morto() or jogador.dirigindo != null or jogador.escondido != null:
		return null
	var pes: Vector3 = jogador.global_position
	var olhos: float = jogador.altura_dos_olhos()
	var melhor: Acerto = _nos_volumes([
		[Alvo.Parte.CABECA, pes + Vector3.UP * olhos, pes + Vector3.UP * (olhos + 0.06), 0.12],
		[Alvo.Parte.TRONCO, pes + Vector3.UP * olhos * 0.55, pes + Vector3.UP * olhos * 0.88, 0.2],
		[Alvo.Parte.PERNAS, pes + Vector3.UP * 0.1, pes + Vector3.UP * olhos * 0.52, 0.15],
	], de, rumo)
	if melhor != null:
		melhor.jogador = jogador
	return melhor


static func _nos_volumes(volumes: Array[Array], de: Vector3, rumo: Vector3) -> Acerto:
	var melhor: Acerto = null
	for volume: Array in volumes:
		var raio: float = volume[3]
		var perto: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			de, de + rumo * 300.0, volume[1] as Vector3, volume[2] as Vector3)
		var longe: float = perto[0].distance_to(perto[1])
		if longe > raio:
			continue
		var distancia: float = de.distance_to(perto[0]) - sqrt(raio * raio - longe * longe)
		if melhor == null or distancia < melhor.distancia:
			melhor = Acerto.new()
			melhor.parte = volume[0]
			melhor.distancia = distancia
			melhor.ponto = de + rumo * distancia
	return melhor
