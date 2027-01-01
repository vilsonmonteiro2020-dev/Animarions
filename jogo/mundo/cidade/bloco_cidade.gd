class_name BlocoCidade
extends Node3D
## Uma quadra de 64 m, montada aos poucos: um passo por quadro, para o jogo não engasgar.
##
## Longe, só o chão; casas, árvores e roças ao longe são da VistaCidade. Perto, tudo: plantas, colisão,
## interiores, carros e o caminho dos zumbis. Portas e armários são criados à parte, pelo Carregador.

## Distância em que o prédio completo dá lugar à versão simples (m).
const TROCA: Array[float] = [50.0, 60.0, 74.0]
## Daqui em diante cada árvore vira um cartão da VistaCidade.
const TROCA_ARVORE: Array[float] = [32.0, 44.0, 60.0]
## Só bem de perto a copa tem todos os ramos.
const TROCA_COPA: Array[float] = [9.0, 16.0, 26.0]
## Até onde se vê o interior pelo vidro; além disso, vidro_loja já escureceu.
const ALCANCE_DENTRO: Array[float] = [15.0, 22.0, 30.0]
const VIDRO: ShaderMaterial = preload("res://mundo/cidade/materiais/vidro_loja.tres")
const ALCANCE_ENFEITE: float = 52.0
const ALCANCE_MOITA: float = 40.0
## O mesmo de vale/milho_longe.tres.
const ALCANCE_LAVOURA: float = 36.0
## Tratores, cercas e fardos aparecem de longe, no meio do pasto.
const GRANDE: float = 2.0
const ALCANCE_GRANDE: float = 84.0
## Postes e semáforos marcam a rua: aparecem até mais longe.
const ALCANCE_POSTE: float = 120.0
const ALCANCE_DETALHE: float = 100.0
const ALCANCE_PLACA: float = 34.0
## Tronco do poste; o resto dele fica alto demais para esbarrar.
const FINOS: Dictionary[String, Vector3] = {"poste_rua": Vector3(0.3, 5.0, 0.3), "semaforo": Vector3(0.34, 5.0, 0.34),
	"poste_madeira": Vector3(0.32, 5.0, 0.32), "placa_rua": Vector3(0.12, 3.0, 0.12), "sinal_trem": Vector3(0.12, 3.0, 0.12)}
const CAMINHOS: String = "res://mundo/cidade/caminhos/%d_%d.res"
const PREDIOS: String = "res://mundo/cidade/predios/%s.res"
const QUADRAS: String = "res://mundo/cidade/quadras/%d_%d.res"
const M: String = "res://mundo/cidade/materiais/%s.tres"
const RUA: MeshLibrary = preload("res://mundo/cidade/modelos/rua.res")
const MOVEIS: PackedScene = preload("res://mundo/cidade/modelos/moveis.glb")
const TINTA_MOVEIS: Material = preload("res://mundo/cidade/modelos/moveis.tres")
## Madeira e cimento soam mais surdos. Os outros prédios têm piso frio.
const SEM_ECO: Array[String] = ["moradia", "oficina", "hospital", "casa_a", "casa_b", "sobrado", "cabana", "celeiro", "galpao", "galinheiro", "capela",
	"quartel", "torre_controle", "torre_vigia", "vagao", "trapiche", "castelo", "farol", "estacao"]
## Assoalho: o passo range e bate oco.
const DE_MADEIRA: Array[String] = ["cabana", "celeiro", "galinheiro", "capela", "trapiche", "vagao", "casa_a", "casa_b", "sobrado"]
## Aqui se pisa no próprio mato.
const NO_MATO: Array[String] = ["acampamento", "barracas", "moinho", "caixa_dagua", "barraca_militar"]

## As árvores de uma quadra de mata são plantadas em tantas vezes.
const PARTES: int = 4
## Não barram ninguém.
const MOLES: Array[String] = ["papelao", "cadeira_plastica"]

static var arvoredo: Arvoredo
static var _sombras: Dictionary[String, Mesh] = {}
static var _dados: Dictionary[String, DadosPredio] = {}
## A memória da partida, do Carregador: diz quais janelas já foram quebradas.
static var memoria: Dictionary[String, Variant] = {}
static var _moveis: Dictionary[String, Mesh] = {}

var casa: Vector2i
var planta: PlantaCidade.Quarteirao
var perto: bool = false

var _tarefas: Array[Callable] = []
var _de_perto: Node3D
var _forma: DadosQuadra
## Paredes e corpo de cada prédio montado, para abrir as janelas.
var _paredes: Dictionary[int, MeshInstance3D] = {}
var _corpos: Dictionary[int, StaticBody3D] = {}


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


