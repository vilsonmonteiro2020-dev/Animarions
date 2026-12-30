class_name ArvoreFolhosa
extends RefCounted
## Desenha uma árvore de rua: raiz larga, tronco torto, galhos que se dividem e ramos com folha de verdade.

const RELEVO: Texture2D = preload("res://mundo/floresta/fotos/ramo_normal.png")

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
## Cada galho: pontos do eixo e grossura em cada um.
var _galhos: Array[Array] = []
## Onde nasce cada ramo de folhas e para onde ele cresce.
var _ramos: Array[PackedVector3Array] = []


func _init(semente: int) -> void:
	_sorte.seed = semente
	_crescer()


func _crescer() -> void:
	var topo: float = _sorte.randf_range(3.1, 3.8)
	var tombo: Vector3 = Vector3(_sorte.randf_range(-0.4, 0.4), 0.0, _sorte.randf_range(-0.4, 0.4))
	var tronco: PackedVector3Array = []
	var grossura: PackedFloat32Array = []
	for parte: float in [-0.12, 0.0, 0.05, 0.12, 0.3, 0.55, 0.8, 1.0]:
		tronco.append(Vector3.UP * topo * parte + tombo * sin(maxf(parte, 0.0) * 2.4))
		grossura.append(0.25 - 0.07 * parte + 0.24 * exp(-maxf(parte, 0.0) * 22.0))
	_galhos.append([tronco, grossura])
	var quantos: int = _sorte.randi_range(4, 5)
	for galho: int in quantos:
		var giro: float = TAU * galho / quantos + _sorte.randf_range(-0.35, 0.35)
		# Um deles continua o tronco para cima; os outros abrem.
		var abre: float = 0.25 if galho == 0 else _sorte.randf_range(0.7, 1.15)
		_galho(tronco[-1] - Vector3.UP * 0.12 * galho, Vector3(cos(giro) * abre, 1.0, sin(giro) * abre).normalized(),
			_sorte.randf_range(3.0, 4.6), 0.13, 0)
	# Galhos baixos, finos e quase deitados: fecham a copa por baixo.
	for galho: int in 4:
		var giro: float = TAU * (galho + 0.4) / 4.0 + _sorte.randf_range(-0.4, 0.4)
		_galho(tronco[-1].lerp(tronco[-3], _sorte.randf_range(0.0, 0.8)), Vector3(cos(giro), _sorte.randf_range(0.15, 0.5), sin(giro)).normalized(),
			_sorte.randf_range(1.9, 2.7), 0.06, 1)


func _galho(de: Vector3, rumo: Vector3, comprido: float, grosso: float, nivel: int) -> void:
	var eixo: PackedVector3Array = [de]
	var raios: PackedFloat32Array = [grosso]
	var ponto: Vector3 = de
	var passos: int = 4 if nivel == 0 else 2
	for passo: int in range(1, passos + 1):
		var torto: Vector3 = Vector3(_sorte.randf_range(-1, 1), _sorte.randf_range(-0.5, 0.9), _sorte.randf_range(-1, 1)) * 0.22
		rumo = (rumo + torto).normalized()
		ponto += rumo * comprido / passos
		eixo.append(ponto)
		raios.append(grosso * (1.0 - 0.8 * passo / passos))
		if nivel == 0 and passo > 1:
			for lado: float in [-1.0, 1.0]:
				var fora: Vector3 = rumo.cross(Vector3.UP).normalized() * lado
				_galho(ponto, (rumo * 0.7 + fora * _sorte.randf_range(0.6, 1.0) + Vector3.UP * _sorte.randf_range(-0.2, 0.35)).normalized(),
					comprido * _sorte.randf_range(0.34, 0.5), grosso * 0.42, 1)
		elif nivel == 1:
			for vez: int in 2:
				_ramos.append([ponto - rumo * (0.1 + 0.45 * vez), (rumo + _solto(1.1)).normalized()])
	_ramos.append([ponto - rumo * 0.3, rumo])
	_galhos.append([eixo, raios])


## De onde a copa se abre: a luz e a sombra das folhas contam daqui.
func _miolo(_ponto: Vector3) -> Vector3:
	return Vector3(0.0, 6.3, 0.0)


func _solto(quanto: float) -> Vector3:
	return Vector3(_sorte.randf_range(-1, 1), _sorte.randf_range(-0.7, 1), _sorte.randf_range(-1, 1)) * quanto


func tronco() -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tubo(lapis, _galhos[0][0], _galhos[0][1], 10)
	for indice: int in range(1, _galhos.size()):
		_tubo(lapis, _galhos[indice][0], _galhos[indice][1], 5 if (_galhos[indice][0] as PackedVector3Array).size() > 4 else 3)
	lapis.generate_tangents()
	return lapis.commit()


