extends SceneTree
## Molda os objetos de rua, de estrada e de roça e grava em mundo/cidade/modelos/rua.res.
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
		"ponto_onibus": _ponto_onibus, "sacos_lixo": _sacos_lixo, "luminoso_taxi": _luminoso_taxi,
		"poste_madeira": _poste_madeira, "placa_rua": _placa_rua, "cerca": _cerca, "feno": _feno, "trator": _trator, "toras": _toras,
		"espantalho": _espantalho, "cocho": _cocho, "caixa_correio": _caixa_correio,
		"barco": _barco, "cerca_militar": _cerca_militar, "sacos_areia": _sacos_areia, "tambores": _tambores, "aviao": _aviao, "sinal_trem": _sinal_trem,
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


# ---------------------------------------------------------------- estrada e roça

const PAU: Color = Color(0.36, 0.28, 0.2)
const PALHA: Color = Color(0.66, 0.52, 0.25)


## Poste de luz de madeira, com a cruzeta ao longo de x. Os fios são desenhados na quadra.
func _poste_madeira() -> void:
	_tubo(Vector3.ZERO, Vector3(0.0, 8.4, 0.0), 0.15, 0.1, PAU)
	_caixa(Vector3(0.0, 7.6, 0.0), Vector3(1.9, 0.13, 0.11), PAU * 0.9)
	for x: float in [-0.85, 0.0, 0.85]:
		_tubo(Vector3(x, 7.73, 0.0), Vector3(x, 7.9, 0.0), 0.045, 0.035, Color(0.32, 0.36, 0.33), 6, true)


func _placa_rua() -> void:
	_tubo(Vector3.ZERO, Vector3(0.0, 3.66, 0.0), 0.04, 0.04, Color(0.28, 0.29, 0.28), 6, true)
	_caixa(Vector3(0.52, 3.1, 0.0), Vector3(1.0, 0.24, 0.03), Color(0.02, 0.08, 0.2))
	_caixa(Vector3(0.0, 3.42, 0.52), Vector3(0.03, 0.24, 1.0), Color(0.02, 0.08, 0.2))


## Um vão de cerca de 3 m ao longo de x: um mourão e três réguas, meio tortas.
func _cerca() -> void:
	_caixa(Vector3(-1.44, 0.0, 0.0), Vector3(0.13, 1.25, 0.13), PAU, 0.015)
	_caixa(Vector3(0.0, 0.32, 0.05), Vector3(3.0, 0.13, 0.035), PAU * 1.25)
	_caixa(Vector3(0.0, 0.67, 0.045), Vector3(3.0, 0.13, 0.035), PAU * 1.1)
	_caixa(Vector3(0.0, 1.02, 0.05), Vector3(3.0, 0.13, 0.035), PAU * 1.3)


## Rolo de feno deitado.
func _feno() -> void:
	for anel: int in 3:
		var raio: float = 0.78 - anel * 0.24
		for lado: float in [-1.0, 1.0]:
			_tubo(Vector3(lado * (0.6 + anel * 0.012), 0.78, 0.0), Vector3(lado * (0.612 + anel * 0.012), 0.78, 0.0), raio, raio - 0.24 if anel < 2 else 0.01, PALHA * (0.75 + 0.18 * (anel % 2)), 16)
	_tubo(Vector3(-0.6, 0.78, 0.0), Vector3(0.6, 0.78, 0.0), 0.78, 0.78, PALHA, 16)
	for x: float in [-0.35, 0.0, 0.35]:
		_tubo(Vector3(x - 0.012, 0.78, 0.0), Vector3(x + 0.012, 0.78, 0.0), 0.786, 0.786, PALHA * 0.55, 16)


