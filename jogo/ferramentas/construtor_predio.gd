extends RefCounted
## Ferramentas para montar um prédio: paredes com portas e janelas, telhado, móveis e peças vivas.
## Só é usado por assar_predios.gd; não vai para o jogo.

const PASTA: String = "res://mundo/cidade/materiais/"
const COMUNS: String = "res://mundo/materiais/"
const E: float = 0.2
const X: Vector3 = Vector3.RIGHT

static var _moveis: Dictionary[StringName, Mesh] = {}

var dados: DadosPredio = DadosPredio.new()
var fora: Dictionary[String, SurfaceTool] = {}
var dentro: Dictionary[String, SurfaceTool] = {}
var longe: SurfaceTool = SurfaceTool.new()
## Tudo o que se monta fica deslocado por aqui: andares e alas.
var base: Vector3 = Vector3.ZERO
var pe_direito: float = 2.8
## O que se vê pela janela. O hospital, que por dentro é outra cena, usa o vidro escuro.
var vidro: String = "vidro_loja"
## Chance de cada móvel já estar vazio, além da sorte da tabela.
var saqueado: float = 0.0


func _init(largura: float, fundo: float) -> void:
	dados.medida = Vector2(largura, fundo)
	longe.begin(Mesh.PRIMITIVE_TRIANGLES)


static func material(nome: String) -> Material:
	if nome == "moveis":
		return load("res://mundo/cidade/modelos/moveis.tres")
	return load((PASTA if FileAccess.file_exists(PASTA + nome + ".tres") else COMUNS) + nome + ".tres")


func _lapis(grupo: Dictionary[String, SurfaceTool], nome: String) -> SurfaceTool:
	if not grupo.has(nome):
		var novo: SurfaceTool = SurfaceTool.new()
		novo.begin(Mesh.PRIMITIVE_TRIANGLES)
		grupo[nome] = novo
	return grupo[nome]


## Caixa apoiada em pos. Sem colisão quando solido é falso.
func caixa(grupo: Dictionary[String, SurfaceTool], tinta: String, pos: Vector3, tam: Vector3, cor: Color = Color.WHITE,
		solido: bool = false, chanfro: float = 0.0) -> void:
	var centro: Vector3 = base + pos + Vector3.UP * tam.y * 0.5
	var lapis: SurfaceTool = _lapis(grupo, tinta)
	lapis.set_color(cor)
	PecaMalha.caixa(lapis, centro, tam, chanfro)
	if solido:
		colisao(centro - base, tam)


func colisao(centro: Vector3, tam: Vector3, giro: float = 0.0, rampa: float = 0.0) -> void:
	dados.caixas.append_array([base + centro, tam, Vector3(rampa, giro, 0.0)])


## Um retângulo solto. direita × cima aponta para quem olha.
func placa(grupo: Dictionary[String, SurfaceTool], tinta: String, centro: Vector3, direita: Vector3, cima: Vector3,
		largura: float, altura: float, cor: Color = Color.WHITE) -> void:
	var lapis: SurfaceTool = _lapis(grupo, tinta)
	lapis.set_color(cor)
	PecaMalha.face(lapis, base + centro, direita, cima, largura, altura)


## Vãos de uma parede. tipo: porta, vao, janela, vitrine ou tapada (janela com tábuas).
static func vao(meio: float, largura: float = 1.1, baixo: float = 0.0, alto: float = 2.15, tipo: String = "vao") -> Dictionary:
	return {"meio": meio, "largura": largura, "baixo": baixo, "alto": alto, "tipo": tipo}


static func janela(meio: float, largura: float = 1.3, tapada: bool = false) -> Dictionary:
	return vao(meio, largura, 0.95, 2.1, "tapada" if tapada else "janela")


