class_name Abrigo
extends Node3D
## O que o jogador montou no mundo: camas, baús, bancadas e coletores. Também cuida de quem mora com ele.
##
## Qualquer casa vira abrigo com uma cama montada. Longe, cada móvel é só uma ficha; as tábuas de portas
## e janelas ficam na memória do Carregador.

signal mudou

const PASTA: String = "res://abrigo/moveis/"
const PERTO: float = 55.0
const LONGE: float = 70.0
const INTERVALO: float = 0.5
## Do meio de uma cama até onde ainda é o mesmo abrigo (m).
const RAIO: float = 16.0
## Fama com o grupo que faz alguém aceitar morar junto.
const CONFIANCA: int = 35
const DIA: float = 1440.0
## Minutos de jogo que um morador leva para se mudar.
const MUDANCA: float = 90.0
## Chance de ser atacado numa noite de sono, com tudo aberto e com tudo pregado.
const RISCO_ABERTO: float = 0.5
const RISCO_FECHADO: float = 0.04
const VISITANTES: Vector2i = Vector2i(3, 5)


class Movel:
	var dados: DadosMovel
	var onde: Transform3D
	## Coisas do baú.
	var dentro: Inventario
	## Garrafas no coletor.
	var garrafas: float = 0.0
	## Quem dorme na cama. Vazio = o jogador.
	var dono: StringName = &""
	var no: Node3D


var jogador: Jogador
var carregador: Carregador
var clima: ClimaCidade
var gente: Gente
var horda: HordaCidade
var moveis: Array[Movel] = []
var montador: Montador

var _espera: float = 0.0
var _ultimo_minuto: float = 0.0
var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()

static var _catalogo: Array[DadosMovel] = []


static func catalogo() -> Array[DadosMovel]:
	if _catalogo.is_empty():
		for arquivo: String in ResourceLoader.list_directory(PASTA):
			_catalogo.append(load(PASTA + arquivo) as DadosMovel)
		_catalogo.sort_custom(func(a: DadosMovel, b: DadosMovel) -> bool: return a.ordem < b.ordem)
	return _catalogo


static func ficha_de(id: StringName) -> DadosMovel:
	for dados: DadosMovel in catalogo():
		if dados.id == id:
			return dados
	return null


func iniciar(quem: Jogador, blocos: Carregador, tempo: ClimaCidade, pessoas: Gente, mortos: HordaCidade, antes: Array) -> void:
	jogador = quem
	carregador = blocos
	clima = tempo
	gente = pessoas
	horda = mortos
	_sorte.randomize()
	_ultimo_minuto = TempoJogo.minutos
	for ficha: Dictionary in antes:
		var dados: DadosMovel = ficha_de(StringName(ficha["id"] as String))
		if dados == null:
			continue
		var movel: Movel = _novo(dados, ficha["onde"] as Transform3D)
		movel.garrafas = ficha["garrafas"]
		movel.dono = StringName(ficha["dono"] as String)
		if movel.dentro != null:
			movel.dentro.pilhas = PilhaItem.refazer_varias(ficha["dentro"] as Array)
	montador = Montador.new()
	montador.abrigo = self
	montador.jogador = jogador
	add_child(montador)
	atualizar()


func retrato() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for movel: Movel in moveis:
		lista.append({"id": String(movel.dados.id), "onde": movel.onde, "garrafas": movel.garrafas, "dono": String(movel.dono),
			"dentro": PilhaItem.guardar_varias(movel.dentro.pilhas) if movel.dentro != null else []})
	return lista


func _physics_process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0 or jogador == null:
		return
	_espera = INTERVALO
	var passou: float = maxf(TempoJogo.minutos - _ultimo_minuto, 0.0)
	_ultimo_minuto = TempoJogo.minutos
	_chover(passou / 60.0)
	_dar_ajuda()
	atualizar()


# --- Móveis ------------------------------------------------------------------

