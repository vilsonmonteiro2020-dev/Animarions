extends "res://ferramentas/assar_predios.gd"
## As construções do campo e da mata: celeiro, galpão, galinheiro, silo, moinho, caixa-d'água e acampamentos.
##
##   godot --headless -s ferramentas/assar_fazendas.gd [-- nome nome…]

const VERMELHO: Color = Color(0.95, 0.3, 0.22)
const TABUA: Color = Color(0.8, 0.72, 0.64)
const LONA: Color = Color(0.2, 0.24, 0.15)


func _initialize() -> void:
	var tipos: Dictionary[String, Callable] = {
		"celeiro": _celeiro, "galpao": _galpao, "galinheiro": _galinheiro, "silo": _silo, "moinho": _moinho,
		"caixa_dagua": _caixa_dagua, "acampamento": _acampamento, "barracas": _barracas,
	}
	var pedidos: PackedStringArray = OS.get_cmdline_user_args()
	for nome: String in tipos:
		if pedidos.is_empty() or nome in pedidos:
			_sorte.seed = hash(nome)
			tipos[nome].call(nome)
	quit()


# ---------------------------------------------------------------- formas

## Tubo ou cone entre dois pontos.
func _tubo(c: ConstrutorPredio, tinta: String, a: Vector3, b: Vector3, ra: float, rb: float, cor: Color = BRANCO, lados: int = 8, voltas: float = 1.0) -> void:
	var lapis: SurfaceTool = c._lapis(c.fora, tinta)
	lapis.set_color(cor)
	var rumo: Vector3 = (b - a).normalized()
	var u: Vector3 = rumo.cross(Vector3.RIGHT if absf(rumo.x) < 0.9 else Vector3.UP).normalized()
	var v: Vector3 = rumo.cross(u)
	var comprido: float = a.distance_to(b)
	for lado: int in lados:
		var pontas: Array[Vector3] = []
		for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var giro: float = (lado + canto.x) * TAU / lados
			var fora_dele: Vector3 = u * cos(giro) + v * sin(giro)
			lapis.set_normal(fora_dele)
			lapis.set_uv(Vector2(voltas * (lado + canto.x) / lados, comprido * canto.y * 0.4))
			lapis.add_vertex((a if canto.y == 0 else b) + fora_dele * (ra if canto.y == 0 else rb))
			pontas.append(fora_dele)


func _pau(c: ConstrutorPredio, a: Vector3, b: Vector3, grosso: float = 0.06, tinta: String = "madeira_velha") -> void:
	_tubo(c, tinta, a, b, grosso, grosso, BRANCO, 5)


func _fardo(c: ConstrutorPredio, onde: Vector3, giro: float = 0.0) -> void:
	var tam: Vector3 = _de_lado(Vector3(1.0, 0.5, 0.55), giro)
	var claro: float = _sorte.randf_range(0.85, 1.15)
	c.caixa(c.dentro, "grama_seca", onde, tam, Color(1.25, 1.05, 0.6) * claro, true, 0.05)


# ---------------------------------------------------------------- fazenda