## Parede externa ao longo de x (ou de z). olha é para onde fica a rua: +1 ou -1.
func fachada(ao_longo_de_x: bool, onde: float, de: float, ate: float, olha: float, tinta: String, cor: Color,
		tinta_dentro: String, cor_dentro: Color, vaos: Array[Dictionary] = [], altura: float = -1.0) -> void:
	_parede(ao_longo_de_x, onde, de, ate, olha, tinta, cor, tinta_dentro, cor_dentro, vaos, altura if altura > 0.0 else pe_direito)


func divisoria(ao_longo_de_x: bool, onde: float, de: float, ate: float, tinta: String, cor: Color, vaos: Array[Dictionary] = []) -> void:
	_parede(ao_longo_de_x, onde, de, ate, 0.0, tinta, cor, tinta, cor, vaos, pe_direito)


func _parede(em_x: bool, onde: float, de: float, ate: float, olha: float, tinta: String, cor: Color,
		tinta_dentro: String, cor_dentro: Color, vaos: Array[Dictionary], altura: float) -> void:
	var ordem: Array[Dictionary] = vaos.duplicate()
	ordem.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["meio"] < b["meio"])
	var inicio: float = de
	for furo: Dictionary in ordem:
		var meio: float = furo["meio"]
		var larg: float = furo["largura"]
		_trecho(em_x, onde, inicio, meio - larg * 0.5, 0.0, altura, olha, tinta, cor, tinta_dentro, cor_dentro)
		if furo["baixo"] > 0.0:
			_trecho(em_x, onde, meio - larg * 0.5, meio + larg * 0.5, 0.0, furo["baixo"], olha, tinta, cor, tinta_dentro, cor_dentro)
		_trecho(em_x, onde, meio - larg * 0.5, meio + larg * 0.5, furo["alto"], altura, olha, tinta, cor, tinta_dentro, cor_dentro)
		_acabar_vao(em_x, onde, furo, olha)
		inicio = meio + larg * 0.5
	_trecho(em_x, onde, inicio, ate, 0.0, altura, olha, tinta, cor, tinta_dentro, cor_dentro)


func _ponto(em_x: bool, ao_longo: float, y: float, onde: float) -> Vector3:
	return Vector3(ao_longo, y, onde) if em_x else Vector3(onde, y, ao_longo)


func _tamanho(em_x: bool, comprido: float, alto: float, grosso: float) -> Vector3:
	return Vector3(comprido, alto, grosso) if em_x else Vector3(grosso, alto, comprido)


func _trecho(em_x: bool, onde: float, a: float, b: float, y0: float, y1: float, olha: float, tinta: String, cor: Color,
		tinta_dentro: String, cor_dentro: Color) -> void:
	if b - a < 0.02 or y1 - y0 < 0.02:
		return
	var meio: float = (a + b) * 0.5
	if olha == 0.0:
		caixa(dentro, tinta, _ponto(em_x, meio, y0, onde), _tamanho(em_x, b - a, y1 - y0, 0.12), cor)
		colisao(_ponto(em_x, meio, (y0 + y1) * 0.5, onde), _tamanho(em_x, b - a, y1 - y0, 0.12))
		return
	caixa(fora, tinta, _ponto(em_x, meio, y0, onde + olha * E * 0.25), _tamanho(em_x, b - a, y1 - y0, E * 0.5), cor)
	caixa(dentro, tinta_dentro, _ponto(em_x, meio, y0, onde - olha * E * 0.25), _tamanho(em_x, b - a, y1 - y0, E * 0.5), cor_dentro)
	colisao(_ponto(em_x, meio, (y0 + y1) * 0.5, onde), _tamanho(em_x, b - a, y1 - y0, E))


