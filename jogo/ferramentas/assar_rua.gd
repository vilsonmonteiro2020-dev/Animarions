extends SceneTree
## Molda os objetos das ruas de Nova York e grava em mundo/cidade/modelos/rua.res.
##
##   godot --headless -s ferramentas/assar_rua.gd
## A frente de cada um (+Z) olha para o asfalto.

const FERRO: Color = Color(0.09, 0.1, 0.1)
const VERDE: Color = Color(0.05, 0.16, 0.1)
const AMARELO: Color = Color(0.62, 0.42, 0.04)

var _lapis: SurfaceTool


func _initialize() -> void:
	var moldes: Dictionary[String, Callable] = {
		"poste_rua": _poste_rua, "semaforo": _semaforo, "banco": _banco, "correio": _correio, "cesto": _cesto,
		"ponto_onibus": _ponto_onibus, "sacos_lixo": _sacos_lixo, "jornais": _jornais, "metro": _metro, "luminoso_taxi": _luminoso_taxi,
	}
	var estante: MeshLibrary = MeshLibrary.new()
	var material: Material = load("res://mundo/cidade/materiais/ao_longe.tres")
	for nome: String in moldes:
		_lapis = SurfaceTool.new()
		_lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
		moldes[nome].call()
		_lapis.index()
		_lapis.set_material(material)
		var malha: ArrayMesh = _lapis.commit()
		var numero: int = estante.get_item_list().size()
		estante.create_item(numero)
		estante.set_item_name(numero, nome)
		estante.set_item_mesh(numero, malha)
		print("%-13s %d triângulos" % [nome, malha.surface_get_array_index_len(0) / 3])
	ResourceSaver.save(estante, "res://mundo/cidade/modelos/rua.res", ResourceSaver.FLAG_COMPRESS)
	quit()


func _caixa(pe: Vector3, tam: Vector3, cor: Color, chanfro: float = 0.0) -> void:
	_lapis.set_color(cor)
	PecaMalha.caixa(_lapis, pe + Vector3.UP * tam.y * 0.5, tam, chanfro)


## Tubo entre dois pontos, com raio em cada ponta.
func _tubo(a: Vector3, b: Vector3, ra: float, rb: float, cor: Color, lados: int = 8, tampa: bool = false) -> void:
	_lapis.set_color(cor)
	var rumo: Vector3 = (b - a).normalized()
	var u: Vector3 = rumo.cross(Vector3.RIGHT if absf(rumo.x) < 0.9 else Vector3.UP).normalized()
	var v: Vector3 = rumo.cross(u)
	for lado: int in lados:
		var i: Vector3 = u * cos(lado * TAU / lados) + v * sin(lado * TAU / lados)
		var j: Vector3 = u * cos((lado + 1) * TAU / lados) + v * sin((lado + 1) * TAU / lados)
		PecaMalha.quadro(_lapis, [a + i * ra, a + j * ra, b + j * rb, b + i * rb], [i, j, j, i], (a + b) * 0.0)
		if tampa:
			PecaMalha.triangulo(_lapis, [b, b + i * rb, b + j * rb], [rumo, rumo, rumo], Vector3.ZERO)


func _bola(centro: Vector3, raio: Vector3, cor: Color, gomos: int = 8) -> void:
	_lapis.set_color(cor)
	for faixa: int in gomos / 2:
		for gomo: int in gomos:
			var p: Array[Vector3] = []
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var alto: float = PI * (faixa + canto.y) / (gomos / 2) - PI * 0.5
				var volta: float = TAU * (gomo + canto.x) / gomos
				p.append(Vector3(cos(volta) * cos(alto), sin(alto), sin(volta) * cos(alto)))
			PecaMalha.quadro(_lapis, [centro + p[0] * raio, centro + p[1] * raio, centro + p[2] * raio, centro + p[3] * raio], p, Vector3.ZERO)


