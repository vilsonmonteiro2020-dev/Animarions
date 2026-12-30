extends "res://ferramentas/assar_predios.gd"
## O comércio miúdo da cidadezinha: um por terreno, todos com porta aberta.
##
##   godot --headless -s ferramentas/assar_terreos.gd [-- nome nome…]
## As medidas aqui e em LOJAS, no moldar_vale.py, têm de ser iguais. Depois, assar_cidade.gd.

## O que já levaram destes lugares: são muitos, e a fartura tiraria a graça de procurar.
const SAQUEADO: float = 0.4
const MORTO: float = 0.16
const CLARO: Color = Color(0.95, 0.9, 0.8)
const COURO: Color = Color(0.42, 0.24, 0.18)

## Metade da largura livre, o vidro da frente e a parede dos fundos, em metros.
var _h: float
var _f: float
var _zp: float
var _tinta: String
var _cor: Color


func _initialize() -> void:
	var tipos: Dictionary[String, Callable] = {
		"barbearia": _barbearia, "tabacaria": _tabacaria,
		"livraria": _livraria, "lavanderia": _lavanderia, "bar": _bar, "eletronicos": _eletronicos, "ferragem": _ferragem,
		"clinica": _clinica, "capela": _capela, "hotel": _hotel,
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
	_tinta = tinta
	_cor = cor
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


func _fim(c: ConstrutorPredio, nome: String, bagunca: int = 8, chapado: bool = true) -> void:
	_entulho(c, -_h + 0.5, _h - 0.5, _zp + 0.4, _f - 0.4, bagunca)
	if _sorte.randf() < 0.6:
		_mancha(c, _sorte.randf_range(-_h, _h) * 0.4, (_zp + _f) * 0.5, 1.2)
	if chapado:
		c.laje(c.dados.medida.x, c.dados.medida.y, 3.1, _tinta, _cor)
		c.volume_longe(c.dados.medida.x, 0.0, 3.9, c.dados.medida.y, Color(0.34, 0.29, 0.25), 1)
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
	_frente(c, ["BARBEARIA", "SALÃO DA LÚ"], Color(0.75, 0.3, 0.25))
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
	_frente(c, ["BANCA DA PRAÇA", "DOCES E JORNAIS"], Color(0.72, 0.62, 0.3))
	_fim(c, nome)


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
	_frente(c, ["LIVRARIA", "SEBO"], Color(0.8, 0.72, 0.5))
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
	_frente(c, ["LAVANDERIA"], Color(0.45, 0.65, 0.8))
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
	_frente(c, ["BAR DO TONHO", "BOTECO"], Color(0.7, 0.45, 0.2), false)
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
	_frente(c, ["ELETRÔNICA", "CONSERTO DE TV"], Color(0.4, 0.55, 0.8), false)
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
	_frente(c, ["FERRAGENS", "AGROPECUÁRIA"], Color(0.75, 0.35, 0.2))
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
	_frente(c, ["POSTO DE SAÚDE", "DENTISTA"], Color(0.35, 0.65, 0.6), false)
	_fim(c, nome, 10)


func _capela(nome: String) -> void:
	var c: ConstrutorPredio = _casca(8.8, 12.0, "reboco", Color(0.95, 0.93, 0.88), "assoalho", 2.4, Color(0.74, 0.7, 0.62), true)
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
	# Igreja: telhado de duas águas de frente para os lados e a torre do sino sobre a porta.
	c.telhado(8.8, 12.0, 3.1, 3.4, "reboco", Color(0.92, 0.9, 0.84))
	c.caixa(c.fora, "reboco", Vector3(0.0, 3.1, 4.6), Vector3(3.0, 5.0, 2.8), Color(0.95, 0.93, 0.88), true)
	for lado: float in [-1.0, 1.0]:
		c.placa(c.fora, "metal_escuro", Vector3(0.0, 6.9, 4.6 + lado * 1.41), Vector3.RIGHT * lado, Vector3.UP, 1.1, 1.5)
		c.placa(c.fora, "metal_escuro", Vector3(lado * 1.51, 6.9, 4.6), Vector3.FORWARD * lado, Vector3.UP, 1.1, 1.5)
		c.placa(c.fora, "telha", Vector3(lado * 0.8, 9.05, 4.6), Vector3.FORWARD * lado, Vector3(-lado * 1.6, 1.9, 0.0).normalized(), 3.4, 2.5)
		var frente: Vector3 = Vector3(0.0, 0.0, lado)
		var empena: SurfaceTool = c._lapis(c.fora, "reboco")
		empena.set_color(Color(0.95, 0.93, 0.88))
		PecaMalha.triangulo(empena, [Vector3(-1.5, 8.1, 4.6 + lado * 1.39), Vector3(1.5, 8.1, 4.6 + lado * 1.39), Vector3(0.0, 9.88, 4.6 + lado * 1.39)], [frente, frente, frente], Vector3.ZERO)
	c.caixa(c.fora, "madeira", Vector3(0.0, 9.9, 4.6), Vector3(0.12, 1.7, 0.12))
	c.caixa(c.fora, "madeira", Vector3(0.0, 10.8, 4.6), Vector3(0.9, 0.12, 0.12))
	c.letreiro("IGREJA DE SANTA AURORA", Vector3(0.0, 3.0, 6.08), 0.0, 0.26, Color(0.4, 0.34, 0.26))
	c.volume_longe(8.8, 0.0, 3.1, 12.0, Color(0.52, 0.5, 0.46), 1)
	c.volume_longe(3.0, 3.1, 8.1, 2.8, Color(0.54, 0.52, 0.48), 0, Vector2(0.0, 4.6))
	c.telhado_longe(8.8, 12.0, 3.1, 3.4, Color(0.34, 0.2, 0.15))
	_fim(c, nome, 8, false)


# ---------------------------------------------------------------- frentes largas

func _vaso(c: ConstrutorPredio, x: float, z: float) -> void:
	c.caixa(c.dentro, "concreto", Vector3(x, 0.0, z), Vector3(0.45, 0.5, 0.45), BRANCO, true, 0.03)
	for ponta: int in 7:
		var rumo: Vector3 = Vector3(cos(ponta * 0.9), 1.6, sin(ponta * 0.9)).normalized()
		var lado: Vector3 = rumo.cross(Vector3.UP).normalized()
		for vez: float in [-1.0, 1.0]:
			c.placa(c.dentro, "miudezas", Vector3(x, 0.5, z) + rumo * 0.5, lado * vez, rumo, 0.1, 1.0, Color(0.2, 0.17, 0.07))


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
	_frente(c, ["HOTEL", "POUSADA"], Color(0.8, 0.65, 0.35), false)
	_fim(c, nome, 10)