func _acabar_vao(em_x: bool, onde: float, furo: Dictionary, olha: float) -> void:
	var meio: float = furo["meio"]
	var larg: float = furo["largura"]
	var baixo: float = furo["baixo"]
	var alto: float = furo["alto"]
	var tipo: String = furo["tipo"]
	if tipo == "porta":
		var giro: float = 0.0 if em_x else PI * 0.5
		var dobradica: Vector3 = _ponto(em_x, meio - 0.54 if em_x else meio + 0.54, 0.0, onde)
		peca(&"porta", dobradica, giro, {"material": furo.get("folha", "tinta_porta")})
		var grupo: Dictionary[String, SurfaceTool] = fora if olha != 0.0 else dentro
		for lado: float in [-0.58, 0.58]:
			caixa(grupo, "madeira_velha", _ponto(em_x, meio + lado, 0.0, onde), _tamanho(em_x, 0.08, 2.18, 0.26))
		caixa(grupo, "madeira_velha", _ponto(em_x, meio, 2.12, onde), _tamanho(em_x, 1.24, 0.08, 0.26))
		return
	if tipo not in ["janela", "tapada", "vitrine"]:
		return
	var rua: Vector3 = _ponto(em_x, 0.0, 0.0, olha)
	var direita: Vector3 = Vector3.UP.cross(rua)
	var centro: Vector3 = _ponto(em_x, meio, (baixo + alto) * 0.5, onde + olha * 0.02)
	# O vidro só tem o lado da rua: de dentro, nada atrapalha a vista.
	placa(fora, vidro, centro, direita, Vector3.UP, larg, alto - baixo)
	# Por aqui dá para passar? Então o jogo precisa saber que há uma janela.
	if vidro == "vidro_loja" and baixo <= 1.3 and alto - baixo >= 0.9 and larg >= 0.8:
		dados.janelas.append({"onde": base + _ponto(em_x, meio, baixo, onde), "giro": atan2(rua.x, rua.z), "largura": larg,
			"alto": alto - baixo, "peitoril": baixo, "tipo": StringName(tipo), "caixa": dados.caixas.size() / 3})
	colisao(centro, _tamanho(em_x, larg, alto - baixo, 0.06))
	var moldura: String = "metal_escuro" if tipo == "vitrine" else "madeira_velha"
	var g: float = 0.06
	for lado: float in [-1.0, 1.0]:
		caixa(fora, moldura, _ponto(em_x, meio + lado * (larg - g) * 0.5, baixo, onde + olha * 0.05), _tamanho(em_x, g, alto - baixo, 0.14))
	for y: float in [baixo, alto - g]:
		caixa(fora, moldura, _ponto(em_x, meio, y, onde + olha * 0.05), _tamanho(em_x, larg, g, 0.14))
	if tipo == "vitrine":
		for divisao: int in range(1, int(larg / 1.6)):
			caixa(fora, moldura, _ponto(em_x, meio - larg * 0.5 + divisao * larg / int(larg / 1.6), baixo, onde + olha * 0.05), _tamanho(em_x, 0.05, alto - baixo, 0.1))
		return
	caixa(fora, moldura, _ponto(em_x, meio, baixo, onde + olha * 0.05), _tamanho(em_x, 0.04, alto - baixo, 0.08))
	caixa(fora, "concreto", _ponto(em_x, meio, baixo - 0.07, onde + olha * 0.12), _tamanho(em_x, larg + 0.16, 0.07, 0.2))
	if tipo == "tapada":
		for tabua: int in 4:
			var y: float = baixo + 0.08 + tabua * 0.27
			caixa(fora, "tabuas", _ponto(em_x, meio + (0.06 if tabua % 2 == 0 else -0.05), y, onde + olha * 0.14), _tamanho(em_x, larg + 0.3, 0.17, 0.03))