## Celeiro vermelho: portão largo, baias, fardos e um jirau com escada.
func _celeiro(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(16.0, 11.0)
	c.pe_direito = 5.0
	c.saqueado = 0.2
	c.fachada(true, 5.4, -8.0, 8.0, 1.0, "tabuas", VERMELHO, "tabuas", TABUA, _vaos([c.vao(0.0, 3.8, 0.0, 3.4), c.vao(-5.4, 1.2, 1.4, 2.3, "janela"), c.vao(5.4, 1.2, 1.4, 2.3, "janela")]))
	c.fachada(true, -5.4, -8.0, 8.0, -1.0, "tabuas", VERMELHO, "tabuas", TABUA, _vaos([_porta(-5.6, "madeira_velha"), c.vao(3.0, 1.2, 1.4, 2.3, "janela")]))
	c.fachada(false, -7.9, -5.3, 5.3, -1.0, "tabuas", VERMELHO, "tabuas", TABUA, _vaos([c.vao(0.0, 1.4, 3.6, 4.6, "vao")]))
	c.fachada(false, 7.9, -5.3, 5.3, 1.0, "tabuas", VERMELHO, "tabuas", TABUA, _vaos([_porta(2.6, "madeira_velha")]))
	c.caixa(c.dentro, "grama_seca", Vector3(0.0, -0.08, 0.0), Vector3(15.6, 0.09, 10.6), Color(0.95, 0.82, 0.6))
	c.colisao(Vector3(0.0, -0.1, 0.0), Vector3(15.8, 0.22, 10.8))
	c.cobrir(-8.0, 8.0, -5.5, 5.5)
	c.dados.teto = 5.0
	c.dados.morto = 0.45
	# Folhas do portão, abertas para os lados, com o X branco.
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.fora, "tabuas", Vector3(lado * 2.95, 0.05, 5.62), Vector3(1.9, 3.3, 0.08), VERMELHO * 0.85)
		for y: float in [0.05, 1.6, 3.2]:
			c.caixa(c.fora, "madeira_velha", Vector3(lado * 2.95, y, 5.68), Vector3(1.9, 0.14, 0.04), Color(1.6, 1.55, 1.45))
		for x: float in [-0.9, 0.9]:
			c.caixa(c.fora, "madeira_velha", Vector3(lado * 2.95 + x, 0.05, 5.68), Vector3(0.12, 3.3, 0.04), Color(1.6, 1.55, 1.45))
	for x: float in [-1.96, 1.96]:
		c.caixa(c.fora, "madeira_velha", Vector3(x, 0.0, 5.52), Vector3(0.16, 3.4, 0.14), Color(1.6, 1.55, 1.45))
	c.caixa(c.fora, "madeira_velha", Vector3(0.0, 3.4, 5.52), Vector3(4.1, 0.18, 0.14), Color(1.6, 1.55, 1.45))
	# Pilares e vigas à vista.
	for x: float in [-3.4, 3.4]:
		for z: float in [-2.0, 2.0]:
			c.caixa(c.dentro, "madeira_velha", Vector3(x, 0.0, z), Vector3(0.22, 5.0, 0.22), BRANCO, true)
		c.caixa(c.dentro, "madeira_velha", Vector3(x, 4.8, 0.0), Vector3(0.2, 0.24, 10.6))
	# Baias do lado direito.
	for z: float in [-2.0, 0.6]:
		c.caixa(c.dentro, "tabuas", Vector3(5.8, 0.0, z), Vector3(4.0, 1.3, 0.08), TABUA, true)
	for z: float in [-4.4, -0.7]:
		c.caixa(c.dentro, "tabuas", Vector3(3.75, 0.2, z), Vector3(0.08, 0.9, 1.2), TABUA, true)
	c.caixa(c.dentro, "madeira_velha", Vector3(7.3, 0.0, -0.7), Vector3(0.6, 0.6, 1.8), BRANCO, true)
	# Jirau à esquerda, com a escada encostada na parede do fundo.
	var piso: float = 2.75
	for parte: Rect2 in [Rect2(-7.8, -3.9, 4.4, 9.2), Rect2(-7.8, -5.3, 0.6, 1.4)]:
		var meio: Vector2 = parte.get_center()
		c.caixa(c.dentro, "tabuas", Vector3(meio.x, piso - 0.14, meio.y), Vector3(parte.size.x, 0.14, parte.size.y), TABUA * 0.9, true)
	for z: float in [-3.8, 0.7, 5.2]:
		c.caixa(c.dentro, "madeira_velha", Vector3(-3.45, 0.0, z), Vector3(0.18, piso, 0.18), BRANCO, true)
	c.caixa(c.dentro, "madeira_velha", Vector3(-3.42, piso + 0.85, 0.7), Vector3(0.07, 0.08, 9.2))
	c.colisao(Vector3(-3.42, piso + 0.45, 0.7), Vector3(0.08, 0.9, 9.2))
	for vez: int in 9:
		c.caixa(c.dentro, "madeira_velha", Vector3(-3.42, piso, -3.8 + vez * 1.12), Vector3(0.05, 0.86, 0.05))
	_escada_de_lado(c, -4.7, -2.2, -4.6, piso)
	for vez: int in 13:
		_fardo(c, Vector3(-6.9 + (vez % 3) * 1.05, piso + 0.5 * floorf(vez / 9.0), 4.7 - (vez / 3 % 3) * 0.6))
	for vez: int in 9:
		_fardo(c, Vector3(-6.8 + (vez % 3) * 1.05, 0.5 * floorf(vez / 6.0), 4.6 - (vez / 3 % 2) * 0.6))
	_fardo(c, Vector3(1.4, 0.0, -4.6), PI * 0.5)
	_fardo(c, Vector3(2.2, 0.0, -3.9), 0.0)
	c.guarda("caixote", TAMPA, Vector3(0.0, 0.0, -4.9), 0.0, Vector3(1.0, 0.6, 0.6), "madeira_velha", "deposito")
	c.guarda("caixaferramentas", TAMPA, Vector3(-7.4, 0.0, 0.6), PI * 0.5, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	c.guarda("bau", TAMPA, Vector3(-7.3, piso, 0.4), PI * 0.5, Vector3(1.0, 0.5, 0.55), "madeira_velha", "caca")
	c.guarda("escaninho", PORTA, Vector3(7.5, 0.0, 4.2), -PI * 0.5, Vector3(1.2, 1.9, 0.5), "madeira_velha", "oficina")
	c.movel("ferramentas", Vector3(-7.4, 0.0, 2.0), PI * 0.5)
	c.solto(Vector3(-6.2, piso + 0.002, -1.0), "raro", 0.35)
	c.peca(&"esconderijo", Vector3(5.4, 0.0, 4.95), PI)
	_mancha(c, 0.6, 1.8, 1.8)
	c.telhado(16.0, 11.0, 5.0, 3.6, "tabuas", VERMELHO, "chapa", 0.6)
	c.toca(Vector3(1.4, 0.0, 0.0))
	c.toca(Vector3(5.6, 0.0, -3.4))
	c.volume_longe(16.0, 0.0, 5.0, 11.0, Color(0.3, 0.075, 0.05), 0)
	c.telhado_longe(16.0, 11.0, 5.0, 3.6, Color(0.24, 0.17, 0.13), 0.6)
	c.terminar(nome)


## Degraus que sobem ao longo de x, com a rampa invisível.
func _escada_de_lado(c: ConstrutorPredio, x0: float, x1: float, z: float, altura: float) -> void:
	var degraus: int = 14
	var de: float = x1 + 2.0
	var passo: float = (x0 - 2.4 - de) / degraus
	for degrau: int in degraus:
		c.caixa(c.dentro, "madeira_velha", Vector3(de + (degrau + 0.5) * passo, (degrau + 1) * altura / degraus - 0.06, z), Vector3(absf(passo) + 0.04, 0.06, 1.1))
	var comprido: float = Vector2(passo * degraus, altura).length()
	var meio: Vector3 = Vector3(de + passo * degraus * 0.5, altura * 0.5, z)
	var ladeira: float = atan2(altura, absf(passo * degraus))
	for lado: float in [-0.55, 0.55]:
		_pau(c, Vector3(de, 0.0, z + lado), Vector3(de + passo * degraus, altura, z + lado), 0.05)
	# Um quarto de volta: a rampa das escadas é sempre ao longo do próprio z.
	c.colisao(meio - Vector3(sin(ladeira), cos(ladeira), 0.0) * 0.1, Vector3(1.1, 0.2, comprido), PI * 0.5, ladeira)


## Galpão aberto na frente, para o trator e as ferramentas.
func _galpao(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(11.0, 7.0)
	c.pe_direito = 3.4
	c.saqueado = 0.2
	c.fachada(true, -3.4, -5.5, 5.5, -1.0, "chapa", BRANCO, "chapa", Color(0.7, 0.7, 0.7), _vaos([c.vao(2.0, 1.2, 1.5, 2.3, "janela")]))
	for lado: float in [-1.0, 1.0]:
		c.fachada(false, lado * 5.4, -3.3, 3.5, lado, "chapa", BRANCO, "chapa", Color(0.7, 0.7, 0.7))
	c.fachada(true, 3.4, 1.8, 5.5, 1.0, "chapa", BRANCO, "chapa", Color(0.7, 0.7, 0.7), _vaos([_porta(3.4, "metal")]))
	c.caixa(c.fora, "madeira_velha", Vector3(-1.85, 3.1, 3.4), Vector3(7.3, 0.3, 0.2))
	c.caixa(c.fora, "madeira_velha", Vector3(-1.9, 0.0, 3.4), Vector3(0.2, 3.1, 0.2), BRANCO, true)
	c.divisoria(false, 1.8, -3.3, 3.3, "tabuas", TABUA)
	c.piso(-5.3, 5.3, -3.3, 3.4, "concreto", BRANCO, "chapa", Color(0.5, 0.5, 0.5))
	c.cobrir(-5.5, 5.5, -3.5, 3.5)
	c.dados.teto = 3.4
	c.guarda("caixaferramentas", TAMPA, Vector3(-4.9, 0.0, -1.0), PI * 0.5, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	c.guarda("galoes", TAMPA, Vector3(-3.6, 0.0, -2.9), 0.0, Vector3(1.0, 0.7, 0.6), "metal", "combustivel")
	c.movel("ferramentas", Vector3(-1.6, 0.0, -2.8), 0.0)
	_mercadoria(c, Vector3(0.6, 0.0, -3.0), 0.0, 0.4)
	for vez: int in 3:
		c.movel("pneu", Vector3(-5.0, vez * 0.17 + 0.09, 1.4), vez * 0.5, BRANCO, false)
	c.peca(&"bancada", Vector3(3.6, 0.0, -2.7), 0.0)
	c.guarda("escaninho", PORTA, Vector3(4.9, 0.0, 0.6), -PI * 0.5, Vector3(1.2, 1.9, 0.5), "metal", "oficina")
	c.solto(Vector3(2.4, 0.002, 1.0), "oficina", 0.5)
	_entulho(c, -4.6, 1.2, -2.4, 3.0, 8)
	c.telhado(11.0, 7.0, 3.4, 1.4, "chapa", BRANCO, "chapa", 0.5)
	c.toca(Vector3(-2.0, 0.0, 0.6))
	c.volume_longe(11.0, 0.0, 3.4, 7.0, Color(0.25, 0.2, 0.17), 0)
	c.telhado_longe(11.0, 7.0, 3.4, 1.4, Color(0.27, 0.2, 0.16), 0.5)
	c.terminar(nome)


func _galinheiro(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(6.0, 4.0)
	c.pe_direito = 2.3
	c.fachada(true, 1.9, -3.0, 3.0, 1.0, "tabuas", TABUA, "tabuas", TABUA, _vaos([_porta(1.6, "madeira_velha"), c.vao(-1.2, 2.2, 0.9, 1.9)]))
	c.fachada(true, -1.9, -3.0, 3.0, -1.0, "tabuas", TABUA, "tabuas", TABUA)
	for lado: float in [-1.0, 1.0]:
		c.fachada(false, lado * 2.9, -1.8, 1.8, lado, "tabuas", TABUA, "tabuas", TABUA)
	# Tela da frente.
	for vez: int in 14:
		c.caixa(c.fora, "metal", Vector3(-2.25 + vez * 0.16, 0.9, 1.9), Vector3(0.012, 1.0, 0.012))
	for vez: int in 7:
		c.caixa(c.fora, "metal", Vector3(-1.2, 0.95 + vez * 0.15, 1.9), Vector3(2.2, 0.012, 0.012))
	c.colisao(Vector3(-1.2, 1.4, 1.9), Vector3(2.2, 1.0, 0.05))
	c.caixa(c.dentro, "grama_seca", Vector3(0.0, -0.08, 0.0), Vector3(5.7, 0.09, 3.7), Color(1.0, 0.88, 0.6))
	c.colisao(Vector3(0.0, -0.1, 0.0), Vector3(5.8, 0.22, 3.8))
	c.cobrir(-3.0, 3.0, -2.0, 2.0)
	c.dados.teto = 2.3
	for andar: int in 2:
		c.caixa(c.dentro, "tabuas", Vector3(-1.0, 0.5 + andar * 0.65, -1.45), Vector3(3.6, 0.05, 0.6), TABUA)
		for vez: int in 5:
			c.caixa(c.dentro, "tabuas", Vector3(-2.75 + vez * 0.88, 0.55 + andar * 0.65, -1.45), Vector3(0.04, 0.35, 0.6), TABUA)
			if vez < 4:
				c.caixa(c.dentro, "grama_seca", Vector3(-2.3 + vez * 0.88, 0.55 + andar * 0.65, -1.45), Vector3(0.7, 0.1, 0.5), Color(1.2, 1.0, 0.6), false, 0.04)
	c.colisao(Vector3(-1.0, 0.8, -1.45), Vector3(3.6, 1.6, 0.6))
	c.guarda("caixote", TAMPA, Vector3(2.2, 0.0, -1.2), -PI * 0.5, Vector3(0.9, 0.5, 0.5), "madeira_velha", "despensa")
	c.telhado(6.0, 4.0, 2.3, 0.9, "tabuas", TABUA, "chapa", 0.35)
	c.toca(Vector3(0.6, 0.0, 0.5))
	c.dados.morto = 0.2
	c.volume_longe(6.0, 0.0, 2.3, 4.0, Color(0.27, 0.22, 0.18), 0)
	c.telhado_longe(6.0, 4.0, 2.3, 0.9, Color(0.24, 0.17, 0.13), 0.35)
	c.terminar(nome)


## Silo de chapa com chapéu de cone e escadinha.
func _silo(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(6.0, 6.0)
	var chapa: Color = Color(1.5, 1.6, 1.65)
	c.caixa(c.fora, "concreto", Vector3.ZERO, Vector3(6.0, 0.35, 6.0), BRANCO, true)
	_tubo(c, "metal", Vector3(0.0, 0.35, 0.0), Vector3(0.0, 10.5, 0.0), 2.6, 2.6, chapa, 22, 6.0)
	_tubo(c, "metal", Vector3(0.0, 10.4, 0.0), Vector3(0.0, 12.2, 0.0), 2.75, 0.35, chapa * 0.85, 22, 6.0)
	_tubo(c, "metal_escuro", Vector3(0.0, 12.1, 0.0), Vector3(0.0, 12.6, 0.0), 0.4, 0.4, BRANCO, 10)
	for anel: int in 9:
		_tubo(c, "metal_escuro", Vector3(0.0, 1.3 + anel * 1.1, 0.0), Vector3(0.0, 1.36 + anel * 1.1, 0.0), 2.63, 2.63, BRANCO, 22)
	for lado: float in [-0.25, 0.25]:
		_pau(c, Vector3(lado, 0.35, 2.75), Vector3(lado, 10.8, 2.75), 0.025, "metal_escuro")
	for vez: int in 26:
		_pau(c, Vector3(-0.25, 0.8 + vez * 0.4, 2.75), Vector3(0.25, 0.8 + vez * 0.4, 2.75), 0.016, "metal_escuro")
	for giro: float in [0.0, PI * 0.25]:
		c.colisao(Vector3(0.0, 5.5, 0.0), Vector3(4.6, 11.0, 4.6), giro)
	c.volume_longe(4.3, 0.3, 11.0, 4.3, Color(0.42, 0.44, 0.45), 0)
	c.volume_longe(2.0, 11.0, 12.3, 2.0, Color(0.36, 0.38, 0.39), 0)
	c.terminar(nome)


## Cata-vento de puxar água: torre de ferro e a roda parada.
func _moinho(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(3.0, 3.0)
	var alto: float = 9.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_pau(c, Vector3(x * 1.3, -0.4, z * 1.3), Vector3(x * 0.22, alto, z * 0.22), 0.045, "metal_escuro")
			c.colisao(Vector3(x * 1.25, 1.0, z * 1.25), Vector3(0.14, 2.0, 0.14))
	for vez: int in 5:
		var a: float = lerpf(1.3, 0.22, vez / 5.0)
		var b: float = lerpf(1.3, 0.22, (vez + 1) / 5.0)
		var y: float = alto * vez / 5.0
		for lado: float in [-1.0, 1.0]:
			_pau(c, Vector3(-a, y, lado * a), Vector3(b, y + alto / 5.0, lado * b), 0.022, "metal")
			_pau(c, Vector3(lado * a, y, a), Vector3(lado * b, y + alto / 5.0, -b), 0.022, "metal")
			_pau(c, Vector3(-b, y + alto / 5.0, lado * b), Vector3(b, y + alto / 5.0, lado * b), 0.022, "metal")
	var eixo: Vector3 = Vector3(0.0, alto + 0.25, 0.55)
	_tubo(c, "metal_escuro", Vector3(0.0, alto + 0.25, -0.5), eixo, 0.1, 0.1)
	for pa: int in 14:
		var giro: float = pa * TAU / 14.0
		var rumo: Vector3 = Vector3(cos(giro), sin(giro), 0.0)
		var lado: Vector3 = (rumo.cross(Vector3.BACK) + Vector3.BACK * 0.45).normalized()
		if pa in [4, 9]:
			continue
		for face: float in [-1.0, 1.0]:
			c.placa(c.fora, "chapa", eixo + rumo * 0.95, lado * face, rumo, 0.36, 1.1, Color(1.1, 1.1, 1.1))
	for face: float in [-1.0, 1.0]:
		c.placa(c.fora, "chapa", Vector3(0.0, alto + 0.25, -1.3), Vector3.BACK * face, Vector3.UP, 1.3, 0.7, Color(1.1, 0.8, 0.7))
	c.caixa(c.fora, "concreto", Vector3(2.4, 0.0, 0.0), Vector3(1.4, 0.65, 2.6), BRANCO, true, 0.04)
	c.caixa(c.fora, "vidro_escuro", Vector3(2.4, 0.6, 0.0), Vector3(1.2, 0.06, 2.4))
	c.peca(&"pia", Vector3(2.4, 0.75, 0.0), 0.0)
	c.volume_longe(0.5, 0.0, alto, 0.5, Color(0.2, 0.19, 0.18), 0)
	c.volume_longe(2.6, alto - 1.0, alto + 1.5, 0.1, Color(0.3, 0.28, 0.26), 0, Vector2(0.0, 0.55))
	c.terminar(nome)


func _caixa_dagua(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(5.0, 5.0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_tubo(c, "metal_escuro", Vector3(x * 2.0, -0.4, z * 2.0), Vector3(x * 1.5, 9.0, z * 1.5), 0.13, 0.11, BRANCO, 7)
			c.colisao(Vector3(x * 1.95, 1.4, z * 1.95), Vector3(0.32, 2.8, 0.32))
	for y: float in [0.0, 3.0, 6.0]:
		var a: float = 2.0 - y / 18.0
		var b: float = 2.0 - (y + 3.0) / 18.0
		for lado: float in [-1.0, 1.0]:
			_pau(c, Vector3(-a, y, lado * a), Vector3(b, y + 3.0, lado * b), 0.035, "metal_escuro")
			_pau(c, Vector3(lado * a, y, a), Vector3(lado * b, y + 3.0, -b), 0.035, "metal_escuro")
	_tubo(c, "metal", Vector3(0.0, 8.9, 0.0), Vector3(0.0, 9.0, 0.0), 0.2, 2.5, BRANCO, 18, 5.0)
	_tubo(c, "metal", Vector3(0.0, 9.0, 0.0), Vector3(0.0, 13.0, 0.0), 2.3, 2.3, Color(1.2, 1.3, 1.3), 18, 5.0)
	_tubo(c, "metal", Vector3(0.0, 13.0, 0.0), Vector3(0.0, 14.2, 0.0), 2.45, 0.2, Color(1.1, 0.7, 0.6), 18, 5.0)
	_tubo(c, "metal", Vector3.DOWN * 0.4, Vector3(0.0, 9.0, 0.0), 0.14, 0.14, BRANCO, 7)
	# Em duas linhas: numa só, as letras passariam da curva do tanque.
	c.letreiro("PORTO", Vector3(0.0, 11.35, 2.34), 0.0, 0.5, Color(0.3, 0.12, 0.1))
	c.letreiro("BRUMA", Vector3(0.0, 10.7, 2.34), 0.0, 0.5, Color(0.3, 0.12, 0.1))
	c.volume_longe(4.0, 9.0, 13.6, 4.0, Color(0.4, 0.42, 0.42), 0)
	for x: float in [-1.7, 1.7]:
		c.volume_longe(0.25, 0.0, 9.0, 0.25, Color(0.2, 0.19, 0.18), 0, Vector2(x, 1.7))
		c.volume_longe(0.25, 0.0, 9.0, 0.25, Color(0.2, 0.19, 0.18), 0, Vector2(x, -1.7))
	c.terminar(nome)


# ---------------------------------------------------------------- mata

## Fogueira apagada com panela, e um tronco para sentar.
func _fogueira(c: ConstrutorPredio, x: float, z: float) -> void:
	for pedra: int in 9:
		var giro: float = pedra * TAU / 9.0
		c.caixa(c.dentro, "concreto", Vector3(x + cos(giro) * 0.55, 0.0, z + sin(giro) * 0.55), Vector3(0.24, 0.17, 0.22) * _sorte.randf_range(0.8, 1.2), Color(0.6, 0.58, 0.55), false, 0.05)
	c.caixa(c.dentro, "miudezas", Vector3(x, 0.002, z), Vector3(0.8, 0.03, 0.8), Color(0.03, 0.028, 0.025))
	for lenha: int in 4:
		var giro: float = lenha * 0.8 + 0.2
		var ponta: Vector3 = Vector3(cos(giro), 0.0, sin(giro)) * 0.42
		_tubo(c, "madeira_velha", Vector3(x, 0.12, z) - ponta, Vector3(x, 0.16, z) + ponta, 0.055, 0.045, Color(0.35, 0.3, 0.28), 6)


func _tronco(c: ConstrutorPredio, de: Vector3, ate: Vector3, raio: float) -> void:
	_tubo(c, "casca", de, ate, raio, raio * 0.9, BRANCO, 9, 2.0)
	_tubo(c, "madeira", ate, ate + (ate - de).normalized() * 0.005, raio * 0.9, 0.0, BRANCO, 9)
	_tubo(c, "madeira", de, de - (ate - de).normalized() * 0.005, raio, 0.0, BRANCO, 9)
	var meio: Vector3 = (de + ate) * 0.5
	c.colisao(meio, Vector3(raio * 1.7, raio * 1.8, de.distance_to(ate)), atan2(ate.x - de.x, ate.z - de.z))


## Onde o jogador acorda: catre debaixo da lona, um caixote de cada lado, fogueira e a mata em volta.
func _acampamento(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(9.0, 8.0)
	# Lona esticada: alta na frente, baixa atrás.
	var cantos: Array[Vector3] = [Vector3(-2.3, 2.45, 0.4), Vector3(2.3, 2.45, 0.4), Vector3(2.5, 1.0, -3.3), Vector3(-2.5, 1.0, -3.3)]
	var lapis: SurfaceTool = c._lapis(c.fora, "miudezas")
	for faixa: int in 6:
		for coluna: int in 6:
			var p: Array[Vector3] = []
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = (coluna + canto.x) / 6.0
				var v: float = (faixa + canto.y) / 6.0
				var ponto: Vector3 = cantos[0].lerp(cantos[1], u).lerp(cantos[3].lerp(cantos[2], u), v)
				p.append(ponto + Vector3.DOWN * sin(u * PI) * sin(v * PI) * 0.22)
			var cima: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
			cima = cima if cima.y > 0.0 else -cima
			lapis.set_color(LONA * 0.8)
			PecaMalha.quadro(lapis, p, [cima, cima, cima, cima], p[0] - cima)
			for vez: int in 4:
				p[vez] -= cima * 0.01
			lapis.set_color(LONA * 0.5)
			PecaMalha.quadro(lapis, p, [-cima, -cima, -cima, -cima], p[0] + cima)
	for lado: float in [-1.0, 1.0]:
		_pau(c, Vector3(lado * 2.3, 0.0, 0.4), Vector3(lado * 2.3, 2.5, 0.4), 0.05)
		_pau(c, Vector3(lado * 2.5, 0.0, -3.3), Vector3(lado * 2.5, 1.05, -3.3), 0.05)
		_pau(c, Vector3(lado * 2.3, 2.45, 0.4), Vector3(lado * 3.4, 0.0, 1.7), 0.012, "metal_escuro")
		c.colisao(Vector3(lado * 2.3, 1.2, 0.4), Vector3(0.14, 2.4, 0.14))
	c.colisao(Vector3(0.0, 0.5, -3.3), Vector3(5.0, 1.0, 0.1))
	c.cobrir(-2.4, 2.4, -3.3, 0.4)
	c.dados.teto = 2.3
	# Catre de campanha, com os pés para a mata.
	c.caixa(c.dentro, "lencol", Vector3(0.0, 0.34, -1.6), Vector3(0.78, 0.09, 1.95), Color(0.5, 0.52, 0.4), false, 0.03)
	c.caixa(c.dentro, "lencol", Vector3(0.0, 0.43, -2.35), Vector3(0.56, 0.11, 0.34), Color(0.72, 0.7, 0.64), false, 0.05)
	c.caixa(c.dentro, "lencol", Vector3(0.06, 0.43, -1.1), Vector3(0.82, 0.05, 0.95), Color(0.36, 0.3, 0.26), false, 0.02)
	for x: float in [-0.38, 0.38]:
		_pau(c, Vector3(x, 0.36, -2.6), Vector3(x, 0.36, -0.6), 0.025, "metal_escuro")
		for z: float in [-2.4, -1.6, -0.8]:
			_pau(c, Vector3(x, 0.0, z), Vector3(-x * 0.2, 0.36, z), 0.016, "metal_escuro")
	c.colisao(Vector3(0.0, 0.24, -1.6), Vector3(0.8, 0.48, 2.0))
	c.peca(&"cama", Vector3(0.0, 0.5, -1.6), 0.0)
	# Um caixote de cada lado: a arma em um, a munição no outro.
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.dentro, "madeira_velha", Vector3(lado * 0.85, 0.0, -2.2), Vector3(0.5, 0.45, 0.45), BRANCO, true, 0.01)
	c.guarda("mala", TAMPA, Vector3(-1.75, 0.0, -1.4), PI * 0.5, Vector3(0.7, 0.3, 0.45), "tinta_porta", "acampamento")
	c.guarda("caixote", TAMPA, Vector3(1.75, 0.0, -1.5), -PI * 0.5, Vector3(0.8, 0.5, 0.5), "madeira_velha", "despensa")
	c.peca(&"documento", Vector3(0.0, 0.565, -0.72), 0.3, {"id": "acampamento"})
	_fogueira(c, 0.4, 2.6)
	_tronco(c, Vector3(-1.9, 0.22, 2.2), Vector3(-1.2, 0.22, 4.0), 0.22)
	_tronco(c, Vector3(2.2, 0.2, 3.9), Vector3(2.7, 0.2, 2.2), 0.2)
	c.movel("botijao", Vector3(1.9, 0.0, -0.3), 0.4)
	c.volume_longe(4.6, 1.2, 2.2, 3.4, LONA * 0.8, 0, Vector2(0.0, -1.5))
	c.terminar(nome)


## Um acampamento abandonado: duas barracas, fogueira e o que ficou para trás.
func _barracas(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(9.0, 7.0)
	for qual: int in 2:
		var x: float = -2.5 + qual * 5.0
		var cor: Color = [Color(0.24, 0.1, 0.04), Color(0.05, 0.11, 0.15)][qual]
		var lapis: SurfaceTool = c._lapis(c.fora, "miudezas")
		for lado: float in [-1.0, 1.0]:
			var pe: Vector3 = Vector3(x + lado * 1.2, 0.0, -1.0)
			var topo: Vector3 = Vector3(x, 1.45, -1.0)
			for avesso: float in [1.0, -1.0]:
				lapis.set_color(cor * (1.0 if avesso > 0.0 else 0.55))
				var normal: Vector3 = Vector3(lado * 1.45, 1.2, 0.0).normalized() * avesso
				var p: Array[Vector3] = [pe + Vector3(0.0, 0.0, -1.2), pe + Vector3(0.0, 0.0, 1.2), topo + Vector3(0.0, 0.0, 1.2), topo + Vector3(0.0, 0.0, -1.2)]
				PecaMalha.quadro(lapis, p, [normal, normal, normal, normal], p[0] - normal)
			c.colisao(Vector3(x + lado * 0.95, 0.5, -1.0), Vector3(0.3, 1.0, 2.4))
		lapis.set_color(cor * 0.8)
		var fundo: float = -2.2
		for olha: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
			PecaMalha.triangulo(lapis, [Vector3(x - 1.2, 0.0, fundo), Vector3(x + 1.2, 0.0, fundo), Vector3(x, 1.45, fundo)], [olha, olha, olha], Vector3(x, 0.4, fundo) - olha)
		c.colisao(Vector3(x, 0.6, fundo), Vector3(2.0, 1.2, 0.08))
		c.caixa(c.dentro, "lencol", Vector3(x, 0.0, -1.1), Vector3(1.5, 0.07, 1.9), Color(0.35, 0.38, 0.3), false, 0.02)
		_pau(c, Vector3(x, 0.0, 0.2), Vector3(x, 1.45, 0.2), 0.02, "metal")
	c.cobrir(-3.7, -1.3, -2.2, 0.2)
	c.cobrir(1.3, 3.7, -2.2, 0.2)
	c.dados.teto = 1.2
	c.guarda("mala", TAMPA, Vector3(-2.5, 0.07, -1.6), 0.4, Vector3(0.7, 0.3, 0.45), "borracha", "acampamento")
	c.guarda("mala", TAMPA, Vector3(2.7, 0.07, -1.5), -0.3, Vector3(0.7, 0.3, 0.45), "tinta_porta", "acampamento")
	c.solto(Vector3(1.0, 0.002, 1.6), "caca", 0.7)
	_fogueira(c, 0.0, 2.0)
	_tronco(c, Vector3(-1.9, 0.2, 1.3), Vector3(-1.5, 0.2, 2.9), 0.2)
	_mancha(c, 1.8, 1.2, 1.4)
	c.toca(Vector3(1.6, 0.0, 2.4))
	c.dados.morto = 0.6
	for qual: int in 2:
		c.volume_longe(1.4, 0.0, 1.2, 2.4, [Color(0.34, 0.16, 0.07), Color(0.08, 0.16, 0.2)][qual], 0, Vector2(-2.5 + qual * 5.0, -1.0))
	c.terminar(nome)
