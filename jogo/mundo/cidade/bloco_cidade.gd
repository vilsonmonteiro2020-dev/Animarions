class_name BlocoCidade
extends Node3D
## Uma quadra de 64 m, montada aos poucos: um passo por quadro, para o jogo não engasgar.
##
## Longe, só chão e árvores; as fachadas de Manhattan são da VistaCidade. Perto, tudo: toldos, colisão,
## interiores, carros e o caminho dos zumbis. Portas e armários são criados à parte, pelo Carregador.

## Distância em que o prédio completo dá lugar à versão simples (m).
const TROCA: float = 74.0
## Daqui em diante as árvores trocam folha por folha pela versão simples.
const TROCA_ARVORE: Array[float] = [32.0, 44.0, 60.0]
## Só bem de perto a copa tem todos os ramos.
const TROCA_COPA: Array[float] = [9.0, 16.0, 26.0]
## Até onde se vê o interior pelo vidro; além disso, vidro_loja já escureceu.
const ALCANCE_DENTRO: Array[float] = [15.0, 22.0, 30.0]
const VIDRO: ShaderMaterial = preload("res://mundo/cidade/materiais/vidro_loja.tres")
const ALCANCE_ENFEITE: float = 52.0
## Postes e semáforos marcam a rua: aparecem até mais longe.
const ALCANCE_POSTE: float = 120.0
const ALCANCE_DETALHE: float = 100.0
const ALCANCE_PLACA: float = 34.0
## Tronco do poste; o resto dele fica alto demais para esbarrar.
const FINOS: Dictionary[String, Vector3] = {"poste_rua": Vector3(0.3, 5.0, 0.3), "semaforo": Vector3(0.34, 5.0, 0.34)}
const CAMINHOS: String = "res://mundo/cidade/caminhos/%d_%d.res"
const PREDIOS: String = "res://mundo/cidade/predios/%s.res"
const QUADRAS: String = "res://mundo/cidade/quadras/%d_%d.res"
const M: String = "res://mundo/cidade/materiais/%s.tres"
const RUA: MeshLibrary = preload("res://mundo/cidade/modelos/rua.res")
const MOVEIS: PackedScene = preload("res://mundo/cidade/modelos/moveis.glb")
const TINTA_MOVEIS: Material = preload("res://mundo/cidade/modelos/moveis.tres")
## Madeira e cimento soam mais surdos. Os outros prédios têm piso frio.
const SEM_ECO: Array[String] = ["moradia", "oficina", "hospital", "escadaria"]

## Não barram ninguém.
const MOLES: Array[String] = ["papelao", "cadeira_plastica"]

static var arvoredo: Arvoredo
static var _dados: Dictionary[String, DadosPredio] = {}
static var _moveis: Dictionary[String, Mesh] = {}

var casa: Vector2i
var planta: PlantaCidade.Quarteirao
var perto: bool = false

var _tarefas: Array[Callable] = []
var _de_perto: Node3D
var _forma: DadosQuadra
## Cada interior: [desenho, do mundo para o prédio, metade das medidas].
var _recheios: Array[Array] = []


static func _qualidade() -> int:
	return clampi(Configuracoes.obter_int(&"qualidade"), 0, 2)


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
		for numero: int in RUA.get_item_list():
			_moveis[RUA.get_item_name(numero)] = RUA.get_item_mesh(numero)
	return _moveis[nome]


## O tamanho sólido de um objeto de rua.
static func corpo_do_movel(nome: String) -> Vector3:
	return FINOS[nome] if FINOS.has(nome) else malha_do_movel(nome).get_aabb().size * Vector3(0.9, 0.96, 0.9)


## Ao sair da cidade, solta as malhas guardadas.
static func esquecer() -> void:
	arvoredo = null
	_dados.clear()
	_moveis.clear()
	PlantaCidade.esquecer()


func _init(qual: Vector2i) -> void:
	casa = qual
	planta = PlantaCidade.montar(casa)
	position = PlantaCidade.origem(casa)
	name = "Bloco_%d_%d" % [casa.x, casa.y]
	_tarefas = [_criar_chao, _criar_longe]
	# O arquivo vai sendo lido enquanto a vez dele não chega.
	ResourceLoader.load_threaded_request(QUADRAS % [casa.x, casa.y])