## Janela pintada de andar que não se visita: caixilho, vidro e às vezes ar-condicionado ou tábuas.
func janela_falsa(centro: Vector3, olha: Vector3, largura: float, altura: float, variacao: int) -> void:
	var direita: Vector3 = Vector3.UP.cross(olha)
	placa(fora, "vidro_escuro", centro + olha * 0.03, direita, Vector3.UP, largura, altura)
	var deitada: Vector3 = (direita.abs() * largura) + olha.abs() * 0.1
	var em_pe: Vector3 = (direita.abs() * 0.05) + olha.abs() * 0.1
	for y: float in [-altura * 0.5, altura * 0.5 - 0.05]:
		caixa(fora, "metal_escuro", centro + Vector3.UP * y + olha * 0.03, deitada + Vector3.UP * 0.05)
	for lado: float in [-0.5, 0.0, 0.5]:
		caixa(fora, "metal_escuro", centro + direita * lado * (largura - 0.05) - Vector3.UP * altura * 0.5 + olha * 0.03, em_pe + Vector3.UP * altura)
	caixa(fora, "concreto", centro - Vector3.UP * (altura * 0.5 + 0.08) + olha * 0.08, deitada + olha.abs() * 0.1 + Vector3.UP * 0.08)
	if variacao % 7 == 3:
		var aparelho: Vector3 = centro - Vector3.UP * (altura * 0.5 + 0.6) + olha * 0.2
		caixa(fora, "plastico", aparelho, direita.abs() * 0.8 + olha.abs() * 0.34 + Vector3.UP * 0.5, Color(0.75, 0.74, 0.7))
		placa(fora, "metal_escuro", aparelho + Vector3(-0.1, 0.25, 0.0) + olha * 0.175, direita, Vector3.UP, 0.42, 0.42)
	elif variacao % 9 == 5:
		for tabua: int in 3:
			caixa(fora, "tabuas", centro + olha * 0.1 + Vector3.UP * (tabua * 0.4 - altura * 0.4), deitada + direita.abs() * 0.2 + Vector3.UP * 0.18)


func piso(x0: float, x1: float, z0: float, z1: float, tinta: String, cor: Color = Color.WHITE, tinta_teto: String = "reboco",
		cor_teto: Color = Color(0.8, 0.8, 0.78)) -> void:
	var meio: Vector3 = Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
	caixa(dentro, tinta, meio + Vector3.UP * -0.08, Vector3(x1 - x0, 0.08, z1 - z0), cor)
	colisao(meio + Vector3.UP * -0.1, Vector3(x1 - x0, 0.2, z1 - z0))
	placa(dentro, tinta_teto, meio + Vector3.UP * (pe_direito - 0.01), Vector3.RIGHT, Vector3.BACK, x1 - x0, z1 - z0, cor_teto)


## Prateleira de loja leve: há dezenas delas no mercado.
func prateleira(pos: Vector3, giro: float) -> void:
	var g: Basis = Basis(Vector3.UP, giro)
	var de_lado: bool = absf(sin(giro)) > 0.5
	for tabua: int in 4:
		caixa(dentro, "metal", pos + g * Vector3(0.0, 0.07 + tabua * 0.6, 0.0), Vector3(0.44, 0.035, 1.0) if de_lado else Vector3(1.0, 0.035, 0.44), Color(0.9, 0.9, 0.9))
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.2, 0.2]:
			caixa(dentro, "metal_escuro", pos + g * Vector3(x, 0.0, z), Vector3(0.04, 1.92, 0.04))
	colisao(pos + Vector3.UP * 0.96, Vector3(1.0, 1.92, 0.44), giro)


func cobrir(x0: float, x1: float, z0: float, z1: float) -> void:
	dados.cobertos.append(Rect2(x0, z0, x1 - x0, z1 - z0))