## O braço curvo "cobra", o poste mais comum das avenidas.
func _poste_rua() -> void:
	var cinza: Color = Color(0.3, 0.31, 0.31)
	_tubo(Vector3.ZERO, Vector3(0.0, 0.7, 0.0), 0.2, 0.15, cinza)
	_tubo(Vector3(0.0, 0.7, 0.0), Vector3(0.0, 8.2, 0.0), 0.1, 0.07, cinza)
	var antes: Vector3 = Vector3(0.0, 8.2, 0.0)
	for passo: int in range(1, 5):
		var t: float = passo / 4.0
		var agora: Vector3 = Vector3(0.0, 8.2 + sin(t * PI * 0.5) * 0.7, t * 2.3)
		_tubo(antes, agora, 0.055, 0.05, cinza, 6)
		antes = agora
	_caixa(Vector3(0.0, 8.78, 2.6), Vector3(0.34, 0.16, 0.85), cinza, 0.05)
	_caixa(Vector3(0.0, 8.74, 2.68), Vector3(0.26, 0.05, 0.55), Color(0.55, 0.53, 0.45))


## Poste com braço sobre a rua, duas caixas amarelas e sinal de pedestre. As placas de rua são letras à parte.
func _semaforo() -> void:
	var cinza: Color = Color(0.27, 0.28, 0.27)
	_tubo(Vector3.ZERO, Vector3(0.0, 0.9, 0.0), 0.22, 0.13, cinza)
	_tubo(Vector3(0.0, 0.9, 0.0), Vector3(0.0, 5.6, 0.0), 0.09, 0.075, cinza)
	_tubo(Vector3(0.0, 5.2, 0.0), Vector3(-4.6, 5.75, 0.0), 0.06, 0.045, cinza, 6)
	_tubo(Vector3(0.0, 4.2, 0.0), Vector3(-1.7, 5.35, 0.0), 0.03, 0.03, cinza, 5)
	for x: float in [-4.5, -2.4]:
		var y: float = 5.2 - x * 0.12 - 1.05
		_caixa(Vector3(x, y, 0.0), Vector3(0.34, 1.0, 0.3), AMARELO, 0.03)
		for luz: int in 3:
			var cor: Color = [Color(0.04, 0.12, 0.07), Color(0.2, 0.13, 0.02), Color(0.2, 0.02, 0.02)][luz]
			for lado: float in [-1.0, 1.0]:
				_tubo(Vector3(x, y + 0.18 + luz * 0.32, lado * 0.14), Vector3(x, y + 0.18 + luz * 0.32, lado * 0.17), 0.115, 0.115, cor, 10, true)
				_caixa(Vector3(x, y + 0.29 + luz * 0.32, lado * 0.22), Vector3(0.27, 0.02, 0.16), Color(0.05, 0.05, 0.05))
	_caixa(Vector3(0.24, 2.5, 0.0), Vector3(0.3, 0.42, 0.24), AMARELO, 0.03)
	_caixa(Vector3(0.24, 2.56, 0.0), Vector3(0.24, 0.3, 0.26), Color(0.04, 0.04, 0.04))
	# Placas verdes das duas ruas, em alturas diferentes.
	_caixa(Vector3(0.52, 3.1, 0.0), Vector3(1.0, 0.24, 0.03), Color(0.01, 0.17, 0.08))
	_caixa(Vector3(0.0, 3.42, 0.52), Vector3(0.03, 0.24, 1.0), Color(0.01, 0.17, 0.08))


func _banco() -> void:
	var madeira: Color = Color(0.24, 0.16, 0.09)
	for x: float in [-0.75, 0.0, 0.75]:
		_caixa(Vector3(x, 0.0, 0.0), Vector3(0.06, 0.42, 0.42), FERRO)
		_caixa(Vector3(x, 0.42, -0.24), Vector3(0.06, 0.45, 0.05), FERRO)
	for ripa: int in 4:
		_caixa(Vector3(0.0, 0.42, -0.16 + ripa * 0.125), Vector3(1.7, 0.035, 0.105), madeira)
	for ripa: int in 3:
		_caixa(Vector3(0.0, 0.52 + ripa * 0.125, -0.21), Vector3(1.7, 0.1, 0.03), madeira)


