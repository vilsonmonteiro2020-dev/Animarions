@tool
class_name PecaMalha
extends RefCounted
## Funções comuns para gerar a malha das peças de cenário.


## Peça miúda ou guardada dentro de casa: some de longe e não faz sombra. Cada uma a menos alivia o celular.
static func so_de_perto(raiz: Node, alcance: float) -> void:
	for no: Node in raiz.find_children("*", "GeometryInstance3D", true, false) + ([raiz] if raiz is GeometryInstance3D else []):
		var malha: GeometryInstance3D = no
		malha.visibility_range_end = alcance
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Acrescenta um retângulo. O lado visível é o de direita × cima.
static func face(construtor: SurfaceTool, centro: Vector3, direita: Vector3, cima: Vector3,
		largura: float, altura: float, desloca: Vector3 = Vector3.ZERO) -> void:
	var dx: Vector3 = direita * largura * 0.5
	var dy: Vector3 = cima * altura * 0.5
	var cantos: Array[Vector3] = [centro - dx - dy, centro - dx + dy, centro + dx + dy, centro + dx - dy]
	construtor.set_normal(direita.cross(cima))
	for indice: int in [0, 1, 2, 0, 2, 3]:
		var ponto: Vector3 = cantos[indice]
		# Textura em metros, contada a partir da base da peça.
		var medida: Vector3 = ponto + desloca
		construtor.set_uv(Vector2(medida.dot(direita), -medida.dot(cima)))
		construtor.add_vertex(ponto)


## Caixa com quinas quebradas, que pegam luz como em objetos de verdade.
static func caixa(construtor: SurfaceTool, centro: Vector3, tamanho: Vector3, chanfro: float,
		desloca: Vector3 = Vector3.ZERO) -> void:
	var meio: Vector3 = tamanho * 0.5
	var c: float = minf(chanfro, minf(meio.x, minf(meio.y, meio.z)) * 0.9)
	var liso: Vector3 = tamanho - Vector3.ONE * c * 2.0
	face(construtor, centro + Vector3(0, 0, meio.z), Vector3.RIGHT, Vector3.UP, liso.x, liso.y, desloca)
	face(construtor, centro - Vector3(0, 0, meio.z), Vector3.LEFT, Vector3.UP, liso.x, liso.y, desloca)
	face(construtor, centro + Vector3(meio.x, 0, 0), Vector3.FORWARD, Vector3.UP, liso.z, liso.y, desloca)
	face(construtor, centro - Vector3(meio.x, 0, 0), Vector3.BACK, Vector3.UP, liso.z, liso.y, desloca)
	face(construtor, centro + Vector3(0, meio.y, 0), Vector3.RIGHT, Vector3.FORWARD, liso.x, liso.z, desloca)
	face(construtor, centro - Vector3(0, meio.y, 0), Vector3.RIGHT, Vector3.BACK, liso.x, liso.z, desloca)
	if c <= 0.0:
		return
	var dentro: Vector3 = liso * 0.5
	for eixo: int in 3:
		var a: int = (eixo + 1) % 3
		var b: int = (eixo + 2) % 3
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var na: Vector3 = Vector3.ZERO
				var nb: Vector3 = Vector3.ZERO
				na[a] = sa
				nb[b] = sb
				var canto: Vector3 = Vector3.ZERO
				canto[a] = dentro[a] * sa
				canto[b] = dentro[b] * sb
				var longo: Vector3 = Vector3.ZERO
				longo[eixo] = dentro[eixo]
				quadro(construtor,
					[centro + canto + na * c - longo, centro + canto + na * c + longo,
						centro + canto + nb * c + longo, centro + canto + nb * c - longo],
					[na, na, nb, nb], desloca)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var ponta: Vector3 = centro + dentro * Vector3(sx, sy, sz)
				triangulo(construtor,
					[ponta + Vector3(sx * c, 0, 0), ponta + Vector3(0, sy * c, 0), ponta + Vector3(0, 0, sz * c)],
					[Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)], desloca)


## Cilindro ao longo de um eixo (0 = x, 1 = y, 2 = z).
static func cilindro(construtor: SurfaceTool, centro: Vector3, raio: float, comprimento: float,
		eixo: int, lados: int, desloca: Vector3 = Vector3.ZERO) -> void:
	var ao_longo: Vector3 = Vector3.ZERO
	ao_longo[eixo] = comprimento * 0.5
	var u: Vector3 = Vector3.ZERO
	var v: Vector3 = Vector3.ZERO
	u[(eixo + 1) % 3] = 1.0
	v[(eixo + 2) % 3] = 1.0
	for lado: int in lados:
		var n0: Vector3 = u * cos(TAU * lado / lados) + v * sin(TAU * lado / lados)
		var n1: Vector3 = u * cos(TAU * (lado + 1) / lados) + v * sin(TAU * (lado + 1) / lados)
		quadro(construtor, [centro + n0 * raio - ao_longo, centro + n0 * raio + ao_longo,
			centro + n1 * raio + ao_longo, centro + n1 * raio - ao_longo], [n0, n0, n1, n1], desloca)
		for ponta: float in [-1.0, 1.0]:
			var normal: Vector3 = ao_longo.normalized() * ponta
			triangulo(construtor, [centro + ao_longo * ponta, centro + n0 * raio + ao_longo * ponta,
				centro + n1 * raio + ao_longo * ponta], [normal, normal, normal], desloca)


