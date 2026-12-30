extends "res://ferramentas/assar_predios.gd"
## Os térreos comuns de Manhattan: um por prédio, para que todo prédio tenha por onde entrar.
##
##   godot --headless -s ferramentas/assar_terreos.gd [-- nome nome…]
## As medidas aqui e em TERREOS, no moldar_manhattan.py, têm de ser iguais. Depois, assar_cidade.gd.

## O que já levaram destes lugares: são muitos, e a fartura tiraria a graça de procurar.
const SAQUEADO: float = 0.4
const MORTO: float = 0.16
const CLARO: Color = Color(0.95, 0.9, 0.8)
const COURO: Color = Color(0.42, 0.24, 0.18)

## Metade da largura livre, o vidro da frente e a parede dos fundos, em metros.
var _h: float
var _f: float
var _zp: float


func _initialize() -> void:
	var tipos: Dictionary[String, Callable] = {
		"barbearia": _barbearia, "tabacaria": _tabacaria, "casa": _casa.bind(4.6), "kitnet": _casa.bind(6.4),
		"livraria": _livraria, "lavanderia": _lavanderia, "bar": _bar, "eletronicos": _eletronicos, "ferragem": _ferragem,
		"clinica": _clinica, "capela": _capela, "saguao": _saguao, "escritorio": _escritorio, "hotel": _hotel, "galeria": _galeria,
	}
	var pedidos: PackedStringArray = OS.get_cmdline_user_args()
	for nome: String in tipos:
		if pedidos.is_empty() or nome in pedidos:
			_sorte.seed = hash(nome)
			tipos[nome].call(nome)
	quit()


# ---------------------------------------------------------------- a caixa do prédio

## Paredes, piso, forro, frente envidraçada e a divisória dos fundos. centro: porta no meio, vidro dos dois lados.
func _casca(largura: float, fundo: float, tinta: String, cor: Color, chao: String, dos_fundos: float, parede: Color = CLARO,
		centro: bool = false, moradia: bool = false) -> ConstrutorPredio:
	var c: ConstrutorPredio = ConstrutorPredio.new(largura, fundo)
	c.saqueado = SAQUEADO
	c.dados.morto = MORTO
	c.pe_direito = 3.1
	c.dados.teto = 3.1
	var l: float = largura * 0.5
	var p: float = fundo * 0.5
	_h = l - 0.2
	_f = p - 0.2
	_zp = -p + dos_fundos
	var frente: Array[Dictionary] = []
	if centro:
		frente = _vaos([_porta(0.0, "metal"), c.vao(-l * 0.5 - 0.3, l - 1.5, 0.12, 2.6, "vitrine"), c.vao(l * 0.5 + 0.3, l - 1.5, 0.12, 2.6, "vitrine")])
	elif moradia:
		frente = _vaos([_porta(-l + 1.0, "tinta_porta"), c.janela(0.75, largura - 2.9)])
	else:
		frente = _vaos([_porta(-l + 1.0, "madeira_velha"), c.vao(0.75, largura - 2.1, 0.42, 2.5, "vitrine")])
	c.fachada(true, p - 0.1, -l, l, 1.0, tinta, cor, "reboco", parede, frente)
	c.fachada(true, -p + 0.1, -l, l, -1.0, tinta, cor, "reboco", parede)
	for lado: float in [-1.0, 1.0]:
		c.fachada(false, lado * (l - 0.1), -_f, _f, lado, tinta, cor, "reboco", parede)
	c.divisoria(true, _zp, -_h, _h, "reboco", parede, _vaos([_porta(_h - 0.8)]))
	c.piso(-_h, _h, _zp, _f, chao, BRANCO, "forro", BRANCO)
	c.piso(-_h, _h, -_f, _zp, "concreto", BRANCO, "concreto", BRANCO)
	c.cobrir(-l, l, -p, p)
	c.toca(Vector3(-0.2, 0.0, (_zp + _f) * 0.5))
	return c


## Letreiro com vários nomes possíveis, faixa e toldo.
func _frente(c: ConstrutorPredio, nomes: Array[String], cor: Color, toldo: bool = true) -> void:
	var z: float = c.dados.medida.y * 0.5
	var l: float = c.dados.medida.x
	c.caixa(c.fora, "madeira_velha", Vector3(0.0, 2.62, z + 0.06), Vector3(l - 0.3, 0.46, 0.12), Color(0.6, 0.6, 0.6))
	c.letreiro(nomes[0], Vector3(0.0, 2.85, z + 0.14), 0.0, 0.32 if l > 5.0 else 0.24, cor, nomes)
	if toldo:
		var cai: Vector3 = Vector3(0.0, -0.4, 1.2).normalized()
		c.placa(c.fora, "ao_longe", Vector3(0.0, 2.46, z + 0.5), Vector3.LEFT, cai, l - 0.6, 1.1, cor.darkened(0.45))
		c.placa(c.fora, "ao_longe", Vector3(0.0, 2.45, z + 0.5), Vector3.RIGHT, cai, l - 0.6, 1.1, cor.darkened(0.65))