func _correio() -> void:
	var azul: Color = Color(0.03, 0.08, 0.24)
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.2, 0.2]:
			_caixa(Vector3(x, 0.0, z), Vector3(0.06, 0.16, 0.06), azul)
	_caixa(Vector3(0.0, 0.15, 0.0), Vector3(0.52, 0.85, 0.54), azul, 0.02)
	for gomo: int in 8:
		var a: float = PI * gomo / 8.0
		var b: float = PI * (gomo + 1) / 8.0
		var p: Vector3 = Vector3(0.0, sin(a) * 0.27, cos(a) * 0.27)
		var q: Vector3 = Vector3(0.0, sin(b) * 0.27, cos(b) * 0.27)
		var topo: Vector3 = Vector3(0.0, 1.0, 0.0)
		_lapis.set_color(azul)
		PecaMalha.quadro(_lapis, [topo + p + Vector3.RIGHT * 0.26, topo + p + Vector3.LEFT * 0.26, topo + q + Vector3.LEFT * 0.26, topo + q + Vector3.RIGHT * 0.26],
			[p.normalized(), p.normalized(), q.normalized(), q.normalized()], Vector3.ZERO)
		for lado: float in [-0.26, 0.26]:
			var fora: Vector3 = Vector3.RIGHT * signf(lado)
			PecaMalha.triangulo(_lapis, [topo + fora * 0.26, topo + p + fora * 0.26, topo + q + fora * 0.26], [fora, fora, fora], Vector3.ZERO)
	_caixa(Vector3(0.0, 1.0, 0.25), Vector3(0.4, 0.1, 0.06), Color(0.5, 0.5, 0.5))
	_caixa(Vector3(0.0, 0.55, 0.275), Vector3(0.3, 0.2, 0.01), Color(0.6, 0.6, 0.6))


## Lixeira de arame verde das esquinas, transbordando.
func _cesto() -> void:
	for vara: int in 14:
		var g: float = vara * TAU / 14.0
		_tubo(Vector3(cos(g) * 0.22, 0.02, sin(g) * 0.22), Vector3(cos(g) * 0.3, 0.86, sin(g) * 0.3), 0.012, 0.012, VERDE, 4)
	for anel: Vector2 in [Vector2(0.03, 0.23), Vector2(0.45, 0.265), Vector2(0.85, 0.305)]:
		_tubo(Vector3(0.0, anel.x, 0.0), Vector3(0.0, anel.x + 0.035, 0.0), anel.y, anel.y, VERDE, 14)
	_bola(Vector3(0.0, 0.42, 0.0), Vector3(0.2, 0.42, 0.2), Color(0.05, 0.05, 0.06))
	_bola(Vector3(0.05, 0.84, 0.02), Vector3(0.2, 0.13, 0.18), Color(0.4, 0.38, 0.33), 6)
	_caixa(Vector3(0.34, 0.0, 0.2), Vector3(0.16, 0.09, 0.12), Color(0.45, 0.4, 0.3))


func _ponto_onibus() -> void:
	var cinza: Color = Color(0.33, 0.35, 0.36)
	for x: float in [-1.9, 0.0, 1.9]:
		_caixa(Vector3(x, 0.0, -0.6), Vector3(0.08, 2.4, 0.08), cinza)
	_caixa(Vector3(1.9, 0.0, 0.5), Vector3(0.08, 2.4, 0.08), cinza)
	_caixa(Vector3(0.0, 2.4, 0.0), Vector3(4.1, 0.1, 1.5), cinza, 0.02)
	for x: float in [-0.95, 0.95]:
		_caixa(Vector3(x, 0.25, -0.6), Vector3(1.78, 2.0, 0.02), Color(0.09, 0.12, 0.13))
	_caixa(Vector3(1.9, 0.2, -0.05), Vector3(0.12, 2.0, 1.0), Color(0.5, 0.48, 0.42))
	_caixa(Vector3(-0.6, 0.42, -0.35), Vector3(2.0, 0.05, 0.36), cinza)
	for x: float in [-1.4, 0.2]:
		_caixa(Vector3(x, 0.0, -0.35), Vector3(0.05, 0.42, 0.3), cinza)


