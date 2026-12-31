class_name JanelaQuebrada
extends RefCounted
## Faz uma cópia das paredes de um prédio sem o vidro, as tábuas e o caixilho do meio de algumas janelas.
##
## Todas as casas do mesmo tipo usam a mesma malha; só a casa com janela quebrada ganha uma cópia.

const VIDRO: String = "vidro_loja"
const CACO: Material = preload("res://mundo/cidade/materiais/caco.tres")
## Folga das medidas a partir da parede (m).
const FOLGA: float = 0.02


static func recortar(inteira: ArrayMesh, janelas: Array[Dictionary]) -> ArrayMesh:
	var nova: ArrayMesh = ArrayMesh.new()
	for face: int in inteira.get_surface_count():
		var tinta: Material = inteira.surface_get_material(face)
		var partes: Array = inteira.surface_get_arrays(face)
		var vidro: bool = tinta != null and tinta.resource_path.get_file().begins_with(VIDRO)
		_tirar(partes, janelas, vidro)
		if vidro:
			_por_cacos(nova, janelas)
		if (partes[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
		nova.surface_set_material(nova.get_surface_count() - 1, tinta)
	if nova.get_surface_count() > 0:
		nova.custom_aabb = inteira.get_aabb()
	return nova


static func _tirar(partes: Array, janelas: Array[Dictionary], vidro: bool) -> void:
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX] if partes[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(pontos.size()))
	var some: PackedByteArray = []
	some.resize(pontos.size())
	for janela: Dictionary in janelas:
		var volta: Transform3D = _lugar(janela).affine_inverse()
		var meia: float = float(janela["largura"]) * 0.5
		var alto: float = janela["alto"]
		var pregada: bool = janela["tipo"] == &"tapada"
		for qual: int in pontos.size():
			var p: Vector3 = volta * pontos[qual]
			if p.y < -FOLGA or p.y > alto + FOLGA or absf(p.x) > meia + 0.3:
				continue
			if vidro:
				some[qual] = 1 if absf(p.x) < meia + FOLGA and absf(p.z) < 0.06 else some[qual]
			elif pregada and p.z > 0.112 and p.z < 0.175:
				some[qual] = 1
			elif absf(p.x) < 0.035 and meia < 1.2 and p.z > 0.0 and p.z < 0.1:
				some[qual] = 1
	var restam: PackedInt32Array = []
	for t: int in range(0, indices.size(), 3):
		if some[indices[t]] == 0 or some[indices[t + 1]] == 0 or some[indices[t + 2]] == 0:
			restam.append_array([indices[t], indices[t + 1], indices[t + 2]])
	partes[Mesh.ARRAY_INDEX] = restam


## Pontas de vidro que ficaram presas na moldura, sempre as mesmas para a mesma janela.
static func _por_cacos(malha: ArrayMesh, janelas: Array[Dictionary]) -> void:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for janela: Dictionary in janelas:
		var onde: Transform3D = _lugar(janela)
		var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
		sorte.seed = hash(onde.origin)
		var meia: float = float(janela["largura"]) * 0.5 - 0.05
		var alto: float = float(janela["alto"]) - 0.05
		lapis.set_normal(onde.basis.z)
		# No peitoril ficam só pontinhas: é por ali que se passa.
		_lado(lapis, onde, sorte, Vector2(-meia, 0.05), Vector2(meia, 0.05), Vector2(0.0, 1.0), 0.05)
		_lado(lapis, onde, sorte, Vector2(-meia, alto), Vector2(meia, alto), Vector2(0.0, -1.0), 0.26)
		_lado(lapis, onde, sorte, Vector2(-meia, 0.05), Vector2(-meia, alto), Vector2.RIGHT, 0.22)
		_lado(lapis, onde, sorte, Vector2(meia, 0.05), Vector2(meia, alto), Vector2.LEFT, 0.22)
	lapis.commit(malha)
	malha.surface_set_material(malha.get_surface_count() - 1, CACO)


static func _lado(lapis: SurfaceTool, onde: Transform3D, sorte: RandomNumberGenerator, de: Vector2, ate: Vector2, para: Vector2, fundo: float) -> void:
	var comprido: float = de.distance_to(ate)
	var rumo: Vector2 = (ate - de) / comprido
	var onde_vai: float = 0.0
	while onde_vai < comprido - 0.05:
		var largo: float = minf(sorte.randf_range(0.10, 0.30), comprido - onde_vai)
		if sorte.randf() < 0.75:
			var a: Vector2 = de + rumo * onde_vai
			var b: Vector2 = a + rumo * largo
			var ponta: Vector2 = a.lerp(b, sorte.randf_range(0.1, 0.9)) + para * fundo * sorte.randf_range(0.25, 1.0)
			for p: Vector2 in [a, ponta, b]:
				lapis.add_vertex(onde * Vector3(p.x, p.y, 0.02))
		onde_vai += largo


static func _lugar(janela: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, janela["giro"]), janela["onde"])
