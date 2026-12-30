extends "res://ferramentas/assar_fazendas.gd"
## Base militar, castelo em ruínas, farol, estação de trem, vagões e trapiche.
##
##   godot --headless -s ferramentas/assar_litoral.gd [-- nome nome…]

const OLIVA: Color = Color(0.62, 0.68, 0.5)
const PEDRA: String = "pedra_antiga"
## Quanto sobe cada lance das escadas em volta do miolo.
const LANCE: float = 1.6


func _initialize() -> void:
	var tipos: Dictionary[String, Callable] = {
		"quartel": _quartel, "hangar": _hangar, "torre_controle": _torre_controle, "torre_vigia": _torre_vigia, "barraca_militar": _barraca_militar,
		"castelo": _castelo, "farol": _farol, "estacao": _estacao, "vagao": _vagao, "vagao_tanque": _vagao_tanque, "trapiche": _trapiche,
	}
	var pedidos: PackedStringArray = OS.get_cmdline_user_args()
	for nome: String in tipos:
		if pedidos.is_empty() or nome in pedidos:
			_sorte.seed = hash(nome)
			tipos[nome].call(nome)
	quit()


# ---------------------------------------------------------------- formas

## Escada que sobe em volta de um miolo maciço, colada nas paredes de um poço quadrado. Devolve a altura em que chega.
## O primeiro degrau fica no canto da frente, à esquerda.
func _caracol(c: ConstrutorPredio, meio: Vector3, lado: float, largura: float, lances: int, tinta: String, cor: Color = BRANCO) -> float:
	var r: float = (lado - largura) * 0.5
	var cantos: Array[Vector3] = [Vector3(-r, 0.0, r), Vector3(-r, 0.0, -r), Vector3(r, 0.0, -r), Vector3(r, 0.0, r)]
	var corrida: float = r * 2.0 - largura
	var degraus: int = 8
	for lance: int in lances:
		var rumo: Vector3 = (cantos[(lance + 1) % 4] - cantos[lance % 4]).normalized()
		var de: Vector3 = meio + cantos[lance % 4] + rumo * largura * 0.5 + Vector3.UP * LANCE * lance
		for degrau: int in degraus:
			var alto: float = LANCE / degraus
			var tam: Vector3 = rumo.abs() * (corrida / degraus + 0.03) + Vector3(absf(rumo.z), 0.0, absf(rumo.x)) * largura + Vector3.UP * alto
			c.caixa(c.dentro, tinta, de + rumo * (degrau + 0.5) * corrida / degraus + Vector3.UP * alto * degrau, tam, cor)
		# O giro leva o próprio -z ao rumo da subida.
		var ladeira: float = atan2(LANCE, corrida)
		var normal: Vector3 = (Vector3.UP * corrida - rumo * LANCE).normalized()
		c.colisao(de + rumo * corrida * 0.5 + Vector3.UP * LANCE * 0.5 - normal * 0.1, Vector3(largura, 0.2, Vector2(corrida, LANCE).length()), atan2(-rumo.x, -rumo.z), ladeira)
		if lance < lances - 1:
			c.caixa(c.dentro, tinta, meio + cantos[(lance + 1) % 4] + Vector3.UP * (LANCE * (lance + 1) - 0.2), Vector3(largura, 0.2, largura), cor, true)
	return LANCE * lances


## Piso alto com buracos. As caixas são tiras ao longo de x.
func _laje_furada(c: ConstrutorPredio, area: Rect2, y: float, furos: Array[Rect2], tinta: String, cor: Color = BRANCO) -> void:
	var linhas: Array[float] = [area.position.y, area.end.y]
	for furo: Rect2 in furos:
		linhas.append_array([clampf(furo.position.y, area.position.y, area.end.y), clampf(furo.end.y, area.position.y, area.end.y)])
	linhas.sort()
	for vez: int in linhas.size() - 1:
		var z: float = (linhas[vez] + linhas[vez + 1]) * 0.5
		if linhas[vez + 1] - linhas[vez] < 0.02:
			continue
		var x: float = area.position.x
		var cortes: Array[Rect2] = furos.filter(func(furo: Rect2) -> bool: return furo.position.y < z and furo.end.y > z)
		cortes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		cortes.append(Rect2(area.end.x, z, 0.0, 0.0))
		for furo: Rect2 in cortes:
			if furo.position.x - x > 0.02:
				c.caixa(c.fora, tinta, Vector3((x + furo.position.x) * 0.5, y - 0.2, z), Vector3(furo.position.x - x, 0.2, linhas[vez + 1] - linhas[vez]), cor, true)
			x = maxf(x, furo.end.x)


## O buraco por onde a escada em volta do miolo chega em cima: o último lance e um pedaço do anterior.
func _boca(meio: Vector3, lado: float, largura: float, lances: int) -> Array[Rect2]:
	var m: float = lado * 0.5
	var beiras: Array[Rect2] = [Rect2(-m, -m + largura, largura, lado - largura), Rect2(-m, -m, lado - largura, largura),
		Rect2(m - largura, -m, largura, lado - largura), Rect2(-m + largura, m - largura, lado - largura, largura)]
	var ultimo: Rect2 = beiras[(lances - 1) % 4]
	var pedaco: Rect2
	# Só o fim do lance de antes, perto do canto.
	if (lances - 2) % 4 == 0:
		pedaco = Rect2(-m, -m, largura, largura + 1.1)
	elif (lances - 2) % 4 == 1:
		pedaco = Rect2(m - largura - 1.1, -m, largura + 1.1, largura)
	elif (lances - 2) % 4 == 2:
		pedaco = Rect2(m - largura, m - largura - 1.1, largura, largura + 1.1)
	else:
		pedaco = Rect2(-m, m - largura, largura + 1.1, largura)
	return [Rect2(ultimo.position + Vector2(meio.x, meio.z), ultimo.size), Rect2(pedaco.position + Vector2(meio.x, meio.z), pedaco.size)]


## Guarda-corpo de ferro em volta de um retângulo.
func _guarda_corpo(c: ConstrutorPredio, area: Rect2, y: float, tinta: String = "metal_escuro") -> void:
	var p: Array[Vector3] = [Vector3(area.position.x, y, area.position.y), Vector3(area.end.x, y, area.position.y), Vector3(area.end.x, y, area.end.y), Vector3(area.position.x, y, area.end.y)]
	for lado: int in 4:
		_corrimao(c, p[lado], p[(lado + 1) % 4], tinta)


func _corrimao(c: ConstrutorPredio, a: Vector3, b: Vector3, tinta: String = "metal_escuro", alto: float = 1.0) -> void:
	for y: float in [alto * 0.5, alto]:
		_pau(c, a + Vector3.UP * y, b + Vector3.UP * y, 0.025, tinta)
	var vezes: int = maxi(int(a.distance_to(b) / 1.3), 1)
	for vez: int in vezes + 1:
		var pe: Vector3 = a.lerp(b, float(vez) / vezes)
		_pau(c, pe, pe + Vector3.UP * alto, 0.025, tinta)
	c.colisao((a + b) * 0.5 + Vector3.UP * alto * 0.5, Vector3(absf(b.x - a.x) + 0.08, alto, absf(b.z - a.z) + 0.08))


## Casca redonda feita de painéis; "pula" deixa o vão da porta. O painel 0 olha para +Z.
func _casca_redonda(c: ConstrutorPredio, tinta: String, y0: float, y1: float, r0: float, r1: float, cor: Color, lados: int, pula: Array[int] = []) -> void:
	var lapis: SurfaceTool = c._lapis(c.fora, tinta)
	lapis.set_color(cor)
	for lado: int in lados:
		if lado in pula:
			continue
		var a: float = (lado - 0.5) * TAU / lados
		var b: float = (lado + 0.5) * TAU / lados
		var na: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var nb: Vector3 = Vector3(sin(b), 0.0, cos(b))
		var pontos: Array[Vector3] = [na * r0 + Vector3.UP * y0, nb * r0 + Vector3.UP * y0, nb * r1 + Vector3.UP * y1, na * r1 + Vector3.UP * y1]
		var normais: Array[Vector3] = [na, nb, nb, na]
		var uvs: Array[Vector2] = [Vector2(a * r0, -y0), Vector2(b * r0, -y0), Vector2(b * r0, -y1), Vector2(a * r0, -y1)]
		for qual: int in [0, 2, 1, 0, 3, 2]:
			lapis.set_normal(normais[qual])
			lapis.set_uv(uvs[qual])
			lapis.add_vertex(pontos[qual])


# ---------------------------------------------------------------- base militar