func montar(dados: DadosMovel, onde: Transform3D) -> Movel:
	var movel: Movel = _novo(dados, onde)
	_criar(movel)
	mudou.emit()
	return movel


func _novo(dados: DadosMovel, onde: Transform3D) -> Movel:
	var movel: Movel = Movel.new()
	movel.dados = dados
	movel.onde = onde
	if dados.tipo == DadosMovel.Tipo.BAU:
		movel.dentro = Inventario.new()
		movel.dentro.sem_limite = true
	moveis.append(movel)
	return movel


## Só o que está vazio e sem dono se desmonta. Metade do material volta.
func pode_desmontar(movel: Movel) -> bool:
	return movel.dono == &"" and (movel.dentro == null or movel.dentro.pilhas.is_empty())


func desmontar(movel: Movel) -> void:
	for parte: ItemQuantidade in movel.dados.custo:
		var volta: int = parte.quantidade / 2
		if volta > 0:
			Missoes.dar(jogador, PilhaItem.new(parte.item, volta))
	if movel.no != null:
		movel.no.queue_free()
	moveis.erase(movel)
	mudou.emit()


func atualizar() -> void:
	for movel: Movel in moveis:
		var longe: float = movel.onde.origin.distance_to(jogador.global_position)
		if movel.no == null and longe < PERTO:
			_criar(movel)
		elif movel.no != null and longe > LONGE:
			movel.no.queue_free()
			movel.no = null


func _criar(movel: Movel) -> void:
	movel.no = modelo(movel.dados)
	if movel.no is Recipiente:
		(movel.no as Recipiente).inventario = movel.dentro
	elif movel.no is CamaMontada:
		(movel.no as CamaMontada).dono = movel.dono
	elif movel.no is Coletor:
		var coletor: Coletor = movel.no
		coletor.garrafas = movel.garrafas
		coletor.gastou.connect(func() -> void: movel.garrafas = coletor.garrafas)
	movel.no.transform = movel.onde
	add_child(movel.no)


static func modelo(dados: DadosMovel) -> Node3D:
	match dados.tipo:
		DadosMovel.Tipo.CAMA:
			return CamaMontada.new()
		DadosMovel.Tipo.BAU:
			var bau: Recipiente = Recipiente.new()
			bau.tipo = Recipiente.Tipo.TAMPA
			bau.tamanho = dados.tamanho
			bau.nome = &"RECIPIENTE_BAU"
			bau.material = CamaMontada.MADEIRA
			bau.add_child(_ferragens(dados.tamanho))
			return bau
		DadosMovel.Tipo.BANCADA:
			return Bancada.new()
		DadosMovel.Tipo.COLETOR:
			return Coletor.new()
	return Tabuas.new()


## Cantoneiras, fecho e alças do baú.
static func _ferragens(medida: Vector3) -> MeshInstance3D:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alto: float = medida.y * 0.8
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			PecaMalha.caixa(lapis, Vector3(x * (medida.x * 0.5 - 0.022), alto * 0.5, z * (medida.z * 0.5 + 0.002)), Vector3(0.06, alto, 0.008), 0.002)
			PecaMalha.caixa(lapis, Vector3(x * (medida.x * 0.5 + 0.002), alto * 0.5, z * (medida.z * 0.5 - 0.022)), Vector3(0.008, alto, 0.06), 0.002)
		for ponta: float in [-0.075, 0.075]:
			PecaMalha.caixa(lapis, Vector3(x * (medida.x * 0.5 + 0.02), alto * 0.66, ponta), Vector3(0.04, 0.02, 0.02), 0.004)
		PecaMalha.caixa(lapis, Vector3(x * (medida.x * 0.5 + 0.038), alto * 0.66, 0.0), Vector3(0.016, 0.02, 0.17), 0.005)
	PecaMalha.caixa(lapis, Vector3(0.0, alto - 0.05, medida.z * 0.5 + 0.007), Vector3(0.09, 0.1, 0.014), 0.004)
	PecaMalha.caixa(lapis, Vector3(0.0, alto - 0.06, medida.z * 0.5 + 0.018), Vector3(0.03, 0.045, 0.012), 0.004)
	lapis.generate_tangents()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = lapis.commit()
	malha.material_override = Tabuas.PREGO
	return malha


