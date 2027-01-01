@abstract
class_name Alvo
extends CharacterBody3D
## Corpo que pode ser ferido: zumbi ou gente. Tiro, golpe, fogo e carro só conhecem isto.
##
## Também sabe achar o caminho até um lugar pelo mapa de navegação.

enum Parte {CABECA, TRONCO, PERNAS}

const GRAVIDADE: float = 18.0
## Camadas do mapa de navegação: 1 = livre, 2 = porta fechada que dá para abrir ou arrombar.
const CAMINHO_LIVRE: int = 1
const CAMINHO_COM_PORTAS: int = 3
## Só os mortos que caçam passam por janelas.
const SO_JANELAS: int = 4
const CAMINHO_POR_TUDO: int = 7

var _corpo: CorpoArticulado
## O lugar aonde volta quando não tem o que fazer.
var _casa: Vector3
## Jogado por um carro: voa, quica e rola até parar.
var _jogado: bool = false
var _rolagem: float = 0.0
var _giro_no_ar: float = 0.0
var _destino: Vector3
var _rota: PackedVector3Array = []
var _passo: int = 0
var _tempo_rota: float = 0.0
var _fim_da_rota: Vector3 = Vector3.INF


@abstract func morto() -> bool


## quem é o responsável pelo golpe: o jogador, outra pessoa, ou null.
@abstract func levar_golpe(dano: float, arma: DadosArma, de_onde: Vector3, parte: Parte = Parte.TRONCO, quem: Node3D = null) -> void


## Um carro passou por cima. dano já vem da rapidez dele, e impulso é a velocidade.
@abstract func atropelar(dano: float, de_onde: Vector3, impulso: Vector3) -> void


## De costas e sem desconfiar: dá para acabar com ele em silêncio.
@abstract func desprevenido(de_onde: Vector3) -> bool


## 0 de pé, 1 deitado.
@abstract func quanto_caido() -> float


## Que parte do dano passa ali: 1 = tudo.
@abstract func passa(parte: Parte) -> float


## Está rente ao chão, caído ou rastejando?
@abstract func no_chao() -> bool


## ponto é o lugar da pele que o golpe acertou, no mundo.
func abrir_ferida(ponto: Vector3, parte: Parte, forca: float) -> void:
	_corpo.abrir_ferida(ponto, parte, forca)


func ponto_da_cabeca() -> Vector3:
	return _corpo.ponto_da_cabeca()


## Cada parte que um tiro pode acertar: [parte, de, até, raio], no mundo.
func volumes() -> Array[Array]:
	var cabeca: Vector3 = _corpo.ponto_da_cabeca()
	var lista: Array[Array] = [
		[Parte.CABECA, cabeca - Vector3.UP * 0.02, cabeca + Vector3.UP * 0.03, 0.115],
		[Parte.TRONCO, _corpo.ponto_do_osso("quadril"), _corpo.ponto_do_osso("pescoco"), 0.185],
	]
	for l: String in EsqueletoHumano.LADOS:
		lista.append([Parte.PERNAS, _corpo.ponto_do_osso("coxa_" + l), _corpo.ponto_do_osso("canela_" + l), 0.095])
		lista.append([Parte.PERNAS, _corpo.ponto_do_osso("canela_" + l), _corpo.ponto_do_osso("pe_" + l), 0.075])
	return lista


# --- Atropelado --------------------------------------------------------------

## O para-choque o joga de lado, para fora do caminho, e ele vai rolando no comprido do próprio corpo.
func _ser_jogado(de_onde: Vector3, impulso: Vector3) -> void:
	impulso.y = 0.0
	var forca: float = impulso.length()
	if forca < 3.0:
		return
	var frente: Vector3 = impulso / forca
	var de_lado: Vector3 = Vector3(-frente.z, 0.0, frente.x)
	var desvio: float = (global_position - de_onde).dot(de_lado)
	var lado: float = signf(desvio) if absf(desvio) > 0.12 else (1.0 if randf() < 0.5 else -1.0)
	var voa: Vector3 = frente * forca * 0.8 + de_lado * lado * (3.4 + forca * 0.24) + Vector3.UP * minf(2.4 + forca * 0.17, 5.2)
	set_physics_process(true)
	if _corpo.solto() != null:
		_corpo.solto().lancar(voa, frente * -lado * clampf(forca * 0.55, 3.0, 8.0) + Vector3.UP * randf_range(-2.0, 2.0))
		return
	velocity = voa
	# Deitado ao longo da pista, rolar é ir para o lado.
	rotation.y = atan2(-frente.x, -frente.z) + lado * randf_range(0.1, 0.5)
	_jogado = true
	_rolagem = 0.0
	_giro_no_ar = -lado * clampf(forca * 0.75, 4.0, 11.0)