func _roda(x: float, z: float, raio: float, largo: float, aro: Color) -> void:
	var lado: float = signf(x)
	var a: Vector3 = Vector3(x - largo * 0.5, raio, z)
	var b: Vector3 = Vector3(x + largo * 0.5, raio, z)
	_tubo(a, b, raio, raio, Color(0.035, 0.034, 0.033), 18)
	for gomo: int in 18:
		var giro: float = gomo * TAU / 18.0
		var fora: Vector3 = Vector3(0.0, cos(giro), sin(giro)) * (raio + 0.012)
		_tubo(Vector3(x, raio, z) + fora + Vector3.LEFT * largo * 0.46, Vector3(x, raio, z) + fora + Vector3.RIGHT * largo * 0.46 + Vector3(0.0, -sin(giro), cos(giro)) * 0.12, 0.028, 0.028, Color(0.03, 0.03, 0.03), 4)
	for ponta: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(x + ponta * largo * 0.5, raio, z)
		_tubo(c, c + Vector3.RIGHT * ponta * 0.015, raio, raio * 0.62, Color(0.045, 0.043, 0.04), 18)
	var face: Vector3 = Vector3(x + lado * largo * 0.42, raio, z)
	_tubo(face, face + Vector3.RIGHT * lado * 0.05, raio * 0.68, raio * 0.2, aro, 14)
	_tubo(face + Vector3.RIGHT * lado * 0.05, face + Vector3.RIGHT * lado * 0.12, raio * 0.2, raio * 0.12, aro * 0.6, 8, true)


## Trator velho, com a frente em +Z.
func _trator() -> void:
	var tinta: Color = Color(0.6, 0.1, 0.06)
	var ferro: Color = Color(0.07, 0.07, 0.07)
	for lado: float in [-1.0, 1.0]:
		_roda(lado * 0.82, -0.75, 0.76, 0.4, Color(0.5, 0.42, 0.2))
		_roda(lado * 0.68, 1.35, 0.42, 0.24, Color(0.5, 0.42, 0.2))
		# Para-lama
		for passo: int in 13:
			var giro: float = -0.9 + passo * 0.14
			var onde: Vector3 = Vector3(lado * 0.8, 0.76 + cos(giro) * 0.86, -0.75 - sin(giro) * 0.86)
			_tubo(onde - Vector3.RIGHT * 0.22, onde + Vector3.RIGHT * 0.22, 0.075, 0.075, tinta, 6)
	_caixa(Vector3(0.0, 0.62, 1.0), Vector3(0.5, 0.3, 1.7), ferro, 0.03)
	_caixa(Vector3(0.0, 0.88, 1.0), Vector3(0.62, 0.55, 1.6), tinta, 0.09)
	_caixa(Vector3(0.0, 0.9, 1.81), Vector3(0.5, 0.45, 0.04), ferro)
	for grade: int in 6:
		_caixa(Vector3(0.0, 0.93 + grade * 0.07, 1.84), Vector3(0.46, 0.02, 0.02), Color(0.4, 0.4, 0.38))
	_caixa(Vector3(0.0, 0.55, -0.5), Vector3(0.6, 0.5, 1.4), ferro, 0.04)
	_caixa(Vector3(0.0, 0.42, 1.35), Vector3(1.3, 0.1, 0.12), ferro)
	_caixa(Vector3(0.0, 1.05, 0.12), Vector3(0.5, 0.42, 0.16), tinta * 0.8, 0.04)
	_tubo(Vector3(0.0, 1.35, 0.05), Vector3(0.0, 1.58, -0.22), 0.025, 0.025, ferro, 6)
	for gomo: int in 12:
		var a: float = gomo * TAU / 12.0
		var b: float = (gomo + 1) * TAU / 12.0
		var x: Vector3 = Vector3.RIGHT * 0.2
		var y: Vector3 = Vector3(0.0, 0.13, 0.15)
		_tubo(Vector3(0.0, 1.58, -0.22) + x * cos(a) + y * sin(a), Vector3(0.0, 1.58, -0.22) + x * cos(b) + y * sin(b), 0.018, 0.018, ferro, 5)
	_caixa(Vector3(0.0, 1.05, -0.75), Vector3(0.46, 0.1, 0.42), ferro, 0.04)
	_caixa(Vector3(0.0, 1.12, -0.97), Vector3(0.46, 0.36, 0.08), ferro, 0.03)
	_tubo(Vector3(0.22, 1.4, 1.2), Vector3(0.22, 2.1, 1.2), 0.035, 0.04, Color(0.2, 0.1, 0.06), 8)
	for lado: float in [-1.0, 1.0]:
		_tubo(Vector3(lado * 0.36, 1.25, 1.7), Vector3(lado * 0.36, 1.25, 1.8), 0.09, 0.1, Color(0.6, 0.6, 0.55), 10, true)


