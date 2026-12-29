class_name MaosPrimeiraPessoa
extends Node3D
## Mãos vistas em primeira pessoa. Provisórias: feitas de formas simples.

const COR_PELE: Color = Color(0.72, 0.53, 0.43)
const COR_MANGA: Color = Color(0.52, 0.63, 0.66)
const POSICAO_SOLTA: Vector3 = Vector3(0.21, -0.2, -0.42)
const POSICAO_GUARDA: Vector3 = Vector3(0.15, -0.17, -0.4)

var _guarda: float = 0.0
var _bracos: Array[Node3D] = []


func _ready() -> void:
	var pele: StandardMaterial3D = _material(COR_PELE, 0.65)
	var manga: StandardMaterial3D = _material(COR_MANGA, 0.95)
	for x: float in [-1.0, 1.0]:
		var braco: Node3D = Node3D.new()
		add_child(braco)
		_bracos.append(braco)
		_montar_braco(braco, x, pele, manga)


func balancar(fase: float, forca: float, mirando: bool, delta: float) -> void:
	_guarda = lerpf(_guarda, 1.0 if mirando else 0.0, 1.0 - exp(-10.0 * delta))
	var respiracao: float = sin(Time.get_ticks_msec() * 0.0016) * 0.004
	for lado: int in 2:
		var x: float = -1.0 if lado == 0 else 1.0
		var base: Vector3 = POSICAO_SOLTA.lerp(POSICAO_GUARDA, _guarda)
		var passo: float = sin(fase * 0.5) * x * forca * (1.0 - 0.7 * _guarda)
		_bracos[lado].position = Vector3(
			base.x * x, base.y + respiracao + absf(passo) * 0.03, base.z - passo * 0.12)
		_bracos[lado].rotation = Vector3(
			lerpf(0.3, 0.75, _guarda) + passo * 0.25, lerpf(0.22, 0.3, _guarda) * x, 0.0)


func _montar_braco(braco: Node3D, x: float, pele: Material, manga: Material) -> void:
	# O antebraço aponta para a frente (-Z) e a mão fica na origem.
	_malha(braco, _cilindro(0.036, 0.027, 0.3), pele, Vector3(0.0, 0.0, 0.2),
		Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE)
	_malha(braco, _cilindro(0.062, 0.055, 0.2), manga, Vector3(0.0, 0.0, 0.4),
		Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE)
	_malha(braco, _capsula(0.036, 0.1), pele, Vector3(0.0, 0.0, 0.01),
		Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.05, 0.72, 1.0))
	for dedo: int in 4:
		var lado: float = (dedo - 1.5) * 0.019
		_malha(braco, _capsula(0.0105, 0.055), pele, Vector3(lado, 0.004, -0.05),
			Vector3(PI * 0.5 - 0.5, 0.0, 0.0), Vector3.ONE)
		_malha(braco, _capsula(0.0098, 0.048), pele, Vector3(lado, -0.024, -0.063),
			Vector3(-0.35, 0.0, 0.0), Vector3.ONE)
	_malha(braco, _capsula(0.0125, 0.065), pele, Vector3(-0.036 * x, -0.012, -0.028),
		Vector3(PI * 0.5 - 0.35, 0.5 * x, 0.0), Vector3.ONE)


func _malha(pai: Node3D, forma: Mesh, material: Material, posicao: Vector3,
		giro: Vector3, escala: Vector3) -> void:
	var novo: MeshInstance3D = MeshInstance3D.new()
	novo.mesh = forma
	novo.material_override = material
	novo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	novo.position = posicao
	novo.basis = Basis.from_scale(escala) * Basis.from_euler(giro)
	pai.add_child(novo)


func _material(cor: Color, aspereza: float) -> StandardMaterial3D:
	var novo: StandardMaterial3D = StandardMaterial3D.new()
	novo.albedo_color = cor
	novo.roughness = aspereza
	# Desenha as mãos "mais perto" do que estão, para não entrarem na parede,
	# e com lente própria, para não esticarem quando o zoom muda.
	novo.use_z_clip_scale = true
	novo.z_clip_scale = 0.3
	novo.use_fov_override = true
	novo.fov_override = 55.0
	return novo


func _cilindro(raio_topo: float, raio_base: float, altura: float) -> CylinderMesh:
	var forma: CylinderMesh = CylinderMesh.new()
	forma.top_radius = raio_topo
	forma.bottom_radius = raio_base
	forma.height = altura
	forma.radial_segments = 16
	forma.rings = 1
	return forma


func _capsula(raio: float, altura: float) -> CapsuleMesh:
	var forma: CapsuleMesh = CapsuleMesh.new()
	forma.radius = raio
	forma.height = altura
	forma.radial_segments = 12
	forma.rings = 4
	return forma