func _sacos_lixo() -> void:
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = 12
	for saco: int in 7:
		var tam: float = sorte.randf_range(0.26, 0.4)
		var onde: Vector3 = Vector3(-0.8 + (saco % 4) * 0.5, 0.0 if saco < 4 else 0.36, sorte.randf_range(-0.15, 0.2))
		var claro: float = sorte.randf_range(0.03, 0.07)
		_bola(onde + Vector3.UP * tam * 0.72, Vector3(tam, tam * 0.78, tam * 0.9), Color(claro, claro, claro * 1.1) if saco != 5 else Color(0.5, 0.5, 0.48))
		_tubo(onde + Vector3.UP * tam * 1.35, onde + Vector3(0.03, tam * 1.35 + 0.13, 0.0), 0.03, 0.07, Color(claro, claro, claro), 5)


## Caixas de jornal grátis, lado a lado.
func _jornais() -> void:
	for vez: int in 3:
		var cor: Color = [Color(0.4, 0.05, 0.04), Color(0.05, 0.12, 0.3), Color(0.5, 0.34, 0.04)][vez]
		var x: float = (vez - 1) * 0.5
		_caixa(Vector3(x, 0.0, 0.0), Vector3(0.09, 0.45, 0.09), FERRO)
		_caixa(Vector3(x, 0.4, 0.0), Vector3(0.44, 0.72, 0.4), cor, 0.02)
		_caixa(Vector3(x, 0.72, 0.2), Vector3(0.34, 0.32, 0.015), Color(0.05, 0.06, 0.07))


## Entrada de metrô: grade verde, globos e a escada tampada com tábuas.
func _metro() -> void:
	var l: float = 1.15
	var f: float = 2.5
	_caixa(Vector3(0.0, 0.0, 0.0), Vector3(l * 2.0, 0.05, f * 2.0), Color(0.012, 0.012, 0.012))
	for lado: float in [-1.0, 1.0]:
		_grade(Vector3(lado * l, 0.0, -f), Vector3(lado * l, 0.0, f))
		_tubo(Vector3(lado * l, 0.0, f), Vector3(lado * l, 2.5, f), 0.06, 0.05, VERDE)
		_bola(Vector3(lado * l, 2.72, f), Vector3.ONE * 0.24, Color(0.1, 0.36, 0.2) if lado < 0.0 else Color(0.5, 0.5, 0.46), 10)
	_grade(Vector3(-l, 0.0, -f), Vector3(l, 0.0, -f))
	for tabua: int in 13:
		_caixa(Vector3(0.05 * (tabua % 3 - 1), 0.07, -f + 0.25 + tabua * 0.39), Vector3(l * 2.0 - 0.12, 0.04, 0.3), Color(0.26, 0.19, 0.12) * (0.8 + 0.12 * (tabua % 4)))
	_caixa(Vector3(0.0, 2.05, f), Vector3(l * 2.0, 0.36, 0.05), Color(0.03, 0.03, 0.03))


func _grade(a: Vector3, b: Vector3) -> void:
	for y: float in [0.1, 0.55, 1.08]:
		_tubo(a + Vector3.UP * y, b + Vector3.UP * y, 0.025, 0.025, VERDE, 5)
	var quantas: int = int(a.distance_to(b) / 0.22)
	for vara: int in quantas + 1:
		var p: Vector3 = a.lerp(b, float(vara) / quantas)
		_tubo(p, p + Vector3.UP * 1.08, 0.012, 0.012, VERDE, 4)


func _luminoso_taxi() -> void:
	_caixa(Vector3.ZERO, Vector3(0.62, 0.17, 0.2), Color(0.75, 0.72, 0.62), 0.03)
	_caixa(Vector3(0.0, 0.04, 0.0), Vector3(0.36, 0.09, 0.21), Color(0.05, 0.05, 0.05))