func _toras() -> void:
	var qual: int = 0
	for fila: int in 3:
		for vez: int in 4 - fila:
			var x: float = (vez - (3 - fila) * 0.5) * 0.52
			var y: float = 0.26 + fila * 0.45
			var torto: float = sin(qual * 2.3) * 0.12
			_tubo(Vector3(x, y, -2.1 + torto), Vector3(x, y, 2.1 + torto), 0.255, 0.24, Color(0.24, 0.18, 0.13) * (0.85 + 0.3 * absf(sin(qual))), 9)
			for ponta: float in [-1.0, 1.0]:
				var c: Vector3 = Vector3(x, y, 2.1 * ponta + torto)
				_tubo(c, c + Vector3.BACK * ponta * 0.01, 0.25, 0.01, Color(0.42, 0.3, 0.18), 9)
			qual += 1


func _espantalho() -> void:
	_tubo(Vector3.ZERO, Vector3(0.0, 1.9, 0.0), 0.04, 0.035, PAU, 6)
	_tubo(Vector3(-0.75, 1.42, 0.0), Vector3(0.75, 1.46, 0.0), 0.035, 0.03, PAU, 6)
	_caixa(Vector3(0.0, 0.92, 0.0), Vector3(0.42, 0.56, 0.24), Color(0.2, 0.07, 0.06), 0.08)
	for lado: float in [-1.0, 1.0]:
		_tubo(Vector3(lado * 0.18, 1.4, 0.0), Vector3(lado * 0.64, 1.42, 0.0), 0.11, 0.09, Color(0.2, 0.07, 0.06), 8)
		_tubo(Vector3(lado * 0.62, 1.42, 0.0), Vector3(lado * 0.8, 1.36, 0.0), 0.05, 0.11, PALHA, 6)
		_tubo(Vector3(lado * 0.1, 0.95, 0.0), Vector3(lado * 0.13, 0.42, 0.0), 0.11, 0.1, Color(0.09, 0.1, 0.14), 8)
	_bola(Vector3(0.0, 1.7, 0.0), Vector3(0.16, 0.19, 0.16), Color(0.46, 0.38, 0.25), 10)
	_tubo(Vector3(0.0, 1.8, 0.0), Vector3(0.0, 1.82, 0.0), 0.3, 0.29, PALHA * 0.8, 12, true)
	_tubo(Vector3(0.0, 1.82, 0.0), Vector3(0.02, 2.05, 0.0), 0.15, 0.08, PALHA * 0.7, 10, true)


func _cocho() -> void:
	var tabua: Color = PAU * 1.3
	_caixa(Vector3(0.0, 0.22, 0.0), Vector3(2.0, 0.06, 0.5), tabua)
	for lado: float in [-1.0, 1.0]:
		_caixa(Vector3(0.0, 0.22, lado * 0.25), Vector3(2.0, 0.36, 0.05), tabua)
		_caixa(Vector3(lado * 1.0, 0.0, 0.0), Vector3(0.08, 0.62, 0.56), tabua * 0.8)
	_caixa(Vector3(0.0, 0.42, 0.0), Vector3(1.9, 0.02, 0.44), Color(0.03, 0.04, 0.035))


func _caixa_correio() -> void:
	_caixa(Vector3.ZERO, Vector3(0.09, 1.05, 0.09), PAU)
	_caixa(Vector3(0.0, 1.05, 0.06), Vector3(0.2, 0.22, 0.46), Color(0.3, 0.32, 0.33), 0.06)


