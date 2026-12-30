extends SceneTree
## Monta cada tipo de prédio da cidade e grava em mundo/cidade/predios/.
##
##   godot --headless -s ferramentas/assar_predios.gd [-- nome nome…]
## Depois de mudar um prédio, rode também ferramentas/assar_cidade.gd, que refaz os caminhos dos zumbis.

const ConstrutorPredio: GDScript = preload("res://ferramentas/construtor_predio.gd")
const BRANCO: Color = Color.WHITE
const PORTA: int = 0
const GAVETA: int = 1
const TAMPA: int = 2
const VIVAS: Array[Color] = [Color(0.62, 0.2, 0.16), Color(0.2, 0.34, 0.5), Color(0.7, 0.58, 0.26), Color(0.3, 0.42, 0.26),
	Color(0.72, 0.7, 0.64), Color(0.45, 0.3, 0.42), Color(0.5, 0.4, 0.28)]

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	var tipos: Dictionary[String, Callable] = {
		"mercearia": _loja.bind("mercearia", "tijolo", BRANCO, "DELI · GROCERY", Color(0.75, 0.62, 0.3)),
		"farmacia": _loja.bind("farmacia", "reboco_mofado", Color(1.15, 1.15, 1.15), "PHARMACY", Color(0.35, 0.7, 0.5)),
		"roupas": _loja.bind("roupas", "reboco_gasto", BRANCO, "CLOTHING", Color(0.6, 0.35, 0.4)),
		"lanchonete": _loja.bind("lanchonete", "tijolo_escuro", BRANCO, "DINER", Color(0.8, 0.45, 0.25)),
		"moradia": _moradia, "mercado": _mercado, "posto": _posto, "delegacia": _delegacia, "oficina": _oficina,
		"escola": _escola, "hospital": _hospital, "escadaria": _escadaria,
	}
	var pedidos: PackedStringArray = OS.get_cmdline_user_args()
	for nome: String in tipos:
		if pedidos.is_empty() or nome in pedidos:
			_sorte.seed = hash(nome)
			tipos[nome].call(nome)
	quit()


# ---------------------------------------------------------------- peças que se repetem

func _vaos(lista: Array) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	saida.assign(lista)
	return saida


func _porta(meio: float, folha: String = "tinta_porta") -> Dictionary:
	var furo: Dictionary = ConstrutorPredio.vao(meio, 1.1, 0.0, 2.15, "porta")
	furo["folha"] = folha
	return furo


func _cozinha(c: ConstrutorPredio, x: float, z: float, giro: float) -> void:
	var g: Basis = Basis(Vector3.UP, giro)
	var o: Vector3 = Vector3(x, 0.0, z)
	c.movel("fogao", o + g * Vector3(-1.35, 0.0, 0.02), giro)
	c.guarda("armariocozinha", PORTA, o + g * Vector3(-0.5, 0.0, 0.0), giro, Vector3(1.0, 0.88, 0.58), "madeira_velha", "cozinha")
	c.caixa(c.dentro, "concreto", o + g * Vector3(-0.5, 0.88, 0.0), _de_lado(Vector3(1.06, 0.05, 0.64), giro))
	c.guarda("geladeira", PORTA, o + g * Vector3(1.35, 0.0, 0.02), giro, Vector3(0.72, 1.7, 0.66), "plastico", "geladeira")
	c.caixa(c.dentro, "madeira_velha", o + g * Vector3(0.52, 0.0, 0.0), _de_lado(Vector3(0.9, 0.86, 0.58), giro), BRANCO, true)
	c.caixa(c.dentro, "cromado", o + g * Vector3(0.52, 0.86, 0.0), _de_lado(Vector3(0.94, 0.06, 0.62), giro))
	c.caixa(c.dentro, "metal_escuro", o + g * Vector3(0.52, 0.921, 0.04), _de_lado(Vector3(0.5, 0.004, 0.34), giro))
	c.peca(&"pia", o + g * Vector3(0.52, 0.95, 0.0), giro)
	c.guarda("despensa", PORTA, o + g * Vector3(-0.4, 1.5, -0.13), giro, Vector3(1.6, 0.7, 0.32), "madeira_velha", "despensa")


func _de_lado(tam: Vector3, giro: float) -> Vector3:
	return Vector3(tam.z, tam.y, tam.x) if absf(sin(giro)) > 0.5 else tam


func _banheiro(c: ConstrutorPredio, x: float, z: float, giro: float) -> void:
	var g: Basis = Basis(Vector3.UP, giro)
	var o: Vector3 = Vector3(x, 0.0, z)
	c.caixa(c.dentro, "plastico", o + g * Vector3(-0.7, 0.0, 0.1), _de_lado(Vector3(0.38, 0.4, 0.55), giro), BRANCO, true, 0.06)
	c.caixa(c.dentro, "plastico", o + g * Vector3(-0.7, 0.4, -0.16), _de_lado(Vector3(0.42, 0.42, 0.18), giro), BRANCO, false, 0.04)
	c.caixa(c.dentro, "plastico", o + g * Vector3(0.3, 0.68, 0.0), _de_lado(Vector3(0.55, 0.17, 0.42), giro), BRANCO, false, 0.05)
	c.caixa(c.dentro, "plastico", o + g * Vector3(0.3, 0.0, 0.0), _de_lado(Vector3(0.2, 0.7, 0.2), giro), BRANCO, true, 0.05)
	c.peca(&"pia", o + g * Vector3(0.3, 0.95, 0.0), giro)
	c.guarda("armariobanheiro", PORTA, o + g * Vector3(0.3, 1.45, -0.16), giro, Vector3(0.5, 0.6, 0.15), "plastico", "banheiro")


func _quarto(c: ConstrutorPredio, cama_x: float, cama_z: float, giro: float, roupeiro: Vector3, giro_roupeiro: float) -> void:
	c.cama(cama_x, cama_z, giro)
	var g: Basis = Basis(Vector3.UP, giro)
	c.guarda("criado", GAVETA, Vector3(cama_x, 0.0, cama_z) + g * Vector3(1.02, 0.0, -0.75), giro, Vector3(0.45, 0.55, 0.4), "madeira_velha", "criado")
	c.guarda("guardaroupa", PORTA, roupeiro, giro_roupeiro, Vector3(1.3, 2.0, 0.55), "madeira_velha", "roupas")


func _mercadoria(c: ConstrutorPredio, pos: Vector3, giro: float, cheia: float = 0.55) -> void:
	c.prateleira(pos, giro)
	var g: Basis = Basis(Vector3.UP, giro)
	for tabua: int in 4:
		var x: float = -0.42
		while x < 0.4:
			var l: float = _sorte.randf_range(0.08, 0.2)
			if _sorte.randf() < cheia:
				var tam: Vector3 = Vector3(l * 0.9, _sorte.randf_range(0.1, 0.28), _sorte.randf_range(0.14, 0.26))
				var cor: Color = _gasta(VIVAS[_sorte.randi() % VIVAS.size()], _sorte.randf_range(0.35, 0.8))
				c.caixa(c.dentro, "miudezas", pos + g * Vector3(x + l * 0.5, 0.11 + tabua * 0.6, 0.02), _de_lado(tam, giro), cor)
			x += l


