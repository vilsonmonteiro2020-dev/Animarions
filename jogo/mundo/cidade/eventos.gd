class_name EventosCidade
extends Node3D
## De tempos em tempos acontece alguma coisa: avião com suprimentos, bando passando, tiroteio, alarme,
## pedido de socorro, patrulha e viajante. As cenas com gente ficam em Encontros.

signal aconteceu(qual: StringName, onde: Vector3)

const ENTRE: Vector2 = Vector2(210.0, 420.0)
const PESOS: Dictionary[StringName, float] = {&"suprimento": 2.5, &"bando": 2.5, &"tiroteio": 2.5, &"alarme": 1.5,
	&"socorro": 3.0, &"patrulha": 2.0, &"viajante": 2.5}
const CHANCE_DE_CERCO: float = 0.45
const MILITAR: TabelaSaque = preload("res://mundo/cidade/saque/militar.tres")
const RASTRO: TabelaSaque = preload("res://mundo/cidade/saque/rastro.tres")
const ALTURA: float = 75.0
const QUEDA: float = 5.0
## Horas de jogo até a fumaça do caixote acabar.
const FUMACA_DURA: float = 5.0

var jogador: Jogador
var horda: HordaCidade
var carregador: Carregador
var encontros: Encontros
var abrigo: Abrigo
## Marcas para o mapa: lugar → nome da chave do texto.
var marcas: Dictionary[Vector3, StringName] = {}
## Segundos até o próximo.
var falta: float = 160.0

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
var _ultimo: StringName = &""
var _caindo: Node3D
var _pano: MeshInstance3D
var _voz: AudioStreamPlayer3D


func iniciar(quem: Jogador, mortos: HordaCidade, blocos: Carregador) -> void:
	jogador = quem
	horda = mortos
	carregador = blocos
	_sorte.randomize()
	_voz = AudioStreamPlayer3D.new()
	_voz.bus = &"Mundo"
	_voz.max_distance = 700.0
	_voz.unit_size = 45.0
	add_child(_voz)


func _physics_process(delta: float) -> void:
	if jogador == null:
		return
	falta -= delta
	if falta <= 0.0 and not jogador.sobrevivencia.morto():
		falta = _sorte.randf_range(ENTRE.x, ENTRE.y)
		sortear()
	if _caindo != null:
		_cair(delta)


func sortear() -> void:
	# De noite, com o jogador dentro do abrigo, às vezes é para lá que o bando vai.
	if _ultimo != &"cerco" and pode_cercar() and _sorte.randf() < CHANCE_DE_CERCO:
		acontecer(&"cerco")
		return
	var total: float = 0.0
	for nome: StringName in PESOS:
		total += PESOS[nome] if nome != _ultimo else 0.0
	var alvo: float = _sorte.randf() * total
	for nome: StringName in PESOS:
		if nome == _ultimo:
			continue
		alvo -= PESOS[nome]
		if alvo <= 0.0:
			acontecer(nome)
			return


func acontecer(nome: StringName) -> void:
	_ultimo = nome
	match nome:
		&"suprimento":
			_suprimento()
		&"bando":
			_bando()
		&"tiroteio":
			_tiroteio()
		&"alarme":
			_alarme()
		&"socorro":
			_socorro()
		&"patrulha":
			aconteceu.emit(&"patrulha", encontros.patrulha())
		&"cerco":
			_cerco()
		&"viajante":
			aconteceu.emit(&"viajante", encontros.viajante())


## Uma esquina a certa distância do jogador. INF se não houver.
func _rua_por_perto(de: float, ate: float) -> Vector3:
	var aqui: Vector3 = jogador.global_position
	for vez: int in 60:
		var lugar: Vector3 = PlantaCidade.na_rua_mais_perto(aqui + Vector3.FORWARD.rotated(Vector3.UP, _sorte.randf() * TAU) * _sorte.randf_range(de, ate))
		if lugar.distance_to(aqui) > de * 0.7 and PlantaCidade.ate_a_borda(lugar) > 40.0:
			return lugar
	return PlantaCidade.esquina(_sorte)


# --- Caixote de paraquedas ---------------------------------------------------