## Casco a partir de fatias: em cada z, meia largura em cima, meia largura embaixo, altura da borda e da quilha.
func _casco(fatias: Array[Array], cor: Color, dentro: Color) -> void:
	for vez: int in fatias.size() - 1:
		var a: Array = fatias[vez]
		var b: Array = fatias[vez + 1]
		for lado: float in [-1.0, 1.0]:
			var pontos: Array[Vector3] = [Vector3(lado * a[1], a[3], a[0]), Vector3(lado * a[2], a[4], a[0]), Vector3(lado * b[2], b[4], b[0]), Vector3(lado * b[1], b[3], b[0])]
			var fora: Vector3 = (pontos[1] - pontos[0]).cross(pontos[2] - pontos[0]).normalized()
			fora = fora if fora.x * lado > 0.0 else -fora
			_lapis.set_color(cor)
			PecaMalha.quadro(_lapis, pontos, [fora, fora, fora, fora], Vector3.ZERO)
			_lapis.set_color(dentro)
			PecaMalha.quadro(_lapis, pontos, [-fora, -fora, -fora, -fora], Vector3.ZERO)
			# Fundo, por fora.
			var fundo: Array[Vector3] = [Vector3(lado * a[2], a[4], a[0]), Vector3(0.0, a[4] - 0.12, a[0]), Vector3(0.0, b[4] - 0.12, b[0]), Vector3(lado * b[2], b[4], b[0])]
			_lapis.set_color(Color(0.2, 0.06, 0.04))
			PecaMalha.quadro(_lapis, fundo, [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], Vector3.ZERO)


## Barco de pesca de madeira, com a proa em +Z e uma casinha de comando.
func _barco() -> void:
	var azul: Color = Color(0.06, 0.16, 0.24)
	var branco: Color = Color(0.5, 0.49, 0.44)
	_casco([[-3.2, 1.05, 0.8, 1.0, 0.15], [-1.6, 1.25, 0.95, 0.98, 0.1], [0.4, 1.25, 0.9, 1.0, 0.1], [2.0, 0.9, 0.5, 1.15, 0.16], [3.0, 0.42, 0.14, 1.36, 0.3], [3.5, 0.03, 0.02, 1.5, 0.55]] as Array[Array], azul, PAU * 1.2)
	_caixa(Vector3(0.0, 0.15, -3.2), Vector3(2.0, 0.85, 0.08), azul)
	_caixa(Vector3(0.0, 0.5, -1.25), Vector3(2.0, 0.05, 3.9), PAU * 1.35)
	for lado: float in [-1.0, 1.0]:
		_tubo(Vector3(lado * 1.07, 1.02, -3.2), Vector3(lado * 1.27, 1.0, -1.6), 0.05, 0.05, branco, 5)
		_tubo(Vector3(lado * 1.27, 1.0, -1.6), Vector3(lado * 1.27, 1.02, 0.4), 0.05, 0.05, branco, 5)
		_tubo(Vector3(lado * 1.27, 1.02, 0.4), Vector3(lado * 0.92, 1.17, 2.0), 0.05, 0.05, branco, 5)
		_tubo(Vector3(lado * 0.92, 1.17, 2.0), Vector3(lado * 0.04, 1.52, 3.5), 0.05, 0.05, branco, 5)
	_caixa(Vector3(0.0, 0.55, 0.5), Vector3(1.5, 1.5, 1.4), branco, 0.03)
	_caixa(Vector3(0.0, 2.05, 0.5), Vector3(1.8, 0.08, 1.75), azul, 0.02)
	_caixa(Vector3(0.0, 1.4, 1.2), Vector3(1.2, 0.42, 0.03), Color(0.03, 0.04, 0.05))
	for lado: float in [-1.0, 1.0]:
		_caixa(Vector3(lado * 0.75, 1.4, 0.5), Vector3(0.03, 0.42, 0.9), Color(0.03, 0.04, 0.05))
	_tubo(Vector3(0.0, 2.1, 0.0), Vector3(0.0, 3.9, 0.0), 0.05, 0.03, PAU, 6)
	_caixa(Vector3(0.45, 0.55, -2.2), Vector3(0.6, 0.35, 0.8), Color(0.35, 0.2, 0.05))
	_caixa(Vector3(-0.4, 0.55, -1.7), Vector3(0.9, 0.12, 0.9), Color(0.05, 0.12, 0.1), 0.05)