## O quartinho atrás: estoque, um caixote e onde se esconder.
func _estoque(c: ConstrutorPredio, tabela: String = "deposito") -> void:
	var z: float = (_zp - _f) * 0.5
	_mercadoria(c, Vector3(-_h + 0.25, 0.0, z), PI * 0.5, 0.5)
	c.guarda("caixote", TAMPA, Vector3(-0.3, 0.0, -_f + 0.35), 0.0, Vector3(0.9, 0.55, 0.6), "madeira_velha", tabela)
	c.movel("papelao", Vector3(-1.2, 0.0, -_f + 0.4), 0.3)
	if _h > 2.6:
		c.peca(&"esconderijo", Vector3(1.4, 0.0, -_f + 0.35), 0.0)


func _caixa_da_loja(c: ConstrutorPredio, x: float, z: float) -> void:
	c.caixa(c.dentro, "madeira_velha", Vector3(x, 0.0, z), Vector3(0.55, 0.95, 1.5), BRANCO, true, 0.01)
	c.caixa(c.dentro, "concreto", Vector3(x, 0.95, z), Vector3(0.65, 0.05, 1.6))
	c.movel("caixa_registradora", Vector3(x, 1.0, z + 0.3), -PI * 0.5, BRANCO, false)


func _banqueta(c: ConstrutorPredio, x: float, z: float, cor: Color = COURO) -> void:
	c.caixa(c.dentro, "metal_escuro", Vector3(x, 0.0, z), Vector3(0.3, 0.03, 0.3))
	c.caixa(c.dentro, "metal_escuro", Vector3(x, 0.03, z), Vector3(0.05, 0.67, 0.05))
	c.caixa(c.dentro, "miudezas", Vector3(x, 0.7, z), Vector3(0.34, 0.07, 0.34), cor, false, 0.03)
	c.colisao(Vector3(x, 0.38, z), Vector3(0.3, 0.76, 0.3))


func _quadro(c: ConstrutorPredio, onde: Vector3, olha: Vector3, largura: float, altura: float) -> void:
	var direita: Vector3 = Vector3.UP.cross(olha)
	c.placa(c.dentro, "miudezas", onde + olha * 0.02, direita, Vector3.UP, largura + 0.1, altura + 0.1, Color(0.06, 0.05, 0.04))
	c.placa(c.dentro, "miudezas", onde + olha * 0.03, direita, Vector3.UP, largura, altura, _gasta(VIVAS[_sorte.randi() % 7], 0.9))
	for vez: int in 3:
		var meio: Vector3 = onde + olha * (0.034 + vez * 0.003) + direita * _sorte.randf_range(-0.25, 0.25) * largura + Vector3.UP * _sorte.randf_range(-0.25, 0.25) * altura
		c.placa(c.dentro, "miudezas", meio, direita, Vector3.UP, largura * _sorte.randf_range(0.15, 0.45), altura * _sorte.randf_range(0.15, 0.45), _gasta(VIVAS[_sorte.randi() % 7], 0.9))


func _fim(c: ConstrutorPredio, nome: String, bagunca: int = 8) -> void:
	_entulho(c, -_h + 0.5, _h - 0.5, _zp + 0.4, _f - 0.4, bagunca)
	if _sorte.randf() < 0.6:
		_mancha(c, _sorte.randf_range(-_h, _h) * 0.4, (_zp + _f) * 0.5, 1.2)
	c.terminar(nome)


# ---------------------------------------------------------------- frentes estreitas

func _barbearia(nome: String) -> void:
	var c: ConstrutorPredio = _casca(4.6, 10.0, "tijolo_escuro", BRANCO, "linoleo", 2.6)
	c.caixa(c.dentro, "madeira_velha", Vector3(_h - 0.22, 0.75, 0.9), Vector3(0.44, 0.08, 4.4))
	for vez: int in 3:
		var z: float = -0.8 + vez * 1.65
		c.caixa(c.dentro, "cromado", Vector3(_h - 0.03, 1.1, z), Vector3(0.03, 1.1, 1.1))
		c.movel("poltrona", Vector3(_h - 1.05, 0.0, z), PI * 0.5 + _sorte.randf_range(-0.4, 0.4), Color(0.7, 0.35, 0.3))
	for z: float in [0.2, 0.85, 1.5]:
		c.movel("cadeira", Vector3(-_h + 0.3, 0.0, z), PI * 0.5)
	c.guarda("balcao", GAVETA, Vector3(-_h + 0.3, 0.0, -1.4), PI * 0.5, Vector3(1.2, 0.9, 0.5), "madeira_velha", "banheiro")
	_quadro(c, Vector3(-_h, 1.8, 0.9), Vector3.RIGHT, 1.2, 0.7)
	_estoque(c, "banheiro")
	_frente(c, ["BARBER SHOP", "HAIR CUTS", "NAILS & HAIR", "TATTOO"], Color(0.75, 0.3, 0.25))
	_fim(c, nome)


