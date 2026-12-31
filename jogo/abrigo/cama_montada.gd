class_name CamaMontada
extends Cama
## Cama feita de tábuas e panos: estrado, colchão, travesseiro e cobertor. A cabeceira fica em -Z.

const MADEIRA: Material = preload("res://mundo/cidade/materiais/tabuas.tres")
const PANO: Material = preload("res://mundo/materiais/lencol.tres")
const TAMANHO: Vector3 = Vector3(1.0, 0.5, 2.05)

## Nome de quem dorme aqui. Vazio = é do jogador.
var dono: StringName = &""


func _ready() -> void:
	foco = Vector3(0.0, 0.45, 0.0)
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(TAMANHO.x, 0.44, TAMANHO.z)
	colisao.shape = caixa
	colisao.position.y = 0.22
	corpo.add_child(colisao)
	add_child(corpo)
	var estrado: SurfaceTool = SurfaceTool.new()
	estrado.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.45, 0.45]:
		PecaMalha.caixa(estrado, Vector3(x, 0.2, 0.0), Vector3(0.045, 0.13, TAMANHO.z), 0.006)
		for z: float in [-0.98, 0.98]:
			PecaMalha.caixa(estrado, Vector3(x, 0.16 if z > 0.0 else 0.38, z), Vector3(0.075, 0.32 if z > 0.0 else 0.76, 0.075), 0.008)
	for y: float in [0.46, 0.63]:
		PecaMalha.caixa(estrado, Vector3(0.0, y, -0.985), Vector3(0.94, 0.12, 0.028), 0.005)
	for vez: int in 9:
		PecaMalha.caixa(estrado, Vector3(0.0, 0.262, -0.9 + vez * 0.225), Vector3(0.94, 0.02, 0.11), 0.003)
	_por(estrado, MADEIRA)
	var colchao: SurfaceTool = SurfaceTool.new()
	colchao.begin(Mesh.PRIMITIVE_TRIANGLES)
	PecaMalha.caixa(colchao, Vector3(0.0, 0.345, 0.02), Vector3(0.86, 0.15, 1.88), 0.045)
	PecaMalha.caixa(colchao, Vector3(0.02, 0.455, -0.74), Vector3(0.56, 0.12, 0.32), 0.05)
	_por(colchao, PANO)
	# O cobertor cai dos lados e tem uma dobra em cima.
	var cobertor: SurfaceTool = SurfaceTool.new()
	cobertor.begin(Mesh.PRIMITIVE_TRIANGLES)
	PecaMalha.caixa(cobertor, Vector3(0.0, 0.405, 0.32), Vector3(0.92, 0.055, 1.32), 0.024)
	PecaMalha.caixa(cobertor, Vector3(0.0, 0.43, -0.28), Vector3(0.925, 0.05, 0.2), 0.022)
	for x: float in [-0.452, 0.452]:
		PecaMalha.caixa(cobertor, Vector3(x, 0.32, 0.32), Vector3(0.022, 0.2, 1.3), 0.008)
	var la: StandardMaterial3D = (PANO as StandardMaterial3D).duplicate() as StandardMaterial3D
	la.albedo_color = Color(0.36, 0.42, 0.35)
	_por(cobertor, la)


func texto_acao(jogador: Jogador) -> StringName:
	return &"ACAO_CAMA_OCUPADA" if dono != &"" else super(jogador)


func interagir(jogador: Jogador) -> void:
	if dono == &"":
		super(jogador)


func _por(lapis: SurfaceTool, tinta: Material) -> void:
	lapis.generate_tangents()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = lapis.commit()
	malha.material_override = tinta
	add_child(malha)