func _chover(horas: float) -> void:
	if clima.chuva < 0.05 or horas <= 0.0:
		return
	for movel: Movel in moveis:
		if movel.dados.tipo == DadosMovel.Tipo.COLETOR:
			movel.garrafas = minf(movel.garrafas + clima.chuva * movel.dados.por_hora * horas, movel.dados.cabem)
			if movel.no != null:
				(movel.no as Coletor).garrafas = movel.garrafas


# --- O lugar -----------------------------------------------------------------

func camas() -> Array[Movel]:
	return moveis.filter(func(movel: Movel) -> bool: return movel.dados.tipo == DadosMovel.Tipo.CAMA)


## O abrigo em que este ponto está, pela cama mais perto. null = nenhum.
func em(ponto: Vector3) -> Movel:
	var perto: Movel = null
	for cama: Movel in camas():
		if cama.onde.origin.distance_to(ponto) < (RAIO if perto == null else perto.onde.origin.distance_to(ponto)):
			perto = cama
	return perto


## Um ponto por abrigo, para o mapa.
func lugares() -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for cama: Movel in camas():
		if not lista.any(func(outro: Vector3) -> bool: return outro.distance_to(cama.onde.origin) < RAIO):
			lista.append(cama.onde.origin)
	return lista


## Entradas da casa vindo da rua, e quantas têm tábuas: (protegidas, todas).
func protecao(ponto: Vector3) -> Vector2i:
	var todas: Array[Array] = carregador.entradas(ponto)
	var firmes: int = todas.filter(func(entrada: Array) -> bool: return entrada[1] > 0).size()
	return Vector2i(firmes, todas.size())


## Chance de acordar com visitas, de 0 a 1, para quem dorme aqui a noite inteira.
func risco(ponto: Vector3) -> float:
	var conta: Vector2i = protecao(ponto)
	if conta.y == 0:
		return RISCO_ABERTO if PlantaCidade.zona(PlantaCidade.casa_de(ponto)) != PlantaCidade.PARTIDA else 0.0
	return lerpf(RISCO_ABERTO, RISCO_FECHADO, float(conta.x) / conta.y)


## Os mortos batem à porta. Devolve quantos vieram.
func visita() -> int:
	var aqui: Vector3 = jogador.global_position
	var vieram: int = 0
	var de: float = _sorte.randf() * TAU
	for vez: int in _sorte.randi_range(VISITANTES.x, VISITANTES.y):
		for tenta: int in 12:
			var lugar: Vector3 = aqui + Vector3.FORWARD.rotated(Vector3.UP, de + _sorte.randf_range(-0.6, 0.6) + tenta * 0.5) * _sorte.randf_range(17.0, 26.0)
			lugar.y = PlantaCidade.altura(lugar) + 0.05
			if carregador.coberto(lugar) or PlantaCidade.solo_em(lugar) == 7:
				continue
			horda.chamar(lugar, HordaCidade.LENTO if _sorte.randf() < 0.75 else HordaCidade.CORREDOR)
			vieram += 1
			break
	horda.atualizar()
	horda.cercar(aqui, 32.0)
	return vieram


# --- Moradores ---------------------------------------------------------------

func moradores() -> Array[Gente.Ficha]:
	return gente.fichas.filter(func(ficha: Gente.Ficha) -> bool: return ficha.mora and not ficha.morta())


## Uma cama sobrando, num abrigo em que o jogador também tem a dele.
func cama_livre() -> Movel:
	for lugar: Vector3 in lugares():
		var livres: Array[Movel] = camas().filter(func(cama: Movel) -> bool:
			return cama.dono == &"" and cama.onde.origin.distance_to(lugar) < RAIO)
		if livres.size() >= 2:
			return livres[-1]
	return null