func _tabacaria(nome: String) -> void:
	var c: ConstrutorPredio = _casca(4.6, 10.0, "reboco_gasto", BRANCO, "ladrilho", 2.6)
	for vez: int in 4:
		_mercadoria(c, Vector3(-_h + 0.23, 0.0, -1.6 + vez * 1.02), PI * 0.5, 0.45)
	_caixa_da_loja(c, _h - 1.25, 1.6)
	c.guarda("registradora", GAVETA, Vector3(_h - 0.25, 0.0, 1.7), -PI * 0.5, Vector3(0.9, 0.9, 0.42), "madeira_velha", "caixa")
	c.guarda("geladeira", PORTA, Vector3(_h - 0.35, 0.0, -1.0), -PI * 0.5, Vector3(1.0, 1.95, 0.65), "vidro_escuro", "bebidas")
	_mercadoria(c, Vector3(_h - 0.23, 0.0, 2.9), -PI * 0.5, 0.7)
	_estoque(c)
	_frente(c, ["NEWS · TOBACCO", "CANDY & NEWS", "SMOKE SHOP", "LOTTO · SNACKS"], Color(0.72, 0.62, 0.3))
	_fim(c, nome)


## Casa de tijolo: sala na frente, cozinha atrás. A mais larga tem cama e banheiro.
func _casa(nome: String, largura: float) -> void:
	var c: ConstrutorPredio = _casca(largura, 10.0, "tijolo", Color(0.9, 0.82, 0.78), "assoalho", 3.0, Color(0.86, 0.84, 0.68), false, true)
	c.movel("sofa", Vector3(-_h + 0.45, 0.0, 0.4), PI * 0.5)
	c.guarda("rack", GAVETA, Vector3(_h - 0.25, 0.0, 0.4), -PI * 0.5, Vector3(1.3, 0.5, 0.42), "madeira_velha", "sala")
	c.movel("televisao", Vector3(_h - 0.27, 0.5, 0.4), -PI * 0.5, BRANCO, false)
	c.guarda("guardaroupa", PORTA, Vector3(-_h + 0.32, 0.0, -1.35), PI * 0.5, Vector3(1.0, 2.0, 0.55), "madeira_velha", "roupas")
	_quadro(c, Vector3(-_h, 1.7, 0.5), Vector3.RIGHT, 0.9, 0.6)
	if largura > 5.0:
		c.cama(_h - 0.85, 2.9, PI)
		c.guarda("criado", GAVETA, Vector3(_h - 1.95, 0.0, _f - 0.3), PI, Vector3(0.45, 0.55, 0.4), "madeira_velha", "criado")
		_cozinha(c, -1.2, -_f + 0.35, 0.0)
		_banheiro(c, 2.0, -_f + 0.35, 0.0)
	else:
		c.movel("mesa", Vector3(_h - 0.75, 0.0, 2.6), PI * 0.5, BRANCO, true, c.dentro, 0.7)
		c.movel("cadeira", Vector3(_h - 1.5, 0.0, 2.7), PI * 0.5 + 0.4)
		_cozinha(c, -0.25, -_f + 0.35, 0.0)
	c.caixa(c.fora, "concreto", Vector3(-largura * 0.5 + 1.0, 2.45, 5.25), Vector3(1.6, 0.14, 0.6))
	_fim(c, nome, 6)


# ---------------------------------------------------------------- frentes médias

func _livraria(nome: String) -> void:
	var c: ConstrutorPredio = _casca(6.4, 10.0, "madeira_velha", Color(0.5, 0.62, 0.55), "assoalho", 2.6)
	for vez: int in 5:
		_mercadoria(c, Vector3(-_h + 0.23, 0.0, -1.7 + vez * 1.02), PI * 0.5, 0.92)
	for vez: int in 3:
		_mercadoria(c, Vector3(_h - 0.23, 0.0, -0.2 + vez * 1.02), -PI * 0.5, 0.92)
		_mercadoria(c, Vector3(0.1, 0.0, -0.6 + vez * 1.02), PI * 0.5, 0.85)
		_mercadoria(c, Vector3(-0.4, 0.0, -0.6 + vez * 1.02), -PI * 0.5, 0.85)
	_caixa_da_loja(c, 1.7, 3.2)
	c.guarda("registradora", GAVETA, Vector3(_h - 0.25, 0.0, 3.6), -PI * 0.5, Vector3(0.9, 0.9, 0.42), "madeira_velha", "escritorio")
	c.movel("poltrona", Vector3(-0.3, 0.0, 3.4), 2.6)
	_estoque(c, "escritorio")
	_frente(c, ["USED BOOKS", "BOOKS & PRINTS", "COMICS", "RECORDS"], Color(0.8, 0.72, 0.5))
	_fim(c, nome, 14)


