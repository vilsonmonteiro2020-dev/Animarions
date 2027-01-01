@abstract
class_name CorpoArticulado
extends Node3D
## O que o corpo de um zumbi e o de uma pessoa têm em comum: malha, esqueleto, feridas que sangram e
## quantas vezes por segundo a pose é calculada.

const PERTO: float = 14.0
## Mais longe que isto, a queda calculada basta (m).
const SOLTA_ATE: float = 34.0
## Da base do crânio ao meio do rosto.
const CENTRO_DA_CABECA: Vector3 = Vector3(0.0, 0.09, -0.03)

## Depois disso não se vê mais o corpo (m).
var some: float = 46.0

var _dono: Alvo
var _ossos: EsqueletoHumano
var _feridas: Feridas
var _tamanho: float = 1.0
var _pulos: int = 0
var _acumulado: float = 0.0
var _pinga: float = 0.0
var _empocou: bool = false
var _solto: CorpoSolto
## Já caiu com física: a pose no chão é a que ficou.
var _assentado: bool = false
var _golpe: Vector3 = Vector3.INF
var _forca_do_golpe: float = 0.0


## Calcula a pose deste instante.
@abstract func _animar(delta: float) -> void


func montar(dono: Alvo, pasta: String, aparencia: StringName, tamanho: float) -> void:
	_dono = dono
	var modelo: Node = (load(pasta + aparencia + ".glb") as PackedScene).instantiate()
	add_child(modelo)
	var pele: Array[MeshInstance3D] = []
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no as MeshInstance3D
		var cabelo: bool = malha.name == &"malha_cabelo"
		malha.material_override = load(pasta + aparencia + ("_cabelo.tres" if cabelo else ".tres")) as Material
		malha.visibility_range_end = some * (0.5 if cabelo else 1.0)
		# Celular: troca cedo pelas versões com menos triângulos.
		malha.lod_bias = 0.45
		if cabelo:
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			pele.append(malha)
		# O corpo se estica para fora da caixa medida em repouso.
		malha.extra_cull_margin = 0.8
	_ossos = EsqueletoHumano.new(modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_feridas = Feridas.new(_ossos.esqueleto, pele)
	_tamanho = tamanho
	scale = Vector3.ONE * _tamanho


## Marca a pele no osso mais perto do golpe. ponto está no mundo.
func abrir_ferida(ponto: Vector3, parte: Alvo.Parte, forca: float) -> void:
	_golpe = ponto
	_forca_do_golpe = forca
	var nome: String = "cabeca"
	if parte != Alvo.Parte.CABECA:
		var nomes: Array[String] = ["coluna2", "peito"]
		if parte == Alvo.Parte.PERNAS:
			nomes = ["coxa_L", "coxa_R"]
		var esqueleto: Skeleton3D = _ossos.esqueleto
		var menor: float = INF
		for candidato: String in nomes:
			var longe: float = (esqueleto.global_transform * esqueleto.get_bone_global_pose(_ossos.osso(candidato))).origin.distance_to(ponto)
			if longe < menor:
				menor = longe
				nome = candidato
	var osso: int = _ossos.osso(nome)
	var volta: Transform3D = (_ossos.esqueleto.get_bone_global_rest(osso)
		* (_ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(osso)).affine_inverse())
	var lugar: Vector3 = volta * ponto + Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.05), 0.0)
	_feridas.abrir(osso, lugar, lerpf(0.04, 0.085, clampf(forca, 0.0, 1.0)) * (0.62 if nome == "cabeca" else 1.0))
	_pinga = 0.12


## A ferida nova espirra em pulsos; depois só pinga. Morto, o sangue empoça embaixo dele.
func _sangrar(delta: float) -> void:
	if _feridas.lista.is_empty():
		return
	_feridas.atualizar(delta)
	var ferida: Feridas.Ferida = _feridas.lista.back()
	if _dono.morto() and not _empocou and _dono.quanto_caido() >= 1.0:
		_empocou = true
		Sangue.de(self).empocar(_feridas.ponto(ferida), randf_range(1.15, 1.6), 16.0)
	_pinga -= delta
	if _pinga > 0.0 or ferida.idade > 25.0 or _dono.quanto_caido() > 0.5:
		return
	var fresca: bool = ferida.idade < 2.6
	_pinga = randf_range(0.28, 0.42) if fresca else randf_range(0.7, 1.6)
	var lugar: Vector3 = _feridas.ponto(ferida)
	var fora: Vector3 = (lugar - global_position) * Vector3(1.0, 0.0, 1.0)
	fora = fora.normalized() if fora.length() > 0.02 else -global_basis.z
	for i: int in (3 if fresca else 1):
		Sangue.de(self).pingar(lugar + fora * 0.03, randf_range(0.004, 0.008), fora * (randf_range(0.5, 1.3) if fresca else 0.1)
			+ Vector3.UP * (0.5 if fresca else 0.0))


## Morreu: larga o corpo na física. Devolve falso se não couber mais um; aí vale a queda calculada.
func soltar(de_onde: Vector3, rapidez: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _solto != null or _assentado or not CorpoSolto.cabe() or not Configuracoes.obter_bool(&"corpos_soltos") \
			or camera == null or camera.global_position.distance_to(global_position) > SOLTA_ATE:
		return false
	var rumo: Vector3 = global_position - de_onde
	rumo.y = 0.0
	rumo = rumo.normalized() * lerpf(1.4, 3.6, clampf(_forca_do_golpe, 0.0, 1.0))
	_solto = CorpoSolto.new()
	_dono.add_child(_solto)
	_solto.comecar(_dono, _ossos, rapidez, _golpe, rumo)
	_solto.parou.connect(func() -> void:
		_solto = null
		_assentado = true)
	return true


func solto() -> CorpoSolto:
	return _solto


func assentado() -> bool:
	return _assentado


## O corpo vai servir a outro: volta a ser animado.
func _recolher_solto() -> void:
	if _solto != null:
		_solto.terminar()
		_solto = null
	_assentado = false
	_golpe = Vector3.INF
	_forca_do_golpe = 0.0


func ponto_da_cabeca() -> Vector3:
	var osso: Transform3D = _ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(_ossos.osso("cabeca"))
	return osso * (_ossos.esqueleto.get_bone_global_rest(_ossos.osso("cabeca")).basis.inverse() * CENTRO_DA_CABECA)


func ponto_do_osso(nome: String) -> Vector3:
	return _ossos.esqueleto.global_transform * _ossos.esqueleto.get_bone_global_pose(_ossos.osso(nome)).origin


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var longe: float = 0.0 if camera == null else camera.global_position.distance_to(global_position)
	_acumulado += delta
	_pulos += 1
	# De longe, metade dos quadros basta; atrás da neblina, nenhum.
	if longe > some or (longe > PERTO and _pulos % 2 == 0):
		return
	# Atrás de quem olha, um quadro em cada quatro: ninguém vê, mas os tiros ainda acham a cabeça no lugar.
	if longe > 3.0 and _pulos % 4 != 0 and camera.is_position_behind(global_position + camera.global_basis.z * -1.5):
		return
	if _solto != null:
		_solto.posar()
	elif not _assentado:
		_animar(minf(_acumulado, 0.1))
	if longe < PERTO:
		_sangrar(_acumulado)
	_acumulado = 0.0
