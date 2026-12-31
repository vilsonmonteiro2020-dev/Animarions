class_name Pistas
extends RefCounted
## O que uma emboscada deixa à vista: estacas com pano preto e um fio de fumaça de cigarro.

const MADEIRA: Material = preload("res://mundo/materiais/madeira.tres")


## O sinal dos Corvos: uma estaca torta com tiras de pano preto.
static func estaca(pai: Node3D, onde: Vector3, giro: float) -> void:
	var no: Node3D = Node3D.new()
	pai.add_child(no)
	no.global_position = onde
	no.rotation = Vector3(0.06, giro, -0.09)
	no.add_child(PecaMalha.nova_caixa(Vector3(0.055, 1.25, 0.055), Vector3(0.0, 0.62, 0.0), MADEIRA))
	var pano: StandardMaterial3D = StandardMaterial3D.new()
	pano.albedo_color = Color(0.022, 0.02, 0.022)
	pano.roughness = 0.95
	pano.cull_mode = BaseMaterial3D.CULL_DISABLED
	no.add_child(PecaMalha.nova_caixa(Vector3(0.075, 0.07, 0.075), Vector3(0.0, 1.08, 0.0), pano))
	for vez: int in 3:
		var tira: MeshInstance3D = MeshInstance3D.new()
		tira.mesh = _tira(0.42 + vez * 0.11, pano)
		tira.position = Vector3(0.0, 1.08, 0.0)
		tira.rotation = Vector3(0.0, vez * 1.3 - 0.8, 0.0)
		no.add_child(tira)


## Tira de pano que cai em curva a partir do nó.
static func _tira(comprimento: float, tinta: Material) -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for passo: int in 9:
		var t: float = passo / 8.0
		var meio: Vector3 = Vector3(0.04 + 0.16 * sqrt(t), -comprimento * t * t, 0.035 * sin(t * 7.0))
		var largo: float = lerpf(0.032, 0.05, t)
		for lado: float in [-1.0, 1.0]:
			lapis.set_normal(Vector3(0.5, 0.3, 0.8).normalized())
			lapis.add_vertex(meio + Vector3(0.0, 0.3, 1.0) * largo * lado)
	lapis.set_material(tinta)
	return lapis.commit()


static func fumaca(pai: Node3D, onde: Vector3) -> void:
	var fio: CPUParticles3D = EfeitosTiro.nuvem(16, 3.4, Color(0.75, 0.76, 0.78, 0.22), 0.16, 0.45, -0.12)
	fio.one_shot = false
	fio.explosiveness = 0.0
	fio.direction = Vector3.UP
	fio.spread = 6.0
	pai.add_child(fio)
	fio.global_position = onde
	fio.emitting = true
