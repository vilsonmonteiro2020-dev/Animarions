class_name Terreno
extends StaticBody3D
## Chão da floresta: plano na estrada e ondulado no mato. A cor do vértice diz ao shader o que é lama.

const LADO: float = 150.0
const CELULA: float = 1.5

@export var material: Material
## Lugares planos para os bichos pisarem: x, z e raio.
@export var planos: Array[Vector3] = []

var _alturas: PackedFloat32Array = []
var _longe: PackedFloat32Array = []
var _colunas: int = 0


func montar() -> void:
	_colunas = int(LADO / CELULA) + 1
	var ondas: FastNoiseLite = FastNoiseLite.new()
	ondas.seed = 5
	ondas.frequency = 0.035
	var eixo: PackedVector2Array = Estrada.eixo()
	for linha: int in _colunas:
		for coluna: int in _colunas:
			var lugar: Vector2 = _lugar(coluna, linha)
			var longe: float = Estrada.distancia(lugar, eixo)
			_longe.append(longe)
			var solto: float = 1.0
			for plano: Vector3 in planos:
				solto *= smoothstep(plano.z, plano.z + 7.0, lugar.distance_to(Vector2(plano.x, plano.y)))
			_alturas.append(solto * smoothstep(4.0, 16.0, longe) * (0.9 + ondas.get_noise_2dv(lugar) * 1.8)
				+ smoothstep(56.0, 75.0, maxf(absf(lugar.x), absf(lugar.y))) * 5.0)
	_criar_malha()
	_criar_colisao()


func altura(lugar: Vector2) -> float:
	var ponto: Vector2 = (lugar + Vector2.ONE * LADO * 0.5) / CELULA
	var canto: Vector2i = Vector2i(ponto.floor()).clampi(0, _colunas - 2)
	var parte: Vector2 = (ponto - Vector2(canto)).clampf(0.0, 1.0)
	return lerpf(lerpf(_em(canto.x, canto.y), _em(canto.x + 1, canto.y), parte.x),
		lerpf(_em(canto.x, canto.y + 1), _em(canto.x + 1, canto.y + 1), parte.x), parte.y)


## No leito de lama da estrada, e não no mato.
func perto_da_estrada(ponto: Vector3) -> bool:
	var casa: Vector2i = Vector2i(((Vector2(ponto.x, ponto.z) + Vector2.ONE * LADO * 0.5) / CELULA).round())
	casa = casa.clampi(0, _colunas - 1)
	return _longe[casa.y * _colunas + casa.x] < 3.2


func _lugar(coluna: int, linha: int) -> Vector2:
	return Vector2(coluna, linha) * CELULA - Vector2.ONE * LADO * 0.5


func _em(coluna: int, linha: int) -> float:
	return _alturas[clampi(linha, 0, _colunas - 1) * _colunas + clampi(coluna, 0, _colunas - 1)]


func _criar_malha() -> void:
	var pontos: PackedVector3Array = []
	var normais: PackedVector3Array = []
	var cores: PackedColorArray = []
	var indices: PackedInt32Array = []
	for linha: int in _colunas:
		for coluna: int in _colunas:
			var lugar: Vector2 = _lugar(coluna, linha)
			var indice: int = linha * _colunas + coluna
			pontos.append(Vector3(lugar.x, _alturas[indice], lugar.y))
			normais.append(Vector3(_em(coluna - 1, linha) - _em(coluna + 1, linha), CELULA * 2.0,
				_em(coluna, linha - 1) - _em(coluna, linha + 1)).normalized())
			# Vermelho guarda a distância até o meio da estrada (0 a 10 m).
			cores.append(Color(clampf(_longe[indice] / 10.0, 0.0, 1.0), 0.0, 0.0))
			if coluna < _colunas - 1 and linha < _colunas - 1:
				indices.append_array([indice, indice + 1, indice + _colunas + 1,
					indice, indice + _colunas + 1, indice + _colunas])
	var partes: Array = []
	partes.resize(Mesh.ARRAY_MAX)
	partes[Mesh.ARRAY_VERTEX] = pontos
	partes[Mesh.ARRAY_NORMAL] = normais
	partes[Mesh.ARRAY_COLOR] = cores
	partes[Mesh.ARRAY_INDEX] = indices
	var malha: ArrayMesh = ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
	var chao: MeshInstance3D = MeshInstance3D.new()
	chao.mesh = malha
	chao.material_override = material
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chao)


func _criar_colisao() -> void:
	var forma: HeightMapShape3D = HeightMapShape3D.new()
	forma.map_width = _colunas
	forma.map_depth = _colunas
	forma.map_data = _alturas
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.shape = forma
	colisao.scale = Vector3(CELULA, 1.0, CELULA)
	add_child(colisao)
	# Paredes invisíveis no fim do mapa.
	for lado: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var plano: WorldBoundaryShape3D = WorldBoundaryShape3D.new()
		plano.plane = Plane(-lado, -(LADO * 0.5 - 14.0))
		var parede: CollisionShape3D = CollisionShape3D.new()
		parede.shape = plano
		add_child(parede)