func _lavanderia(nome: String) -> void:
	var c: ConstrutorPredio = _casca(6.4, 10.0, "reboco", Color(0.46, 0.55, 0.6), "ladrilho", 2.6)
	for lado: float in [-1.0, 1.0]:
		for vez: int in 6:
			var onde: Vector3 = Vector3(lado * (_h - 0.36), 0.0, -1.9 + vez * 0.74)
			c.caixa(c.dentro, "plastico", onde, Vector3(0.68, 0.92, 0.7), Color(0.92, 0.92, 0.9), true, 0.02)
			c.caixa(c.dentro, "metal_escuro", onde + Vector3(-lado * 0.35, 0.24, 0.0), Vector3(0.03, 0.44, 0.44), BRANCO, false, 0.1)
			c.caixa(c.dentro, "cromado", onde + Vector3(-lado * 0.35, 0.76, 0.1), Vector3(0.02, 0.08, 0.36))
	c.caixa(c.dentro, "madeira_velha", Vector3(0.0, 0.42, 0.0), Vector3(0.45, 0.06, 2.4))
	c.caixa(c.dentro, "metal", Vector3(0.0, 0.0, 0.0), Vector3(0.1, 0.42, 2.0), BRANCO, true)
	for vez: int in 5:
		c.caixa(c.dentro, "miudezas", Vector3(_sorte.randf_range(-1.0, 1.0), 0.002, _sorte.randf_range(-1.5, 3.5)), Vector3(0.4, 0.09, 0.32), _gasta(VIVAS[vez], 0.9), false, 0.03)
	c.guarda("balcao", GAVETA, Vector3(_h - 0.35, 0.0, 3.6), -PI * 0.5, Vector3(1.4, 0.9, 0.55), "madeira_velha", "roupas")
	c.guarda("mala", TAMPA, Vector3(0.0, 0.48, 0.5), PI * 0.5, Vector3(0.7, 0.28, 0.42), "borracha", "roupas")
	_estoque(c, "banheiro")
	_frente(c, ["LAUNDROMAT", "DRY CLEANERS", "WASH & FOLD"], Color(0.45, 0.65, 0.8))
	_fim(c, nome)


func _bar(nome: String) -> void:
	var c: ConstrutorPredio = _casca(6.4, 10.0, "madeira_velha", Color(0.45, 0.3, 0.25), "assoalho", 2.6, Color(0.66, 0.54, 0.42))
	c.caixa(c.dentro, "madeira_velha", Vector3(_h - 1.5, 0.0, 0.4), Vector3(0.6, 1.05, 4.6), Color(0.6, 0.45, 0.4), true, 0.01)
	c.caixa(c.dentro, "madeira", Vector3(_h - 1.5, 1.05, 0.4), Vector3(0.78, 0.06, 4.8))
	for vez: int in 5:
		_banqueta(c, _h - 2.25, -1.4 + vez * 0.9)
	# Garrafas atrás do balcão, diante do espelho.
	c.caixa(c.dentro, "cromado", Vector3(_h - 0.03, 1.25, 0.6), Vector3(0.03, 1.2, 3.2))
	for tabua: float in [1.2, 1.7]:
		c.caixa(c.dentro, "madeira_velha", Vector3(_h - 0.16, tabua, 0.6), Vector3(0.3, 0.04, 3.4))
		for vez: int in 20:
			if _sorte.randf() < 0.6:
				var cor: Color = [Color(0.12, 0.2, 0.08), Color(0.3, 0.16, 0.05), Color(0.35, 0.36, 0.33)][vez % 3]
				var onde: Vector3 = Vector3(_h - 0.16, tabua + 0.04, -0.95 + vez * 0.162)
				c.caixa(c.dentro, "miudezas", onde, Vector3(0.075, 0.18, 0.075), cor, false, 0.02)
				c.caixa(c.dentro, "miudezas", onde + Vector3.UP * 0.18, Vector3(0.03, 0.09, 0.03), cor)
	c.guarda("freezer", TAMPA, Vector3(_h - 0.35, 0.0, 0.2), -PI * 0.5, Vector3(1.5, 0.85, 0.6), "metal", "bebidas")
	c.guarda("registradora", GAVETA, Vector3(_h - 0.3, 0.0, 1.7), -PI * 0.5, Vector3(0.7, 0.9, 0.45), "madeira_velha", "caixa")
	for z: float in [-1.2, 0.8]:
		c.movel("mesa", Vector3(-_h + 0.65, 0.0, z), PI * 0.5, Color(0.7, 0.55, 0.5), true, c.dentro, 0.65)
		c.movel("cadeira", Vector3(-_h + 0.65, 0.0, z + 0.95), PI + _sorte.randf_range(-0.5, 0.5))
	_quadro(c, Vector3(-_h, 1.8, 0.0), Vector3.RIGHT, 1.6, 0.8)
	_estoque(c, "bebidas")
	_frente(c, ["IRISH PUB", "BAR & GRILL", "TAVERN", "COCKTAILS", "PIANO BAR"], Color(0.7, 0.45, 0.2), false)
	_fim(c, nome)