func _suprimento() -> void:
	if _caindo != null:
		return
	var lugar: Vector3 = _rua_por_perto(70.0, 150.0) + Vector3(_sorte.randf_range(-2.0, 2.0), 0.0, _sorte.randf_range(-2.0, 2.0))
	_soar(&"aviao", lugar + Vector3.UP * 90.0)
	var caixa: Recipiente = Recipiente.new()
	caixa.tipo = Recipiente.Tipo.TAMPA
	caixa.tamanho = Vector3(1.5, 0.85, 1.0)
	caixa.nome = &"RECIPIENTE_SUPRIMENTOS"
	caixa.material = preload("res://mundo/materiais/tinta_porta.tres")
	add_child(caixa)
	caixa.global_position = lugar + Vector3.UP * ALTURA
	caixa.rotation.y = _sorte.randf() * TAU
	for pilha: PilhaItem in MILITAR.sortear(_sorte):
		caixa.inventario.adicionar(pilha)
	_pano = MeshInstance3D.new()
	_pano.mesh = _criar_paraquedas()
	_pano.position.y = 0.8
	caixa.add_child(_pano)
	_caindo = caixa
	marcas[lugar] = &"MAPA_SUPRIMENTOS"
	aconteceu.emit(&"suprimento", lugar)


func _cair(delta: float) -> void:
	var chao: float = PlantaCidade.altura(_caindo.global_position)
	var y: float = _caindo.global_position.y - QUEDA * delta - chao
	_caindo.global_position.y = maxf(y, 0.0) + chao
	_pano.rotation = Vector3(sin(y * 0.35) * 0.07, 0.0, cos(y * 0.27) * 0.07)
	if y > 0.0:
		return
	_pano.queue_free()
	_caindo.add_child(_criar_fumaca())
	Sons.tocar_em(&"impacto", _caindo.global_position, 3.0)
	Barulho.fazer(_caindo.global_position, 45.0, _caindo)
	_caindo = null


func _criar_paraquedas() -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gomos: int = 12
	var ponto: Callable = func(gomo: int, anel: int) -> Vector3:
		var abre: float = [0.0, 1.5, 2.6, 3.1][anel]
		return Vector3(cos(gomo * TAU / gomos) * abre, 7.2 - [0.0, 0.35, 1.15, 2.2][anel], sin(gomo * TAU / gomos) * abre)
	for gomo: int in gomos:
		lapis.set_color(Color(0.62, 0.6, 0.5) if gomo % 2 == 0 else Color(0.58, 0.22, 0.12))
		for anel: int in 3:
			var cantos: Array[Vector3] = [ponto.call(gomo, anel), ponto.call(gomo + 1, anel), ponto.call(gomo + 1, anel + 1), ponto.call(gomo, anel + 1)]
			for indice: int in [0, 1, 2, 0, 2, 3]:
				lapis.set_normal((cantos[indice] - Vector3.UP * 4.0).normalized())
				lapis.add_vertex(cantos[indice])
		lapis.set_color(Color(0.3, 0.3, 0.28))
		var barra: Vector3 = ponto.call(gomo, 3)
		var fio: Vector3 = Vector3(barra.x, 0.0, barra.z).normalized().cross(Vector3.UP) * 0.02
		for canto: Vector3 in [barra - fio, barra + fio, Vector3.ZERO]:
			lapis.set_normal(Vector3.UP)
			lapis.add_vertex(canto)
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.vertex_color_use_as_albedo = true
	tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
	tinta.roughness = 0.9
	lapis.set_material(tinta)
	return lapis.commit()


func _criar_fumaca() -> CPUParticles3D:
	var fumo: CPUParticles3D = CPUParticles3D.new()
	fumo.amount = 34
	fumo.lifetime = 9.0
	fumo.preprocess = 2.0
	fumo.direction = Vector3(0.15, 1.0, 0.05)
	fumo.spread = 7.0
	fumo.gravity = Vector3(0.12, 0.1, 0.0)
	fumo.initial_velocity_min = 2.4
	fumo.initial_velocity_max = 3.2
	fumo.scale_amount_min = 1.0
	fumo.scale_amount_max = 1.5
	var cresce: Curve = Curve.new()
	cresce.add_point(Vector2(0.0, 0.06))
	cresce.add_point(Vector2(1.0, 1.0))
	fumo.scale_amount_curve = cresce
	var some: Gradient = Gradient.new()
	some.colors = [Color(0.95, 0.36, 0.14, 0.0), Color(0.95, 0.38, 0.16, 0.6), Color(0.75, 0.42, 0.28, 0.35), Color(0.65, 0.5, 0.42, 0.0)]
	some.offsets = [0.0, 0.06, 0.5, 1.0]
	fumo.color_ramp = some
	var folha: QuadMesh = QuadMesh.new()
	folha.size = Vector2(4.5, 4.5)
	var tinta: StandardMaterial3D = StandardMaterial3D.new()
	tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tinta.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tinta.vertex_color_use_as_albedo = true
	tinta.albedo_texture = _bola_macia()
	tinta.disable_receive_shadows = true
	folha.material = tinta
	fumo.mesh = folha
	fumo.position = Vector3(0.0, 0.9, 0.0)
	var acaba: float = TempoJogo.minutos + FUMACA_DURA * 60.0
	var relogio: Timer = Timer.new()
	relogio.wait_time = 3.0
	relogio.autostart = true
	relogio.timeout.connect(func() -> void: fumo.emitting = TempoJogo.minutos < acaba)
	fumo.add_child(relogio)
	return fumo