## Bagunça no chão: papelão, garrafas, papéis.
func _entulho(c: ConstrutorPredio, x0: float, x1: float, z0: float, z1: float, quantos: int) -> void:
	for vez: int in quantos:
		var onde: Vector3 = Vector3(_sorte.randf_range(x0, x1), 0.002, _sorte.randf_range(z0, z1))
		var claro: float = _sorte.randf_range(0.12, 0.36)
		c.caixa(c.dentro, "miudezas", onde, Vector3(_sorte.randf_range(0.1, 0.32), 0.006, _sorte.randf_range(0.1, 0.32)), Color(claro, claro * 0.95, claro * 0.85))


## Cor desbotada e empoeirada.
func _gasta(cor: Color, claro: float) -> Color:
	return cor.lerp(Color(0.5, 0.46, 0.4), 0.45) * Color(claro, claro, claro)


## Poça de sangue seco de contorno torto.
func _mancha(c: ConstrutorPredio, x: float, z: float, largura: float) -> void:
	var centro: Vector3 = c.base + Vector3(x, 0.004, z)
	var borda: Array[Vector3] = []
	for ponta: int in 18:
		var raio: float = largura * _sorte.randf_range(0.3, 0.55)
		borda.append(centro + Vector3(cos(ponta * TAU / 18.0) * raio, 0.0, sin(ponta * TAU / 18.0) * raio * 0.7))
	for ponta: int in 18:
		PecaMalha.triangulo(c._lapis(c.dentro, "sangue_seco"), [centro, borda[ponta], borda[(ponta + 1) % 18]],
			[Vector3.UP, Vector3.UP, Vector3.UP], centro + Vector3.DOWN)


# ---------------------------------------------------------------- centro

func _loja(nome: String, tipo: String, tinta: String, cor: Color, letreiro: String, cor_letreiro: Color) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(12.0, 14.0)
	c.pe_direito = 3.3
	var parede: Color = Color(0.78, 0.76, 0.7)
	var entrada: float = 3.6 if tipo in ["mercearia", "roupas"] else -3.6
	c.fachada(true, 6.9, -6.0, 6.0, 1.0, tinta, cor, "reboco", parede,
		_vaos([_porta(entrada, "madeira_velha"), c.vao(-signf(entrada) * 1.6, 6.4, 0.5, 2.5, "vitrine")]))
	c.fachada(true, -6.9, -6.0, 6.0, -1.0, tinta, cor, "reboco", parede, _vaos([_porta(-4.2, "metal"), c.vao(2.6, 1.0, 1.9, 2.5, "janela")]))
	c.fachada(false, -5.9, -6.8, 6.8, -1.0, tinta, cor, "reboco", parede)
	c.fachada(false, 5.9, -6.8, 6.8, 1.0, tinta, cor, "reboco", parede)
	c.divisoria(true, -2.8, -5.8, 5.8, "reboco", parede, _vaos([_porta(3.6)]))
	c.divisoria(false, 0.4, -6.8, -2.86, "reboco", parede, _vaos([_porta(-3.8)]))
	c.piso(-5.8, 5.8, -2.8, 6.8, {"roupas": "assoalho", "lanchonete": "linoleo"}.get(tipo, "ladrilho"), BRANCO, "forro", BRANCO)
	c.piso(-5.8, 5.8, -6.8, -2.8, "concreto", BRANCO, "concreto", BRANCO)
	c.cobrir(-6.0, 6.0, -7.0, 7.0)
	c.dados.teto = 3.3
	match tipo:
		"mercearia":
			for fila: float in [-3.4, -1.0]:
				for z: float in [0.2, 1.25, 2.3, 3.35]:
					_mercadoria(c, Vector3(fila - 0.25, 0.0, z), -PI * 0.5, 0.4)
					_mercadoria(c, Vector3(fila + 0.25, 0.0, z), PI * 0.5, 0.4)
			c.guarda("prateleira", PORTA, Vector3(-5.5, 0.0, 1.0), PI * 0.5, Vector3(1.4, 1.9, 0.5), "metal", "mercado")
			c.guarda("geladeira", PORTA, Vector3(-5.45, 0.0, 3.4), PI * 0.5, Vector3(1.0, 1.95, 0.65), "vidro_escuro", "bebidas")
			c.guarda("geladeira", PORTA, Vector3(-2.6, 0.0, -2.4), 0.0, Vector3(1.0, 1.95, 0.65), "vidro_escuro", "bebidas")
			_balcao(c, 4.6, 1.2)
		"farmacia":
			for z: float in [0.6, 1.65, 2.7]:
				_mercadoria(c, Vector3(-1.2, 0.0, z), PI * 0.5, 0.45)
				_mercadoria(c, Vector3(-1.7, 0.0, z), -PI * 0.5, 0.45)
			for x: float in [-4.6, -3.0, -1.4]:
				c.guarda("medicamentos", PORTA, Vector3(x, 0.0, -2.5), 0.0, Vector3(1.4, 2.0, 0.4), "plastico", "farmacia")
			_balcao(c, 4.4, 0.6)
			c.guarda("maca", TAMPA, Vector3(5.2, 0.0, 4.2), -PI * 0.5, Vector3(0.8, 0.45, 0.5), "metal", "farmacia")
		"roupas":
			for x: float in [-4.4, -2.0, 0.4]:
				c.caixa(c.dentro, "cromado", Vector3(x, 1.45, 2.0), Vector3(0.04, 0.04, 3.0))
				for z: float in [0.5, 3.5]:
					c.caixa(c.dentro, "cromado", Vector3(x, 0.0, z), Vector3(0.05, 1.47, 0.05), BRANCO, true)
				for peca: int in 13:
					if _sorte.randf() < 0.75:
						c.caixa(c.dentro, "miudezas", Vector3(x, _sorte.randf_range(0.55, 0.75), 0.7 + peca * 0.21), Vector3(0.44, 0.72, 0.05), _gasta(VIVAS[_sorte.randi() % 7], 0.75), false, 0.02)
			for z: float in [0.6, 3.0]:
				c.guarda("guardaroupa", PORTA, Vector3(-5.5, 0.0, z), PI * 0.5, Vector3(1.6, 2.0, 0.55), "madeira_velha", "loja_roupas")
			c.guarda("vitrine", TAMPA, Vector3(-3.4, 0.0, 6.0), PI, Vector3(1.4, 0.5, 0.7), "madeira_velha", "loja_roupas")
			_balcao(c, 4.6, 0.8)
		"lanchonete":
			for z: float in [0.0, 2.2, 4.4]:
				c.movel("mesa", Vector3(4.2, 0.0, z), PI * 0.5, Color(0.85, 0.8, 0.8), true, c.dentro, 0.85)
				c.movel("cadeira", Vector3(3.2, 0.0, z), PI * 0.5 + _sorte.randf_range(-0.6, 0.6))
				c.movel("cadeira", Vector3(5.3, 0.0, z + 0.1), -PI * 0.5)
			c.caixa(c.dentro, "ladrilho", Vector3(-1.4, 0.0, 0.2), Vector3(0.7, 1.05, 5.0), Color(0.8, 0.5, 0.4), true)
			c.caixa(c.dentro, "madeira_velha", Vector3(-1.4, 1.05, 0.2), Vector3(0.9, 0.06, 5.2))
			c.movel("caixa_registradora", Vector3(-1.4, 1.11, 2.0), PI * 0.5, BRANCO, false)
			c.movel("fogao", Vector3(-4.0, 0.0, -2.35), 0.0)
			c.guarda("geladeira", PORTA, Vector3(-2.9, 0.0, -2.38), 0.0, Vector3(0.8, 1.8, 0.66), "plastico", "geladeira")
			c.guarda("balcao", GAVETA, Vector3(-5.4, 0.0, 0.6), PI * 0.5, Vector3(1.8, 0.9, 0.6), "metal", "cozinha")
	# Depósito nos fundos
	_mercadoria(c, Vector3(5.45, 0.0, -4.4), -PI * 0.5, 0.5)
	c.guarda("caixote", TAMPA, Vector3(2.4, 0.0, -6.3), 0.0, Vector3(0.9, 0.55, 0.6), "madeira_velha", "deposito")
	c.movel("papelao", Vector3(4.0, 0.0, -6.2), 0.3)
	c.movel("papelao", Vector3(4.1, 0.34, -6.3), 0.9, BRANCO, false)
	c.movel("escrivaninha", Vector3(-4.6, 0.0, -3.5), 0.0, BRANCO, true, c.dentro, 0.8)
	c.guarda("gaveteiro", GAVETA, Vector3(-2.4, 0.0, -3.2), PI, Vector3(0.5, 0.75, 0.5), "metal", "escritorio")
	c.peca(&"esconderijo", Vector3(-0.3, 0.0, -6.2), 0.0)
	_entulho(c, -5.0, 5.0, -1.5, 6.0, 14)
	_mancha(c, 1.5, 4.6, 1.3)
	# Fachada: faixa do letreiro, toldo e porta de aço meio aberta.
	c.caixa(c.fora, "madeira_velha", Vector3(0.0, 2.62, 7.08), Vector3(11.4, 0.62, 0.14), Color(0.8, 0.8, 0.8))
	c.letreiro(letreiro, Vector3(0.0, 2.93, 7.17), 0.0, 0.42, cor_letreiro)
	var toldo: Vector3 = Vector3(0.0, -0.4, 1.2).normalized()
	c.placa(c.fora, "ao_longe", Vector3(0.0, 2.45, 7.6), Vector3.LEFT, toldo, 11.0, 1.25, cor_letreiro.darkened(0.3))
	c.placa(c.fora, "ao_longe", Vector3(0.0, 2.44, 7.6), Vector3.RIGHT, toldo, 11.0, 1.25, cor_letreiro.darkened(0.6))
	c.caixa(c.fora, "porta_de_aco", Vector3(-signf(entrada) * 1.6, 2.1, 7.06), Vector3(6.5, 0.45, 0.06))
	c.movel("ar_condicionado", Vector3(3.6, 2.4, -7.15), PI, BRANCO, false, c.fora, 0.7)
	c.movel("caixa_de_luz", Vector3(-1.8, 0.0, -7.3), PI, BRANCO, true, c.fora, 0.8)
	c.toca(Vector3(1.4, 0.0, 4.6))
	c.toca(Vector3(4.4, 0.0, -4.6))
	var de_longe: Color = {"tijolo": Color(0.29, 0.19, 0.17), "tijolo_escuro": Color(0.15, 0.12, 0.11), "reboco_mofado": Color(0.32, 0.36, 0.26)}.get(tinta, Color(0.45, 0.4, 0.34))
	c.terminar(nome)