func _eletronicos(nome: String) -> void:
	var c: ConstrutorPredio = _casca(8.8, 11.0, "chapa", Color(0.7, 0.75, 0.85), "linoleo", 2.8)
	for vez: int in 5:
		var z: float = -1.9 + vez * 1.15
		for tabua: float in [0.55, 1.15, 1.75]:
			c.caixa(c.dentro, "metal", Vector3(-_h + 0.28, tabua, z), Vector3(0.5, 0.04, 1.1))
			if _sorte.randf() < 0.55:
				c.movel("televisao", Vector3(-_h + 0.28, tabua + 0.04, z), PI * 0.5 + _sorte.randf_range(-0.2, 0.2), BRANCO, false, c.dentro, 0.95)
	c.colisao(Vector3(-_h + 0.28, 0.9, 0.4), Vector3(0.5, 1.8, 5.8))
	for z: float in [-0.7, 1.5]:
		c.caixa(c.dentro, "madeira_velha", Vector3(0.3, 0.0, z), Vector3(1.2, 0.8, 1.4), BRANCO, true, 0.02)
		c.caixa(c.dentro, "plastico", Vector3(0.3, 0.8, z), Vector3(1.3, 0.05, 1.5))
		for vez: int in 6:
			if _sorte.randf() < 0.6:
				c.caixa(c.dentro, "metal_escuro", Vector3(0.0 + (vez % 2) * 0.6, 0.85, z - 0.5 + (vez / 2) * 0.5), Vector3(0.28, 0.02, 0.2))
	_caixa_da_loja(c, _h - 1.3, 2.4)
	c.guarda("registradora", GAVETA, Vector3(_h - 0.25, 0.0, 2.4), -PI * 0.5, Vector3(0.9, 0.9, 0.42), "metal", "caixa")
	c.guarda("escaninho", PORTA, Vector3(_h - 0.3, 0.0, -0.4), -PI * 0.5, Vector3(1.4, 1.9, 0.5), "metal", "oficina")
	c.movel("papelao", Vector3(2.6, 0.0, -1.8), 0.5)
	_estoque(c, "oficina")
	_frente(c, ["ELECTRONICS", "PHONES & REPAIR", "CAMERAS", "TV · RADIO"], Color(0.4, 0.55, 0.8), false)
	_fim(c, nome, 12)


func _ferragem(nome: String) -> void:
	var c: ConstrutorPredio = _casca(8.8, 11.0, "tijolo", BRANCO, "concreto", 2.8)
	for vez: int in 5:
		var z: float = -1.9 + vez * 1.02
		_mercadoria(c, Vector3(-_h + 0.23, 0.0, z), PI * 0.5, 0.6)
		if vez < 4:
			_mercadoria(c, Vector3(-1.05, 0.0, z), -PI * 0.5, 0.5)
			_mercadoria(c, Vector3(-0.55, 0.0, z), PI * 0.5, 0.5)
	c.movel("ferramentas", Vector3(1.5, 0.0, -1.9), 0.3)
	c.movel("botijao", Vector3(_h - 0.4, 0.0, -1.9), 0.0)
	c.movel("botijao", Vector3(_h - 0.8, 0.0, -2.1), 0.7)
	_caixa_da_loja(c, _h - 1.3, 2.4)
	c.guarda("registradora", GAVETA, Vector3(_h - 0.25, 0.0, 2.4), -PI * 0.5, Vector3(0.9, 0.9, 0.42), "madeira_velha", "caixa")
	c.guarda("oficina", TAMPA, Vector3(_h - 0.35, 0.0, -0.3), -PI * 0.5, Vector3(1.0, 0.5, 0.55), "metal_escuro", "oficina")
	_estoque(c, "oficina")
	_frente(c, ["HARDWARE", "PAINT & TOOLS", "LOCKSMITH", "PLUMBING SUPPLY"], Color(0.75, 0.35, 0.2))
	_fim(c, nome, 12)