## Falta montar alguma coisa?
func pendente() -> bool:
	return not _tarefas.is_empty()


func passo() -> void:
	if pendente():
		(_tarefas.pop_front() as Callable).call()


func aproximar(ligado: bool) -> void:
	VIDRO.set_shader_parameter(&"some", Vector2(0.72, 0.96) * ALCANCE_DENTRO[_qualidade()])
	if ligado == perto:
		return
	perto = ligado
	if not ligado:
		if _de_perto != null:
			_recheios.clear()
			_de_perto.queue_free()
			_de_perto = null
		_tarefas = _tarefas.filter(func(tarefa: Callable) -> bool: return tarefa.get_method() in [&"_criar_chao", &"_criar_longe"])
		return
	_tarefas.append(_criar_base)
	for indice: int in planta.predios.size():
		_tarefas.append(_criar_predio.bind(indice))
	_tarefas.append(_criar_detalhes)
	_tarefas.append(_criar_enfeites)
	_tarefas.append(_criar_mata)
	for indice: int in planta.veiculos.size():
		_tarefas.append(_criar_veiculo.bind(indice))


# --- Longe -------------------------------------------------------------------

func _criar_chao() -> void:
	_forma = ResourceLoader.load_threaded_get(QUADRAS % [casa.x, casa.y])
	_mostrar(self, _forma.chao, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _criar_longe() -> void:
	for predio: Array in planta.predios:
		var dados: DadosPredio = dados_de(predio[0])
		if dados.longe != null:
			var simples: MeshInstance3D = _mostrar(self, dados.longe, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			simples.transform = predio[1]
			simples.visibility_range_begin = TROCA
	if planta.arvores.is_empty():
		return
	var arvores: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.de_longe, null, planta.arvores, 0, 1)
	arvores.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arvores.visibility_range_begin = TROCA_ARVORE[_qualidade()]
	add_child(arvores)


# --- Perto -------------------------------------------------------------------

func _criar_base() -> void:
	_de_perto = Node3D.new()
	add_child(_de_perto)
	var corpo: StaticBody3D = _corpo()
	corpo.set_meta(&"quarteirao", true)
	for triangulos: PackedVector3Array in [_forma.solo, _forma.paredes]:
		if triangulos.is_empty():
			continue
		var solido: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		# Dos dois lados: de um só, dava para escorregar pela quina de uma loja para dentro do vão do prédio.
		solido.backface_collision = true
		solido.set_faces(triangulos)
		var dono: int = corpo.create_shape_owner(corpo)
		corpo.shape_owner_add_shape(dono, solido)
	var regiao: NavigationRegion3D = NavigationRegion3D.new()
	regiao.navigation_mesh = load(CAMINHOS % [casa.x, casa.y])
	_de_perto.add_child(regiao)


func _criar_detalhes() -> void:
	if _forma.detalhes != null:
		var enfeite: MeshInstance3D = _mostrar(_de_perto, _forma.detalhes, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		enfeite.visibility_range_end = ALCANCE_DETALHE
	for placa: Array in planta.placas:
		var onde: Transform3D = placa[0]
		_escrever_placa(placa[1], onde.translated_local(Vector3(0.52, 3.22, 0.0)))
		_escrever_placa(placa[2], onde.translated_local(Vector3(0.0, 3.54, 0.52)).rotated_local(Vector3.UP, PI * 0.5))


## Nome da rua nos dois lados da placa verde, como nas esquinas de Nova York.
func _escrever_placa(nome: String, onde: Transform3D) -> void:
	for lado: int in 2:
		var letras: Label3D = Label3D.new()
		letras.text = nome
		letras.font_size = 64
		letras.pixel_size = 0.0022
		letras.outline_size = 0
		letras.shaded = true
		letras.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		letras.width = 440.0
		letras.visibility_range_end = ALCANCE_PLACA
		letras.transform = onde.rotated_local(Vector3.UP, PI * lado).translated_local(Vector3(0.0, 0.0, 0.018))
		_de_perto.add_child(letras)


func _criar_predio(indice: int) -> void:
	var nome: String = planta.predios[indice][0]
	var dados: DadosPredio = dados_de(nome)
	var no: Node3D = Node3D.new()
	no.transform = planta.predios[indice][1]
	_de_perto.add_child(no)
	var paredes: MeshInstance3D = _mostrar(no, dados.fora, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if dados.longe != null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	paredes.visibility_range_end = TROCA
	if dados.dentro != null:
		var recheio: MeshInstance3D = _mostrar(no, dados.dentro, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		recheio.visibility_range_end = ALCANCE_DENTRO[_qualidade()] + dados.medida.length() * 0.5
		if dados.longe == null:
			_recheios.append([recheio, (Transform3D(Basis.IDENTITY, position) * no.transform).affine_inverse(), dados.medida * 0.5])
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
			no.add_child(_criar_letreiro(peca, indice + casa.x * 7 + casa.y * 13))


## Um térreo só tem vidro na frente: visto de trás ou muito de lado, não há por que desenhar o que tem dentro.
func espiar(de: Vector3) -> void:
	for recheio: Array in _recheios:
		var olho: Vector3 = (recheio[1] as Transform3D) * de
		var meia: Vector2 = recheio[2]
		(recheio[0] as Node3D).visible = (olho.z > meia.y - 0.6 and absf(olho.x) - meia.x < 5.0 * (olho.z - meia.y) + 3.0) or (absf(olho.x) < meia.x + 1.0 and olho.z > -meia.y - 1.0)


func _criar_letreiro(peca: Dictionary, qual: int) -> Label3D:
	var letras: Label3D = Label3D.new()
	var nomes: Array = peca.get("nomes", [])
	letras.text = peca["texto"] if nomes.is_empty() else nomes[qual % nomes.size()]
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
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = corpo_do_movel(nome)
		for indice: int in lugares.size():
			var onde: Transform3D = lugares[indice]
			grupo.set_instance_transform(indice, onde)
			if nome in MOLES:
				continue
			var dono: int = corpo.create_shape_owner(corpo)
			corpo.shape_owner_set_transform(dono, onde.translated_local(Vector3.UP * forma.size.y * 0.5))
			corpo.shape_owner_add_shape(dono, forma)
		var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
		no.multimesh = grupo
		if RUA.find_item_by_name(nome) < 0:
			no.material_override = TINTA_MOVEIS
		no.visibility_range_end = ALCANCE_POSTE if FINOS.has(nome) else ALCANCE_ENFEITE
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_de_perto.add_child(no)


	_acender_postes()


func _acender_postes() -> void:
	var acesos: Array[Transform3D] = LuzesDaRua.acesos(planta)
	if acesos.is_empty():
		return
	var grupo: MultiMesh = MultiMesh.new()
	grupo.transform_format = MultiMesh.TRANSFORM_3D
	grupo.mesh = LuzesDaRua.malha()
	grupo.instance_count = acesos.size()
	for indice: int in acesos.size():
		grupo.set_instance_transform(indice, acesos[indice])
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = grupo
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.visibility_range_end = ALCANCE_POSTE + 40.0
	no.add_to_group(&"clarao")
	_de_perto.add_child(no)


func _criar_mata() -> void:
	if not planta.arvores.is_empty():
		for tipo: int in Arvoredo.TIPOS:
			var troncos: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.troncos[tipo], Arvoredo.CASCA, planta.arvores, tipo, Arvoredo.TIPOS)
			var perto_dela: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.copas[tipo], arvoredo.copa, planta.arvores, tipo, Arvoredo.TIPOS)
			var meio: MultiMeshInstance3D = Arvoredo.grupo(arvoredo.copas_simples[tipo], arvoredo.copa, planta.arvores, tipo, Arvoredo.TIPOS)
			for no: MultiMeshInstance3D in [troncos, perto_dela, meio]:
				no.visibility_range_end = TROCA_ARVORE[_qualidade()]
				if no != troncos and Configuracoes.obter_int(&"qualidade") < 2:
					no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_de_perto.add_child(no)
			perto_dela.visibility_range_end = TROCA_COPA[_qualidade()]
			meio.visibility_range_begin = TROCA_COPA[_qualidade()]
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


func _mostrar(pai: Node3D, malha: Mesh, sombra: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = malha
	no.cast_shadow = sombra
	pai.add_child(no)
	return no
