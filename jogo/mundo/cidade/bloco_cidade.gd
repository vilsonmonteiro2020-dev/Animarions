class_name BlocoCidade
extends Node3D
## Um quarteirão de 64 m, montado aos poucos: um passo por quadro, para o jogo não engasgar.
##
## Longe, só chão, árvores e a versão simples dos prédios. Perto, tudo: paredes, móveis, colisão,
## carros e o caminho dos zumbis. Portas e armários são criados à parte, pelo Carregador.

## Distância em que o prédio completo dá lugar à versão simples (m).
const TROCA: float = 74.0
const ALCANCE_DENTRO: float = 42.0
const ALCANCE_ENFEITE: float = 52.0
const CAMINHOS: String = "res://mundo/cidade/caminhos/%d_%d.res"
const PREDIOS: String = "res://mundo/cidade/predios/%s.res"
const M: String = "res://mundo/cidade/materiais/%s.tres"
const ASFALTO: Material = preload("res://mundo/clima/chao_molhado.tres")
const CONCRETO: Material = preload("res://mundo/cidade/materiais/concreto_rua.tres")
const PROPRIOS: Dictionary[String, Material] = {"asfalto": ASFALTO, "concreto": CONCRETO}
const MOVEIS: PackedScene = preload("res://mundo/cidade/modelos/moveis.glb")
const TINTA_MOVEIS: Material = preload("res://mundo/cidade/modelos/moveis.tres")
## Madeira e cimento soam mais surdos. Os outros prédios têm piso frio.
const SEM_ECO: Array[String] = ["casa_a", "casa_b", "sobrado", "cabana", "moradia", "oficina", "hospital", "fonte"]

static var arvoredo: Arvoredo
static var _dados: Dictionary[String, DadosPredio] = {}
static var _moveis: Dictionary[String, Mesh] = {}

var casa: Vector2i
var planta: PlantaCidade.Quarteirao
var perto: bool = false

var _tarefas: Array[Callable] = []
var _de_perto: Node3D
## Pares [prédio, molde simples da sombra].
var _sombras: Array[Array] = []


static func dados_de(nome: String) -> DadosPredio:
	if not _dados.has(nome):
		_dados[nome] = load(PREDIOS % nome)
	return _dados[nome]


static func malha_do_movel(nome: String) -> Mesh:
	if _moveis.is_empty():
		var cena: Node = MOVEIS.instantiate()
		for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
			_moveis[String(no.name)] = (no as MeshInstance3D).mesh
		cena.free()
	return _moveis[nome]


## Ao sair da cidade, solta as malhas guardadas.
static func esquecer() -> void:
	arvoredo = null
	_dados.clear()
	_moveis.clear()


func _init(qual: Vector2i) -> void:
	casa = qual
	planta = PlantaCidade.montar(casa)
	position = PlantaCidade.origem(casa)
	name = "Bloco_%d_%d" % [casa.x, casa.y]
	_tarefas = [_criar_chao, _criar_longe]


## Falta montar alguma coisa?
func pendente() -> bool:
	return not _tarefas.is_empty()


func passo() -> void:
	if pendente():
		(_tarefas.pop_front() as Callable).call()


func aproximar(ligado: bool) -> void:
	if ligado == perto:
		return
	perto = ligado
	if not ligado:
		if _de_perto != null:
			_de_perto.queue_free()
			_de_perto = null
			_sombras.clear()
		_tarefas = _tarefas.filter(func(tarefa: Callable) -> bool: return tarefa.get_method() in [&"_criar_chao", &"_criar_longe"])
		return
	_tarefas.append(_criar_base)
	for indice: int in planta.predios.size():
		_tarefas.append(_criar_predio.bind(indice))
	_tarefas.append(_criar_enfeites)
	_tarefas.append(_criar_mata)
	for indice: int in planta.veiculos.size():
		_tarefas.append(_criar_veiculo.bind(indice))


# --- Chão --------------------------------------------------------------------