func _clinica(nome: String) -> void:
	var c: ConstrutorPredio = _casca(8.8, 11.0, "reboco", Color(0.5, 0.56, 0.54), "piso_hospital", 3.6, Color(0.78, 0.82, 0.8))
	for vez: int in 4:
		c.movel("cadeira", Vector3(-_h + 0.3, 0.0, -0.8 + vez * 0.65), PI * 0.5)
		c.movel("cadeira", Vector3(-0.6, 0.0, -0.8 + vez * 0.65), -PI * 0.5 + (0.6 if vez == 2 else 0.0))
	c.caixa(c.dentro, "plastico", Vector3(_h - 1.7, 0.0, 0.8), Vector3(0.6, 1.05, 2.6), Color(0.85, 0.9, 0.9), true, 0.02)
	c.caixa(c.dentro, "madeira", Vector3(_h - 1.7, 1.05, 0.8), Vector3(0.75, 0.05, 2.7))
	c.guarda("arquivo", GAVETA, Vector3(_h - 0.3, 0.0, 0.2), -PI * 0.5, Vector3(0.9, 1.2, 0.5), "metal", "escritorio")
	c.guarda("primeirossocorros", PORTA, Vector3(_h - 0.1, 1.2, 1.5), -PI * 0.5, Vector3(0.5, 0.5, 0.2), "plastico", "farmacia")
	# Consultório
	c.cama(-_h + 0.85, -_f + 1.1, 0.0)
	c.guarda("medicamentos", PORTA, Vector3(0.2, 0.0, -_f + 0.25), 0.0, Vector3(1.4, 2.0, 0.4), "plastico", "farmacia")
	c.peca(&"pia", Vector3(1.8, 0.95, -_f + 0.3), 0.0)
	c.caixa(c.dentro, "plastico", Vector3(1.8, 0.0, -_f + 0.3), Vector3(0.7, 0.86, 0.5), BRANCO, true, 0.02)
	_quadro(c, Vector3(-_h, 1.8, 0.2), Vector3.RIGHT, 1.0, 0.7)
	_frente(c, ["MEDICAL OFFICE", "DENTIST", "EYE CARE", "WALK-IN CLINIC"], Color(0.35, 0.65, 0.6), false)
	_fim(c, nome, 10)


func _capela(nome: String) -> void:
	var c: ConstrutorPredio = _casca(8.8, 12.0, "pedra", BRANCO, "assoalho", 2.4, Color(0.74, 0.7, 0.62), true)
	for fila: int in 5:
		for lado: float in [-1.0, 1.0]:
			var onde: Vector3 = Vector3(lado * 2.35, 0.0, -0.6 + fila * 1.05)
			c.caixa(c.dentro, "madeira_velha", onde + Vector3.UP * 0.42, Vector3(2.9, 0.06, 0.42))
			c.caixa(c.dentro, "madeira_velha", onde + Vector3(0.0, 0.42, 0.24), Vector3(2.9, 0.55, 0.05))
			for ponta: float in [-1.42, 1.42]:
				c.caixa(c.dentro, "madeira_velha", onde + Vector3(ponta, 0.0, 0.05), Vector3(0.06, 0.8, 0.5))
			c.colisao(onde + Vector3(0.0, 0.48, 0.05), Vector3(2.9, 0.96, 0.5))
	c.caixa(c.dentro, "madeira_velha", Vector3(-0.6, 0.0, _zp + 0.9), Vector3(2.2, 0.95, 0.7), Color(0.7, 0.5, 0.4), true, 0.02)
	c.caixa(c.dentro, "lencol", Vector3(-0.6, 0.95, _zp + 0.9), Vector3(2.4, 0.03, 0.8))
	c.caixa(c.dentro, "madeira", Vector3(-0.6, 1.3, _zp + 0.1), Vector3(0.12, 1.5, 0.08))
	c.caixa(c.dentro, "madeira", Vector3(-0.6, 2.25, _zp + 0.1), Vector3(0.85, 0.12, 0.08))
	c.guarda("bau", TAMPA, Vector3(-_h + 0.4, 0.0, _zp + 0.8), PI * 0.5, Vector3(1.0, 0.5, 0.55), "madeira_velha", "deposito")
	c.guarda("suprimentos", TAMPA, Vector3(-0.3, 0.0, -_f + 0.35), 0.0, Vector3(0.9, 0.55, 0.6), "madeira_velha", "despensa")
	c.guarda("armario", PORTA, Vector3(-2.2, 0.0, -_f + 0.3), 0.0, Vector3(1.2, 1.9, 0.5), "madeira_velha", "roupas")
	_fim(c, nome, 8)


# ---------------------------------------------------------------- frentes largas

func _vaso(c: ConstrutorPredio, x: float, z: float) -> void:
	c.caixa(c.dentro, "concreto", Vector3(x, 0.0, z), Vector3(0.45, 0.5, 0.45), BRANCO, true, 0.03)
	for ponta: int in 7:
		var rumo: Vector3 = Vector3(cos(ponta * 0.9), 1.6, sin(ponta * 0.9)).normalized()
		var lado: Vector3 = rumo.cross(Vector3.UP).normalized()
		for vez: float in [-1.0, 1.0]:
			c.placa(c.dentro, "miudezas", Vector3(x, 0.5, z) + rumo * 0.5, lado * vez, rumo, 0.1, 1.0, Color(0.2, 0.17, 0.07))