static func _bola_macia() -> GradientTexture2D:
	var foto: GradientTexture2D = GradientTexture2D.new()
	foto.fill = GradientTexture2D.FILL_RADIAL
	foto.fill_from = Vector2(0.5, 0.5)
	foto.fill_to = Vector2(0.5, 0.0)
	foto.width = 64
	foto.height = 64
	var cores: Gradient = Gradient.new()
	cores.colors = [Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)]
	foto.gradient = cores
	return foto


# --- Os outros ---------------------------------------------------------------

## Um bando atravessa a rua mais perto do jogador.
func _bando() -> void:
	var aqui: Vector3 = PlantaCidade.na_rua_mais_perto(jogador.global_position)
	var rumo: Vector3 = PlantaCidade.rumo_da_rua(aqui) * (1.0 if _sorte.randf() < 0.5 else -1.0)
	var de: Vector3 = PlantaCidade.na_rua_mais_perto(aqui - rumo * 95.0)
	var ate: Vector3 = PlantaCidade.na_rua_mais_perto(aqui + rumo * 190.0)
	horda.juntar_bando(de, ate)
	_soar(&"gemido1", de + Vector3.UP * 1.6)
	aconteceu.emit(&"bando", de)


func pode_cercar() -> bool:
	return abrigo != null and TempoJogo.noite() and abrigo.em(jogador.global_position) != null and carregador.coberto(jogador.global_position)


## Um bando fareja o abrigo e tenta entrar. Tábuas dão tempo para reagir.
func _cerco() -> void:
	if abrigo.visita() > 0:
		_soar(&"gemido2", jogador.global_position + Vector3.FORWARD.rotated(Vector3.UP, _sorte.randf() * TAU) * 14.0)
		aconteceu.emit(&"cerco", jogador.global_position)


## Um grito na beira da estrada. Pode ser verdade ou não.
func _socorro() -> void:
	var lugar: Vector3 = _rua_por_perto(45.0, 85.0)
	encontros.socorro(lugar)
	marcas[lugar] = &"MAPA_SOCORRO"
	aconteceu.emit(&"socorro", lugar)


## Tiros ao longe: Corvos contra zumbis, e às vezes contra quem viajava. Dá para ir ver, ou esperar acabar.
func _tiroteio() -> void:
	var lugar: Vector3 = _rua_por_perto(80.0, 170.0)
	encontros.tiroteio(lugar)
	_soar(&"tiroteio", lugar + Vector3.UP * 1.5)
	var mochila: Recipiente = Recipiente.new()
	mochila.tipo = Recipiente.Tipo.TAMPA
	mochila.tamanho = Vector3(0.5, 0.3, 0.34)
	mochila.nome = &"RECIPIENTE_RASTRO"
	mochila.material = preload("res://mundo/materiais/lencol.tres")
	add_child(mochila)
	mochila.global_position = lugar
	for pilha: PilhaItem in RASTRO.sortear(_sorte):
		mochila.inventario.adicionar(pilha)
	for vez: int in 3:
		var corpo: Vector3 = lugar + Vector3(_sorte.randf_range(-4.0, 4.0), 0.03, _sorte.randf_range(-4.0, 4.0))
		corpo.y = PlantaCidade.altura(corpo) + 0.05
		horda._fichar(corpo, _sorte.randf() * TAU, HordaCidade.LENTO, &"", Zumbi.Estado.MORTO)
	Barulho.fazer(lugar, 75.0, mochila)
	marcas[lugar] = &"MAPA_TIROS"
	aconteceu.emit(&"tiroteio", lugar)


## Um carro por perto dispara o alarme sozinho.
func _alarme() -> void:
	var perto: Array[Veiculo] = []
	for no: Node in get_tree().get_nodes_in_group(&"interagivel"):
		var carro: Veiculo = no as Veiculo
		if carro != null and carro.tem_alarme and not carro.apitando():
			var longe: float = carro.global_position.distance_to(jogador.global_position)
			if longe > 18.0 and longe < 90.0:
				perto.append(carro)
	if perto.is_empty():
		acontecer(&"bando")
		return
	var escolhido: Veiculo = perto[_sorte.randi() % perto.size()]
	escolhido.disparar()
	aconteceu.emit(&"alarme", escolhido.global_position)


func _soar(nome: StringName, onde: Vector3) -> void:
	_voz.stream = Sons.obter(nome)
	_voz.global_position = onde
	_voz.play()
