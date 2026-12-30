class_name Feridas
extends RefCounted
## Feridas abertas em um corpo com esqueleto: a pele mancha, escorre e pinga.

const MAXIMO: int = 4
const FORMA: Shader = preload("res://sangue/ferida.gdshader")
const MANCHAS: Texture2D = preload("res://mundo/materiais/manchas_clima.png")
const SEGUNDOS_PARA_SECAR: float = 80.0


class Ferida:
	var osso: int
	## Lugar da ferida, no espaço do corpo em repouso.
	var lugar: Vector3
	var raio: float
	var idade: float = 0.0
	var aberta: bool = true


var lista: Array[Ferida] = []
var material: ShaderMaterial = ShaderMaterial.new()

var _esqueleto: Skeleton3D
var _malhas: Array[MeshInstance3D] = []


func _init(esqueleto: Skeleton3D, malhas: Array[MeshInstance3D]) -> void:
	_esqueleto = esqueleto
	_malhas = malhas
	material.shader = FORMA
	material.set_shader_parameter(&"manchas", MANCHAS)


## lugar é o ponto da pele com o corpo em repouso.
func abrir(osso: int, lugar: Vector3, raio: float) -> Ferida:
	for velha: Ferida in lista:
		# Outro golpe no mesmo lugar aumenta a ferida.
		if velha.osso == osso and velha.lugar.distance_to(lugar) < velha.raio * 0.8:
			velha.raio = minf(velha.raio * 1.15, 0.095)
			velha.idade = minf(velha.idade, 3.0)
			return velha
	var nova: Ferida = Ferida.new()
	nova.osso = osso
	nova.lugar = lugar
	nova.raio = raio
	if lista.size() >= MAXIMO:
		lista.pop_front()
	lista.append(nova)
	mostrar(true)
	return nova


func limpar() -> void:
	lista.clear()
	mostrar(false)


func mostrar(sim: bool) -> void:
	for malha: MeshInstance3D in _malhas:
		malha.material_overlay = material if sim and Sangue.ligado() else null


## Onde a ferida está agora, no mundo.
func ponto(ferida: Ferida) -> Vector3:
	return _esqueleto.global_transform * (_esqueleto.get_bone_global_pose(ferida.osso)
		* (_esqueleto.get_bone_global_rest(ferida.osso).affine_inverse() * ferida.lugar))


func atualizar(delta: float) -> void:
	if lista.is_empty():
		return
	var linhas: PackedVector4Array = []
	var estado: PackedVector4Array = []
	linhas.resize(MAXIMO * 3)
	estado.resize(MAXIMO)
	for i: int in lista.size():
		var ferida: Ferida = lista[i]
		ferida.idade += delta
		# Do corpo dobrado para o corpo em repouso, com a ferida no centro.
		var volta: Transform3D = (Transform3D(Basis.IDENTITY, -ferida.lugar)
			* _esqueleto.get_bone_global_rest(ferida.osso)
			* _esqueleto.get_bone_global_pose(ferida.osso).affine_inverse())
		for linha: int in 3:
			linhas[i * 3 + linha] = Vector4(volta.basis.x[linha], volta.basis.y[linha], volta.basis.z[linha], volta.origin[linha])
		var abre: float = 0.55 + 0.45 * smoothstep(0.0, 1.2, ferida.idade)
		var desce: float = ferida.raio * 6.0 * (1.0 - exp(-ferida.idade * 0.35))
		var seca: float = 0.0 if ferida.aberta and ferida.idade < 12.0 else clampf((ferida.idade - 12.0) / SEGUNDOS_PARA_SECAR, 0.0, 1.0)
		estado[i] = Vector4(ferida.raio * abre, desce, seca, 0.0)
	material.set_shader_parameter(&"linhas", linhas)
	material.set_shader_parameter(&"estado", estado)