func _saguao(nome: String) -> void:
	var c: ConstrutorPredio = _casca(12.4, 12.0, "pedra", Color(0.9, 0.88, 0.84), "piso_hospital", 3.0, Color(0.72, 0.68, 0.6), true)
	for x: float in [-3.8, 3.8]:
		c.caixa(c.dentro, "pedra", Vector3(x, 0.0, 1.2), Vector3(0.6, 3.1, 0.6), BRANCO, true, 0.02)
	# Elevadores parados, um deles entreaberto.
	for vez: int in 3:
		var x: float = -4.4 + vez * 2.0
		c.caixa(c.dentro, "metal_escuro", Vector3(x, 0.0, _zp + 0.07), Vector3(1.5, 2.35, 0.04))
		c.caixa(c.dentro, "metal", Vector3(x - (0.33 if vez != 1 else 0.5), 0.02, _zp + 0.1), Vector3(0.62, 2.2, 0.03))
		c.caixa(c.dentro, "metal", Vector3(x + (0.33 if vez != 1 else 0.45), 0.02, _zp + 0.1), Vector3(0.62, 2.2, 0.03))
	c.caixa(c.dentro, "madeira", Vector3(2.6, 0.0, -0.9), Vector3(3.0, 1.1, 0.6), BRANCO, true, 0.02)
	c.caixa(c.dentro, "concreto", Vector3(2.6, 1.1, -0.9), Vector3(3.2, 0.06, 0.8))
	c.guarda("balcao", GAVETA, Vector3(2.0, 0.0, -1.7), PI, Vector3(1.2, 0.8, 0.45), "madeira_velha", "escritorio")
	c.movel("sofa", Vector3(-_h + 0.45, 0.0, 3.0), PI * 0.5, Color(0.6, 0.6, 0.65))
	c.movel("sofa", Vector3(_h - 0.45, 0.0, 3.0), -PI * 0.5, Color(0.6, 0.6, 0.65))
	c.guarda("mala", TAMPA, Vector3(-4.4, 0.0, 3.8), 0.5, Vector3(0.7, 0.28, 0.42), "borracha", "roupas")
	_vaso(c, -_h + 0.4, 5.2)
	_vaso(c, _h - 0.4, 5.2)
	_quadro(c, Vector3(-_h, 1.8, 0.0), Vector3.RIGHT, 2.0, 1.1)
	c.guarda("escaninho", PORTA, Vector3(-_h + 0.3, 0.0, -4.4), PI * 0.5, Vector3(1.4, 1.9, 0.5), "metal", "oficina")
	c.guarda("caixaferramentas", TAMPA, Vector3(-2.0, 0.0, -_f + 0.3), 0.0, Vector3(0.7, 0.4, 0.4), "metal_escuro", "oficina")
	c.peca(&"esconderijo", Vector3(1.4, 0.0, -_f + 0.35), 0.0)
	c.caixa(c.fora, "metal_escuro", Vector3(0.0, 2.7, 6.6), Vector3(4.4, 0.18, 1.3))
	_fim(c, nome, 16)


func _escritorio(nome: String) -> void:
	var c: ConstrutorPredio = _casca(12.4, 12.0, "concreto", Color(0.8, 0.82, 0.84), "linoleo", 3.0, CLARO, true)
	for fila: int in 3:
		for lado: float in [-1.0, 1.0]:
			var onde: Vector3 = Vector3(lado * 3.7, 0.0, -1.3 + fila * 2.2)
			c.movel("escrivaninha", onde, 0.0, BRANCO, true, c.dentro, 0.9)
			c.movel("televisao", onde + Vector3(0.3, 0.71, 0.0), PI + _sorte.randf_range(-0.4, 0.4), BRANCO, false, c.dentro, 0.8)
			c.movel("cadeira", onde + Vector3(_sorte.randf_range(-0.5, 0.5), 0.0, -0.8), _sorte.randf_range(-0.8, 0.8))
			c.caixa(c.dentro, "miudezas", onde + Vector3(-0.5, 0.715, 0.1), Vector3(0.22, 0.05, 0.3), Color(0.55, 0.53, 0.48))
	c.guarda("gaveteiro", GAVETA, Vector3(-1.9, 0.0, -1.3), 0.0, Vector3(0.45, 0.65, 0.5), "metal", "escritorio")
	c.guarda("gaveteiro", GAVETA, Vector3(5.4, 0.0, 0.9), 0.0, Vector3(0.45, 0.65, 0.5), "metal", "escritorio")
	c.guarda("arquivo", GAVETA, Vector3(-3.0, 0.0, _zp + 0.35), 0.0, Vector3(1.4, 1.3, 0.5), "metal", "escritorio")
	c.guarda("maquina", PORTA, Vector3(0.6, 0.0, _zp + 0.45), 0.0, Vector3(0.95, 1.9, 0.75), "vidro_escuro", "bebidas")
	_vaso(c, 2.2, _zp + 0.4)
	# Copa
	_cozinha(c, -3.2, -_f + 0.35, 0.0)
	c.movel("mesa", Vector3(1.4, 0.0, -_f + 1.0), 0.0, BRANCO, true, c.dentro, 0.7)
	_fim(c, nome, 34)


