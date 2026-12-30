extends RefCounted
## A conta de verdade de assar_cidade.gd. Fica separada porque usa classes que dependem dos autoloads.

const VIZINHANCA: float = 1.6
## Com menos árvores que isto na quadra, os caminhos contornam cada uma.
const CLARO: int = 26
## O hospital por dentro tem caminhos próprios (assar_caminhos.gd): aqui, o lugar dele é um buraco até o portão.
const HOSPITAL: Rect2 = Rect2(-0.4, -7.4, 45.0, 20.5)

var _tudo: PackedByteArray
var _onde: Dictionary


func assar() -> void:
	var pedidos: PackedStringArray = OS.get_cmdline_user_args()
	_tudo = FileAccess.get_file_as_bytes(pedidos[0] + "/moldes.bin")
	_onde = (JSON.parse_string(FileAccess.get_file_as_string(pedidos[0] + "/moldes.json")) as Dictionary)["navegar"]
	var casas: Array[Vector2i] = []
	for pedido: String in pedidos.slice(1):
		casas.append(Vector2i(int(pedido.get_slice(",", 0)), int(pedido.get_slice(",", 1))))
	if casas.is_empty():
		casas = PlantaCidade.casas()
	var malhas: Array[NavigationMesh] = []
	var fontes: Array[NavigationMeshSourceGeometryData3D] = []
	for casa: Vector2i in casas:
		malhas.append(_nova_malha())
		fontes.append(_juntar(casa))
	var grupo: int = WorkerThreadPool.add_group_task(func(indice: int) -> void:
		NavigationServer3D.bake_from_source_geometry_data(malhas[indice], fontes[indice]), casas.size())
	WorkerThreadPool.wait_for_group_task_completion(grupo)
	var soma: int = 0
	for indice: int in casas.size():
		_soldar(malhas[indice])
		soma += malhas[indice].get_polygon_count()
		ResourceSaver.save(malhas[indice], BlocoCidade.CAMINHOS % [casas[indice].x, casas[indice].y], ResourceSaver.FLAG_COMPRESS)
	print("%d quarteirões, %d polígonos" % [casas.size(), soma])


## Pontos quase no mesmo lugar viram um só: lascas mais finas que a célula do mapa confundem o Godot.
func _soldar(malha: NavigationMesh) -> void:
	var pontos: PackedVector3Array = malha.get_vertices()
	var donos: PackedInt32Array = []
	for indice: int in pontos.size():
		var dono: int = indice
		for outro: int in indice:
			if donos[outro] == outro and pontos[outro].distance_squared_to(pontos[indice]) < 0.024:
				dono = outro
				# Quem fica é o ponto da divisa, para encaixar na quadra vizinha.
				if _na_divisa(pontos[indice]) and not _na_divisa(pontos[outro]):
					pontos[outro] = pontos[indice]
				break
		donos.append(dono)
	var poligonos: Array[PackedInt32Array] = []
	for qual: int in malha.get_polygon_count():
		var limpo: PackedInt32Array = []
		for ponto: int in malha.get_polygon(qual):
			if donos[ponto] not in limpo:
				limpo.append(donos[ponto])
		if limpo.size() >= 3:
			poligonos.append(limpo)
	_sem_sobra(pontos, poligonos)
	malha.clear_polygons()
	malha.set_vertices(pontos)
	for poligono: PackedInt32Array in poligonos:
		malha.add_polygon(poligono)


## Uma beirada só pode ter dois donos: onde três polígonos se encostam, sai o menor.
func _sem_sobra(pontos: PackedVector3Array, poligonos: Array[PackedInt32Array]) -> void:
	for vez: int in 8:
		var donos: Dictionary[String, PackedInt32Array] = {}
		var sobras: Dictionary[int, bool] = {}
		for qual: int in poligonos.size():
			var volta: PackedInt32Array = poligonos[qual]
			for lado: int in volta.size():
				var de: Vector3i = Vector3i((pontos[volta[lado]] / 0.1).floor())
				var ate: Vector3i = Vector3i((pontos[volta[(lado + 1) % volta.size()]] / 0.1).floor())
				var nome: String = str(de, ate) if de < ate else str(ate, de)
				var lista: PackedInt32Array = donos.get(nome, PackedInt32Array())
				lista.append(qual)
				donos[nome] = lista
		for nome: String in donos:
			if donos[nome].size() > 2:
				var menor: int = donos[nome][0]
				for qual: int in donos[nome]:
					if _area_de(pontos, poligonos[qual]) < _area_de(pontos, poligonos[menor]):
						menor = qual
				sobras[menor] = true
		if sobras.is_empty():
			return
		for qual: int in range(poligonos.size() - 1, -1, -1):
			if sobras.has(qual):
				poligonos.remove_at(qual)


func _area_de(pontos: PackedVector3Array, volta: PackedInt32Array) -> float:
	var soma: float = 0.0
	for passo: int in range(2, volta.size()):
		soma += (pontos[volta[passo - 1]] - pontos[volta[0]]).cross(pontos[volta[passo]] - pontos[volta[0]]).length() * 0.5
	return soma


func _na_divisa(ponto: Vector3) -> bool:
	return absf(fposmod(ponto.x + 1.0, PlantaCidade.LADO) - 1.0) < 0.01 or absf(fposmod(ponto.z + 1.0, PlantaCidade.LADO) - 1.0) < 0.01