func _balcao(c: ConstrutorPredio, x: float, z: float) -> void:
	c.caixa(c.dentro, "madeira_velha", Vector3(x - 1.3, 0.0, z), Vector3(0.6, 0.95, 2.8), BRANCO, true, 0.01)
	c.caixa(c.dentro, "concreto", Vector3(x - 1.3, 0.95, z), Vector3(0.74, 0.05, 2.94))
	c.movel("caixa_registradora", Vector3(x - 1.3, 1.0, z + 0.7), PI * 0.5, BRANCO, false)
	c.guarda("registradora", GAVETA, Vector3(x + 0.95, 0.0, z - 0.6), -PI * 0.5, Vector3(0.9, 0.9, 0.45), "madeira_velha", "caixa")


## Prédio de apartamentos: no térreo, entrada e dois apartamentos; em cima, só a fachada.
func _moradia(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(14.0, 14.0)
	var cor: Color = BRANCO
	var claro: Color = Color(0.7, 0.68, 0.6)
	c.pe_direito = 2.9
	c.fachada(true, 6.9, -7.0, 7.0, 1.0, "tijolo_escuro", cor, "reboco", claro, _vaos([_porta(0.0, "metal"), c.janela(-4.4, 1.6), c.janela(4.4, 1.6, true)]))
	c.fachada(true, -6.9, -7.0, 7.0, -1.0, "tijolo_escuro", cor, "reboco", claro, _vaos([_porta(0.0, "metal"), c.janela(-4.6, 1.3), c.janela(4.6, 1.3)]))
	for lado: float in [-1.0, 1.0]:
		c.fachada(false, lado * 6.9, -6.8, 6.8, lado, "tijolo_escuro", cor, "reboco", claro)
		c.divisoria(false, lado * 1.2, -6.8, 6.8, "reboco", Color(0.55, 0.6, 0.52), _vaos([_porta(lado * 2.0)]))
	c.divisoria(true, -0.6, -6.8, -1.26, "reboco", claro, _vaos([_porta(-3.0)]))
	c.divisoria(true, 0.6, 1.26, 6.8, "reboco", claro, _vaos([_porta(3.0)]))
	c.piso(-1.2, 1.2, -6.8, 6.8, "ladrilho", BRANCO, "reboco")
	c.piso(-6.8, -1.2, -6.8, 6.8, "assoalho", Color(0.85, 0.8, 0.8))
	c.piso(1.2, 6.8, -6.8, 6.8, "assoalho", Color(0.95, 0.85, 0.75))
	c.cobrir(-7.0, 7.0, -7.0, 7.0)
	c.dados.teto = 2.9
	# Apartamento da esquerda
	_cozinha(c, -4.6, 6.5, PI)
	c.movel("sofa", Vector3(-6.2, 0.0, 1.6), PI * 0.5)
	c.movel("mesa", Vector3(-3.0, 0.0, 4.0), 0.0, BRANCO, true, c.dentro, 0.8)
	c.movel("cadeira", Vector3(-2.2, 0.0, 3.0), 0.3)
	_quarto(c, -4.4, -5.6, 0.0, Vector3(-6.4, 0.0, -2.2), PI * 0.5)
	c.guarda("rack", GAVETA, Vector3(-4.6, 0.0, -0.3), 0.0, Vector3(1.3, 0.5, 0.42), "madeira_velha", "sala")
	c.movel("televisao", Vector3(-4.6, 0.5, -0.3), 0.0, BRANCO, false)
	# Apartamento da direita, revirado
	_cozinha(c, 4.6, -6.5, 0.0)
	c.movel("poltrona", Vector3(5.6, 0.0, -1.2), 2.4)
	c.movel("estante", Vector3(6.4, 0.0, -3.4), -PI * 0.5)
	c.movel("papelao", Vector3(2.0, 0.0, -0.4), 0.4)
	_quarto(c, 4.8, 5.6, PI, Vector3(6.4, 0.0, 2.0), -PI * 0.5)
	c.solto(Vector3(3.4, 0.002, -2.6), "raro", 0.5)
	_mancha(c, 3.6, 2.2, 1.6)
	c.movel("caixa_de_luz", Vector3(-0.8, 0.0, -5.4), PI * 0.5, BRANCO, true, c.dentro, 0.7)
	_entulho(c, 1.8, 6.2, -5.6, 0.0, 12)
	c.caixa(c.fora, "concreto", Vector3(0.0, 2.45, 7.5), Vector3(3.0, 0.16, 1.3))
	c.toca(Vector3(0.0, 0.0, 3.0))
	c.toca(Vector3(3.6, 0.0, 2.4))
	c.terminar(nome)


func _mercado(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(30.0, 22.0)
	c.pe_direito = 4.2
	var cor: Color = Color(0.82, 0.84, 0.86)
	var claro: Color = Color(0.8, 0.8, 0.76)
	c.fachada(true, 10.9, -15.0, 15.0, 1.0, "reboco", cor, "reboco", claro,
		_vaos([c.vao(0.0, 3.0, 0.0, 2.6), c.vao(-7.6, 8.0, 0.5, 2.8, "vitrine"), c.vao(7.6, 8.0, 0.5, 2.8, "vitrine")]))
	c.fachada(true, -10.9, -15.0, 15.0, -1.0, "reboco", cor, "reboco", claro, _vaos([_porta(9.0, "metal"), c.vao(-10.0, 3.2, 0.0, 2.8)]))
	c.fachada(false, -14.9, -10.8, 10.8, -1.0, "reboco", cor, "reboco", claro)
	c.fachada(false, 14.9, -10.8, 10.8, 1.0, "reboco", cor, "reboco", claro)
	c.divisoria(true, -5.4, -14.8, 14.8, "reboco", claro, _vaos([c.vao(-6.0, 2.2, 0.0, 2.6), _porta(9.0, "metal")]))
	c.divisoria(false, 4.0, -10.8, -5.46, "reboco", claro)
	c.piso(-14.8, 14.8, -5.4, 10.8, "piso_hospital", BRANCO, "forro", BRANCO)
	c.piso(-14.8, 14.8, -10.8, -5.4, "concreto", BRANCO, "concreto", BRANCO)
	c.cobrir(-15.0, 15.0, -11.0, 11.0)
	c.dados.teto = 4.2
	for corredor: int in 5:
		var x: float = -11.0 + corredor * 4.2
		for vez: int in 7:
			var z: float = -2.9 + vez * 1.04
			_mercadoria(c, Vector3(x - 0.25, 0.0, z), -PI * 0.5, 0.42)
			_mercadoria(c, Vector3(x + 0.25, 0.0, z), PI * 0.5, 0.42)
		c.guarda("prateleira", PORTA, Vector3(x, 0.0, 4.35), 0.0, Vector3(1.0, 1.7, 0.45), "metal", "mercado")
	for z: float in [-3.6, -1.2, 1.2, 3.6]:
		c.guarda("geladeira", PORTA, Vector3(14.45, 0.0, z), -PI * 0.5, Vector3(1.4, 1.95, 0.7), "vidro_escuro", "bebidas")
	for x: float in [-10.5, -6.5]:
		c.guarda("freezer", TAMPA, Vector3(x, 0.0, -4.9), 0.0, Vector3(1.8, 0.85, 0.75), "plastico", "geladeira")
	for x: float in [-9.0, -5.0, 5.0]:
		c.caixa(c.dentro, "madeira_velha", Vector3(x, 0.0, 8.0), Vector3(0.7, 0.9, 2.4), BRANCO, true, 0.01)
		c.caixa(c.dentro, "borracha", Vector3(x, 0.9, 8.2), Vector3(0.5, 0.03, 1.8))
		c.movel("caixa_registradora", Vector3(x, 0.93, 7.0), PI * 0.5, BRANCO, false)
		c.guarda("registradora", GAVETA, Vector3(x + 1.1, 0.0, 7.0), -PI * 0.5, Vector3(0.6, 0.8, 0.4), "metal", "caixa")
	# Depósito
	for x: float in [-13.0, -9.0, -2.0]:
		_mercadoria(c, Vector3(x, 0.0, -10.4), 0.0, 0.7)
	for x: float in [-4.0, 0.6]:
		c.guarda("caixote", TAMPA, Vector3(x, 0.0, -10.2), 0.0, Vector3(1.1, 0.6, 0.7), "madeira_velha", "deposito")
	for vez: int in 7:
		c.movel("papelao", Vector3(-12.5 + vez * 2.1, 0.0, -6.2 - (vez % 3) * 0.4), vez * 1.3)
	c.movel("escrivaninha", Vector3(12.8, 0.0, -9.6), 0.0)
	c.guarda("cofre", PORTA, Vector3(6.0, 0.0, -10.3), 0.0, Vector3(0.7, 1.0, 0.6), "metal_escuro", "raro")
	c.guarda("escaninho", PORTA, Vector3(14.4, 0.0, -7.0), -PI * 0.5, Vector3(1.2, 1.9, 0.5), "metal", "roupas")
	c.peca(&"esconderijo", Vector3(8.0, 0.0, -10.2), 0.0)
	c.peca(&"lampada", Vector3(0.0, 3.9, 6.0), 0.0, {"luz": 1, "alcance": 11.0})
	c.peca(&"lampada", Vector3(-6.0, 3.9, -4.9), 0.0, {"luz": 1, "alcance": 9.0})
	_entulho(c, -13.0, 13.0, -4.5, 10.0, 46)
	_mancha(c, 0.4, 6.2, 2.2)
	_mancha(c, -8.8, 1.0, 1.5)
	c.caixa(c.fora, "chapa", Vector3(0.0, 3.1, 11.3), Vector3(22.0, 1.5, 0.5))
	c.letreiro("SUPERMARKET", Vector3(0.0, 3.85, 11.58), 0.0, 1.0, Color(0.82, 0.72, 0.5))
	c.caixa(c.fora, "concreto", Vector3(0.0, 2.85, 12.2), Vector3(24.0, 0.2, 2.6))
	c.cobrir(-12.0, 12.0, 11.0, 13.4)
	for x: float in [-11.0, -4.0, 4.0, 11.0]:
		c.caixa(c.fora, "concreto", Vector3(x, 0.0, 13.2), Vector3(0.35, 2.86, 0.35), BRANCO, true, 0.03)
	for x: float in [-9.0, 6.0]:
		c.movel("ar_condicionado", Vector3(x, 4.8, -4.0), 0.0, BRANCO, false, c.fora, 1.6)
	for onde: Vector3 in [Vector3(-3.0, 0.0, 6.0), Vector3(-9.0, 0.0, 1.0), Vector3(3.6, 0.0, 0.0), Vector3(10.0, 0.0, 6.4), Vector3(-10.0, 0.0, -8.0), Vector3(9.0, 0.0, -7.5)]:
		c.toca(onde)
	c.terminar(nome)


func _posto(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(18.0, 20.0)
	c.embutido = false
	var cor: Color = Color(0.86, 0.84, 0.8)
	# Loja no fundo (z de -10 a -3) e cobertura das bombas na frente.
	c.base.z = -6.5
	c.pe_direito = 3.0
	c.fachada(true, 3.4, -6.0, 6.0, 1.0, "reboco", cor, "reboco", cor, _vaos([_porta(0.0, "metal"), c.vao(-3.4, 4.0, 0.6, 2.4, "vitrine"), c.vao(3.4, 4.0, 0.6, 2.4, "vitrine")]))
	c.fachada(true, -3.4, -6.0, 6.0, -1.0, "reboco", cor, "reboco", cor, _vaos([_porta(4.6, "metal")]))
	c.fachada(false, -5.9, -3.3, 3.3, -1.0, "reboco", cor, "reboco", cor)
	c.fachada(false, 5.9, -3.3, 3.3, 1.0, "reboco", cor, "reboco", cor)
	c.divisoria(false, 3.2, -3.3, 0.6, "reboco", cor, _vaos([_porta(-0.2)]))
	c.divisoria(true, 0.6, 3.26, 5.8, "reboco", cor)
	c.piso(-5.8, 5.8, -3.3, 3.3, "ladrilho", BRANCO, "forro", BRANCO)
	for x: float in [-3.6, -1.6]:
		_mercadoria(c, Vector3(x, 0.0, 0.3), 0.0, 0.4)
		_mercadoria(c, Vector3(x, 0.0, -0.2), PI, 0.4)
	c.guarda("geladeira", PORTA, Vector3(-5.4, 0.0, -1.6), PI * 0.5, Vector3(1.4, 1.95, 0.7), "vidro_escuro", "bebidas")
	c.guarda("prateleira", PORTA, Vector3(-1.4, 0.0, -3.0), 0.0, Vector3(1.4, 1.8, 0.45), "metal", "posto")
	c.guarda("prateleira", PORTA, Vector3(-3.2, 0.0, -3.0), 0.0, Vector3(1.4, 1.8, 0.45), "metal", "posto")
	c.caixa(c.dentro, "madeira_velha", Vector3(3.4, 0.0, 1.7), Vector3(2.2, 0.95, 0.6), BRANCO, true, 0.01)
	c.movel("caixa_registradora", Vector3(3.2, 0.95, 1.7), PI, BRANCO, false)
	c.guarda("registradora", GAVETA, Vector3(5.45, 0.0, 1.4), -PI * 0.5, Vector3(0.8, 0.85, 0.45), "metal", "caixa")
	c.guarda("caixaferramentas", TAMPA, Vector3(4.2, 0.0, -2.9), 0.0, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	c.movel("botijao", Vector3(5.4, 0.0, -1.0), 0.0)
	_entulho(c, -5.0, 2.6, -2.4, 3.0, 10)
	c.laje(12.0, 7.0, 3.0, "reboco", cor)
	c.letreiro("FOOD MART", Vector3(0.0, 3.25, 3.53), 0.0, 0.5, Color(0.75, 0.68, 0.5))
	c.cobrir(-6.0, 6.0, -10.0, -3.0)
	c.toca(Vector3(-3.0, 0.0, 1.8))
	c.base = Vector3.ZERO
	c.caixa(c.fora, "chapa", Vector3(0.0, 4.5, 4.5), Vector3(16.0, 0.75, 9.0), BRANCO)
	c.placa(c.fora, "porta_de_aco", Vector3(0.0, 4.49, 4.5), Vector3.RIGHT, Vector3.BACK, 15.8, 8.8)
	c.cobrir(-8.0, 8.0, 0.0, 9.0)
	c.dados.teto = 3.0
	c.letreiro("GASOLINE", Vector3(0.0, 4.88, 9.03), 0.0, 0.62, Color(0.9, 0.82, 0.62))
	for x: float in [-4.5, 4.5]:
		c.caixa(c.fora, "concreto", Vector3(x, 0.0, 4.5), Vector3(1.4, 0.16, 5.6), BRANCO, true, 0.03)
		for z: float in [2.2, 6.8]:
			c.caixa(c.fora, "metal", Vector3(x, 0.0, z), Vector3(0.3, 4.5, 0.3), BRANCO, true, 0.02)
		for z: float in [3.6, 5.5]:
			c.caixa(c.fora, "chapa", Vector3(x, 0.16, z), Vector3(0.6, 1.5, 0.8), BRANCO, true, 0.04)
			c.caixa(c.fora, "metal_escuro", Vector3(x, 1.66, z), Vector3(0.66, 0.28, 0.86), BRANCO, false, 0.03)
			for lado: float in [-1.0, 1.0]:
				c.caixa(c.fora, "vidro_escuro", Vector3(x + lado * 0.31, 1.1, z), Vector3(0.02, 0.34, 0.5))
				c.caixa(c.fora, "borracha", Vector3(x + lado * 0.36, 0.5, z + 0.25), Vector3(0.07, 0.62, 0.06))
	c.guarda("galoes", TAMPA, Vector3(7.4, 0.0, -1.0), -PI * 0.5, Vector3(1.0, 0.7, 0.6), "metal", "combustivel")
	c.movel("lixeira", Vector3(-6.6, 0.0, -2.0), 0.4, BRANCO, true, c.fora)
	c.movel("pneu", Vector3(6.8, 0.0, -4.0), 0.0, BRANCO, false, c.fora)
	c.volume_longe(12.0, 0.0, 3.8, 7.0, Color(0.42, 0.41, 0.4), 1, Vector2(0.0, -6.5))
	c.volume_longe(16.0, 4.5, 5.25, 9.0, Color(0.45, 0.2, 0.16), 0, Vector2(0.0, 4.5))
	c.terminar(nome)


func _delegacia(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(24.0, 14.0)
	c.pe_direito = 3.2
	var cor: Color = Color(0.72, 0.76, 0.82)
	var claro: Color = Color(0.66, 0.7, 0.72)
	c.fachada(true, 6.9, -12.0, 12.0, 1.0, "reboco", cor, "reboco", claro,
		_vaos([_porta(0.0, "metal"), c.janela(-3.0, 1.6, true), c.janela(-7.0, 1.6, true), c.janela(3.6, 1.6), c.janela(8.4, 1.6, true)]))
	c.fachada(true, -6.9, -12.0, 12.0, -1.0, "reboco", cor, "reboco", claro, _vaos([_porta(-2.0, "metal"), c.vao(8.0, 1.0, 2.0, 2.6, "janela"), c.vao(4.8, 1.0, 2.0, 2.6, "janela")]))
	c.fachada(false, -11.9, -6.8, 6.8, -1.0, "reboco", cor, "reboco", claro, _vaos([c.janela(3.0, 1.4)]))
	c.fachada(false, 11.9, -6.8, 6.8, 1.0, "reboco", cor, "reboco", claro)
	c.divisoria(true, 0.8, -11.8, 11.8, "reboco", claro, _vaos([_porta(0.0, "metal"), _porta(7.0)]))
	c.divisoria(true, -1.4, -11.8, 11.8, "reboco", claro, _vaos([_porta(-2.0, "metal"), _porta(-8.0, "metal"), c.vao(6.4, 1.6, 0.0, 2.3)]))
	c.divisoria(false, 4.0, 0.86, 6.8, "reboco", claro)
	c.divisoria(false, -4.6, 0.86, 6.8, "reboco", claro, _vaos([_porta(3.0)]))
	c.divisoria(false, -4.6, -6.8, -1.46, "reboco", claro)
	c.divisoria(false, 0.8, -6.8, -1.46, "reboco", claro)
	c.piso(-11.8, 11.8, -6.8, 6.8, "piso_hospital", BRANCO, "forro", BRANCO)
	c.cobrir(-12.0, 12.0, -7.0, 7.0)
	c.dados.teto = 3.2
	# Recepção
	c.caixa(c.dentro, "madeira_velha", Vector3(1.6, 0.0, 3.4), Vector3(3.4, 1.05, 0.6), BRANCO, true, 0.01)
	c.caixa(c.dentro, "concreto", Vector3(1.6, 1.05, 3.4), Vector3(3.6, 0.05, 0.76))
	c.guarda("gaveteiro", GAVETA, Vector3(2.6, 0.0, 2.6), PI, Vector3(0.5, 0.75, 0.5), "metal", "escritorio")
	for x: float in [-3.9, -3.2]:
		c.movel("cadeira_escola", Vector3(x, 0.0, 6.2), PI)
	# Salas da frente
	for x: float in [-7.4, -10.2]:
		c.movel("escrivaninha", Vector3(x, 0.0, 3.6), PI)
		c.movel("cadeira_escola", Vector3(x, 0.0, 2.6), 0.2)
	c.guarda("arquivo", GAVETA, Vector3(-11.4, 0.0, 1.8), PI * 0.5, Vector3(0.9, 1.3, 0.55), "metal", "escritorio")
	c.movel("escrivaninha", Vector3(8.4, 0.0, 4.4), PI)
	c.movel("poltrona", Vector3(8.4, 0.0, 5.7), PI)
	c.guarda("arquivo", GAVETA, Vector3(11.4, 0.0, 3.0), -PI * 0.5, Vector3(0.9, 1.3, 0.55), "metal", "escritorio")
	c.guarda("cofre", PORTA, Vector3(4.5, 0.0, 6.4), PI, Vector3(0.7, 1.0, 0.6), "metal_escuro", "raro")
	# Sala de armas
	c.guarda("armas", PORTA, Vector3(-11.4, 0.0, -3.0), PI * 0.5, Vector3(1.6, 2.0, 0.5), "metal_escuro", "armas")
	c.guarda("armas", PORTA, Vector3(-11.4, 0.0, -5.0), PI * 0.5, Vector3(1.6, 2.0, 0.5), "metal_escuro", "coletes")
	c.guarda("caixamunicao", TAMPA, Vector3(-7.4, 0.0, -6.3), 0.0, Vector3(1.2, 0.5, 0.55), "tinta_porta", "municao")
	c.movel("caixote_militar", Vector3(-5.6, 0.0, -6.2), 0.0)
	# Vestiário
	c.peca(&"esconderijo", Vector3(-4.0, 0.0, -6.2), 0.0)
	c.guarda("escaninho", PORTA, Vector3(0.3, 0.0, -4.6), -PI * 0.5, Vector3(1.2, 1.9, 0.5), "metal", "roupas")
	# Celas
	for x: float in [2.4, 6.4, 10.2]:
		c.caixa(c.dentro, "concreto", Vector3(x, 0.0, -6.3), Vector3(1.9, 0.45, 0.8), BRANCO, true, 0.02)
		c.caixa(c.dentro, "lencol", Vector3(x, 0.45, -6.3), Vector3(1.8, 0.12, 0.7), Color(0.6, 0.6, 0.55), false, 0.03)
	for x: float in [4.4, 8.4]:
		_grade(c, Vector3(x, 0.0, -5.2), false, 3.2, 0.0)
	_grade(c, Vector3(6.3, 0.0, -3.6), true, 11.0, 1.2)
	_mancha(c, 6.4, -4.6, 1.6)
	_mancha(c, -1.6, 3.0, 1.4)
	_entulho(c, -11.0, 11.0, 1.4, 6.2, 26)
	c.peca(&"lampada", Vector3(0.0, 2.95, 5.6), 0.0, {"luz": 1, "alcance": 7.0})
	c.peca(&"lampada", Vector3(-8.0, 2.95, -1.7), 0.0, {"luz": 1, "alcance": 7.0})
	c.caixa(c.fora, "concreto", Vector3(0.0, 2.6, 7.8), Vector3(6.0, 0.2, 1.8))
	for x: float in [-2.7, 2.7]:
		c.caixa(c.fora, "concreto", Vector3(x, 0.0, 8.5), Vector3(0.3, 2.6, 0.3), BRANCO, true, 0.03)
	c.caixa(c.fora, "tinta_porta", Vector3(0.0, 2.9, 7.06), Vector3(8.0, 0.8, 0.12))
	c.letreiro("POLICE DEPT.", Vector3(0.0, 3.3, 7.14), 0.0, 0.62, Color(0.82, 0.84, 0.86))
	for x: float in [-9.0, -6.0, 5.0]:
		c.movel("barreira", Vector3(x, 0.0, 9.6), 0.1 * x, BRANCO, true, c.fora)
	for onde: Vector3 in [Vector3(-2.4, 0.0, 3.6), Vector3(-8.4, 0.0, 5.0), Vector3(8.0, 0.0, 0.0), Vector3(6.4, 0.0, -5.0), Vector3(-7.6, 0.0, -4.2)]:
		c.toca(onde)
	c.terminar(nome)


## Grade de cela. vao deixa uma passagem no meio de cada terço.
func _grade(c: ConstrutorPredio, centro: Vector3, em_x: bool, comprida: float, passagem: float) -> void:
	var quantas: int = int(comprida / 0.16)
	for barra: int in quantas:
		var ao_longo: float = (barra + 0.5) * comprida / quantas - comprida * 0.5
		var no_terco: float = fposmod(ao_longo + comprida * 0.5, comprida / 3.0) - comprida / 6.0
		if passagem > 0.0 and absf(no_terco) < passagem * 0.5:
			continue
		c.caixa(c.dentro, "metal_escuro", centro + (Vector3(ao_longo, 0.0, 0.0) if em_x else Vector3(0.0, 0.0, ao_longo)), Vector3(0.03, 3.15, 0.03))
	for y: float in [0.05, 2.2]:
		if passagem > 0.0 and y < 1.0:
			continue
		c.caixa(c.dentro, "metal_escuro", centro + Vector3.UP * y, Vector3(comprida, 0.06, 0.05) if em_x else Vector3(0.05, 0.06, comprida))
	if passagem <= 0.0:
		c.colisao(centro + Vector3.UP * 1.6, Vector3(comprida, 3.2, 0.08) if em_x else Vector3(0.08, 3.2, comprida))
		return
	var trecho: float = (comprida / 3.0 - passagem) * 0.5
	for terco: int in 3:
		for lado: float in [0.0, 1.0]:
			var x: float = (terco + lado) * comprida / 3.0 + trecho * (0.5 - lado) - comprida * 0.5
			c.colisao(centro + Vector3(x, 1.6, 0.0), Vector3(trecho, 3.2, 0.08))


func _oficina(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(20.0, 13.0)
	c.pe_direito = 4.2
	var cor: Color = BRANCO
	var claro: Color = Color(0.62, 0.62, 0.58)
	c.fachada(true, 6.4, -10.0, 10.0, 1.0, "tijolo", cor, "reboco", claro,
		_vaos([c.vao(-6.2, 4.0, 0.0, 3.2), c.vao(-0.8, 4.0, 0.0, 3.2), _porta(6.0, "metal"), c.janela(8.2, 1.4)]))
	c.fachada(true, -6.4, -10.0, 10.0, -1.0, "tijolo", cor, "reboco", claro, _vaos([_porta(-8.0, "metal"), c.vao(-2.0, 2.4, 2.2, 3.2, "janela")]))
	c.fachada(false, -9.9, -6.3, 6.3, -1.0, "tijolo", cor, "reboco", claro)
	c.fachada(false, 9.9, -6.3, 6.3, 1.0, "tijolo", cor, "reboco", claro)
	c.divisoria(false, 3.8, -6.3, 6.3, "reboco", claro, _vaos([_porta(2.0, "metal")]))
	c.piso(-9.8, 9.8, -6.3, 6.3, "concreto", BRANCO, "chapa", Color(0.5, 0.5, 0.5))
	c.cobrir(-10.0, 10.0, -6.5, 6.5)
	c.dados.teto = 4.2
	for x: float in [-6.2, -0.8]:
		c.caixa(c.fora, "porta_de_aco", Vector3(x, 2.7, 6.52), Vector3(4.1, 0.6, 0.08))
	c.peca(&"veiculo", Vector3(-6.2, 0.0, 0.6), PI, {"modelo": "seda", "barro": 0.8})
	# Elevador com um carro suspenso só pela plataforma.
	for x: float in [-2.3, 0.7]:
		c.caixa(c.dentro, "chapa", Vector3(x, 0.0, 0.4), Vector3(0.35, 3.0, 0.45), BRANCO, true, 0.02)
		c.caixa(c.dentro, "metal_escuro", Vector3(x + (0.6 if x < -1.0 else -0.6), 1.5, 0.4), Vector3(1.1, 0.12, 1.4))
	c.peca(&"bancada", Vector3(2.4, 0.0, -5.7), 0.0)
	c.movel("ferramentas", Vector3(-3.6, 0.0, -5.8), 0.0)
	c.guarda("oficina", TAMPA, Vector3(-5.4, 0.0, -5.8), 0.0, Vector3(1.1, 0.55, 0.6), "metal", "oficina")
	c.guarda("caixaferramentas", TAMPA, Vector3(3.3, 0.0, -2.6), -PI * 0.5, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	_mercadoria(c, Vector3(3.45, 0.0, 4.4), -PI * 0.5, 0.35)
	for vez: int in 5:
		c.movel("pneu", Vector3(-9.2, vez * 0.17 + 0.09, -4.8), vez * 0.5, BRANCO, false)
	c.colisao(Vector3(-9.2, 0.5, -4.8), Vector3(0.6, 1.0, 0.6))
	c.movel("botijao", Vector3(-9.3, 0.0, 3.0), 0.0)
	# Escritório
	c.movel("escrivaninha", Vector3(7.4, 0.0, -2.4), 0.0)
	c.movel("cadeira_escola", Vector3(7.4, 0.0, -3.4), 0.1)
	c.guarda("arquivo", GAVETA, Vector3(9.4, 0.0, 0.6), -PI * 0.5, Vector3(0.9, 1.3, 0.55), "metal", "escritorio")
	c.guarda("gaveteiro", GAVETA, Vector3(5.0, 0.0, -5.9), 0.0, Vector3(0.6, 0.8, 0.5), "metal", "caixa")
	c.movel("sofa", Vector3(9.3, 0.0, 3.8), -PI * 0.5)
	c.solto(Vector3(7.4, 0.79, -2.4), "oficina", 0.8)
	_mancha(c, -3.6, 3.0, 1.2)
	_entulho(c, -9.0, 3.0, -4.6, 5.6, 16)
	c.letreiro("AUTO REPAIR", Vector3(-1.0, 3.75, 6.55), 0.0, 0.55, Color(0.8, 0.7, 0.45))
	c.toca(Vector3(-3.6, 0.0, 3.4))
	c.toca(Vector3(7.0, 0.0, 2.6))
	c.terminar(nome)


func _escola(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(42.0, 18.0)
	c.pe_direito = 3.3
	var cor: Color = Color(1.2, 1.1, 1.05)
	var claro: Color = Color(0.74, 0.76, 0.64)
	var frente: Array[Dictionary] = _vaos([c.vao(0.0, 2.4, 0.0, 2.5)])
	var tras: Array[Dictionary] = _vaos([_porta(0.0, "metal")])
	for sala: float in [-15.6, -7.8, 7.8, 15.6]:
		for x: float in [-1.8, 1.8]:
			frente.append(c.janela(sala + x, 2.2, _sorte.randf() < 0.3))
			tras.append(c.janela(sala + x, 2.2, _sorte.randf() < 0.3))
	c.fachada(true, 8.9, -21.0, 21.0, 1.0, "tijolo_escuro", cor, "reboco", claro, frente)
	c.fachada(true, -8.9, -21.0, 21.0, -1.0, "tijolo_escuro", cor, "reboco", claro, tras)
	c.fachada(false, -20.9, -8.8, 8.8, -1.0, "tijolo_escuro", cor, "reboco", claro, _vaos([_porta(0.0, "metal")]))
	c.fachada(false, 20.9, -8.8, 8.8, 1.0, "tijolo_escuro", cor, "reboco", claro, _vaos([_porta(0.0, "metal")]))
	for lado: float in [-1.0, 1.0]:
		c.divisoria(true, lado * 1.5, -20.8, 20.8, "reboco", claro,
			_vaos([_porta(-13.0), _porta(-5.2), c.vao(0.0, 2.6, 0.0, 2.5), _porta(5.2), _porta(13.0)]))
		for x: float in [-11.7, -3.9, 3.9, 11.7]:
			c.divisoria(false, x, 1.56 if lado > 0.0 else -8.8, 8.8 if lado > 0.0 else -1.56, "reboco", claro)
	c.piso(-20.8, 20.8, -8.8, 8.8, "piso_hospital", BRANCO, "forro", BRANCO)
	c.cobrir(-21.0, 21.0, -9.0, 9.0)
	c.dados.teto = 3.3
	for sala: float in [-16.2, -7.8, 7.8, 16.2]:
		for lado: float in [-1.0, 1.0]:
			if sala == 16.2 and lado < 0.0:
				continue
			for fila: int in 3:
				for coluna: int in 3:
					if _sorte.randf() < 0.82:
						var torto: float = _sorte.randf_range(-0.25, 0.25) + (PI if _sorte.randf() < 0.05 else 0.0)
						var onde: Vector3 = Vector3(sala - 1.7 + coluna * 1.7, 0.0, lado * (3.6 + fila * 1.55))
						c.movel("carteira", onde, torto + PI * 0.5)
						c.movel("cadeira_escola", onde + Vector3(-0.62, 0.0, _sorte.randf_range(-0.15, 0.15)), torto + PI * 0.5)
			c.movel("lousa", Vector3(sala + 3.0, 0.0, lado * 6.6), -PI * 0.5)
			c.guarda("mesaprofessor", GAVETA, Vector3(sala + 2.9, 0.0, lado * 4.6), -PI * 0.5, Vector3(1.2, 0.75, 0.6), "madeira_velha", "escola")
	# Cozinha da escola, no canto nordeste
	_cozinha(c, 15.0, -8.45, 0.0)
	for z: float in [-4.0, -5.8]:
		c.movel("mesa", Vector3(18.4, 0.0, z), 0.0)
	c.guarda("despensa", PORTA, Vector3(20.4, 0.0, -7.4), -PI * 0.5, Vector3(1.4, 1.9, 0.5), "metal", "despensa")
	# Corredor com armários
	for x: float in [-18.0, -10.0, 9.0, 17.2]:
		c.peca(&"esconderijo", Vector3(x, 0.0, -1.0), 0.0)
		c.guarda("escaninho", PORTA, Vector3(x + 1.5, 0.0, 1.2), PI, Vector3(1.2, 1.8, 0.42), "metal", "escola")
	c.guarda("primeirossocorros", PORTA, Vector3(-2.0, 1.1, -1.35), 0.0, Vector3(0.5, 0.6, 0.2), "plastico", "banheiro")
	c.caixa(c.dentro, "madeira_velha", Vector3(-3.4, 0.0, 6.0), Vector3(0.6, 1.0, 3.0), BRANCO, true, 0.01)
	_mancha(c, 6.0, 0.2, 1.8)
	_mancha(c, -15.0, 4.0, 1.4)
	_entulho(c, -20.0, 20.0, -8.0, 8.0, 60)
	c.peca(&"lampada", Vector3(-9.0, 3.05, 0.0), 0.0, {"luz": 1, "alcance": 8.0})
	c.peca(&"lampada", Vector3(9.0, 3.05, 0.0), 0.0, {"luz": 1, "alcance": 8.0})
	c.caixa(c.fora, "concreto", Vector3(0.0, 2.75, 10.2), Vector3(6.0, 0.22, 2.6))
	for x: float in [-2.7, 2.7]:
		c.caixa(c.fora, "concreto", Vector3(x, 0.0, 11.2), Vector3(0.35, 2.76, 0.35), BRANCO, true, 0.03)
	c.caixa(c.fora, "reboco", Vector3(0.0, 3.0, 9.0), Vector3(12.0, 1.6, 0.3), Color(0.7, 0.68, 0.6))
	c.letreiro("PUBLIC SCHOOL", Vector3(0.0, 3.85, 9.18), 0.0, 0.7, Color(0.25, 0.3, 0.42))
	for onde: Vector3 in [Vector3(-9.0, 0.0, 0.4), Vector3(3.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.3), Vector3(-13.4, 0.0, 6.0), Vector3(5.4, 0.0, 7.4), Vector3(-5.6, 0.0, -7.6), Vector3(17.0, 0.0, -3.0), Vector3(12.6, 0.0, 7.6)]:
		c.toca(onde)
	c.terminar(nome)


## O hospital visto da rua. A entrada ficou bloqueada quando o jogador saiu.
## A entrada do hospital de onde o jogador saiu, trancada por dentro.
## Só a fachada: o hospital por dentro é mundo/hospital/hospital.tscn, encostado atrás desta parede.
func _hospital(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(22.0, 3.0)
	c.vidro = "vidro_escuro"
	var cor: Color = Color(0.6, 0.66, 0.7)
	c.pe_direito = 3.6
	c.fachada(true, 1.4, -11.0, 11.0, 1.0, "pedra", cor, "reboco_mofado", cor,
		_vaos([c.vao(0.0, 3.4, 0.0, 2.5), c.janela(-7.4, 2.2, true), c.janela(7.4, 2.2)]), 3.6)
	# Atrás das janelas, escuro.
	for lado: float in [-7.4, 7.4]:
		c.caixa(c.dentro, "metal_escuro", Vector3(lado, 0.8, 1.27), Vector3(2.4, 1.5, 0.04), Color(0.2, 0.2, 0.2))
	c.caixa(c.fora, "concreto", Vector3(0.0, 0.0, 1.62), Vector3(3.4, 0.004, 0.3), BRANCO)
	c.colisao(Vector3(0.0, -0.1, 1.4), Vector3(3.6, 0.2, 0.7))
	c.caixa(c.dentro, "concreto", Vector3(0.0, -0.1, 1.35), Vector3(3.6, 0.1, 0.5), BRANCO)
	c.caixa(c.fora, "concreto", Vector3(0.0, 3.0, 3.0), Vector3(10.0, 0.3, 3.2), BRANCO, false, 0.03)
	c.cobrir(-5.0, 5.0, 1.3, 4.6)
	# O teto do hospital inteiro.
	c.cobrir(-37.3, 7.3, -19.1, 1.4)
	c.dados.teto = 3.0
	for x: float in [-4.6, 4.6]:
		c.caixa(c.fora, "concreto", Vector3(x, 0.0, 4.3), Vector3(0.4, 3.0, 0.4), BRANCO, true, 0.04)
	for lado: float in [-7.4, 7.4]:
		c.caixa(c.fora, "lataria_branca", Vector3(lado, 2.25, 1.5), Vector3(1.3, 1.3, 0.12))
		c.caixa(c.fora, "lataria_azul", Vector3(lado, 2.4, 1.56), Vector3(0.28, 1.0, 0.08))
		c.caixa(c.fora, "lataria_azul", Vector3(lado, 2.76, 1.56), Vector3(1.0, 0.28, 0.08))
	c.letreiro("HOSPITAL", Vector3(0.0, 3.52, 4.62), 0.0, 0.5, Color(0.8, 0.84, 0.86))
	c.peca(&"lampada", Vector3(0.0, 2.9, 2.8), 0.0, {"luz": 1, "alcance": 8.0})
	c.terminar(nome)


## A arquibancada vermelha do alto da Times Square: 27 degraus de frente para o sul.
func _escadaria(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(13.0, 17.0)
	c.embutido = false
	var degraus: int = 27
	var alto: float = 4.9 / degraus
	var fundo: float = 12.4 / degraus
	var vermelho: Color = Color(0.42, 0.025, 0.02)
	for degrau: int in degraus:
		var z: float = 8.0 - (degrau + 0.5) * fundo
		c.caixa(c.fora, "ao_longe", Vector3(0.0, degrau * alto, z), Vector3(12.0, alto, fundo + 0.02), vermelho * (0.82 + 0.18 * (degrau % 2)))
	c.caixa(c.fora, "ao_longe", Vector3(0.0, 0.0, -6.4), Vector3(12.0, 4.9, 4.0), Color(0.05, 0.05, 0.06), true)
	c.placa(c.fora, "ao_longe", Vector3(0.0, 4.905, -6.4), Vector3.RIGHT, Vector3.FORWARD, 12.0, 4.0, vermelho)
	var comprida: float = Vector2(12.4, 4.9).length()
	c.colisao(Vector3(0.0, 2.45, 1.8) - Vector3(0.0, cos(atan2(4.9, 12.4)), sin(atan2(4.9, 12.4))) * 0.2, Vector3(12.0, 0.4, comprida), 0.0, atan2(4.9, 12.4))
	for lado: float in [-1.0, 1.0]:
		for degrau: int in 9:
			var z: float = 8.0 - (degrau + 0.5) * 12.4 / 9.0
			c.caixa(c.fora, "vidro_escuro", Vector3(lado * 6.06, 0.0, z), Vector3(0.08, (degrau + 0.5) * 4.9 / 9.0 + 1.1, 1.38))
			c.colisao(Vector3(lado * 6.06, (degrau + 0.5) * 4.9 / 18.0 + 0.55, z), Vector3(0.12, (degrau + 0.5) * 4.9 / 9.0 + 1.1, 1.38))
		c.caixa(c.fora, "vidro_escuro", Vector3(lado * 6.06, 0.0, -6.4), Vector3(0.08, 6.0, 4.0), BRANCO, true)
	c.caixa(c.fora, "vidro_escuro", Vector3(0.0, 4.9, -8.36), Vector3(12.0, 1.1, 0.08), BRANCO, true)
	c.letreiro("TICKETS", Vector3(0.0, 3.4, -8.45), PI, 1.3, Color(0.8, 0.2, 0.15))
	c.solto(Vector3(1.0, 4.92, -6.0), "raro", 0.9)
	c.volume_longe(12.0, 0.0, 4.6, 4.0, Color(0.3, 0.02, 0.02), 0, Vector2(0.0, -6.4))
	c.volume_longe(12.0, 0.0, 2.2, 6.0, Color(0.3, 0.02, 0.02), 0, Vector2(0.0, -1.6))
	c.terminar(nome)