func _hotel(nome: String) -> void:
	var c: ConstrutorPredio = _casca(12.4, 12.0, "tijolo_escuro", BRANCO, "assoalho", 4.2, Color(0.85, 0.62, 0.54), true)
	c.caixa(c.dentro, "miudezas", Vector3(0.0, 0.003, 2.0), Vector3(2.0, 0.008, 6.6), Color(0.28, 0.07, 0.06))
	c.caixa(c.dentro, "madeira", Vector3(-3.4, 0.0, -0.2), Vector3(3.4, 1.08, 0.6), Color(0.7, 0.5, 0.42), true, 0.02)
	c.caixa(c.dentro, "concreto", Vector3(-3.4, 1.08, -0.2), Vector3(3.6, 0.05, 0.76))
	# Escaninhos das chaves
	c.caixa(c.dentro, "madeira_velha", Vector3(-3.4, 1.1, _zp + 0.12), Vector3(2.6, 1.2, 0.12))
	for vez: int in 24:
		c.caixa(c.dentro, "miudezas", Vector3(-4.5 + (vez % 8) * 0.315, 1.2 + (vez / 8) * 0.36, _zp + 0.19), Vector3(0.25, 0.28, 0.01), Color(0.05, 0.04, 0.03))
	c.guarda("balcao", GAVETA, Vector3(-4.2, 0.0, -0.8), PI, Vector3(1.2, 0.8, 0.45), "madeira_velha", "caixa")
	c.movel("sofa", Vector3(_h - 0.45, 0.0, 1.0), -PI * 0.5, Color(0.7, 0.4, 0.38))
	c.movel("poltrona", Vector3(3.6, 0.0, 2.8), PI, Color(0.7, 0.4, 0.38))
	c.guarda("mala", TAMPA, Vector3(2.6, 0.0, 0.2), 0.7, Vector3(0.75, 0.3, 0.45), "borracha", "roupas")
	c.guarda("mala", TAMPA, Vector3(-4.8, 0.0, 3.6), -0.4, Vector3(0.75, 0.3, 0.45), "borracha", "loja_roupas")
	_quadro(c, Vector3(_h, 1.8, 1.0), Vector3.LEFT, 1.6, 0.9)
	_vaso(c, -_h + 0.4, 5.2)
	# Um quarto atrás
	c.divisoria(false, 1.6, -_f, _zp - 0.06, "reboco", CLARO, _vaos([_porta(_zp - 1.0)]))
	_quarto(c, -1.4, -_f + 1.1, 0.0, Vector3(-_h + 0.32, 0.0, -3.2), PI * 0.5)
	_banheiro(c, 3.8, -_f + 0.35, 0.0)
	_frente(c, ["HOTEL", "THE GRAND HOTEL", "INN & SUITES", "ROOMS"], Color(0.8, 0.65, 0.35), false)
	_fim(c, nome, 10)


func _galeria(nome: String) -> void:
	var c: ConstrutorPredio = _casca(12.4, 12.0, "reboco", Color(0.58, 0.58, 0.56), "concreto", 2.8, Color(0.92, 0.92, 0.9), true)
	for lado: float in [-1.0, 1.0]:
		for vez: int in 3:
			_quadro(c, Vector3(lado * _h, 1.65, -1.4 + vez * 2.5), Vector3(-lado, 0.0, 0.0), _sorte.randf_range(1.2, 1.9), _sorte.randf_range(1.0, 1.5))
	for x: float in [-3.4, 0.2]:
		_quadro(c, Vector3(x, 1.65, _zp + 0.06), Vector3.BACK, 2.0, 1.4)
	c.divisoria(true, 1.4, -2.6, 2.6, "reboco", Color(0.92, 0.92, 0.9))
	_quadro(c, Vector3(0.0, 1.65, 1.46), Vector3.BACK, 3.0, 1.6)
	for x: float in [-3.8, 3.8]:
		c.caixa(c.dentro, "concreto", Vector3(x, 0.0, 0.4), Vector3(0.6, 1.0, 0.6), BRANCO, true, 0.02)
		c.caixa(c.dentro, "cromado", Vector3(x, 1.0, 0.4), Vector3(0.22, 0.5, 0.3), BRANCO, false, 0.08)
	c.caixa(c.dentro, "madeira_velha", Vector3(0.0, 0.4, -0.6), Vector3(1.8, 0.07, 0.5))
	c.caixa(c.dentro, "metal_escuro", Vector3(0.0, 0.0, -0.6), Vector3(1.4, 0.4, 0.08), BRANCO, true)
	c.guarda("balcao", GAVETA, Vector3(4.6, 0.0, 4.6), PI, Vector3(1.6, 0.95, 0.55), "plastico", "caixa")
	c.guarda("cofre", PORTA, Vector3(-_h + 0.4, 0.0, -4.4), PI * 0.5, Vector3(0.7, 1.0, 0.6), "metal_escuro", "raro")
	_estoque(c)
	_frente(c, ["ART GALLERY", "ANTIQUES", "FURNITURE", "DANCE STUDIO"], Color(0.75, 0.75, 0.72), false)
	_fim(c, nome, 10)
