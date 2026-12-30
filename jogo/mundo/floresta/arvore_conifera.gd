class_name ArvoreConifera
extends ArvoreFolhosa
## Pinheiro alto: tronco reto e galhos em rodas, compridos embaixo e curtos na ponta, um pouco caídos.

## Cada galho: de onde sai, rumo e comprimento.
var _agulhas: Array[Array] = []


func _crescer() -> void:
	var alto: float = _sorte.randf_range(13.2, 14.6)
	var tombo: Vector3 = Vector3(_sorte.randf_range(-0.25, 0.25), 0.0, _sorte.randf_range(-0.25, 0.25))
	var eixo: PackedVector3Array = []
	var grossura: PackedFloat32Array = []
	for parte: float in [-0.03, 0.0, 0.025, 0.08, 0.3, 0.6, 0.85, 1.0]:
		eixo.append(Vector3.UP * alto * parte + tombo * sin(maxf(parte, 0.0) * 2.0))
		grossura.append(0.03 + 0.18 * (1.0 - maxf(parte, 0.0)) + 0.14 * exp(-maxf(parte, 0.0) * 45.0))
	_galhos.append([eixo, grossura])
	# Galhos secos, onde a sombra já matou as agulhas.
	for vez: int in 9:
		var giro: float = _sorte.randf() * TAU
		var de: Vector3 = Vector3.UP * _sorte.randf_range(2.2, 4.0)
		var rumo: Vector3 = Vector3(cos(giro), _sorte.randf_range(-0.35, 0.1), sin(giro)).normalized()
		_galhos.append([PackedVector3Array([de, de + rumo * _sorte.randf_range(0.5, 1.4)]), PackedFloat32Array([0.035, 0.008])])
	var pe: float = _sorte.randf_range(3.6, 4.2)
	var y: float = pe
	var volta: float = 0.0
	while y < alto - 0.25:
		var t: float = (y - pe) / (alto - pe)
		var comprido: float = 3.3 * pow(1.0 - t, 0.82) + 0.45
		# As rodas de baixo são ralas, como em árvore que cresceu apertada.
		comprido *= lerpf(0.72, 1.0, smoothstep(0.0, 0.16, t))
		var quantos: int = 6 if t < 0.6 else 5 if t < 0.85 else 4
		for galho: int in quantos:
			var giro: float = volta + TAU * galho / quantos + _sorte.randf_range(-0.22, 0.22)
			var sobe: float = lerpf(-0.16, 0.55, t) + _sorte.randf_range(-0.12, 0.12)
			_agulhas.append([Vector3.UP * (y + _sorte.randf_range(-0.2, 0.2)) + tombo * sin(y / alto * 2.0),
				Vector3(cos(giro), sobe, sin(giro)).normalized(), comprido * _sorte.randf_range(0.8, 1.12)])
		volta += 0.9
		y += lerpf(0.82, 0.5, t)
	_agulhas.append([Vector3.UP * (alto - 0.75) + tombo * 0.9, Vector3.UP, 1.3])


func _miolo(ponto: Vector3) -> Vector3:
	return Vector3(0.0, ponto.y - 0.4, 0.0)


func copa(simples: bool = false) -> ArrayMesh:
	var lapis: SurfaceTool = SurfaceTool.new()
	lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
	for indice: int in range(0, _agulhas.size(), 2 if simples else 1):
		var galho: Array = _agulhas[indice]
		var tamanho: float = float(galho[2]) * (1.22 if simples else 1.0)
		# Duas folhas em V deitado: de lado e de baixo sempre se vê uma de frente.
		for giro: float in [0.62, -0.62]:
			_folhas(lapis, galho[0], galho[1], tamanho, giro, 1 if simples else 2)
	return lapis.commit()