## De perto, muitos ramos pequenos e encurvados. "simples": a metade deles, maiores, para a meia distância.
func copa(simples: bool = false) -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for indice: int in range(0, _ramos.size(), 2 if simples else 1):
		var ramo: PackedVector3Array = _ramos[indice]
		var tamanho: float = _sorte.randf_range(1.25, 1.85) * (1.4 if simples else 1.0)
		var giro: float = _sorte.randf() * PI
		_folhas(lapis, ramo[0], ramo[1], tamanho, giro, 1 if simples else 2)
		_folhas(lapis, ramo[0], ramo[1], tamanho, giro + PI * 0.5, 1 if simples else 2)
	return lapis.commit()


func de_longe(casca: Material, folha: Material) -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tubo(lapis, [Vector3.DOWN * 0.3, Vector3.UP * 5.0], [0.26, 0.12], 4)
	lapis.generate_tangents()
	lapis.set_material(casca)
	var malha: ArrayMesh = lapis.commit()
	lapis = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for indice: int in range(0, _ramos.size(), 6):
		var ramo: PackedVector3Array = _ramos[indice]
		_folhas(lapis, ramo[0] - ramo[1] * 0.8, ramo[1], 4.2, indice * 1.3)
	lapis.set_material(folha)
	return lapis.commit(malha)


## Um ramo: nasce no galho, cresce no rumo dele, cai na ponta e se fecha dos lados, como uma concha.
func _folhas(lapis: SurfaceTool, de: Vector3, rumo: Vector3, tamanho: float, giro: float, dobras: int = 1) -> void:
	var lado: Vector3 = rumo.cross(Vector3.UP if absf(rumo.y) < 0.95 else Vector3.RIGHT).normalized().rotated(rumo, giro)
	var cima: Vector3 = lado.cross(rumo)
	if cima.y < 0.0:
		cima = -cima
	var tom: float = _sorte.randf()
	for linha: int in dobras:
		for coluna: int in dobras:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = (coluna + canto.x) / float(dobras)
				var v: float = (linha + canto.y) / float(dobras)
				var ponto: Vector3 = (de + rumo * tamanho * 0.98 * v + lado * (u - 0.5) * tamanho
					- cima * tamanho * absf(u - 0.5) * 0.42 * float(dobras > 1) + Vector3.DOWN * tamanho * 0.2 * v * v)
				var fora: Vector3 = ponto - _miolo(ponto)
				# No miolo chega pouco céu; em cima e nas pontas, muito.
				var ceu: float = clampf(0.5 + fora.length() * 0.15 + fora.y * 0.05, 0.5, 1.0)
				lapis.set_uv(Vector2(u, 1.0 - v))
				lapis.set_color(Color(v, ceu, tom))
				lapis.set_normal((fora + Vector3.UP * 2.6).normalized())
				lapis.set_tangent(Plane(lado, 1.0))
				lapis.add_vertex(ponto)


func _tubo(lapis: SurfaceTool, eixo: PackedVector3Array, raios: PackedFloat32Array, lados: int) -> void:
	var volta: float = 0.0
	var aneis: Array[PackedVector3Array] = []
	for no: int in eixo.size():
		var rumo: Vector3 = (eixo[mini(no + 1, eixo.size() - 1)] - eixo[maxi(no - 1, 0)]).normalized()
		var x: Vector3 = rumo.cross(Vector3.FORWARD if absf(rumo.z) < 0.9 else Vector3.RIGHT).normalized()
		var z: Vector3 = x.cross(rumo)
		var anel: PackedVector3Array = []
		for lado: int in lados + 1:
			var giro: float = TAU * lado / lados
			anel.append(x * cos(giro) + z * sin(giro))
		aneis.append(anel)
	# A casca dá um número inteiro de voltas, para não aparecer emenda.
	var voltas: float = maxf(roundf(TAU * raios[-1] / 0.9), 1.0)
	for trecho: int in eixo.size() - 1:
		var comprimento: float = eixo[trecho].distance_to(eixo[trecho + 1])
		for lado: int in lados:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var no: int = trecho + canto.y
				var fora: Vector3 = aneis[no][lado + canto.x]
				var raio: float = raios[no]
				if lados > 8:
					# Raízes: gomos largos rente ao chão, que somem subindo.
					raio += maxf(raio - 0.26, 0.0) * 0.7 * sin((lado + canto.x) * TAU / lados * 5.0)
				# Úmida e escura no pé.
				var claro: float = lerpf(0.5, 1.0, smoothstep(0.0, 1.3, eixo[no].y))
				lapis.set_color(Color(claro, claro * lerpf(1.06, 1.0, claro), claro))
				lapis.set_normal(fora)
				lapis.set_uv(Vector2(voltas * (lado + canto.x) / lados, (volta + comprimento * canto.y) / 0.9))
				lapis.add_vertex(eixo[no] + fora * raio)
		volta += comprimento