## Um vão de 3 m de alambrado com arame farpado em cima.
func _cerca_militar() -> void:
	var cinza: Color = Color(0.3, 0.31, 0.3)
	_tubo(Vector3(-1.5, 0.0, 0.0), Vector3(-1.5, 2.5, 0.0), 0.045, 0.045, cinza, 6)
	_tubo(Vector3(-1.5, 2.5, 0.0), Vector3(-1.5, 2.95, 0.35), 0.035, 0.03, cinza, 5)
	for y: float in [0.08, 2.45]:
		_tubo(Vector3(-1.5, y, 0.0), Vector3(1.5, y, 0.0), 0.022, 0.022, cinza, 4)
	for vez: int in 3:
		_tubo(Vector3(-1.5, 2.6 + vez * 0.16, 0.08 + vez * 0.13), Vector3(1.5, 2.6 + vez * 0.16, 0.08 + vez * 0.13), 0.012, 0.012, cinza * 0.8, 3)
	# A tela, em arames cruzados.
	_lapis.set_color(cinza * 0.9)
	for sinal: float in [-1.0, 1.0]:
		for vez: int in range(-8, 11):
			var x: float = vez * 0.3 if sinal > 0.0 else 3.0 - vez * 0.3
			var de: Vector2 = Vector2(x, 0.1)
			var ate: Vector2 = Vector2(x + sinal * 2.35, 2.45)
			var corte: PackedVector2Array = Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([de, ate]), PackedVector2Array([Vector2(0, 0), Vector2(3, 0), Vector2(3, 3), Vector2(0, 3)]))[0] if (maxf(de.x, ate.x) > 0.05 and minf(de.x, ate.x) < 2.95) else PackedVector2Array()
			if corte.size() < 2:
				continue
			var a: Vector3 = Vector3(corte[0].x - 1.5, corte[0].y, 0.0)
			var b: Vector3 = Vector3(corte[1].x - 1.5, corte[1].y, 0.0)
			var grosso: Vector3 = (b - a).cross(Vector3.BACK).normalized() * 0.007
			for olha: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
				PecaMalha.quadro(_lapis, [a - grosso, a + grosso, b + grosso, b - grosso], [olha, olha, olha, olha], Vector3.ZERO)


## Trincheira de sacos de areia.
func _sacos_areia() -> void:
	for fila: int in 4:
		for vez: int in 6 - fila % 2:
			var x: float = -1.35 + vez * 0.54 + (fila % 2) * 0.27
			var claro: float = 0.85 + 0.3 * fposmod(vez * 0.37 + fila * 0.61, 1.0)
			_caixa(Vector3(x, fila * 0.21, sin(vez * 2.1 + fila) * 0.04), Vector3(0.56, 0.23, 0.36), Color(0.27, 0.23, 0.15) * claro, 0.08)


func _tambores() -> void:
	for ficha: Array in [[Vector3(-0.35, 0.0, 0.0), Color(0.12, 0.16, 0.08)], [Vector3(0.32, 0.0, 0.12), Color(0.3, 0.09, 0.03)], [Vector3(0.02, 0.0, -0.58), Color(0.12, 0.16, 0.08)]]:
		var pe: Vector3 = ficha[0]
		_tubo(pe, pe + Vector3.UP * 0.88, 0.29, 0.29, ficha[1] as Color, 12, true)
		for y: float in [0.02, 0.3, 0.58, 0.85]:
			_tubo(pe + Vector3.UP * y, pe + Vector3.UP * (y + 0.03), 0.303, 0.303, (ficha[1] as Color) * 0.8, 12)