func _nova_malha() -> NavigationMesh:
	var malha: NavigationMesh = NavigationMesh.new()
	malha.cell_size = 0.1
	malha.cell_height = 0.1
	malha.agent_radius = 0.3
	malha.agent_height = 1.7
	malha.agent_max_climb = 0.3
	malha.agent_max_slope = 46.0
	malha.region_min_size = 12.0
	malha.edge_max_length = 0.0
	malha.border_size = VIZINHANCA
	var l: float = PlantaCidade.LADO
	malha.filter_baking_aabb = AABB(Vector3(-VIZINHANCA, -6.0, -VIZINHANCA), Vector3(l + VIZINHANCA * 2.0, 90.0, l + VIZINHANCA * 2.0))
	return malha


## Tudo o que é sólido na quadra, mais uma faixa em volta para as bordas se encaixarem.
func _juntar(casa: Vector2i) -> NavigationMeshSourceGeometryData3D:
	var fonte: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	var q: PlantaCidade.Quarteirao = PlantaCidade.montar(casa)
	# O relevo e as ruas, com um pouco dos vizinhos, já vêm calculados.
	var pedaco: Array = _onde["%d_%d" % [casa.x, casa.y]]
	# No mar aberto não há por onde andar.
	if int(pedaco[1]) == 0:
		return fonte
	fonte.add_faces(_tudo.slice(int(pedaco[0]), int(pedaco[0]) + int(pedaco[1])).to_vector3_array(), Transform3D.IDENTITY)
	_furar_hospital(fonte, casa)
	# Na mata fechada seriam furos demais: lá eles esbarram no tronco e deslizam em volta.
	if q.arvores.size() < CLARO:
		for arvore: Vector3 in q.arvores:
			_caixa(fonte, Transform3D(Basis.IDENTITY, Vector3(arvore.x, PlantaCidade.altura(PlantaCidade.origem(casa) + arvore) + 1.5, arvore.z)), Vector3(0.6, 3.0, 0.6))
	for nome: String in q.enfeites:
		var medida: Vector3 = BlocoCidade.corpo_do_movel(nome)
		# Alto o bastante para ninguém querer andar por cima de um caixote baixo.
		medida.y = maxf(medida.y, 1.2)
		for onde: Transform3D in q.enfeites[nome]:
			if nome not in BlocoCidade.MOLES:
				_caixa(fonte, onde.translated_local(Vector3.UP * medida.y * 0.5), medida)
	for carro: Array in q.veiculos:
		var moto: bool = String(carro[0]).begins_with("moto")
		_caixa(fonte, (carro[1] as Transform3D).translated_local(Vector3.UP * 0.8), Vector3(0.5, 1.6, 2.0) if moto else Vector3(1.8, 1.6, 4.4))
	for predio: Array in q.predios:
		var dados: DadosPredio = BlocoCidade.dados_de(predio[0])
		var onde: Transform3D = predio[1]
		for vez: int in range(0, dados.caixas.size(), 3):
			_caixa(fonte, onde * Transform3D(Basis.from_euler(dados.caixas[vez + 2]), dados.caixas[vez]), dados.caixas[vez + 1])
		for peca: Dictionary in dados.pecas:
			var aqui: Transform3D = onde * Transform3D(Basis(Vector3.UP, peca["giro"]), peca["onde"])
			match peca["tipo"]:
				&"porta":
					_caixa(fonte, aqui.translated_local(Vector3(0.54, 1.06, 0.0)), Vector3(1.1, 2.12, 0.1))
				&"recipiente":
					var tam: Vector3 = peca["tamanho"]
					_caixa(fonte, aqui.translated_local(Vector3.UP * tam.y * 0.5), tam)
				&"esconderijo":
					_caixa(fonte, aqui.translated_local(Vector3.UP), Vector3(0.9, 2.0, 0.6))
				&"bancada":
					_caixa(fonte, aqui.translated_local(Vector3.UP * 0.45), Bancada.TAMANHO)
				&"veiculo":
					_caixa(fonte, aqui.translated_local(Vector3.UP * 0.8), Vector3(1.8, 1.6, 4.4))
	return fonte


func _furar_hospital(fonte: NavigationMeshSourceGeometryData3D, casa: Vector2i) -> void:
	var predio: Transform3D = PlantaCidade.procurar("l")[0].translated_local(Hospital.RECUO)
	var cantos: PackedVector3Array = []
	for canto: Vector2 in [HOSPITAL.position, Vector2(HOSPITAL.end.x, HOSPITAL.position.y), HOSPITAL.end, Vector2(HOSPITAL.position.x, HOSPITAL.end.y)]:
		cantos.append(predio * Vector3(canto.x, 0.0, canto.y) - PlantaCidade.origem(casa))
	fonte.add_projected_obstruction(cantos, predio.origin.y - 0.6, 6.0, true)


func _caixa(fonte: NavigationMeshSourceGeometryData3D, onde: Transform3D, tamanho: Vector3) -> void:
	var malha: BoxMesh = BoxMesh.new()
	malha.size = tamanho
	fonte.add_mesh_array(malha.get_mesh_arrays(), onde)