func pode_convidar(ficha: Gente.Ficha) -> bool:
	return not ficha.mora and ficha.id != &"" and ficha.dados.ajuda != null and gente.reputacao.com(ficha.dados.grupo) >= CONFIANCA


func convidar(ficha: Gente.Ficha) -> bool:
	var cama: Movel = cama_livre()
	if cama == null or not pode_convidar(ficha):
		return false
	cama.dono = ficha.id
	if cama.no != null:
		(cama.no as CamaMontada).dono = ficha.id
	ficha.mora = true
	ficha.ajudou_em = TempoJogo.minutos + MUDANCA
	gente.mudar_de_casa(ficha, _ao_pe_da(cama), TempoJogo.minutos + MUDANCA)
	mudou.emit()
	return true


func despedir(ficha: Gente.Ficha) -> void:
	_soltar_cama(ficha)
	ficha.mora = false
	gente.mudar_de_casa(ficha, ficha.origem, TempoJogo.minutos + MUDANCA)
	mudou.emit()


func _soltar_cama(ficha: Gente.Ficha) -> void:
	for cama: Movel in camas():
		if cama.dono == ficha.id:
			_soltar_cama_vazia(cama)


func _soltar_cama_vazia(cama: Movel) -> void:
	cama.dono = &""
	if cama.no != null:
		(cama.no as CamaMontada).dono = &""


func cama_de(ficha: Gente.Ficha) -> Movel:
	for cama: Movel in camas():
		if cama.dono == ficha.id:
			return cama
	return null


## Onde cabe uma pessoa de pé em volta da cama.
func _ao_pe_da(cama: Movel) -> Vector3:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var corpo: CapsuleShape3D = CapsuleShape3D.new()
	corpo.radius = 0.3
	corpo.height = 1.7
	var melhor: Vector3 = cama.onde * Vector3(0.95, 0.05, 0.3)
	for lado: Vector3 in [Vector3(0.95, 0.05, 0.3), Vector3(-0.95, 0.05, 0.3), Vector3(0.0, 0.05, 1.5), Vector3(0.95, 0.05, -0.5), Vector3(-0.95, 0.05, -0.5)] as Array[Vector3]:
		var lugar: Vector3 = cama.onde * lado
		var cabe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		cabe.shape = corpo
		cabe.transform = Transform3D(Basis.IDENTITY, lugar + Vector3.UP * 0.95)
		cabe.collision_mask = 1
		if espaco.intersect_shape(cabe, 1).is_empty() and (carregador.coberto(lugar) or not carregador.coberto(cama.onde.origin)):
			return lugar
	return melhor


## Uma vez por dia cada morador põe algo no baú; quem sabe consertar cuida das tábuas.
func _dar_ajuda() -> void:
	for cama: Movel in camas():
		if cama.dono != &"":
			var quem: Gente.Ficha = gente.pessoa(cama.dono)
			if quem == null or quem.morta():
				_soltar_cama_vazia(cama)
	for ficha: Gente.Ficha in moradores():
		if TempoJogo.minutos - ficha.ajudou_em < DIA:
			continue
		var cama: Movel = cama_de(ficha)
		if cama == null:
			continue
		ficha.ajudou_em = TempoJogo.minutos
		if ficha.dados.conserta_tabuas:
			carregador.consertar_tabuas(cama.onde.origin)
		var bau: Movel = _bau_perto(cama.onde.origin)
		if bau == null:
			continue
		for pilha: PilhaItem in ficha.dados.ajuda.sortear(_sorte):
			bau.dentro.adicionar(pilha)


func _bau_perto(ponto: Vector3) -> Movel:
	for movel: Movel in moveis:
		if movel.dados.tipo == DadosMovel.Tipo.BAU and movel.onde.origin.distance_to(ponto) < RAIO:
			return movel
	return null