func telhado(largura: float, fundo: float, y: float, alto: float, tinta_oitao: String, cor: Color, tinta: String = "telha", beiral: float = 0.55,
		cor_telha: Color = Color.WHITE) -> void:
	var meia: float = fundo * 0.5 + beiral
	var comprido: float = largura + beiral * 1.4
	var desce: float = alto * beiral / (fundo * 0.5)
	for lado: float in [-1.0, 1.0]:
		var ladeira: Vector3 = Vector3(0.0, alto + desce, -lado * meia)
		var cima: Vector3 = ladeira.normalized()
		var direita: Vector3 = Vector3.RIGHT * lado
		var centro: Vector3 = Vector3(0.0, y + (alto - desce) * 0.5, lado * meia * 0.5)
		placa(fora, tinta, centro + Vector3.UP * 0.09, direita, cima, comprido, ladeira.length(), cor_telha)
		placa(fora, "tabuas", centro, -direita, cima, comprido, ladeira.length(), Color(0.55, 0.5, 0.46))
		caixa(fora, "madeira_velha", Vector3(0.0, y - desce - 0.05, lado * (meia - 0.02)), Vector3(comprido, 0.17, 0.05))
		# Oitões.
		var lapis: SurfaceTool = _lapis(fora, tinta_oitao)
		lapis.set_color(cor)
		var x: float = lado * largura * 0.5
		var pontos: Array[Vector3] = [base + Vector3(x, y, -fundo * 0.5), base + Vector3(x, y, fundo * 0.5), base + Vector3(x, y + alto, 0.0)]
		var fora_dele: Vector3 = Vector3.RIGHT * lado
		PecaMalha.triangulo(lapis, pontos, [fora_dele, fora_dele, fora_dele], Vector3.ZERO)
		for agua: float in [-1.0, 1.0]:
			var topo: Vector3 = Vector3(lado * comprido * 0.5, y + alto, 0.0)
			var ponta: Vector3 = Vector3(lado * comprido * 0.5, y - desce, agua * meia)
			_ripa(fora, "madeira_velha", topo, ponta, 0.13, 0.05)
	caixa(fora, tinta, Vector3(0.0, y + alto + 0.02, 0.0), Vector3(comprido, 0.13, 0.26), cor_telha)
	colisao(Vector3(0.0, y + alto * 0.5, 0.0), Vector3(largura, alto, fundo * 0.5))


func _ripa(grupo: Dictionary[String, SurfaceTool], tinta: String, a: Vector3, b: Vector3, alta: float, grossa: float) -> void:
	var lapis: SurfaceTool = _lapis(grupo, tinta)
	lapis.set_color(Color.WHITE)
	var rumo: Vector3 = (b - a).normalized()
	var lado: Vector3 = Vector3.RIGHT
	var cima: Vector3 = lado.cross(rumo).normalized()
	if cima.y < 0.0:
		cima = -cima
	var centro: Vector3 = base + (a + b) * 0.5
	for par: Array in [[lado, cima, grossa, alta], [cima, lado, alta, grossa]]:
		for sinal: float in [-1.0, 1.0]:
			var normal: Vector3 = (par[0] as Vector3) * sinal
			var outro: Vector3 = par[1]
			var c: Vector3 = centro + normal * float(par[2]) * 0.5
			var d: Vector3 = rumo * a.distance_to(b) * 0.5
			var o: Vector3 = outro * float(par[3]) * 0.5
			PecaMalha.quadro(lapis, [c - d - o, c - d + o, c + d + o, c + d - o], [normal, normal, normal, normal], Vector3.ZERO)


## Laje com mureta em volta, caixa-d'água e entulho.
func laje(largura: float, fundo: float, y: float, tinta: String, cor: Color) -> void:
	caixa(fora, "concreto", Vector3(0.0, y, 0.0), Vector3(largura, 0.2, fundo), Color(0.8, 0.8, 0.8), true)
	for lado: float in [-1.0, 1.0]:
		caixa(fora, tinta, Vector3(0.0, y + 0.2, lado * (fundo * 0.5 - 0.08)), Vector3(largura, 0.6, 0.16), cor)
		caixa(fora, tinta, Vector3(lado * (largura * 0.5 - 0.08), y + 0.2, 0.0), Vector3(0.16, 0.6, fundo - 0.32), cor)
		caixa(fora, "concreto", Vector3(0.0, y + 0.8, lado * (fundo * 0.5 - 0.08)), Vector3(largura + 0.1, 0.07, 0.26))
		caixa(fora, "concreto", Vector3(lado * (largura * 0.5 - 0.08), y + 0.8, 0.0), Vector3(0.26, 0.07, fundo))


