class_name Janela
extends Interagivel
## Janela por onde se passa. A origem é o meio do peitoril e +Z aponta para a rua.
##
## Vidro se quebra com o braço na hora de pular. Com tábuas pregadas, é preciso arrancá-las antes.
## O desenho e a colisão do vidro são do BlocoCidade; aqui fica só o que o jogador faz.

const PUXOES: int = 3
## Até onde se ouve o vidro e as tábuas (m).
const BARULHO_VIDRO: float = 16.0
const BARULHO_TABUA: float = 9.0
const BARULHO_PULO: float = 4.0
## Distâncias da parede em que se tenta pôr os pés, da mais curta à mais longa (m).
const POUSOS: Array[float] = [0.55, 0.7, 0.9, 1.15]
## Com um móvel bem em frente, cai-se um pouco para o lado (m).
const DESVIOS: Array[float] = [0.0, 0.3, -0.3, 0.55, -0.55]
## Folga de cada lado do corpo (m).
const OMBROS: float = 0.42
const FUNDURA_MAXIMA: float = 6.0

var largura: float = 1.3
var alto: float = 1.15
## Altura do peitoril acima do piso de dentro.
var peitoril: float = 0.95
var pregada: bool = false
var aberta: bool = false
## Tira o vidro e as tábuas da casa e anota na memória da partida. Quem cria a janela diz como.
var ao_abrir: Callable = Callable()

var _puxoes: int = 0


func _ready() -> void:
	add_to_group(&"janelas")
	foco = Vector3(0.0, minf(alto * 0.4, 0.5), 0.0)


func texto_acao(jogador: Jogador) -> StringName:
	if not _alcanca(jogador):
		return &""
	return &"ACAO_ARRANCAR_TABUAS" if pregada and not aberta else &"ACAO_PULAR_JANELA"


func interagir(jogador: Jogador) -> void:
	if not _alcanca(jogador):
		return
	if pregada and not aberta:
		_arrancar(jogador)
		return
	var pouso: Vector3 = achar_pouso(jogador)
	if pouso == Vector3.INF:
		jogador.aviso.emit(&"AVISO_JANELA_OBSTRUIDA")
		return
	jogador.salto.comecar(self, travessia(jogador), pouso)


## O peitoril tem de estar entre o joelho e o peito de quem quer passar.
func _alcanca(jogador: Jogador) -> bool:
	var sobe: float = global_position.y - jogador.global_position.y
	# De cima de um móvel baixo também se passa.
	return sobe > -0.35 and sobe < 1.45 and jogador.is_on_floor() and jogador.dirigindo == null


## O ponto do peitoril por onde este jogador passa: o mais perto dele, longe dos cantos e dos caixilhos.
func travessia(jogador: Jogador) -> Vector3:
	var aqui: Vector3 = global_transform.affine_inverse() * jogador.global_position
	var folhas: int = maxi(int(largura / 1.6), 1) if largura > 2.4 else 1
	var folha: float = largura / folhas
	var qual: float = clampf(floorf((aqui.x + largura * 0.5) / folha), 0.0, folhas - 1.0)
	var meio: float = -largura * 0.5 + (qual + 0.5) * folha
	var folga: float = maxf(folha * 0.5 - OMBROS, 0.0)
	return global_transform * Vector3(clampf(aqui.x, meio - folga, meio + folga), 0.0, 0.0)


## De que lado está quem olha: 1 na rua, -1 dentro de casa.
func lado_de(ponto: Vector3) -> float:
	return 1.0 if (global_transform.affine_inverse() * ponto).z >= 0.0 else -1.0


## Onde os pés param do outro lado, ou INF se móveis ou paredes não deixam.
func achar_pouso(jogador: Jogador) -> Vector3:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var meio: Vector3 = travessia(jogador)
	var rumo: Vector3 = global_basis.z.normalized() * -lado_de(jogador.global_position)
	var corpo: CapsuleShape3D = CapsuleShape3D.new()
	corpo.radius = 0.27
	corpo.height = jogador.dados.altura_agachado
	var de_lado: Vector3 = global_basis.x.normalized()
	for vez: int in POUSOS.size() * DESVIOS.size():
		var longe: float = POUSOS[vez % POUSOS.size()]
		var alto_dele: Vector3 = meio + rumo * longe + de_lado * DESVIOS[vez / POUSOS.size()] + Vector3.UP * 0.45
		var desce: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			alto_dele, alto_dele + Vector3.DOWN * FUNDURA_MAXIMA, jogador.collision_mask, [jogador.get_rid()])
		var chao: Dictionary = espaco.intersect_ray(desce)
		if chao.is_empty() or (chao[&"normal"] as Vector3).y < 0.6:
			continue
		var pes: Vector3 = chao[&"position"]
		# Em cima de um móvel alto a cabeça bateria no teto da janela.
		if pes.y > meio.y + 0.12:
			continue
		var cabe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		cabe.shape = corpo
		cabe.transform = Transform3D(Basis.IDENTITY, pes + Vector3.UP * (corpo.height * 0.5 + 0.06))
		cabe.collision_mask = jogador.collision_mask
		cabe.exclude = [jogador.get_rid()]
		if espaco.intersect_shape(cabe, 1).is_empty():
			return pes
	return Vector3.INF


## Cada puxão solta um prego; no último a tábua cai e leva o vidro junto.
func _arrancar(jogador: Jogador) -> void:
	_puxoes += 1
	Sons.tocar_em(&"batida_porta", ponto_foco(), -5.0)
	Barulho.fazer(global_position, BARULHO_TABUA, jogador)
	jogador.camera.tranco(Vector2(-0.02, 0.015))
	Entrada.vibrar(70, 0.6)
	if _puxoes < PUXOES:
		return
	jogador.aviso.emit(&"AVISO_TABUAS_SOLTAS")
	abrir(jogador)


func abrir(quem: Node3D) -> void:
	if aberta:
		return
	aberta = true
	Sons.tocar_em(&"janela_quebra", ponto_foco(), 0.0)
	Barulho.fazer(global_position, BARULHO_VIDRO, quem)
	if ao_abrir.is_valid():
		ao_abrir.call()
	_soltar_cacos(lado_de(quem.global_position))


## Os cacos voam para o lado oposto ao da pancada.
func _soltar_cacos(de: float) -> void:
	var cacos: Cacos = Cacos.new()
	add_child(cacos)
	cacos.soltar(largura, alto, -de)