## O prédio inteiro como uma malha só, sem os vidros.
static func _sombra_de(nome: String) -> Mesh:
	if not _sombras.has(nome):
		var fora: Mesh = dados_de(nome).fora
		var pontos: PackedVector3Array = []
		for parte: int in fora.get_surface_count():
			if fora.surface_get_material(parte) == VIDRO:
				continue
			var listas: Array = fora.surface_get_arrays(parte)
			var de: PackedVector3Array = listas[Mesh.ARRAY_VERTEX]
			if listas[Mesh.ARRAY_INDEX] == null:
				pontos.append_array(de)
				continue
			for qual: int in listas[Mesh.ARRAY_INDEX] as PackedInt32Array:
				pontos.append(de[qual])
		var tudo: Array = []
		tudo.resize(Mesh.ARRAY_MAX)
		tudo[Mesh.ARRAY_VERTEX] = pontos
		var malha: ArrayMesh = ArrayMesh.new()
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tudo)
		_sombras[nome] = malha
	return _sombras[nome]


## O tamanho sólido de um objeto de rua.
static func corpo_do_movel(nome: String) -> Vector3:
	return FINOS[nome] if FINOS.has(nome) else malha_do_movel(nome).get_aabb().size * Vector3(0.9, 0.96, 0.9)


## Ao sair da cidade, solta as malhas guardadas.
static func esquecer() -> void:
	arvoredo = null
	memoria = {}
	_dados.clear()
	_sombras.clear()
	_moveis.clear()
	PlantaCidade.esquecer()


func _init(qual: Vector2i) -> void:
	casa = qual
	planta = PlantaCidade.montar(casa)
	position = PlantaCidade.origem(casa)
	name = "Bloco_%d_%d" % [casa.x, casa.y]
	_tarefas = [_criar_chao]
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
			_de_perto.queue_free()
			_de_perto = null
			_paredes.clear()
			_corpos.clear()
		_tarefas = _tarefas.filter(func(tarefa: Callable) -> bool: return tarefa.get_method() == &"_criar_chao")
		return
	_tarefas.append(_criar_base)
	for indice: int in planta.predios.size():
		_tarefas.append(_criar_predio.bind(indice))
	_tarefas.append(_criar_detalhes)
	_tarefas.append(_criar_enfeites)
	for vez: int in PARTES:
		_tarefas.append(_plantar_arvores.bind(vez))
	_tarefas.append(_criar_troncos)
	_tarefas.append(_criar_moitas)
	for tipo: String in planta.lavouras:
		_tarefas.append(_plantar_roca.bind(tipo))
	for indice: int in planta.veiculos.size():
		_tarefas.append(_criar_veiculo.bind(indice))


# --- Longe -------------------------------------------------------------------

