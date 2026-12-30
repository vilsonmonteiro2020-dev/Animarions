extends SceneTree
## Monta as malhas do mundo com o que ferramentas/moldar_vale.py calculou.
##
##   godot --headless -s ferramentas/assar_vale.gd -- PASTA_DOS_MOLDES [parte/total]
## Depois rode ferramentas/assar_cidade.gd, que refaz os caminhos dos zumbis.

const PASTA: String = "res://mundo/cidade/"
const TINTAS: Dictionary[String, String] = {
	"asfalto": "res://mundo/clima/chao_molhado.tres", "concreto": PASTA + "materiais/concreto_rua.tres", "calcada": PASTA + "materiais/calcada.tres",
	"pedra": PASTA + "materiais/pedra.tres", "faixa": PASTA + "materiais/faixa.tres", "metal_escuro": "res://mundo/materiais/metal_escuro.tres",
	"terra": PASTA + "vale/terra.tres", "terra_longe": PASTA + "vale/terra_longe.tres", "serra": PASTA + "vale/serra.tres", "asfalto_longe": PASTA + "vale/asfalto_longe.tres",
	"mar": PASTA + "vale/mar.tres", "brita": PASTA + "materiais/brita.tres", "madeira": "res://mundo/cidade/materiais/madeira_velha.tres",
}

const LARGURA: int = 2304

var _tudo: PackedByteArray
var _tintas: Dictionary[String, Material] = {}


func _initialize() -> void:
	_assar.call_deferred()


func _assar() -> void:
	var de: String = OS.get_cmdline_user_args()[0]
	_tudo = FileAccess.get_file_as_bytes(de + "/moldes.bin")
	var indice: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(de + "/moldes.json"))
	# "1/3" faz só a segunda de três partes: assim várias janelas trabalham ao mesmo tempo.
	var fatia: PackedStringArray = (OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "0/1").split("/")
	for pasta: String in ["quadras", "vistas"]:
		DirAccess.make_dir_recursive_absolute(PASTA + pasta)
	for nome: String in TINTAS:
		_tintas[nome] = load(TINTAS[nome])
	var vistas: Array = indice["vistas"].keys()
	var casas: Array = indice["quadras"].keys()
	for qual: int in range(int(fatia[0]), vistas.size() + casas.size(), int(fatia[1])):
		if qual < vistas.size():
			var ficha: Dictionary = indice["vistas"][vistas[qual]]
			var vista: DadosVista = DadosVista.new()
			vista.malha = _malha(ficha["malha"])
			for tipo: String in ["arvores", "milho", "trigo"]:
				if ficha.has(tipo):
					vista.set(tipo, _fatia(ficha[tipo]).to_float32_array())
			_gravar(vista, "vistas/" + vistas[qual])
			continue
		var casa: String = casas[qual - vistas.size()]
		var quadra: DadosQuadra = DadosQuadra.new()
		quadra.chao = _malha(indice["chaos"].get(casa, []))
		quadra.detalhes = _malha(indice["detalhes"].get(casa, []))
		quadra.solo = _fatia(indice["duros"][casa][0]).to_vector3_array()
		_gravar(quadra, "quadras/" + casa)
	if int(fatia[0]) > 0:
		quit()
		return
	var cidade: DadosCidade = DadosCidade.new()
	cidade.quadras = indice["quadras"]
	for quadra: Dictionary in cidade.quadras.values():
		for tipo: String in ["arvores", "moitas", "pedras", "zumbis"]:
			quadra[tipo] = _pontos(quadra[tipo])
		for tipo: String in quadra["lavouras"]:
			quadra["lavouras"][tipo] = _pontos(quadra["lavouras"][tipo])
	cidade.pisos = _fatia(indice["pisos"])
	cidade.alturas = _fatia(indice["alturas"]).to_float32_array()
	for no: Array in indice["nos"]:
		cidade.nos.append(Vector2(no[0], no[1]))
	for par: Array in indice["arestas"]:
		cidade.trechos.append_array([int(par[0]), int(par[1])])
	for rua: Array in indice["ruas"]:
		cidade.nomes.append(rua[0])
		var linha: PackedVector2Array = []
		for ponto: Array in rua[1]:
			linha.append(Vector2(ponto[0], ponto[1]))
		cidade.linhas.append(linha)
	cidade.lugares = indice["lugares"]
	_gravar(cidade, "vale")
	# O relevo também vira foto, para o capim saber em que altura nascer.
	var larga: int = LARGURA / 4 + 1
	var foto: Image = Image.create_from_data(larga, cidade.alturas.size() / larga, false, Image.FORMAT_RF, cidade.alturas.to_byte_array())
	foto.convert(Image.FORMAT_RH)
	_gravar(ImageTexture.create_from_image(foto), "vale/alturas")
	print("%d quadras, %d vistas" % [indice["quadras"].size(), indice["vistas"].size()])
	quit()


func _pontos(lista: Array) -> PackedVector3Array:
	var pontos: PackedVector3Array = []
	for v: Array in lista:
		pontos.append(Vector3(v[0], v[1], v[2]))
	return pontos


func _fatia(onde: Array) -> PackedByteArray:
	return _tudo.slice(int(onde[0]), int(onde[0]) + int(onde[1]))


func _malha(partes: Array) -> ArrayMesh:
	if partes.is_empty():
		return null
	var malha: ArrayMesh = ArrayMesh.new()
	for parte: Dictionary in partes:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _fatia(parte["p"]).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = _fatia(parte["n"]).to_vector3_array()
		a[Mesh.ARRAY_INDEX] = _fatia(parte["i"]).to_int32_array()
		# O relevo é pintado pela posição no mundo e dispensa o resto.
		if String(parte["m"]) not in ["terra", "terra_longe", "serra", "asfalto_longe", "mar"]:
			a[Mesh.ARRAY_TEX_UV] = _fatia(parte["uv"]).to_vector2_array()
			if String(parte["m"]) != "metal_escuro":
				var tangentes: PackedFloat32Array = []
				for vez: int in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
					tangentes.append_array([1.0, 0.0, 0.0, 1.0])
				a[Mesh.ARRAY_TANGENT] = tangentes
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		malha.surface_set_material(malha.get_surface_count() - 1, _tintas[parte["m"]])
	return malha


func _gravar(coisa: Resource, nome: String) -> void:
	var erro: Error = ResourceSaver.save(coisa, PASTA + nome + ".res", ResourceSaver.FLAG_COMPRESS)
	assert(erro == OK, nome)