func movel(nome: String, pos: Vector3, giro: float = 0.0, cor: Color = Color.WHITE, solido: bool = true,
		grupo: Dictionary[String, SurfaceTool] = dentro, escala: float = 1.0) -> void:
	var malha: Mesh = malha_do_movel(nome)
	var onde: Transform3D = Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * escala), base + pos)
	_copiar(_lapis(grupo, "moveis"), malha, onde, cor)
	if solido:
		var medida: Vector3 = malha.get_aabb().size * escala
		colisao(pos + Vector3.UP * medida.y * 0.5, medida * Vector3(0.94, 1.0, 0.94), giro)


static func malha_do_movel(nome: String) -> Mesh:
	if _moveis.is_empty():
		var cena: Node = (load("res://mundo/cidade/modelos/moveis.glb") as PackedScene).instantiate()
		for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
			_moveis[no.name] = (no as MeshInstance3D).mesh
		cena.free()
	return _moveis[nome]


## Copia uma malha para dentro do desenho, pintada com a cor dada.
static func _copiar(lapis: SurfaceTool, malha: Mesh, onde: Transform3D, cor: Color) -> void:
	var partes: Array = malha.surface_get_arrays(0)
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = partes[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = partes[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
	lapis.set_color(cor)
	for indice: int in indices:
		lapis.set_normal((onde.basis * normais[indice]).normalized())
		lapis.set_uv(uvs[indice])
		lapis.add_vertex(onde * pontos[indice])


## Peça viva: porta, recipiente, cama… O jogo a cria quando o jogador chega perto.
func peca(tipo: StringName, onde: Vector3, giro: float = 0.0, extra: Dictionary = {}) -> void:
	var nova: Dictionary = {"tipo": tipo, "onde": base + onde, "giro": giro}
	nova.merge(extra)
	dados.pecas.append(nova)


## Móvel com itens. tabela é o nome de um arquivo em mundo/cidade/saque.
func guarda(nome: String, forma: int, onde: Vector3, giro: float, tamanho: Vector3, tinta: String, tabela: String) -> void:
	peca(&"recipiente", onde, giro, {"nome": StringName("RECIPIENTE_" + nome.to_upper()), "forma": forma, "tamanho": tamanho, "material": tinta, "tabela": tabela, "saqueado": saqueado})


func solto(onde: Vector3, tabela: String, chance: float = 0.5) -> void:
	peca(&"solto", onde, 0.4, {"tabela": tabela, "chance": chance})


## nomes: cada prédio igual sorteia um destes.
func letreiro(texto: String, onde: Vector3, giro: float, altura_letra: float, cor: Color, nomes: Array[String] = []) -> void:
	peca(&"letreiro", onde, giro, {"texto": texto, "nomes": nomes, "altura": altura_letra, "cor": cor})


func toca(onde: Vector3) -> void:
	dados.tocas.append(base + onde)


func cama(x: float, z: float, giro: float) -> void:
	var g: Basis = Basis(Vector3.UP, giro)
	var de_lado: bool = absf(sin(giro)) > 0.5
	var medir: Callable = func(tam: Vector3) -> Vector3: return Vector3(tam.z, tam.y, tam.x) if de_lado else tam
	var c: Vector3 = Vector3(x, 0.0, z)
	caixa(dentro, "madeira_velha", c + Vector3.UP * 0.12, medir.call(Vector3(1.45, 0.2, 2.0)), Color.WHITE, false, 0.01)
	caixa(dentro, "lencol", c + Vector3.UP * 0.32, medir.call(Vector3(1.38, 0.2, 1.92)), Color.WHITE, false, 0.05)
	caixa(dentro, "madeira_velha", c + g * Vector3(0.0, 0.0, -1.0), medir.call(Vector3(1.5, 1.0, 0.07)), Color.WHITE, false, 0.015)
	for lado: float in [-0.35, 0.35]:
		caixa(dentro, "lencol", c + g * Vector3(lado, 0.5, -0.68), medir.call(Vector3(0.58, 0.13, 0.4)), Color(0.9, 0.9, 0.92), false, 0.05)
	caixa(dentro, "lencol", c + g * Vector3(0.0, 0.5, 0.35), medir.call(Vector3(1.46, 0.07, 1.15)), Color(0.55, 0.5, 0.45), false, 0.03)
	colisao(c + Vector3.UP * 0.28, medir.call(Vector3(1.45, 0.56, 2.0)))
	peca(&"cama", c + Vector3.UP * 0.62, giro)


## A última cor de parede, para os oitões do telhado.
var _parede_longe: Color = Color(0.42, 0.4, 0.37)


## Volume liso para ver de longe, com faixas de janela escuras.
func volume_longe(largura: float, y0: float, y1: float, fundo: float, cor: Color, andares: int = 0, centro: Vector2 = Vector2.ZERO) -> void:
	_parede_longe = cor
	longe.set_color(cor)
	PecaMalha.caixa(longe, Vector3(centro.x, (y0 + y1) * 0.5, centro.y), Vector3(largura, y1 - y0, fundo), 0.0)
	longe.set_color(Color(0.05, 0.06, 0.07))
	for andar: int in andares:
		var y: float = y0 + (andar + 0.55) * (y1 - y0) / andares
		var quantas: int = maxi(int(largura / 3.0), 2)
		for coluna: int in quantas:
			var x: float = centro.x + (coluna + 0.5 - quantas * 0.5) * largura / quantas
			for lado: float in [-1.0, 1.0]:
				PecaMalha.face(longe, Vector3(x, y, centro.y + lado * (fundo * 0.5 + 0.04)), Vector3.RIGHT * lado, Vector3.UP, 1.3, 1.2)


func telhado_longe(largura: float, fundo: float, y: float, alto: float, cor: Color, beiral: float = 0.55) -> void:
	var meia: float = fundo * 0.5 + beiral
	for lado: float in [-1.0, 1.0]:
		var ladeira: Vector3 = Vector3(0.0, alto, -lado * meia)
		longe.set_color(cor)
		PecaMalha.face(longe, Vector3(0.0, y + alto * 0.5, lado * meia * 0.5), Vector3.RIGHT * lado, ladeira.normalized(), largura + beiral, ladeira.length())
		var x: float = lado * largura * 0.5
		longe.set_color(_parede_longe)
		PecaMalha.triangulo(longe, [Vector3(x, y, -fundo * 0.5), Vector3(x, y, fundo * 0.5), Vector3(x, y + alto, 0.0)],
			[Vector3.RIGHT * lado, Vector3.RIGHT * lado, Vector3.RIGHT * lado], Vector3.ZERO)


func terminar(nome: String) -> void:
	dados.fora = _juntar(fora)
	dados.dentro = _juntar(dentro)
	longe.set_material(load(PASTA + "ao_longe.tres") as Material)
	dados.longe = longe.commit()
	dados.resource_name = nome
	var erro: Error = ResourceSaver.save(dados, "res://mundo/cidade/predios/%s.res" % nome, ResourceSaver.FLAG_COMPRESS)
	assert(erro == OK)
	print("%-14s fora %d×%d, dentro %d×%d, longe %d, %d caixas, %d peças" % [nome, _triangulos(dados.fora), fora.size(),
		_triangulos(dados.dentro), dentro.size(), _triangulos(dados.longe), dados.caixas.size() / 3, dados.pecas.size()])


static func _juntar(grupo: Dictionary[String, SurfaceTool]) -> ArrayMesh:
	if grupo.is_empty():
		return null
	var malha: ArrayMesh = ArrayMesh.new()
	for nome: String in grupo:
		var lapis: SurfaceTool = grupo[nome]
		lapis.index()
		lapis.generate_tangents()
		lapis.set_material(material(nome))
		lapis.commit(malha)
	return malha


static func _triangulos(malha: ArrayMesh) -> int:
	var soma: int = 0
	if malha != null:
		for parte: int in malha.get_surface_count():
			soma += malha.surface_get_array_index_len(parte) / 3
	return soma