func _voar(delta: float) -> void:
	velocity.y -= GRAVIDADE * 0.8 * delta
	var anda: Vector3 = velocity * delta
	var meio: Vector3 = global_position + Vector3.UP * 0.35
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var parede: Vector3 = Vector3(anda.x, 0.0, anda.z)
	var batida: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(meio, meio + parede + parede.normalized() * 0.4, 1))
	if not batida.is_empty() and (batida[&"normal"] as Vector3).y < 0.5:
		# Contra a parede o corpo para e escorrega até o chão.
		velocity = velocity.bounce(batida[&"normal"] as Vector3) * Vector3(0.15, 1.0, 0.15)
		anda = velocity * delta
	global_position += anda
	_rolagem += _giro_no_ar * delta
	var chao: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 0.06, 1))
	if chao.is_empty() or (velocity.y > 0.0 and global_position.y > (chao[&"position"] as Vector3).y + 0.01):
		if global_position.y < -20.0:
			_jogado = false
		return
	global_position.y = (chao[&"position"] as Vector3).y
	if velocity.y < -1.5:
		Sons.tocar_em(&"corpo_cai", global_position, clampf(-velocity.y - 5.0, -8.0, 2.0))
	velocity.y = -velocity.y * 0.22 if velocity.y < -2.0 else 0.0
	var no_chao: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 11.0 * delta)
	velocity.x = no_chao.x
	velocity.z = no_chao.z
	# No chão ele rola conforme desliza, e termina de costas ou de bruços, nunca de quina.
	_giro_no_ar = signf(_giro_no_ar) * minf(absf(_giro_no_ar), no_chao.length() * 2.6)
	if no_chao.length() < 0.35:
		_giro_no_ar = 0.0
		var pousa: float = roundf(_rolagem / PI) * PI
		_rolagem = move_toward(_rolagem, pousa, delta * 5.0)
		velocity = Vector3.ZERO
		if is_equal_approx(_rolagem, pousa):
			_jogado = false
			_casa = global_position


## Quanto o corpo rolou no comprido, em radianos. Volta a zero quando ele se levanta.
func rolagem() -> float:
	return _rolagem


## Altura do corpo jogado acima do chão (m).
func altura_do_voo() -> float:
	if _corpo != null and _corpo.solto() != null:
		return maxf(_corpo.solto().meio().y - global_position.y - 0.15, 0.0)
	return maxf(global_position.y - PlantaCidade.altura(global_position), 0.0) if _jogado else 0.0


func sendo_jogado() -> bool:
	return _jogado


# --- Caminho -----------------------------------------------------------------

func _falta(lugar: Vector3) -> float:
	return Vector2(lugar.x - global_position.x, lugar.z - global_position.z).length()


## O caminho acabou antes do destino: porta trancada ou lugar fora do mapa.
func _sem_saida() -> bool:
	return not _rota.is_empty() and _passo >= _rota.size() and _rota[-1].distance_to(_destino) > 1.3


## Próximo ponto do caminho até o destino, contornando paredes quando há mapa de navegação.
func _proximo_ponto(delta: float, camadas: int) -> Vector3:
	_tempo_rota -= delta
	if _tempo_rota <= 0.0 or _fim_da_rota.distance_to(_destino) > 0.8:
		# Entre duas entradas parecidas, quem recalcula demais fica indo e voltando.
		_tempo_rota = randf_range(0.6, 1.0) * (3.0 if camadas == CAMINHO_POR_TUDO else 1.0)
		_fim_da_rota = _destino
		_rota = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, _destino, true, camadas)
		_passo = 1
		# Quem já está no vão da porta não volta para o começo dela.
		while _passo + 1 < _rota.size() and _falta(_rota[_passo + 1]) < _rota[_passo].distance_to(_rota[_passo + 1]):
			_passo += 1
	while _passo < _rota.size() and _falta(_rota[_passo]) < 0.35:
		_passo += 1
	if _rota.is_empty():
		return _destino
	if _passo < _rota.size():
		return _rota[_passo]
	return global_position if _sem_saida() else _destino