func _beliche(c: ConstrutorPredio, x: float, z: float) -> void:
	for y: float in [0.38, 1.35]:
		c.caixa(c.dentro, "metal_escuro", Vector3(x, y, z), Vector3(0.95, 0.06, 2.0))
		c.caixa(c.dentro, "lencol", Vector3(x, y + 0.06, z), Vector3(0.88, 0.14, 1.92), Color(0.42, 0.46, 0.34), false, 0.04)
		c.caixa(c.dentro, "lencol", Vector3(x, y + 0.2, z - 0.72), Vector3(0.6, 0.1, 0.36), Color(0.75, 0.75, 0.7), false, 0.04)
	for dx: float in [-0.46, 0.46]:
		for dz: float in [-0.98, 0.98]:
			c.caixa(c.dentro, "metal_escuro", Vector3(x + dx, 0.0, z + dz), Vector3(0.05, 1.75, 0.05))
	c.colisao(Vector3(x, 0.85, z), Vector3(1.0, 1.7, 2.05))


## Alojamento comprido: camas de um lado, sala de armas e escritório do outro.
func _quartel(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(22.0, 9.0)
	c.pe_direito = 3.0
	c.saqueado = 0.15
	var cor: Color = OLIVA * 1.1
	var claro: Color = Color(0.72, 0.75, 0.66)
	c.fachada(true, 4.4, -11.0, 11.0, 1.0, "reboco_gasto", cor, "reboco", claro, _vaos([_porta(-1.0, "metal"), c.janela(-8.6), c.janela(-5.0, 1.3, true), c.janela(3.4), c.janela(7.6, 1.3, true)]))
	c.fachada(true, -4.4, -11.0, 11.0, -1.0, "reboco_gasto", cor, "reboco", claro, _vaos([_porta(8.8, "metal"), c.janela(-8.6), c.janela(-5.0), c.janela(-1.4, 1.3, true), c.janela(4.4)]))
	c.fachada(false, -10.9, -4.3, 4.3, -1.0, "reboco_gasto", cor, "reboco", claro, _vaos([c.janela(0.0)]))
	c.fachada(false, 10.9, -4.3, 4.3, 1.0, "reboco_gasto", cor, "reboco", claro)
	c.divisoria(false, 1.0, -4.3, 4.3, "reboco", claro, _vaos([_porta(0.6, "metal")]))
	c.divisoria(true, -0.6, 1.06, 10.8, "reboco", claro, _vaos([_porta(6.6, "metal")]))
	c.piso(-10.8, 10.8, -4.3, 4.3, "concreto", Color(0.85, 0.85, 0.82), "forro", BRANCO)
	c.cobrir(-11.0, 11.0, -4.5, 4.5)
	c.dados.teto = 3.0
	c.dados.morto = 0.75
	for vez: int in 5:
		_beliche(c, -10.0 + vez * 2.3, -3.2)
		c.guarda("bau", TAMPA, Vector3(-10.0 + vez * 2.3, 0.0, -1.7), 0.0, Vector3(0.9, 0.45, 0.5), "tinta_porta", "militar" if vez % 2 == 0 else "roupas")
	for vez: int in 2:
		_beliche(c, -10.0 + vez * 2.3, 3.2)
	c.guarda("escaninho", PORTA, Vector3(-4.6, 0.0, 3.9), PI, Vector3(1.6, 1.9, 0.5), "metal", "roupas")
	c.guarda("primeirossocorros", PORTA, Vector3(0.85, 1.2, 2.8), -PI * 0.5, Vector3(0.45, 0.45, 0.2), "plastico", "banheiro")
	# Escritório do comando.
	c.movel("escrivaninha", Vector3(4.6, 0.0, 1.6), PI)
	c.movel("cadeira_escola", Vector3(4.6, 0.0, 0.6), 0.2)
	c.guarda("arquivo", GAVETA, Vector3(10.4, 0.0, 1.6), -PI * 0.5, Vector3(0.9, 1.3, 0.55), "metal", "escritorio")
	c.guarda("cofre", PORTA, Vector3(10.4, 0.0, 3.6), -PI * 0.5, Vector3(0.7, 1.0, 0.6), "metal_escuro", "raro")
	c.peca(&"cama", Vector3(1.9, 0.62, 3.1), 0.0)
	c.caixa(c.dentro, "metal_escuro", Vector3(1.9, 0.0, 3.1), Vector3(0.95, 0.4, 2.0), BRANCO, true)
	c.caixa(c.dentro, "lencol", Vector3(1.9, 0.4, 3.1), Vector3(0.9, 0.16, 1.95), Color(0.42, 0.46, 0.34), false, 0.04)
	# Armaria.
	c.guarda("armas", PORTA, Vector3(1.5, 0.0, -2.0), PI * 0.5, Vector3(1.6, 2.0, 0.5), "metal_escuro", "armas")
	c.guarda("armas", PORTA, Vector3(3.6, 0.0, -4.0), 0.0, Vector3(1.6, 2.0, 0.5), "metal_escuro", "coletes")
	c.guarda("caixamunicao", TAMPA, Vector3(6.2, 0.0, -4.0), 0.0, Vector3(1.2, 0.5, 0.55), "tinta_porta", "municao")
	c.guarda("caixote", TAMPA, Vector3(10.2, 0.0, -1.6), -PI * 0.5, Vector3(1.1, 0.6, 0.6), "tinta_porta", "militar")
	c.movel("caixote_militar", Vector3(4.6, 0.0, -1.4), 0.0)
	_mancha(c, -3.0, 0.4, 1.8)
	_mancha(c, 7.0, -2.4, 1.3)
	_entulho(c, -10.0, 0.0, -1.0, 2.4, 14)
	for onde: Vector3 in [Vector3(-6.0, 0.0, 0.4), Vector3(-1.0, 0.0, 1.6), Vector3(7.4, 0.0, 2.4), Vector3(8.4, 0.0, -2.6)]:
		c.toca(onde)
	c.telhado(22.0, 9.0, 3.0, 1.5, "reboco_gasto", cor, "chapa", 0.5, OLIVA)
	c.letreiro("ALOJAMENTO", Vector3(-1.0, 2.6, 4.56), 0.0, 0.34, Color(0.16, 0.18, 0.12))
	c.volume_longe(22.0, 0.0, 3.0, 9.0, Color(0.3, 0.33, 0.25), 1)
	c.telhado_longe(22.0, 9.0, 3.0, 1.5, Color(0.2, 0.23, 0.16), 0.5)
	c.terminar(nome)


## Hangar de teto redondo, com a boca aberta para a pista.
func _hangar(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(24.0, 20.0)
	c.saqueado = 0.15
	var gomos: int = 14
	var chapa: Color = Color(0.86, 0.92, 0.84)
	var arco: Callable = func(vez: int) -> Vector2:
		var giro: float = PI * vez / gomos
		return Vector2(-cos(giro) * 12.0, 1.0 + sin(giro) * 7.2)
	for vez: int in gomos:
		var a: Vector2 = arco.call(vez)
		var b: Vector2 = arco.call(vez + 1)
		var meio: Vector2 = (a + b) * 0.5
		var ao_longo: Vector2 = (b - a).normalized()
		var fora_dele: Vector3 = Vector3(-ao_longo.y, ao_longo.x, 0.0)
		var cima: Vector3 = Vector3(ao_longo.x, ao_longo.y, 0.0)
		c.placa(c.fora, "chapa", Vector3(meio.x, meio.y, 0.0), Vector3.BACK if fora_dele.dot(Vector3.BACK.cross(cima)) > 0.0 else Vector3.FORWARD, cima, 20.0, a.distance_to(b) + 0.02, chapa)
		c.placa(c.fora, "chapa", Vector3(meio.x, meio.y, 0.0) - fora_dele * 0.12, Vector3.FORWARD if fora_dele.dot(Vector3.BACK.cross(cima)) > 0.0 else Vector3.BACK, cima, 20.0, a.distance_to(b), chapa * 0.6)
		for z: float in [-9.9, -5.0, 0.0, 5.0, 9.9]:
			_pau(c, Vector3(a.x, a.y, z) - fora_dele * 0.2, Vector3(b.x, b.y, z) - fora_dele * 0.2, 0.09, "metal_escuro")
		# Paredes do fundo e testeira da frente, cortadas pelo arco.
		for z: float in [-9.85, 9.85]:
			var chao: float = 0.0 if z < 0.0 or absf(meio.x) > 8.2 else 5.3
			for olha: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
				var lapis: SurfaceTool = c._lapis(c.fora, "chapa")
				lapis.set_color(chapa * 0.9)
				var p: Array[Vector3] = [Vector3(a.x, minf(chao, a.y), z), Vector3(b.x, minf(chao, b.y), z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z)]
				PecaMalha.quadro(lapis, p, [olha, olha, olha, olha], Vector3.ZERO)
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.fora, "chapa", Vector3(lado * 11.95, 0.0, 0.0), Vector3(0.14, 1.1, 20.0), chapa * 0.9)
		c.colisao(Vector3(lado * 11.8, 2.5, 0.0), Vector3(0.5, 5.0, 20.0))
		c.colisao(Vector3(lado * 10.0, 3.2, 9.85), Vector3(3.9, 6.4, 0.2))
		# Folhas do portão, corridas para os lados.
		c.caixa(c.fora, "metal", Vector3(lado * 9.4, 0.05, 10.15), Vector3(4.4, 5.3, 0.1), Color(0.7, 0.75, 0.62))
	c.colisao(Vector3(0.0, 3.8, -9.85), Vector3(23.6, 7.6, 0.2))
	c.colisao(Vector3(0.0, 8.3, 0.0), Vector3(18.0, 0.6, 20.0))
	c.caixa(c.dentro, "concreto", Vector3(0.0, -0.08, 0.0), Vector3(23.7, 0.09, 19.8), Color(0.8, 0.8, 0.78))
	c.colisao(Vector3(0.0, -0.1, 0.0), Vector3(23.8, 0.22, 20.0))
	c.cobrir(-12.0, 12.0, -10.0, 10.0)
	c.dados.teto = 7.6
	c.dados.morto = 0.7
	c.peca(&"bancada", Vector3(-8.0, 0.0, -9.2), 0.0)
	c.guarda("caixaferramentas", TAMPA, Vector3(-5.6, 0.0, -9.2), 0.0, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	c.movel("ferramentas", Vector3(-10.9, 0.0, -7.0), PI * 0.5)
	c.guarda("galoes", TAMPA, Vector3(-10.9, 0.0, -3.4), PI * 0.5, Vector3(1.0, 0.7, 0.6), "metal", "combustivel")
	c.guarda("galoes", TAMPA, Vector3(-10.9, 0.0, -1.8), PI * 0.5, Vector3(1.0, 0.7, 0.6), "metal", "combustivel")
	for vez: int in 3:
		c.guarda("caixote", TAMPA, Vector3(10.6, 0.0, -8.0 + vez * 2.0), -PI * 0.5, Vector3(1.4, 0.75, 0.8), "tinta_porta", ["militar", "municao", "armas"][vez])
		c.movel("caixote_militar", Vector3(8.8, 0.0, -8.6 + vez * 1.5), 0.3 * vez)
	c.guarda("suprimentos", TAMPA, Vector3(3.0, 0.0, -8.8), 0.0, Vector3(1.5, 0.85, 1.0), "tinta_porta", "militar")
	for vez: int in 4:
		c.movel("pneu", Vector3(-10.6, vez * 0.17 + 0.09, 3.0), vez * 0.5, BRANCO, false)
	for vez: int in 6:
		_tubo(c, "metal", Vector3(6.4 + (vez % 3) * 0.7, 0.0, -9.2 + floorf(vez / 3.0) * 0.7), Vector3(6.4 + (vez % 3) * 0.7, 0.9, -9.2 + floorf(vez / 3.0) * 0.7), 0.3, 0.3, OLIVA, 10)
	c.colisao(Vector3(7.1, 0.45, -8.85), Vector3(2.0, 0.9, 1.3))
	_mancha(c, 1.6, 2.0, 2.2)
	_entulho(c, -8.0, 8.0, -7.0, 8.0, 16)
	for onde: Vector3 in [Vector3(-4.0, 0.0, -4.0), Vector3(5.0, 0.0, -3.0), Vector3(0.0, 0.0, 4.0)]:
		c.toca(onde)
	c._parede_longe = Color(0.34, 0.37, 0.32)
	for vez: int in 3:
		var meia: float = [12.0, 9.6, 5.4][vez]
		c.volume_longe(meia * 2.0, [0.0, 5.0, 7.0][vez], [5.0, 7.0, 8.1][vez], 20.0, Color(0.34, 0.37, 0.32), 0)
	c.longe.set_color(Color(0.05, 0.055, 0.05))
	PecaMalha.face(c.longe, Vector3(0.0, 2.7, 10.05), Vector3.RIGHT, Vector3.UP, 14.4, 5.4)
	c.terminar(nome)


## Torre de controle: escada em volta do miolo e sala envidraçada em cima.
func _torre_controle(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(8.0, 8.0)
	var lances: int = 6
	var topo: float = LANCE * lances
	var cor: Color = Color(0.92, 0.92, 0.88)
	c.pe_direito = topo
	c.saqueado = 0.1
	c.fachada(true, 2.5, -2.6, 2.6, 1.0, "concreto", cor, "reboco", cor, _vaos([_porta(-1.6, "metal"), c.vao(1.5, 0.8, 3.4, 4.6, "janela")]))
	c.fachada(true, -2.5, -2.6, 2.6, -1.0, "concreto", cor, "reboco", cor, _vaos([c.vao(0.0, 0.8, 5.4, 6.6, "janela")]))
	for lado: float in [-1.0, 1.0]:
		c.fachada(false, lado * 2.5, -2.4, 2.4, lado, "concreto", cor, "reboco", cor, _vaos([c.vao(0.0, 0.8, 4.2, 5.4, "janela")]))
	c.caixa(c.dentro, "concreto", Vector3(0.0, -0.08, 0.0), Vector3(4.8, 0.08, 4.8))
	c.colisao(Vector3(0.0, -0.1, 0.0), Vector3(5.0, 0.2, 5.0))
	c.caixa(c.dentro, "reboco", Vector3.ZERO, Vector3(2.3, topo - 0.2, 2.3), Color(0.7, 0.72, 0.68), true)
	_caracol(c, Vector3.ZERO, 4.8, 1.25, lances, "concreto")
	_laje_furada(c, Rect2(-3.9, -3.9, 7.8, 7.8), topo, _boca(Vector3.ZERO, 4.8, 1.25, lances), "concreto")
	# A sala de cima.
	c.base = Vector3.UP * topo
	c.pe_direito = 2.7
	for lado: float in [-1.0, 1.0]:
		c.fachada(true, lado * 3.8, -3.9, 3.9, lado, "concreto", cor, "reboco", cor, _vaos([c.vao(0.0, 6.8, 0.9, 2.3, "vitrine")]))
		c.fachada(false, lado * 3.8, -3.7, 3.7, lado, "concreto", cor, "reboco", cor, _vaos([c.vao(0.0, 6.6, 0.9, 2.3, "vitrine")]))
	c.caixa(c.fora, "concreto", Vector3(0.0, 2.7, 0.0), Vector3(8.6, 0.25, 8.6), Color(0.8, 0.8, 0.8), true)
	_pau(c, Vector3(2.0, 2.9, 2.0), Vector3(2.0, 7.4, 2.0), 0.05, "metal_escuro")
	_pau(c, Vector3(1.3, 6.4, 2.0), Vector3(2.7, 6.4, 2.0), 0.02, "metal_escuro")
	c.caixa(c.dentro, "metal", Vector3(-3.2, 0.0, 0.6), Vector3(0.8, 0.85, 5.0), Color(0.6, 0.65, 0.6), true, 0.02)
	for vez: int in 5:
		c.caixa(c.dentro, "metal_escuro", Vector3(-3.35, 0.85, -1.4 + vez * 0.95), Vector3(0.4, 0.34, 0.6), BRANCO, false, 0.02)
	c.guarda("arquivo", GAVETA, Vector3(3.3, 0.0, 2.4), -PI * 0.5, Vector3(0.9, 1.0, 0.55), "metal", "escritorio")
	c.guarda("caixote", TAMPA, Vector3(0.6, 0.0, 0.0), 0.0, Vector3(1.1, 0.6, 0.6), "tinta_porta", "militar")
	c.guarda("caixamunicao", TAMPA, Vector3(-0.7, 0.0, 0.3), 0.4, Vector3(0.7, 0.4, 0.45), "tinta_porta", "municao")
	c.toca(Vector3(-2.2, 0.0, 3.0))
	c.base = Vector3.ZERO
	c.cobrir(-4.3, 4.3, -4.3, 4.3)
	c.dados.teto = topo + 2.7
	c.dados.morto = 0.8
	c.toca(Vector3(1.9, 0.0, 1.9))
	c.volume_longe(5.2, 0.0, topo, 5.2, Color(0.42, 0.42, 0.39), 0)
	c.volume_longe(7.8, topo, topo + 2.7, 7.8, Color(0.42, 0.42, 0.39), 1)
	c.volume_longe(8.6, topo + 2.7, topo + 2.95, 8.6, Color(0.36, 0.36, 0.35), 0)
	c.terminar(nome)


## Posto de vigia sobre quatro pernas, com escada de um lance.
func _torre_vigia(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(3.4, 3.4)
	var alto: float = 3.4
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			c.caixa(c.fora, "madeira_velha", Vector3(x, -0.3, z), Vector3(0.18, alto + 2.6, 0.18), BRANCO)
			c.colisao(Vector3(x, 1.6, z), Vector3(0.2, 3.4, 0.2))
	for lado: float in [-1.4, 1.4]:
		_pau(c, Vector3(-1.4, 0.2, lado), Vector3(1.4, alto - 0.3, lado), 0.05)
	c.caixa(c.fora, "tabuas", Vector3(0.0, alto - 0.14, 0.0), Vector3(3.2, 0.14, 3.2), TABUA, true)
	c.caixa(c.fora, "tabuas", Vector3(0.0, alto, -1.5), Vector3(3.2, 1.0, 0.08), TABUA, true)
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.fora, "tabuas", Vector3(lado * 1.5, alto, 0.0), Vector3(0.08, 1.0, 3.1), TABUA, true)
		c.caixa(c.fora, "tabuas", Vector3(lado * 1.1, alto, 1.5), Vector3(0.9, 1.0, 0.08), TABUA, true)
	# Subida pela frente.
	var degraus: int = 13
	var corrida: float = 4.4
	for degrau: int in degraus:
		c.caixa(c.fora, "tabuas", Vector3(0.0, (degrau + 1) * alto / degraus - 0.05, 1.6 + corrida * (1.0 - (degrau + 0.5) / degraus)), Vector3(1.2, 0.05, corrida / degraus + 0.04), TABUA)
	for lado: float in [-0.6, 0.6]:
		_pau(c, Vector3(lado, -0.1, 1.6 + corrida), Vector3(lado, alto, 1.6), 0.06)
	var normal: Vector3 = Vector3(0.0, corrida, alto).normalized()
	c.colisao(Vector3(0.0, alto * 0.5, 1.6 + corrida * 0.5) - normal * 0.1, Vector3(1.2, 0.2, Vector2(corrida, alto).length()), 0.0, atan2(alto, corrida))
	c.telhado(3.2, 3.2, alto + 2.2, 0.6, "tabuas", TABUA, "chapa", 0.3)
	c.guarda("caixamunicao", TAMPA, Vector3(-0.9, alto, -1.1), 0.0, Vector3(0.7, 0.4, 0.45), "tinta_porta", "municao")
	c.solto(Vector3(0.9, alto + 0.002, -0.9), "militar", 0.5)
	c.cobrir(-1.8, 1.8, -1.8, 1.8)
	c.dados.teto = alto + 2.2
	c.dados.morto = 0.25
	c.toca(Vector3(0.0, 0.0, 0.0))
	c.volume_longe(3.2, alto - 0.1, alto + 1.0, 3.2, Color(0.27, 0.22, 0.18), 0)
	c.telhado_longe(3.2, 3.2, alto + 2.2, 0.6, Color(0.24, 0.17, 0.13), 0.3)
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			c.volume_longe(0.2, 0.0, alto + 2.2, 0.2, Color(0.2, 0.16, 0.13), 0, Vector2(x, z))
	c.terminar(nome)


## Barraca grande de lona, com macas e caixotes.
func _barraca_militar(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(6.0, 9.0)
	c.saqueado = 0.2
	var perfil: Array[Vector2] = [Vector2(-3.0, 0.0), Vector2(-2.7, 1.5), Vector2(0.0, 2.9), Vector2(2.7, 1.5), Vector2(3.0, 0.0)]
	var lapis: SurfaceTool = c._lapis(c.fora, "miudezas")
	for vez: int in 4:
		var normal: Vector3 = Vector3(-(perfil[vez + 1].y - perfil[vez].y), perfil[vez + 1].x - perfil[vez].x, 0.0).normalized()
		for lado: float in [1.0, -1.0]:
			var p: Array[Vector3] = []
			for canto: Vector2 in [Vector2(vez, -4.5), Vector2(vez + 1, -4.5), Vector2(vez + 1, 4.5), Vector2(vez, 4.5)]:
				p.append(Vector3(perfil[int(canto.x)].x, perfil[int(canto.x)].y, canto.y) - normal * (0.0 if lado > 0.0 else 0.02))
			lapis.set_color(LONA * (0.85 if lado > 0.0 else 0.5))
			PecaMalha.quadro(lapis, p, [normal * lado, normal * lado, normal * lado, normal * lado], p[0] - normal * lado)
	for ponta: float in [-4.5, 4.5]:
		for lado: float in [-1.0, 1.0]:
			for avesso: float in [1.0, -1.0]:
				var olha: Vector3 = Vector3.BACK * avesso
				lapis.set_color(LONA * 0.7)
				var beira: Array[Vector3] = [Vector3(lado * 3.0, 0.0, ponta), Vector3(lado * 0.8, 0.0, ponta), Vector3(lado * 0.8, 2.48, ponta), Vector3(lado * 2.7, 1.5, ponta)]
				PecaMalha.quadro(lapis, beira, [olha, olha, olha, olha], beira[0] - olha)
			c.colisao(Vector3(lado * 1.9, 1.2, ponta), Vector3(2.2, 2.4, 0.1))
			_pau(c, Vector3(lado * 0.8, 0.0, ponta), Vector3(lado * 0.8, 2.48, ponta), 0.03, "metal_escuro")
	for lado: float in [-1.0, 1.0]:
		c.colisao(Vector3(lado * 2.85, 1.0, 0.0), Vector3(0.2, 2.0, 9.0))
		for vez: int in 3:
			var z: float = -3.2 + vez * 2.5
			c.caixa(c.dentro, "lencol", Vector3(lado * 1.95, 0.34, z), Vector3(0.78, 0.09, 1.95), Color(0.5, 0.52, 0.4), false, 0.03)
			for x: float in [-0.36, 0.36]:
				_pau(c, Vector3(lado * 1.95 + x, 0.0, z - 0.8), Vector3(lado * 1.95 + x, 0.36, z - 0.8), 0.02, "metal_escuro")
				_pau(c, Vector3(lado * 1.95 + x, 0.0, z + 0.8), Vector3(lado * 1.95 + x, 0.36, z + 0.8), 0.02, "metal_escuro")
			c.colisao(Vector3(lado * 1.95, 0.22, z), Vector3(0.8, 0.44, 1.95))
	c.cobrir(-2.8, 2.8, -4.5, 4.5)
	c.dados.teto = 2.4
	c.dados.morto = 0.6
	c.guarda("maca", TAMPA, Vector3(0.0, 0.0, -3.9), 0.0, Vector3(1.0, 0.5, 0.5), "plastico", "farmacia")
	c.guarda("caixote", TAMPA, Vector3(2.0, 0.0, 3.7), -PI * 0.5, Vector3(1.0, 0.55, 0.6), "tinta_porta", "militar")
	c.solto(Vector3(-1.0, 0.002, 1.0), "militar", 0.4)
	_mancha(c, 0.2, 0.6, 1.6)
	c.toca(Vector3(0.0, 0.0, 1.8))
	c.toca(Vector3(0.0, 0.0, -1.6))
	c.volume_longe(5.8, 0.0, 1.6, 9.0, LONA * 0.8, 0)
	c.volume_longe(3.0, 1.6, 2.6, 9.0, LONA * 0.75, 0)
	c.terminar(nome)


# ---------------------------------------------------------------- castelo

## Um pano de muralha caído aos pedaços, com ameias onde ainda está inteiro. altos: altura a cada 2 m.
func _muralha(c: ConstrutorPredio, a: Vector3, b: Vector3, altos: Array[float], grossa: float = 1.3) -> void:
	var rumo: Vector3 = (b - a).normalized()
	var passo: float = a.distance_to(b) / altos.size()
	for vez: int in altos.size():
		var alto: float = altos[vez]
		if alto <= 0.0:
			continue
		var onde: Vector3 = a + rumo * passo * (vez + 0.5) + Vector3.DOWN * 0.6
		var tam: Vector3 = rumo.abs() * (passo + 0.02) + Vector3(absf(rumo.z), 0.0, absf(rumo.x)) * grossa
		var claro: float = _sorte.randf_range(0.82, 1.12)
		c.caixa(c.fora, PEDRA, onde, tam + Vector3.UP * (alto + 0.6), Color(claro, claro, claro * 0.97), true, 0.05)
		if alto > 5.4:
			c.caixa(c.fora, PEDRA, onde - rumo * passo * 0.25 + Vector3.UP * (alto + 0.6), rumo.abs() * passo * 0.5 + Vector3(absf(rumo.z), 0.0, absf(rumo.x)) * 0.5 + Vector3.UP * 0.9, Color(claro, claro, claro))


func _ruinas(c: ConstrutorPredio, centro: Vector3, raio: float, quantas: int) -> void:
	for vez: int in quantas:
		var onde: Vector3 = centro + Vector3(_sorte.randf_range(-raio, raio), -0.15, _sorte.randf_range(-raio, raio))
		var lado: float = _sorte.randf_range(0.35, 1.0)
		c.caixa(c.fora, PEDRA, onde, Vector3(lado, lado * _sorte.randf_range(0.5, 0.9), lado * _sorte.randf_range(0.7, 1.2)), Color(0.9, 0.9, 0.87), lado > 0.6, 0.08)


## Ruínas no alto do morro: muralhas, portão em arco, a torre inteira que se sobe e a outra partida.
func _castelo(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(38.0, 34.0)
	c.saqueado = 0.1
	var m: Vector2 = Vector2(17.0, 15.0)
	# Frente, com o portão no meio.
	_muralha(c, Vector3(-m.x, 0.0, m.y), Vector3(-3.0, 0.0, m.y), [5.6, 5.8, 5.6, 4.6, 5.7, 5.8, 5.8] as Array[float])
	_muralha(c, Vector3(3.0, 0.0, m.y), Vector3(m.x, 0.0, m.y), [5.8, 5.8, 5.0, 3.2, 1.6, 2.4, 4.4] as Array[float])
	_muralha(c, Vector3(-m.x, 0.0, -m.y), Vector3(m.x, 0.0, -m.y), [5.8, 5.7, 5.8, 5.6, 5.2, 3.4, 1.2, 0.5, 0.0, 1.0, 3.0, 5.6, 5.8, 5.6, 5.8, 5.7, 5.8] as Array[float])
	_muralha(c, Vector3(-m.x, 0.0, -m.y), Vector3(-m.x, 0.0, m.y), [5.8, 5.8, 5.7, 5.8, 5.0, 4.0, 5.6, 5.8, 5.8, 5.6, 5.8, 5.7, 5.8, 5.6, 5.8] as Array[float])
	_muralha(c, Vector3(m.x, 0.0, -m.y), Vector3(m.x, 0.0, m.y), [5.8, 5.8, 5.7, 4.6, 2.6, 1.0, 0.4, 0.0, 0.6, 2.2, 4.0, 5.6, 5.8, 5.7, 5.8] as Array[float])
	# Portão: dois pilares, o arco e o passadiço em cima.
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.fora, PEDRA, Vector3(lado * 2.7, -0.6, m.y), Vector3(1.6, 7.2, 2.4), Color(1.0, 1.0, 0.97), true, 0.05)
	for vez: int in 7:
		var giro: float = PI * (vez + 0.5) / 7.0
		var onde: Vector3 = Vector3(cos(giro) * 2.05, 2.7 + sin(giro) * 1.5, m.y)
		c.caixa(c.fora, PEDRA, onde - Vector3.UP * 0.35, Vector3(0.8, 0.75, 2.3), Color(0.92, 0.92, 0.9), false, 0.06)
	c.caixa(c.fora, PEDRA, Vector3(0.0, 4.4, m.y), Vector3(4.0, 2.2, 2.3), Color(0.98, 0.98, 0.95), true, 0.04)
	for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		c.caixa(c.fora, PEDRA, Vector3(x, 6.6, m.y + 0.9), Vector3(0.8, 0.9, 0.5), Color(0.95, 0.95, 0.92))
	# Torre inteira no canto do fundo, à esquerda; a escada gira em volta do miolo.
	var torre: Vector3 = Vector3(-m.x + 3.0, 0.0, -m.y + 3.0)
	var lances: int = 6
	var topo: float = LANCE * lances
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.fora, PEDRA, torre + Vector3(0.0, -0.6, lado * 2.95) if lado < 0.0 else torre + Vector3(1.275, -0.6, 2.95), Vector3(6.9 if lado < 0.0 else 4.35, topo + 0.6, 1.0), BRANCO, true)
		c.caixa(c.fora, PEDRA, torre + Vector3(lado * 2.95, -0.6, 0.0), Vector3(1.0, topo + 0.6, 4.9), BRANCO, true)
	c.caixa(c.fora, PEDRA, torre + Vector3(-2.725, -0.6, 2.95), Vector3(1.45, topo + 0.6, 1.0), BRANCO, true)
	c.caixa(c.fora, PEDRA, torre + Vector3(-1.45, 2.3, 2.95), Vector3(1.12, topo - 2.3, 1.0), BRANCO, true)
	c.caixa(c.dentro, PEDRA, torre + Vector3.UP * -0.1, Vector3(4.9, 0.12, 4.9), Color(0.7, 0.7, 0.68), true)
	c.caixa(c.dentro, PEDRA, torre, Vector3(2.7, topo - 0.2, 2.7), Color(0.8, 0.8, 0.78), true)
	_caracol(c, torre, 4.9, 1.1, lances, PEDRA, Color(0.85, 0.85, 0.82))
	var beira: Rect2 = Rect2(torre.x - 3.45, torre.z - 3.45, 6.9, 6.9)
	_laje_furada(c, beira, topo, _boca(torre, 4.9, 1.1, lances), PEDRA)
	for vez: int in 4:
		for passo: int in 5:
			var ao_longo: float = -2.76 + passo * 1.38
			var onde: Vector3 = [Vector3(ao_longo, 0, 3.2), Vector3(ao_longo, 0, -3.2), Vector3(3.2, 0, ao_longo), Vector3(-3.2, 0, ao_longo)][vez]
			c.caixa(c.fora, PEDRA, torre + onde + Vector3.UP * topo, Vector3(1.4 if vez < 2 else 0.5, 1.35 if passo % 2 == 0 else 0.75, 0.5 if vez < 2 else 1.4), Color(0.95, 0.95, 0.92), true)
	# Torre partida no canto da frente, à direita.
	var outra: Vector3 = Vector3(m.x - 2.6, -0.6, m.y - 2.6)
	c.caixa(c.fora, PEDRA, outra + Vector3(2.6, 0.0, 0.0), Vector3(1.0, 8.2, 6.2), BRANCO, true)
	c.caixa(c.fora, PEDRA, outra + Vector3(0.0, 0.0, 2.6), Vector3(4.2, 6.6, 1.0), BRANCO, true)
	c.caixa(c.fora, PEDRA, outra + Vector3(1.4, 0.0, -2.6), Vector3(1.6, 4.4, 1.0), BRANCO, true)
	c.caixa(c.fora, PEDRA, outra + Vector3(-2.6, 0.0, 1.5), Vector3(1.0, 3.2, 2.2), BRANCO, true)
	_ruinas(c, Vector3(m.x - 4.0, 0.0, 3.0), 4.5, 26)
	_ruinas(c, Vector3(1.0, 0.0, -m.y + 1.0), 4.0, 20)
	_ruinas(c, Vector3(8.0, 0.0, m.y - 2.0), 3.0, 12)
	# O salão sem teto, encostado no muro da direita ao fundo.
	_muralha(c, Vector3(4.0, 0.0, -m.y + 0.6), Vector3(4.0, 0.0, -4.0), [4.4, 4.0, 0.0, 2.6, 3.4] as Array[float], 0.8)
	_muralha(c, Vector3(4.0, 0.0, -4.0), Vector3(m.x - 0.6, 0.0, -4.0), [3.4, 2.2, 0.0, 1.4, 3.0, 3.6] as Array[float], 0.8)
	c.caixa(c.dentro, PEDRA, Vector3(10.4, -0.1, -9.2), Vector3(12.0, 0.12, 10.0), Color(0.62, 0.62, 0.6), true)
	# Alguém acampou aqui.
	_fogueira(c, 9.0, -8.6)
	_tronco(c, Vector3(7.0, 0.2, -9.6), Vector3(7.4, 0.2, -7.4), 0.2)
	c.caixa(c.dentro, "lencol", Vector3(12.6, 0.02, -10.6), Vector3(0.8, 0.08, 1.9), Color(0.36, 0.3, 0.26), false, 0.03)
	c.guarda("bau", TAMPA, Vector3(14.6, 0.0, -13.2), 0.0, Vector3(1.1, 0.55, 0.6), "madeira_velha", "raro")
	c.guarda("mala", TAMPA, Vector3(13.8, 0.02, -9.2), -0.6, Vector3(0.7, 0.3, 0.45), "tinta_porta", "acampamento")
	c.guarda("caixote", TAMPA, Vector3(torre.x + 0.4, topo, torre.z), 0.3, Vector3(1.0, 0.55, 0.55), "tinta_porta", "militar")
	c.guarda("caixamunicao", TAMPA, Vector3(torre.x - 0.6, topo, torre.z + 0.7), 0.0, Vector3(0.6, 0.35, 0.4), "tinta_porta", "caca")
	c.solto(Vector3(-9.0, 0.002, 6.0), "rastro", 0.7)
	c.cobrir(torre.x - 3.4, torre.x + 3.4, torre.z - 3.4, torre.z + 3.4)
	c.dados.teto = topo - 0.2
	c.dados.morto = 0.6
	for onde: Vector3 in [Vector3(0.0, 0.0, 6.0), Vector3(-8.0, 0.0, 2.0), Vector3(10.0, 0.0, -6.0), Vector3(6.0, 0.0, 8.0), torre + Vector3(1.9, 0.0, 1.9)]:
		c.toca(onde)
	var longe: Color = Color(0.25, 0.24, 0.22)
	c.volume_longe(6.9, 0.0, topo + 1.0, 6.9, longe, 0, Vector2(torre.x, torre.z))
	c.volume_longe(5.0, 0.0, 6.6, 5.4, longe, 0, Vector2(outra.x + 0.6, outra.z))
	c.volume_longe(6.6, 0.0, 6.8, 2.4, longe, 0, Vector2(0.0, m.y))
	c.volume_longe(13.0, 0.0, 5.4, 1.3, longe, 0, Vector2(-10.0, m.y))
	c.volume_longe(5.0, 0.0, 5.0, 1.3, longe, 0, Vector2(6.0, m.y))
	c.volume_longe(1.3, 0.0, 5.6, 30.0, longe, 0, Vector2(-m.x, 0.0))
	c.volume_longe(14.0, 0.0, 5.0, 1.3, longe, 0, Vector2(-10.0, -m.y))
	c.volume_longe(12.0, 0.0, 5.4, 1.3, longe, 0, Vector2(11.0, -m.y))
	c.volume_longe(1.3, 0.0, 5.2, 9.0, longe, 0, Vector2(m.x, -10.5))
	c.volume_longe(1.3, 0.0, 5.2, 8.0, longe, 0, Vector2(m.x, 11.0))
	c.terminar(nome)


# ---------------------------------------------------------------- farol

## Farol branco e vermelho: entra-se por baixo e sobe-se até a sacada.
func _farol(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(8.0, 8.0)
	var lances: int = 9
	var topo: float = LANCE * lances
	var cal: Color = Color(1.25, 1.24, 1.2)
	c.pe_direito = topo
	c.saqueado = 0.1
	var faixas: int = 6
	for faixa: int in faixas:
		var y0: float = faixa * topo / faixas
		var y1: float = (faixa + 1) * topo / faixas
		var raio: Callable = func(y: float) -> float: return lerpf(3.95, 3.5, y / topo)
		if faixa == 0:
			# O vão da porta: um painel a menos até 2,3 m.
			_casca_redonda(c, "reboco", -0.4, 2.3, 3.98, raio.call(2.3), cal, 16, [0] as Array[int])
			_casca_redonda(c, "reboco", 2.3, y1, raio.call(2.3), raio.call(y1), cal, 16)
			continue
		_casca_redonda(c, "reboco", y0, y1, raio.call(y0), raio.call(y1), cal if faixa % 2 == 0 else Color(0.95, 0.2, 0.14), 16)
	# Dentro, um poço quadrado.
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.dentro, "reboco", Vector3(lado * 2.45, 0.0, 0.0), Vector3(0.1, topo - 0.2, 5.0), Color(0.75, 0.75, 0.7))
		c.colisao(Vector3(lado * 2.9, topo * 0.5, 0.0), Vector3(1.0, topo, 5.0))
	c.caixa(c.dentro, "reboco", Vector3(0.0, 0.0, -2.45), Vector3(4.8, topo - 0.2, 0.1), Color(0.75, 0.75, 0.7))
	c.colisao(Vector3(0.0, topo * 0.5, -2.9), Vector3(5.0, topo, 1.0))
	# Parede da frente, com o corredor curto da porta atravessando a casca.
	for lado: float in [-1.0, 1.0]:
		c.caixa(c.dentro, "reboco", Vector3(lado * 1.55, 0.0, 2.45), Vector3(1.9, topo - 0.2, 0.1), Color(0.75, 0.75, 0.7))
		c.caixa(c.dentro, "reboco", Vector3(lado * 0.69, 0.0, 3.0), Vector3(0.16, 2.3, 1.1), Color(0.75, 0.75, 0.7))
		c.colisao(Vector3(lado * 1.57, topo * 0.5, 2.95), Vector3(1.86, topo, 1.1))
	c.caixa(c.dentro, "reboco", Vector3(0.0, 2.2, 2.45), Vector3(1.4, topo - 2.4, 0.1), Color(0.75, 0.75, 0.7))
	c.caixa(c.dentro, "reboco", Vector3(0.0, 2.2, 3.0), Vector3(1.4, 0.12, 1.1), Color(0.75, 0.75, 0.7))
	c.colisao(Vector3(0.0, 2.2 + (topo - 2.2) * 0.5, 2.95), Vector3(1.4, topo - 2.2, 1.1))
	c.peca(&"porta", Vector3(-0.54, 0.0, 3.4), 0.0, {"material": "tinta_porta"})
	for lado: float in [-0.6, 0.6]:
		c.caixa(c.fora, "madeira_velha", Vector3(lado, 0.0, 3.45), Vector3(0.1, 2.2, 0.8))
	c.caixa(c.fora, "madeira_velha", Vector3(0.0, 2.14, 3.45), Vector3(1.3, 0.1, 0.84))
	for faixa: int in 3:
		for lado: float in [-1.0, 1.0]:
			c.placa(c.fora, "vidro_escuro", Vector3(lado * (3.93 - 0.032 * (3.0 + faixa * 4.4)), 3.0 + faixa * 4.4, 0.0), Vector3.FORWARD * lado, Vector3.UP, 0.5, 0.9)
	c.caixa(c.dentro, "concreto", Vector3(0.0, -0.08, 0.2), Vector3(4.8, 0.08, 6.6))
	c.colisao(Vector3(0.0, -0.1, 0.4), Vector3(5.0, 0.2, 7.0))
	c.caixa(c.dentro, "reboco", Vector3.ZERO, Vector3(2.6, topo - 0.2, 2.6), Color(0.66, 0.66, 0.62), true)
	_caracol(c, Vector3.ZERO, 4.8, 1.1, lances, "metal", Color(0.6, 0.62, 0.62))
	_laje_furada(c, Rect2(-4.3, -4.3, 8.6, 8.6), topo, _boca(Vector3.ZERO, 4.8, 1.1, lances), "concreto")
	_guarda_corpo(c, Rect2(-4.2, -4.2, 8.4, 8.4), topo)
	# A lanterna, em cima do miolo.
	c.caixa(c.fora, "reboco", Vector3(0.0, topo, 0.0), Vector3(2.4, 0.8, 2.4), cal, true, 0.05)
	_tubo(c, "vidro_escuro", Vector3(0.0, topo + 0.8, 0.0), Vector3(0.0, topo + 2.7, 0.0), 1.12, 1.12, BRANCO, 12)
	_tubo(c, "cromado", Vector3(0.0, topo + 0.9, 0.0), Vector3(0.0, topo + 2.3, 0.0), 1.13, 1.13, BRANCO, 3)
	for vez: int in 12:
		var giro: float = vez * TAU / 12.0
		var pe: Vector3 = Vector3(cos(giro) * 1.14, topo + 0.8, sin(giro) * 1.14)
		_pau(c, pe, pe + Vector3.UP * 1.9, 0.03, "metal_escuro")
	c.colisao(Vector3(0.0, topo + 1.8, 0.0), Vector3(2.1, 2.0, 2.1))
	_tubo(c, "metal", Vector3(0.0, topo + 2.7, 0.0), Vector3(0.0, topo + 4.1, 0.0), 1.45, 0.1, Color(0.95, 0.2, 0.14), 16)
	_pau(c, Vector3(0.0, topo + 4.0, 0.0), Vector3(0.0, topo + 5.4, 0.0), 0.03, "metal_escuro")
	c.guarda("caixote", TAMPA, Vector3(3.5, topo, 3.4), -0.4, Vector3(0.9, 0.5, 0.5), "madeira_velha", "raro")
	c.guarda("caixaferramentas", TAMPA, Vector3(1.5, 0.0, 1.9), PI, Vector3(0.6, 0.35, 0.4), "metal", "oficina")
	c.solto(Vector3(-3.5, topo + 0.002, 3.5), "caca", 0.6)
	c.cobrir(-3.4, 3.4, -3.4, 3.4)
	c.dados.teto = topo - 0.2
	c.dados.morto = 0.6
	c.toca(Vector3(1.6, 0.0, 1.9))
	for faixa: int in faixas:
		c.volume_longe(6.6, faixa * topo / faixas, (faixa + 1) * topo / faixas, 6.6, Color(0.62, 0.61, 0.58) if faixa % 2 == 0 else Color(0.42, 0.08, 0.05), 0)
	c.volume_longe(8.6, topo - 0.2, topo + 0.1, 8.6, Color(0.4, 0.4, 0.39), 0)
	c.volume_longe(2.4, topo, topo + 2.7, 2.4, Color(0.16, 0.18, 0.2), 0)
	c.volume_longe(1.7, topo + 2.7, topo + 3.7, 1.7, Color(0.42, 0.08, 0.05), 0)
	c.terminar(nome)


# ---------------------------------------------------------------- trem

## Estação pequena, com a plataforma e a cobertura para o lado dos trilhos (+Z).
func _estacao(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(20.0, 14.0)
	c.base = Vector3(0.0, 0.0, -2.6)
	c.pe_direito = 3.4
	c.saqueado = 0.3
	var claro: Color = Color(0.8, 0.77, 0.68)
	c.fachada(true, 3.9, -10.0, 10.0, 1.0, "tijolo", BRANCO, "reboco", claro, _vaos([_porta(-3.0), _porta(3.0), c.janela(-7.4, 1.5), c.janela(0.0, 1.8), c.janela(7.6, 1.5, true)]))
	c.fachada(true, -3.9, -10.0, 10.0, -1.0, "tijolo", BRANCO, "reboco", claro, _vaos([_porta(0.0), c.janela(-6.0, 1.5, true), c.janela(5.6, 1.5)]))
	c.fachada(false, -9.9, -3.8, 3.8, -1.0, "tijolo", BRANCO, "reboco", claro, _vaos([c.janela(0.0, 1.4)]))
	c.fachada(false, 9.9, -3.8, 3.8, 1.0, "tijolo", BRANCO, "reboco", claro)
	c.divisoria(false, 5.0, -3.8, 3.8, "reboco", claro, _vaos([_porta(-1.6)]))
	c.divisoria(false, -5.2, -3.8, 3.8, "reboco", claro, _vaos([_porta(1.0)]))
	c.piso(-9.8, 9.8, -3.8, 3.8, "ladrilho", BRANCO, "tabuas", Color(0.6, 0.56, 0.5))
	c.cobrir(-10.0, 10.0, -4.0, 8.4)
	c.dados.teto = 3.4
	c.dados.morto = 0.6
	# Sala de espera.
	for x: float in [-2.6, 0.0, 2.6]:
		c.caixa(c.dentro, "madeira_velha", Vector3(x, 0.42, -0.4), Vector3(1.9, 0.06, 0.5), BRANCO)
		c.caixa(c.dentro, "madeira_velha", Vector3(x, 0.48, -0.66), Vector3(1.9, 0.5, 0.05), BRANCO)
		c.caixa(c.dentro, "metal_escuro", Vector3(x, 0.0, -0.4), Vector3(1.6, 0.42, 0.3), BRANCO)
		c.colisao(Vector3(x, 0.45, -0.45), Vector3(1.9, 0.9, 0.55))
	# Bilheteria e depósito.
	c.caixa(c.dentro, "madeira_velha", Vector3(6.4, 0.0, 1.4), Vector3(2.4, 1.0, 0.6), BRANCO, true, 0.01)
	c.guarda("registradora", GAVETA, Vector3(6.2, 1.0, 1.4), PI, Vector3(0.45, 0.25, 0.4), "metal", "caixa")
	c.guarda("arquivo", GAVETA, Vector3(9.4, 0.0, 2.6), -PI * 0.5, Vector3(0.9, 1.3, 0.55), "metal", "escritorio")
	c.guarda("cofre", PORTA, Vector3(9.4, 0.0, -2.9), -PI * 0.5, Vector3(0.7, 1.0, 0.6), "metal_escuro", "raro")
	c.guarda("escaninho", PORTA, Vector3(-9.4, 0.0, -2.2), PI * 0.5, Vector3(1.6, 1.9, 0.5), "metal", "roupas")
	_mercadoria(c, Vector3(-7.0, 0.0, -3.4), 0.0, 0.4)
	_mercadoria(c, Vector3(-8.1, 0.0, -3.4), 0.0, 0.4)
	c.guarda("mala", TAMPA, Vector3(-1.0, 0.0, 2.9), PI, Vector3(0.7, 0.3, 0.45), "borracha", "roupas")
	c.guarda("caixaferramentas", TAMPA, Vector3(-6.0, 0.0, 3.2), PI, Vector3(0.7, 0.35, 0.4), "metal", "oficina")
	_entulho(c, -4.4, 4.4, 0.6, 3.4, 14)
	_mancha(c, 1.6, 1.6, 1.5)
	# Plataforma e a cobertura sobre ela.
	c.caixa(c.fora, "concreto", Vector3(0.0, -0.6, 6.1), Vector3(26.0, 0.6, 4.3), Color(0.8, 0.8, 0.78), true)
	c.caixa(c.fora, "faixa", Vector3(0.0, 0.002, 7.9), Vector3(26.0, 0.004, 0.14), Color(0.9, 0.75, 0.2))
	for x: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		c.caixa(c.fora, "madeira_velha", Vector3(x, 0.0, 7.2), Vector3(0.18, 2.9, 0.18), BRANCO, true)
		_pau(c, Vector3(x, 2.2, 7.2), Vector3(x, 2.9, 6.4), 0.05)
	c.caixa(c.fora, "madeira_velha", Vector3(0.0, 2.9, 7.2), Vector3(20.0, 0.18, 0.18))
	for lado: float in [1.0, -1.0]:
		var ladeira: Vector3 = Vector3(0.0, 0.45, -4.8).normalized()
		c.placa(c.fora, "telha" if lado > 0.0 else "tabuas", Vector3(0.0, 3.28 + lado * 0.03, 6.1), Vector3.RIGHT * lado, ladeira, 21.0, 4.9)
	c.telhado(20.0, 8.0, 3.4, 2.2, "tijolo", BRANCO, "telha", 0.5)
	c.caixa(c.fora, "tinta_porta", Vector3(0.0, 2.5, 7.36), Vector3(5.4, 0.6, 0.06))
	c.letreiro("ESTAÇÃO VELHA", Vector3(0.0, 2.8, 7.41), 0.0, 0.4, Color(0.85, 0.84, 0.76))
	for onde: Vector3 in [Vector3(0.0, 0.0, 1.6), Vector3(7.0, 0.0, -1.6), Vector3(-7.4, 0.0, 0.6)]:
		c.toca(onde)
	c.base = Vector3.ZERO
	c.volume_longe(20.0, 0.0, 3.4, 8.0, Color(0.36, 0.2, 0.15), 1, Vector2(0.0, -2.6))
	c.volume_longe(20.0, 3.0, 3.2, 4.8, Color(0.3, 0.17, 0.12), 0, Vector2(0.0, 3.6))
	c.volume_longe(20.6, 3.4, 4.6, 5.4, Color(0.3, 0.16, 0.12), 0, Vector2(0.0, -2.6))
	c.volume_longe(20.6, 4.6, 5.4, 2.4, Color(0.3, 0.16, 0.12), 0, Vector2(0.0, -2.6))
	c.terminar(nome)


## Rodas e chassi de um vagão, ao longo de x.
func _truque(c: ConstrutorPredio, comprido: float) -> void:
	c.caixa(c.fora, "metal_escuro", Vector3(0.0, 0.92, 0.0), Vector3(comprido, 0.22, 2.2))
	for ponta: float in [-1.0, 1.0]:
		for eixo: float in [-0.85, 0.85]:
			var x: float = ponta * (comprido * 0.5 - 1.9) + eixo
			for lado: float in [-1.0, 1.0]:
				_tubo(c, "metal_escuro", Vector3(x, 0.46, lado * 0.66), Vector3(x, 0.46, lado * 0.82), 0.44, 0.44, Color(1.3, 1.0, 0.8), 14)
				_tubo(c, "metal_escuro", Vector3(x, 0.46, lado * 0.82), Vector3(x, 0.46, lado * 0.84), 0.44, 0.1, Color(1.3, 1.0, 0.8), 14)
			_pau(c, Vector3(x, 0.46, -0.7), Vector3(x, 0.46, 0.7), 0.07, "metal_escuro")
		for lado: float in [-1.0, 1.0]:
			c.caixa(c.fora, "metal_escuro", Vector3(ponta * (comprido * 0.5 - 1.9), 0.4, lado * 0.95), Vector3(2.4, 0.26, 0.12))
		_pau(c, Vector3(ponta * comprido * 0.5, 0.95, 0.0), Vector3(ponta * (comprido * 0.5 + 0.5), 0.95, 0.0), 0.1, "metal_escuro")
	c.colisao(Vector3(0.0, 0.5, 0.0), Vector3(comprido, 1.0, 2.3))


## Vagão fechado, com as portas corridas: serve de abrigo e guarda carga.
func _vagao(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(11.0, 3.0)
	c.saqueado = 0.2
	_truque(c, 11.0)
	var ferrugem: Color = Color(0.95, 0.5, 0.36)
	c.base = Vector3.UP * 1.14
	c.pe_direito = 2.5
	for lado: float in [-1.0, 1.0]:
		c.fachada(true, lado * 1.4, -5.5, 5.5, lado, "chapa", ferrugem, "tabuas", TABUA, _vaos([c.vao(0.0, 2.2, 0.0, 2.2)]))
		c.fachada(false, lado * 5.4, -1.3, 1.3, lado, "chapa", ferrugem, "tabuas", TABUA)
		c.caixa(c.fora, "chapa", Vector3(lado * 2.3, 0.05, lado * 1.54), Vector3(2.3, 2.2, 0.06), ferrugem * 0.85)
		for vez: int in 8:
			c.caixa(c.fora, "metal_escuro", Vector3(-5.2 + vez * 1.48 + (0.0 if vez < 4 else 0.05), 0.0, lado * 1.51), Vector3(0.07, 2.5, 0.05), Color(1.2, 0.8, 0.6))
	c.caixa(c.fora, "tabuas", Vector3(0.0, -0.1, 0.0), Vector3(10.8, 0.12, 2.8), TABUA * 0.8, true)
	c.caixa(c.fora, "chapa", Vector3(0.0, 2.5, 0.0), Vector3(11.2, 0.12, 3.1), ferrugem * 0.8, true)
	c.caixa(c.fora, "chapa", Vector3(0.0, 2.6, 0.0), Vector3(11.0, 0.16, 1.6), ferrugem * 0.8)
	c.guarda("caixote", TAMPA, Vector3(-4.6, 0.02, -0.6), PI * 0.5, Vector3(1.1, 0.6, 0.6), "madeira_velha", "deposito")
	c.guarda("caixote", TAMPA, Vector3(4.6, 0.02, 0.5), -PI * 0.5, Vector3(1.1, 0.6, 0.6), "madeira_velha", "deposito")
	c.guarda("bau", TAMPA, Vector3(4.6, 0.02, -0.8), -PI * 0.5, Vector3(0.9, 0.5, 0.5), "tinta_porta", "oficina")
	_fardo(c, Vector3(-3.2, 0.02, 0.8))
	_fardo(c, Vector3(-3.0, 0.52, 0.8), 0.0)
	c.solto(Vector3(2.4, 0.022, 0.3), "rastro", 0.6)
	c.toca(Vector3(-2.0, 0.0, 0.0))
	c.base = Vector3.ZERO
	# Caixotes fazem o degrau dos dois lados. Os trilhos deixam o vagão um palmo acima do chão.
	for lado: float in [-1.0, 1.0]:
		for degrau: int in 3:
			c.caixa(c.fora, "tabuas", Vector3(0.3, -0.45, lado * (1.85 + degrau * 0.6)), Vector3(1.6, 1.2 - degrau * 0.4, 0.6), TABUA * (1.0 - 0.1 * degrau))
		var normal: Vector3 = Vector3(0.0, 1.95, lado * 1.5).normalized()
		c.colisao(Vector3(0.3, 0.42, lado * 2.35) - normal * 0.1, Vector3(1.6, 0.2, 2.6), 0.0 if lado > 0.0 else PI, atan2(1.5, 1.95))
	c.cobrir(-5.5, 5.5, -1.5, 1.5)
	c.dados.teto = 3.6
	c.dados.morto = 0.45
	c.volume_longe(11.0, 0.95, 3.8, 3.0, Color(0.26, 0.12, 0.08), 0)
	c.volume_longe(9.0, 0.1, 0.95, 1.8, Color(0.05, 0.045, 0.04), 0)
	c.terminar(nome)


func _vagao_tanque(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(10.4, 3.0)
	_truque(c, 10.4)
	var cinza: Color = Color(0.75, 0.74, 0.7)
	for ponta: float in [-1.0, 1.0]:
		_tubo(c, "metal", Vector3(ponta * 4.4, 2.3, 0.0), Vector3(ponta * 4.95, 2.3, 0.0), 1.25, 0.5, cinza, 18, 3.0)
		_tubo(c, "metal", Vector3(ponta * 4.95, 2.3, 0.0), Vector3(ponta * 5.0, 2.3, 0.0), 0.5, 0.01, cinza, 18, 3.0)
	_tubo(c, "metal", Vector3(-4.4, 2.3, 0.0), Vector3(4.4, 2.3, 0.0), 1.25, 1.25, cinza, 18, 3.0)
	for x: float in [-3.0, 0.0, 3.0]:
		_tubo(c, "metal_escuro", Vector3(x - 0.06, 2.3, 0.0), Vector3(x + 0.06, 2.3, 0.0), 1.275, 1.275, BRANCO, 18)
	_tubo(c, "metal", Vector3(0.0, 3.4, 0.0), Vector3(0.0, 3.95, 0.0), 0.45, 0.45, cinza, 12)
	_tubo(c, "metal", Vector3(0.0, 3.95, 0.0), Vector3(0.0, 4.0, 0.0), 0.5, 0.02, cinza, 12)
	for lado: float in [-0.22, 0.22]:
		_pau(c, Vector3(1.0 + lado, 1.0, 1.32), Vector3(1.0 + lado, 3.3, 1.0), 0.025, "metal_escuro")
	for vez: int in 6:
		_pau(c, Vector3(0.78, 1.25 + vez * 0.38, 1.32 - vez * 0.045), Vector3(1.22, 1.25 + vez * 0.38, 1.32 - vez * 0.045), 0.018, "metal_escuro")
	c.colisao(Vector3(0.0, 2.3, 0.0), Vector3(9.8, 2.4, 2.3))
	c.volume_longe(9.8, 1.05, 3.5, 2.1, Color(0.36, 0.35, 0.33), 0)
	c.volume_longe(9.0, 0.1, 1.05, 1.8, Color(0.05, 0.045, 0.04), 0)
	c.terminar(nome)


# ---------------------------------------------------------------- mar

## Trapiche de madeira: começa na areia (-Z) e entra no mar. O tabuado fica na altura do piso.
func _trapiche(nome: String) -> void:
	var c: ConstrutorPredio = ConstrutorPredio.new(9.0, 40.0)
	var cinza: Color = Color(0.86, 0.82, 0.78)
	c.saqueado = 0.2
	for trecho: Rect2 in [Rect2(-1.4, -20.0, 2.8, 34.0), Rect2(-4.5, 14.0, 9.0, 6.0)]:
		var tabuas: int = int(trecho.size.y / 0.5)
		for vez: int in tabuas:
			if _sorte.randf() < 0.05:
				continue
			var claro: float = _sorte.randf_range(0.8, 1.15)
			c.caixa(c.fora, "tabuas", Vector3(trecho.get_center().x + _sorte.randf_range(-0.05, 0.05), -0.07, trecho.position.y + (vez + 0.5) * 0.5), Vector3(trecho.size.x, 0.06, 0.45), cinza * claro)
		c.colisao(Vector3(trecho.get_center().x, -0.12, trecho.get_center().y), Vector3(trecho.size.x, 0.22, trecho.size.y))
		for lado: float in [-1.0, 1.0]:
			c.caixa(c.fora, "madeira_velha", Vector3(trecho.get_center().x + lado * (trecho.size.x * 0.5 - 0.2), -0.3, trecho.get_center().y), Vector3(0.16, 0.22, trecho.size.y))
	for vez: int in 14:
		for lado: float in [-1.0, 1.0]:
			var x: float = lado * (1.35 if vez < 12 else 4.4)
			var z: float = -19.0 + vez * 2.9 if vez < 12 else 14.4 + (vez - 12) * 5.2
			_tubo(c, "casca", Vector3(x, -7.0, z), Vector3(x, 0.75 if vez % 2 == 0 else 0.1, z), 0.13, 0.12, Color(0.7, 0.66, 0.62), 7)
	# Corda de lado a lado; a parede invisível impede de cair no fundo.
	for lado: float in [-1.0, 1.0]:
		_corrimao(c, Vector3(lado * 1.38, 0.0, -16.0), Vector3(lado * 1.38, 0.0, 14.0), "madeira_velha", 0.8)
		c.colisao(Vector3(lado * 1.46, 1.3, -1.0), Vector3(0.1, 2.6, 30.0))
		_corrimao(c, Vector3(lado * 4.4, 0.0, 14.1), Vector3(lado * 4.4, 0.0, 19.9), "madeira_velha", 0.8)
		c.colisao(Vector3(lado * 4.48, 1.3, 17.0), Vector3(0.1, 2.6, 6.0))
		_corrimao(c, Vector3(lado * 1.4, 0.0, 14.1), Vector3(lado * 4.4, 0.0, 14.1), "madeira_velha", 0.8)
		c.colisao(Vector3(lado * 2.95, 1.3, 14.05), Vector3(3.1, 2.6, 0.1))
	_corrimao(c, Vector3(-4.4, 0.0, 19.9), Vector3(4.4, 0.0, 19.9), "madeira_velha", 0.8)
	c.colisao(Vector3(0.0, 1.3, 19.98), Vector3(9.0, 2.6, 0.1))
	c.guarda("caixote", TAMPA, Vector3(3.4, 0.0, 15.0), 0.2, Vector3(1.0, 0.55, 0.55), "madeira_velha", "despensa")
	c.guarda("bau", TAMPA, Vector3(-3.4, 0.0, 18.9), PI, Vector3(1.0, 0.5, 0.55), "tinta_porta", "deposito")
	for vez: int in 3:
		_tubo(c, "metal", Vector3(-3.6 + vez * 0.75, 0.0, 15.0), Vector3(-3.6 + vez * 0.75, 0.88, 15.0), 0.3, 0.3, Color(0.5, 0.62, 0.8), 10)
	c.colisao(Vector3(-2.85, 0.45, 15.0), Vector3(2.2, 0.9, 0.6))
	c.toca(Vector3(1.0, 0.0, 17.0))
	c.dados.morto = 0.5
	c.volume_longe(2.8, -0.3, 0.0, 34.0, Color(0.3, 0.27, 0.24), 0, Vector2(0.0, -3.0))
	c.volume_longe(9.0, -0.3, 0.0, 6.0, Color(0.3, 0.27, 0.24), 0, Vector2(0.0, 17.0))
	for z: float in [-10.0, 0.0, 10.0, 19.0]:
		for x: float in [-1.35, 1.35]:
			c.volume_longe(0.26, -7.0, 0.6, 0.26, Color(0.16, 0.13, 0.11), 0, Vector2(x, z))
	c.terminar(nome)