func _criar_chao() -> void:
	var lapis: Dictionary[String, SurfaceTool] = {}
	var l: float = PlantaCidade.LADO
	var r: float = PlantaCidade.MEIA_RUA
	var y: float = PlantaCidade.DEGRAU
	var ruas: Array[bool] = planta.ruas
	var urbana: bool = PlantaCidade.urbana(casa)
	var x0: float = r if ruas[2] else 0.0
	var x1: float = l - r if ruas[3] else l
	var z0: float = r if ruas[0] else 0.0
	var z1: float = l - r if ruas[1] else l
	# Asfalto: norte e sul de ponta a ponta; oeste e leste no meio.
	if ruas[0]:
		_piso(lapis, "asfalto", Rect2(0.0, 0.0, l, r), 0.0)
	if ruas[1]:
		_piso(lapis, "asfalto", Rect2(0.0, l - r, l, r), 0.0)
	if ruas[2]:
		_piso(lapis, "asfalto", Rect2(0.0, z0, r, z1 - z0), 0.0)
	if ruas[3]:
		_piso(lapis, "asfalto", Rect2(l - r, z0, r, z1 - z0), 0.0)
	_faixas(lapis)
	# Cantos onde a rua dos vizinhos dobra sem passar por aqui.
	for canto: int in 4:
		var norte: bool = canto < 2
		var oeste: bool = canto % 2 == 0
		if ruas[0 if norte else 1] or ruas[2 if oeste else 3]:
			continue
		var de_lado: Vector2i = casa + (Vector2i.LEFT if oeste else Vector2i.RIGHT)
		if PlantaCidade.ruas_de(de_lado)[0 if norte else 1]:
			_piso(lapis, "asfalto", Rect2(0.0 if oeste else l - r, 0.0 if norte else l - r, r, r), y + 0.012)
	var c: float = PlantaCidade.CALCADA if urbana else 0.0
	var lote: Rect2 = Rect2(x0 + (c if ruas[2] else 0.0), z0 + (c if ruas[0] else 0.0), 0.0, 0.0)
	lote.end = Vector2(x1 - (c if ruas[3] else 0.0), z1 - (c if ruas[1] else 0.0))
	# No centro velho a calçada é de pedra.
	var calcamento: String = "pedra" if planta.zona in ["a", "q", "c"] else "calcada"
	if urbana:
		_piso(lapis, calcamento, Rect2(x0, z0, x1 - x0, c), y)
		_piso(lapis, calcamento, Rect2(x0, z1 - c, x1 - x0, c), y)
		_piso(lapis, calcamento, Rect2(x0, z0 + c, c, z1 - z0 - c * 2.0), y)
		_piso(lapis, calcamento, Rect2(x1 - c, z0 + c, c, z1 - z0 - c * 2.0), y)
	# O lote, recortado onde há pisos especiais em cima só quando cobrem tudo.
	var coberto: bool = not planta.pisos.is_empty() and (planta.pisos[0][0] as Rect2).encloses(lote.grow(-0.1))
	if not coberto:
		_gramado(lapis, lote, y)
	for area: Array in planta.pisos:
		_piso(lapis, area[1], area[0], y + (0.0 if coberto else 0.015))
	if urbana:
		for lado: int in 4:
			var centro: Vector3 = [Vector3(l * 0.5, 0.0, z0), Vector3(l * 0.5, 0.0, z1), Vector3(x0, 0.0, l * 0.5), Vector3(x1, 0.0, l * 0.5)][lado]
			var comprido: float = (x1 - x0) if lado < 2 else (z1 - z0)
			PecaMalha.caixa(_lapis(lapis, "concreto"), centro + Vector3.UP * 0.035, Vector3(comprido, 0.09, 0.16) if lado < 2 else Vector3(0.16, 0.09, comprido), 0.0)
	for muro: Array in planta.muros:
		var tam: Vector3 = muro[1]
		PecaMalha.caixa(_lapis(lapis, muro[2]), (muro[0] as Vector3) + Vector3.UP * (tam.y * 0.5 + y), tam, 0.0)
	var malha: ArrayMesh = ArrayMesh.new()
	for nome: String in lapis:
		lapis[nome].generate_tangents()
		lapis[nome].set_material(PROPRIOS[nome] if PROPRIOS.has(nome) else load(M % nome))
		lapis[nome].commit(malha)
	_mostrar(self, malha, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _lapis(lapis: Dictionary[String, SurfaceTool], nome: String) -> SurfaceTool:
	if not lapis.has(nome):
		lapis[nome] = SurfaceTool.new()
		lapis[nome].begin(Mesh.PRIMITIVE_TRIANGLES)
		lapis[nome].set_color(Color.WHITE)
	return lapis[nome]


func _piso(lapis: Dictionary[String, SurfaceTool], nome: String, area: Rect2, y: float) -> void:
	var centro: Vector2 = area.get_center()
	PecaMalha.face(_lapis(lapis, nome), Vector3(centro.x, y, centro.y), Vector3.RIGHT, Vector3.FORWARD, area.size.x, area.size.y)


## Folhas no mato, grama rala na praça, seca em metade do bairro.
func _grama() -> String:
	if planta.zona in ["f", "k"]:
		return "folhas"
	if planta.zona == "q":
		return "grama_rala"
	return "grama_seca" if (casa.x * 7 + casa.y * 3) % 3 == 0 else "grama"


## Grama em quadros de tons diferentes, para não parecer um tapete.
func _gramado(lapis: Dictionary[String, SurfaceTool], area: Rect2, y: float) -> void:
	var caneta: SurfaceTool = _lapis(lapis, _grama())
	var partes: int = 6
	var passo_x: float = area.size.x / partes
	var passo_z: float = area.size.y / partes
	var tom: Callable = func(x: float, z: float) -> Color:
		var onda: float = sin((x + position.x) * 0.13) * cos((z + position.z) * 0.17) + sin((x + z + position.x) * 0.31) * 0.5
		return Color(0.78, 0.76, 0.7).lerp(Color(1.05, 1.0, 0.86), clampf(onda * 0.35 + 0.5, 0.0, 1.0))
	caneta.set_normal(Vector3.UP)
	for i: int in partes:
		for j: int in partes:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x: float = area.position.x + (i + canto.x) * passo_x
				var z: float = area.position.y + (j + canto.y) * passo_z
				caneta.set_color(tom.call(x, z))
				caneta.set_uv(Vector2(x, z))
				caneta.add_vertex(Vector3(x, y, z))


## Faixas tracejadas no meio da rua e de pedestres nas esquinas, já gastas.
func _faixas(lapis: Dictionary[String, SurfaceTool]) -> void:
	var l: float = PlantaCidade.LADO
	for lado: int in 4:
		if not planta.ruas[lado]:
			continue
		var trecho: float = 9.0
		while trecho < l - 9.0:
			var a: Vector3 = PlantaCidade.na_borda(lado, trecho, 0.04)
			_piso(lapis, "faixa", Rect2(a.x - 1.1, a.z - 0.07, 2.2, 0.14) if lado < 2 else Rect2(a.x - 0.07, a.z - 1.1, 0.14, 2.2), 0.012)
			trecho += 5.1
		if PlantaCidade.urbana(casa):
			for ponta: float in [6.6, l - 6.6]:
				for risca: int in 4:
					var b: Vector3 = PlantaCidade.na_borda(lado, ponta, 0.7 + risca * 1.15)
					_piso(lapis, "faixa", Rect2(b.x - 1.2, b.z - 0.25, 2.4, 0.5) if lado < 2 else Rect2(b.x - 0.25, b.z - 1.2, 0.5, 2.4), 0.012)


# --- Longe -------------------------------------------------------------------

func _criar_longe() -> void:
	for predio: Array in planta.predios:
		var simples: MeshInstance3D = _mostrar(self, dados_de(predio[0]).longe, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		simples.transform = predio[1]
		simples.visibility_range_begin = TROCA
	if planta.arvores.is_empty():
		return
	var arvores: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.de_longe, null, planta.arvores, 0, 1)
	arvores.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arvores.visibility_range_begin = TROCA + 8.0
	add_child(arvores)


# --- Perto -------------------------------------------------------------------

func _criar_base() -> void:
	_de_perto = Node3D.new()
	add_child(_de_perto)
	var corpo: StaticBody3D = _corpo()
	corpo.set_meta(&"quarteirao", true)
	var l: float = PlantaCidade.LADO
	var r: float = PlantaCidade.MEIA_RUA
	var x0: float = r if planta.ruas[2] else 0.0
	var x1: float = l - r if planta.ruas[3] else l
	var z0: float = r if planta.ruas[0] else 0.0
	var z1: float = l - r if planta.ruas[1] else l
	_caixa(corpo, Vector3((x0 + x1) * 0.5, PlantaCidade.DEGRAU - 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, 1.0, z1 - z0))
	for muro: Array in planta.muros:
		var tam: Vector3 = muro[1]
		_caixa(corpo, (muro[0] as Vector3) + Vector3.UP * tam.y * 0.5, tam)
	var regiao: NavigationRegion3D = NavigationRegion3D.new()
	regiao.navigation_mesh = caminho_de(casa)
	_de_perto.add_child(regiao)


## Mapa de passagem do quarteirão. O mato é livre: um quadrado só.
static func caminho_de(qual: Vector2i) -> NavigationMesh:
	var arquivo: String = CAMINHOS % [qual.x, qual.y]
	if PlantaCidade.zona(qual) != "f":
		return load(arquivo) if ResourceLoader.exists(arquivo) else null
	var malha: NavigationMesh = NavigationMesh.new()
	malha.cell_size = 0.1
	malha.cell_height = 0.1
	var l: float = PlantaCidade.LADO
	malha.vertices = [Vector3(0.0, 0.1, 0.0), Vector3(l, 0.1, 0.0), Vector3(l, 0.1, l), Vector3(0.0, 0.1, l)]
	malha.add_polygon([0, 1, 2, 3])
	return malha


func _criar_predio(indice: int) -> void:
	var nome: String = planta.predios[indice][0]
	var dados: DadosPredio = dados_de(nome)
	var no: Node3D = Node3D.new()
	no.transform = planta.predios[indice][1]
	_de_perto.add_child(no)
	var paredes: MeshInstance3D = _mostrar(no, dados.fora, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	paredes.visibility_range_end = TROCA
	var sombra: MeshInstance3D = _mostrar(no, dados.longe, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	sombra.visibility_range_end = TROCA
	_sombras.append([paredes, sombra])
	sombrear()
	if dados.dentro != null:
		var recheio: MeshInstance3D = _mostrar(no, dados.dentro, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		recheio.visibility_range_end = ALCANCE_DENTRO
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	corpo.set_meta(&"piso", Passos.Piso.CONCRETO if nome in SEM_ECO else Passos.Piso.AZULEJO)
	var formas: Array[BoxShape3D] = dados.formas()
	for vez: int in formas.size():
		var dono: int = corpo.create_shape_owner(corpo)
		var giro: Vector3 = dados.caixas[vez * 3 + 2]
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.from_euler(giro), dados.caixas[vez * 3]))
		corpo.shape_owner_add_shape(dono, formas[vez])
	no.add_child(corpo)
	for peca: Dictionary in dados.pecas:
		if peca["tipo"] == &"letreiro":
			no.add_child(_criar_letreiro(peca))


## Na qualidade alta a sombra sai do prédio inteiro; na média, da versão simples dele.
func sombrear() -> void:
	var inteira: bool = Configuracoes.obter_int(&"qualidade") >= 2
	for par: Array in _sombras:
		(par[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if inteira else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(par[1] as MeshInstance3D).visible = not inteira


func _criar_letreiro(peca: Dictionary) -> Label3D:
	var letras: Label3D = Label3D.new()
	letras.text = peca["texto"]
	letras.font_size = 96
	letras.pixel_size = float(peca["altura"]) / 80.0
	letras.modulate = peca["cor"]
	letras.outline_size = 0
	letras.shaded = true
	letras.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	letras.position = peca["onde"]
	letras.rotation.y = peca["giro"]
	letras.visibility_range_end = TROCA
	return letras


func _criar_enfeites() -> void:
	var corpo: StaticBody3D = _corpo()
	corpo.set_meta(&"piso", Passos.Piso.CONCRETO)
	for nome: String in planta.enfeites:
		var malha: Mesh = malha_do_movel(nome)
		var lugares: Array = planta.enfeites[nome]
		var grupo: MultiMesh = MultiMesh.new()
		grupo.transform_format = MultiMesh.TRANSFORM_3D
		grupo.mesh = malha
		grupo.instance_count = lugares.size()
		var medida: AABB = malha.get_aabb()
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = medida.size * Vector3(0.9, 0.96, 0.9)
		for indice: int in lugares.size():
			var onde: Transform3D = lugares[indice]
			grupo.set_instance_transform(indice, onde)
			if nome in ["papelao", "cadeira_plastica"]:
				continue
			var dono: int = corpo.create_shape_owner(corpo)
			corpo.shape_owner_set_transform(dono, onde.translated_local(Vector3.UP * medida.size.y * 0.5))
			corpo.shape_owner_add_shape(dono, forma)
		var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
		no.multimesh = grupo
		no.material_override = TINTA_MOVEIS
		no.visibility_range_end = ALCANCE_ENFEITE
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_de_perto.add_child(no)


func _criar_mata() -> void:
	if not planta.arvores.is_empty():
		for tipo: int in Arvoredo.TIPOS:
			var troncos: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.troncos[tipo], Arvoredo.CASCA, planta.arvores, tipo, Arvoredo.TIPOS)
			var copas: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.copas[tipo], arvoredo.copa, planta.arvores, tipo, Arvoredo.TIPOS)
			copas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for no: MultiMeshInstance3D in [troncos, copas]:
				no.visibility_range_end = TROCA + 8.0
				_de_perto.add_child(no)
		var corpo: StaticBody3D = _corpo()
		corpo.set_meta(&"piso", Passos.Piso.MATO)
		var forma: CylinderShape3D = CylinderShape3D.new()
		forma.radius = 0.36
		forma.height = 5.0
		for arvore: Vector3 in planta.arvores:
			var dono: int = corpo.create_shape_owner(corpo)
			corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, Vector3(arvore.x, 2.4, arvore.z)))
			corpo.shape_owner_add_shape(dono, forma)
	if not planta.moitas.is_empty():
		var moitas: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.moita, arvoredo.folha_moita, planta.moitas, 0, 1)
		moitas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		moitas.visibility_range_end = 56.0
		_de_perto.add_child(moitas)


func _criar_veiculo(indice: int) -> void:
	var ficha: Array = planta.veiculos[indice]
	var carro: Veiculo = Veiculo.new()
	carro.modelo = ficha[0]
	carro.transform = ficha[1]
	carro.tem_alarme = ficha[2]
	carro.luzes = ficha[3]
	carro.barro = 0.45 + fposmod(indice * 0.37 + casa.x * 0.21, 0.5)
	carro.some_a = 78.0
	_de_perto.add_child(carro)


func _corpo() -> StaticBody3D:
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	_de_perto.add_child(corpo)
	return corpo


func _caixa(corpo: StaticBody3D, centro: Vector3, tamanho: Vector3) -> void:
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	var dono: int = corpo.create_shape_owner(corpo)
	corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, centro))
	corpo.shape_owner_add_shape(dono, forma)


func _mostrar(pai: Node3D, malha: Mesh, sombra: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = malha
	no.cast_shadow = sombra
	pai.add_child(no)
	return no