## Contorno (z, y) esticado em x, estreitando para cima: carroceria, capota, para-brisa.
static func perfil(construtor: SurfaceTool, contorno: PackedVector2Array, largura: float,
		afina: float, desloca: Vector3 = Vector3.ZERO) -> void:
	var baixo: float = INF
	var alto: float = -INF
	for ponto: Vector2 in contorno:
		baixo = minf(baixo, ponto.y)
		alto = maxf(alto, ponto.y)
	var lateral: Callable = func(ponto: Vector2, lado: float) -> Vector3:
		var quanto: float = (ponto.y - baixo) / maxf(alto - baixo, 0.001)
		return Vector3(lado * (largura * 0.5 - afina * quanto * quanto), ponto.y, ponto.x)
	var horario: bool = Geometry2D.is_polygon_clockwise(contorno)
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(contorno)
	for lado: float in [-1.0, 1.0]:
		var normal: Vector3 = Vector3(lado, afina / maxf(alto - baixo, 0.001), 0.0).normalized()
		for i: int in range(0, indices.size(), 3):
			triangulo(construtor, [lateral.call(contorno[indices[i]], lado),
				lateral.call(contorno[indices[i + 1]], lado), lateral.call(contorno[indices[i + 2]], lado)],
				[normal, normal, normal], desloca)
	var total: int = contorno.size()
	var normais: Array[Vector3] = []
	for i: int in total:
		var trecho: Vector2 = contorno[(i + 1) % total] - contorno[i]
		var fora: Vector2 = Vector2(trecho.y, -trecho.x).normalized() * (-1.0 if horario else 1.0)
		normais.append(Vector3(0.0, fora.y, fora.x))
	for i: int in total:
		var proximo: int = (i + 1) % total
		var n: Vector3 = normais[i]
		# Curva suave onde o contorno dobra pouco; quina viva onde dobra muito.
		var antes: Vector3 = normais[(i + total - 1) % total]
		var depois: Vector3 = normais[proximo]
		var n0: Vector3 = (n + antes).normalized() if n.dot(antes) > 0.75 else n
		var n1: Vector3 = (n + depois).normalized() if n.dot(depois) > 0.75 else n
		quadro(construtor, [lateral.call(contorno[i], -1.0), lateral.call(contorno[i], 1.0),
			lateral.call(contorno[proximo], 1.0), lateral.call(contorno[proximo], -1.0)],
			[n0, n0, n1, n1], desloca)


static func quadro(construtor: SurfaceTool, pontos: Array[Vector3], normais: Array[Vector3],
		desloca: Vector3) -> void:
	triangulo(construtor, [pontos[0], pontos[1], pontos[2]], [normais[0], normais[1], normais[2]], desloca)
	triangulo(construtor, [pontos[0], pontos[2], pontos[3]], [normais[0], normais[2], normais[3]], desloca)


## Vira o triângulo para o lado das normais, então a ordem dos pontos não importa.
static func triangulo(construtor: SurfaceTool, pontos: Array[Vector3], normais: Array[Vector3],
		desloca: Vector3) -> void:
	var media: Vector3 = normais[0] + normais[1] + normais[2]
	var ordem: Array[int] = [0, 1, 2]
	if (pontos[1] - pontos[0]).cross(pontos[2] - pontos[0]).dot(media) > 0.0:
		ordem = [0, 2, 1]
	var forte: int = media.abs().max_axis_index()
	for indice: int in ordem:
		var medida: Vector3 = pontos[indice] + desloca
		var uv: Vector2 = Vector2(medida.x, -medida.y)
		if forte == Vector3.AXIS_X:
			uv = Vector2(medida.z, -medida.y)
		elif forte == Vector3.AXIS_Y:
			uv = Vector2(medida.x, medida.z)
		construtor.set_normal(normais[indice])
		construtor.set_uv(uv)
		construtor.add_vertex(pontos[indice])


## Peça pronta para pendurar em portas, móveis e luminárias.
static func nova_caixa(tamanho: Vector3, posicao: Vector3, material: Material,
		chanfro: float = 0.006) -> MeshInstance3D:
	var construtor: SurfaceTool = SurfaceTool.new()
	construtor.begin(Mesh.PRIMITIVE_TRIANGLES)
	caixa(construtor, Vector3.ZERO, tamanho, chanfro, posicao)
	construtor.generate_tangents()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = construtor.commit()
	malha.material_override = material
	malha.position = posicao
	return malha
