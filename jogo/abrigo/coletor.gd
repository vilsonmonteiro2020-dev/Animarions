class_name Coletor
extends Interagivel
## Lona esticada em quatro estacas que leva a chuva até um tambor. Cada garrafa vazia sai cheia de água limpa.

signal gastou

const DADOS: DadosMovel = preload("res://abrigo/moveis/coletor.tres")
const AGUA: DadosItem = preload("res://itens/dados/agua_limpa.tres")
const MADEIRA: Material = preload("res://mundo/cidade/materiais/tabuas.tres")
const PANO: Material = preload("res://mundo/materiais/lencol.tres")
const TAMBOR: Material = preload("res://mundo/materiais/lataria_azul.tres")
const RAIO: float = 0.27
const ALTO: float = 0.78

## Garrafas de água dentro do tambor.
var garrafas: float = 0.0:
	set(valor):
		garrafas = clampf(valor, 0.0, DADOS.cabem)
		if _agua != null:
			_agua.position.y = lerpf(0.08, ALTO - 0.06, garrafas / DADOS.cabem)
			_agua.visible = garrafas > 0.05

var _agua: MeshInstance3D


func _ready() -> void:
	foco = Vector3(0.0, 0.7, 0.0)
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = RAIO + 0.04
	forma.height = ALTO
	colisao.shape = forma
	colisao.position.y = ALTO * 0.5
	corpo.add_child(colisao)
	add_child(corpo)
	_criar_tambor()
	_criar_lona()
	_agua = MeshInstance3D.new()
	var disco: CylinderMesh = CylinderMesh.new()
	disco.top_radius = RAIO - 0.015
	disco.bottom_radius = RAIO - 0.015
	disco.height = 0.004
	disco.radial_segments = 20
	disco.rings = 1
	_agua.mesh = disco
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.albedo_color = Color(0.09, 0.14, 0.15)
	tinta.roughness = 0.04
	tinta.metallic_specular = 0.8
	_agua.material_override = tinta
	add_child(_agua)
	garrafas = garrafas


func texto_acao(jogador: Jogador) -> StringName:
	if garrafas < 1.0:
		return &"ACAO_COLETOR_VAZIO"
	return &"ACAO_ENCHER" if jogador.inventario.tem(&"garrafa_vazia") else &"ACAO_BEBER_COLETOR"


func interagir(jogador: Jogador) -> void:
	if garrafas < 1.0:
		jogador.aviso.emit(&"AVISO_COLETOR_VAZIO")
		return
	if jogador.inventario.gastar(&"garrafa_vazia"):
		Missoes.dar(jogador, PilhaItem.new(AGUA))
	elif jogador.sobrevivencia.precisa_de(AGUA):
		jogador.sobrevivencia.aplicar(AGUA, PilhaItem.Estado.BOM)
	else:
		jogador.aviso.emit(&"AVISO_SEM_NECESSIDADE")
		return
	garrafas -= 1.0
	gastou.emit()
	Sons.tocar_em(&"beber", ponto_foco())


## Parede dupla e aros, aberto em cima, para se ver a água.
func _criar_tambor() -> void:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perfil: Array[Vector2] = [Vector2(RAIO, 0.0), Vector2(RAIO, 0.24), Vector2(RAIO + 0.012, 0.26), Vector2(RAIO, 0.28),
		Vector2(RAIO, 0.5), Vector2(RAIO + 0.012, 0.52), Vector2(RAIO, 0.54), Vector2(RAIO, ALTO - 0.02), Vector2(RAIO + 0.014, ALTO),
		Vector2(RAIO - 0.012, ALTO), Vector2(RAIO - 0.014, 0.03), Vector2(0.0, 0.03)]
	var lados: int = 20
	for lado: int in lados:
		var a: float = TAU * lado / lados
		var b: float = TAU * (lado + 1) / lados
		for anel: int in perfil.size() - 1:
			var p: Vector2 = perfil[anel]
			var q: Vector2 = perfil[anel + 1]
			var sai: Vector2 = Vector2(q.y - p.y, p.x - q.x).normalized()
			var cantos: Array[Vector3] = []
			var normais: Array[Vector3] = []
			for ponto: Array in [[p, a], [q, a], [q, b], [p, b]]:
				var raio: Vector2 = ponto[0]
				var gira: float = ponto[1]
				cantos.append(Vector3(cos(gira) * raio.x, raio.y, sin(gira) * raio.x))
				normais.append(Vector3(cos(gira) * sai.x, sai.y, sin(gira) * sai.x))
			PecaMalha.quadro(lapis, cantos, normais, Vector3.ZERO)
	_por(lapis, TAMBOR)


func _criar_lona() -> void:
	var estacas: SurfaceTool = SurfaceTool.new()
	estacas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var meio: float = 0.62
	for x: float in [-meio, meio]:
		for z: float in [-meio, meio]:
			PecaMalha.caixa(estacas, Vector3(x, 0.78, z), Vector3(0.05, 1.62, 0.05), 0.006)
	_por(estacas, MADEIRA)
	# A lona afunda no meio, onde a água escorre para o tambor.
	var pano: SurfaceTool = SurfaceTool.new()
	pano.begin(Mesh.PRIMITIVE_TRIANGLES)
	var partes: int = 10
	var alto: Callable = func(u: float, v: float) -> Vector3:
		var longe: float = clampf(Vector2(u, v).length() / 1.0, 0.0, 1.0)
		var onda: float = 0.03 * sin(u * 9.0 + v * 4.0) * longe * (1.0 - absf(u * v))
		return Vector3(u * meio, 0.98 + 0.52 * smoothstep(0.0, 1.05, longe) - 0.1 * (1.0 - absf(u * v)) * longe + onda, v * meio)
	for i: int in partes:
		for j: int in partes:
			var cantos: Array[Vector3] = []
			for passo: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)] as Array[Vector2i]:
				cantos.append(alto.call(-1.0 + 2.0 * (i + passo.x) / partes, -1.0 + 2.0 * (j + passo.y) / partes))
			for indice: int in [0, 2, 1, 0, 3, 2]:
				pano.set_uv(Vector2(cantos[indice].x, cantos[indice].z))
				pano.add_vertex(cantos[indice])
	pano.index()
	pano.generate_normals()
	pano.generate_tangents()
	var lona: StandardMaterial3D = (PANO as StandardMaterial3D).duplicate() as StandardMaterial3D
	lona.albedo_color = Color(0.3, 0.42, 0.5)
	lona.roughness = 0.45
	lona.cull_mode = BaseMaterial3D.CULL_DISABLED
	_por(pano, lona, false)


func _por(lapis: SurfaceTool, tinta: Material, tangentes: bool = true) -> void:
	if tangentes:
		lapis.generate_tangents()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = lapis.commit()
	malha.material_override = tinta
	add_child(malha)