func _criar_chao() -> void:
	_forma = ResourceLoader.load_threaded_get(QUADRAS % [casa.x, casa.y])
	_mostrar(self, _forma.chao, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


# --- Perto -------------------------------------------------------------------

func _criar_base() -> void:
	_de_perto = Node3D.new()
	add_child(_de_perto)
	var corpo: StaticBody3D = _corpo()
	corpo.set_meta(&"quarteirao", true)
	var solido: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	solido.set_faces(_forma.solo)
	corpo.shape_owner_add_shape(corpo.create_shape_owner(corpo), solido)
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


## Nome da rua nos dois lados da placa azul.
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
	var paredes: MeshInstance3D = _mostrar(no, dados.fora, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	paredes.visibility_range_end = TROCA[_qualidade()]
	paredes.add_to_group(&"predio_perto")
	# As paredes têm um desenho por material; a sombra, que não tem cor, sai numa peça só.
	_mostrar(no, _sombra_de(nome), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if dados.dentro != null:
		var recheio: MeshInstance3D = _mostrar(no, dados.dentro, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		recheio.visibility_range_end = ALCANCE_DENTRO[_qualidade()] + dados.medida.length() * 0.5
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	corpo.set_meta(&"piso", Passos.Piso.MATO if nome in NO_MATO else Passos.Piso.MADEIRA if nome in DE_MADEIRA else Passos.Piso.CONCRETO if nome in SEM_ECO else Passos.Piso.AZULEJO)
	var formas: Array[BoxShape3D] = dados.formas()
	for vez: int in formas.size():
		var dono: int = corpo.create_shape_owner(corpo)
		var giro: Vector3 = dados.caixas[vez * 3 + 2]
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.from_euler(giro), dados.caixas[vez * 3]))
		corpo.shape_owner_add_shape(dono, formas[vez])
	no.add_child(corpo)
	_paredes[indice] = paredes
	_corpos[indice] = corpo
	if not dados.janelas.is_empty():
		abrir_janelas(indice)
	for peca: Dictionary in dados.pecas:
		if peca["tipo"] == &"letreiro":
			no.add_child(_criar_letreiro(peca, indice + casa.x * 7 + casa.y * 13))


# --- Janelas quebradas ----------------------------------------------------------

static func chave_da_janela(qual: Vector2i, predio: int, janela: int) -> String:
	return "%d_%d_%d_j%d" % [qual.x, qual.y, predio, janela]


## Tira vidro, tábuas e o caixilho do meio das janelas que a memória diz que estão abertas.
func abrir_janelas(indice: int) -> void:
	if not _paredes.has(indice):
		return
	var dados: DadosPredio = dados_de(planta.predios[indice][0])
	var abertas: Array[Dictionary] = []
	for qual: int in dados.janelas.size():
		if memoria.has(chave_da_janela(casa, indice, qual)):
			abertas.append(dados.janelas[qual])
			_corpos[indice].shape_owner_set_disabled(int(dados.janelas[qual]["caixa"]), true)
	if not abertas.is_empty():
		_paredes[indice].mesh = JanelaQuebrada.recortar(dados.fora, abertas)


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
	letras.visibility_range_end = TROCA[_qualidade()]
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
		no.visibility_range_end = ALCANCE_POSTE if FINOS.has(nome) else ALCANCE_GRANDE if malha.get_aabb().get_longest_axis_size() > GRANDE else ALCANCE_ENFEITE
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


## As plantas vão em grupos de 16 m, cada um com uma malha só. O cartão da VistaCidade some no mesmo lugar em que o grupo aparece.
func _plantar_arvores(parte: int) -> void:
	var qualidade: int = _qualidade()
	var grupos: Dictionary[Vector2i, Array] = Arvoredo.agrupar(planta.arvores, position)
	var tipos: Dictionary[Vector2i, int] = Arvoredo.tipos_dos_grupos(planta.arvores, position)
	for grupo: Vector2i in grupos:
		if posmod(grupo.y, PARTES) != parte:
			continue
		var tipo: int = tipos[grupo]
		var troncos: MultiMeshInstance3D = _plantar(arvoredo.troncos[tipo], arvoredo.cascas[tipo], grupo, grupos[grupo], TROCA_ARVORE[qualidade])
		var inteiras: MultiMeshInstance3D = _plantar(arvoredo.copas[tipo], arvoredo.folhagens[tipo], grupo, grupos[grupo], TROCA_COPA[qualidade])
		var simples: MultiMeshInstance3D = _plantar(arvoredo.copas_simples[tipo], arvoredo.folhagens[tipo], grupo, grupos[grupo], TROCA_ARVORE[qualidade])
		simples.visibility_range_begin = TROCA_COPA[qualidade]
		troncos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if qualidade == 2:
			inteiras.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			simples.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _plantar(malha: Mesh, tinta: Material, grupo: Vector2i, lugares: Array, alcance: float) -> MultiMeshInstance3D:
	var no: MultiMeshInstance3D = Arvoredo.plantar(malha, tinta, grupo, lugares, position)
	no.visibility_range_end = alcance
	_de_perto.add_child(no)
	return no


func _criar_troncos() -> void:
	if planta.arvores.is_empty() and planta.pedras.is_empty():
		return
	var corpo: StaticBody3D = _corpo()
	corpo.set_meta(&"piso", Passos.Piso.MATO)
	var tronco: CylinderShape3D = CylinderShape3D.new()
	tronco.radius = 0.36
	tronco.height = 5.0
	for arvore: Vector3 in planta.arvores:
		var chao: float = PlantaCidade.altura(position + arvore)
		var dono: int = corpo.create_shape_owner(corpo)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, Vector3(arvore.x, chao + 2.4, arvore.z)))
		corpo.shape_owner_add_shape(dono, tronco)
	for pedra: Vector3 in planta.pedras:
		var bola: SphereShape3D = SphereShape3D.new()
		bola.radius = Arvoredo.RAIO_PEDRA * pedra.y
		var dono: int = corpo.create_shape_owner(corpo)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, Vector3(pedra.x, PlantaCidade.altura(position + pedra), pedra.z)))
		corpo.shape_owner_add_shape(dono, bola)


func _criar_moitas() -> void:
	for parte: Array in [[planta.moitas, arvoredo.moita, arvoredo.folha_moita], [planta.pedras, arvoredo.pedra, Arvoredo.PEDRA]]:
		var grupos: Dictionary[Vector2i, Array] = Arvoredo.agrupar(parte[0], position)
		for grupo: Vector2i in grupos:
			_plantar(parte[1], parte[2], grupo, grupos[grupo], ALCANCE_MOITA)


func _plantar_roca(tipo: String) -> void:
	var grupos: Dictionary[Vector2i, Array] = Arvoredo.agrupar(planta.lavouras[tipo], position)
	for grupo: Vector2i in grupos:
		_plantar(arvoredo.lavouras[tipo], null, grupo, grupos[grupo], ALCANCE_LAVOURA)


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