## Aviãozinho caído: nariz em +Z, uma asa partida e a cauda torta.
func _aviao() -> void:
	var branco: Color = Color(0.46, 0.46, 0.42)
	var faixa: Color = Color(0.32, 0.07, 0.04)
	var fatias: Array[Vector3] = [Vector3(3.2, 0.32, 0.95), Vector3(2.6, 0.58, 0.95), Vector3(1.6, 0.72, 1.1), Vector3(-0.4, 0.74, 1.15), Vector3(-2.2, 0.46, 1.2), Vector3(-4.4, 0.16, 1.42)]
	for vez: int in fatias.size() - 1:
		_tubo(Vector3(0.0, fatias[vez].z, fatias[vez].x), Vector3(0.0, fatias[vez + 1].z, fatias[vez + 1].x), fatias[vez].y, fatias[vez + 1].y, faixa if vez == 1 else branco, 12)
	_tubo(Vector3(0.0, 0.95, 3.2), Vector3(0.0, 0.95, 3.5), 0.32, 0.05, faixa, 12)
	_caixa(Vector3(0.0, 0.1, 3.48), Vector3(0.14, 1.7, 0.05), Color(0.05, 0.05, 0.05))
	_caixa(Vector3(0.0, 1.52, 0.9), Vector3(1.1, 0.5, 1.6), Color(0.04, 0.05, 0.06), 0.16)
	_caixa(Vector3(0.0, 1.98, 0.6), Vector3(1.4, 0.12, 1.5), branco, 0.03)
	# A asa inteira e o toco da outra.
	_caixa(Vector3(3.0, 1.96, 0.6), Vector3(4.8, 0.14, 1.4), branco, 0.04)
	_caixa(Vector3(4.9, 1.97, 0.6), Vector3(0.9, 0.15, 1.42), faixa, 0.04)
	_tubo(Vector3(0.6, 0.8, 0.7), Vector3(2.6, 1.98, 0.7), 0.04, 0.04, branco, 5)
	_caixa(Vector3(-1.0, 1.96, 0.6), Vector3(0.9, 0.14, 1.4), branco, 0.04)
	_caixa(Vector3(-3.4, 0.0, -0.4), Vector3(3.6, 0.14, 1.3), branco * 0.9, 0.04)
	_caixa(Vector3(0.0, 1.45, -4.2), Vector3(2.6, 0.08, 0.7), branco, 0.03)
	_caixa(Vector3(0.0, 1.45, -4.3), Vector3(0.09, 1.3, 0.8), faixa, 0.03)


## Cruz de Santo André na passagem de nível.
func _sinal_trem() -> void:
	_tubo(Vector3.ZERO, Vector3(0.0, 3.0, 0.0), 0.05, 0.05, Color(0.4, 0.4, 0.38), 6, true)
	for sinal: float in [-1.0, 1.0]:
		var rumo: Vector3 = Vector3(sinal * 0.62, 0.42, 0.0)
		var meio: Vector3 = Vector3(0.0, 2.7, 0.06 + 0.012 * sinal)
		var largo: Vector3 = Vector3(-rumo.y, rumo.x, 0.0).normalized() * 0.09
		for olha: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			_lapis.set_color(Color(0.55, 0.54, 0.5))
			PecaMalha.quadro(_lapis, [meio - rumo - largo, meio - rumo + largo, meio + rumo + largo, meio + rumo - largo], [olha, olha, olha, olha], Vector3.ZERO)
			_lapis.set_color(Color(0.4, 0.05, 0.03))
			for ponta: float in [-1.0, 1.0]:
				var de: Vector3 = meio + rumo * ponta * 0.72 + olha * 0.004
				PecaMalha.quadro(_lapis, [de - largo * 0.9, de + largo * 0.9, de + rumo * ponta * 0.26 + largo * 0.9, de + rumo * ponta * 0.26 - largo * 0.9], [olha, olha, olha, olha], Vector3.ZERO)
	_caixa(Vector3(0.0, 2.05, 0.06), Vector3(0.6, 0.22, 0.03), Color(0.55, 0.54, 0.5))
	for x: float in [-0.2, 0.2]:
		_tubo(Vector3(x, 2.16, 0.07), Vector3(x, 2.16, 0.12), 0.08, 0.08, Color(0.25, 0.02, 0.01), 8, true)
