extends SceneTree
## Monta as malhas da cidade com o que ferramentas/moldar_manhattan.py calculou.
##
##   godot --headless -s ferramentas/assar_manhattan.gd -- PASTA_DOS_MOLDES [parte/total]
## Depois rode ferramentas/assar_cidade.gd, que refaz os caminhos dos zumbis.

const PASTA: String = "res://mundo/cidade/"
const PROPRIOS: Dictionary[String, String] = {"asfalto": "res://mundo/clima/chao_molhado.tres", "concreto": "res://mundo/cidade/materiais/concreto_rua.tres"}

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
		for antigo: String in DirAccess.get_files_at(PASTA + pasta):
			if not (indice[pasta] as Dictionary).has(antigo.get_basename()):
				DirAccess.remove_absolute(PASTA + pasta + "/" + antigo)
	for nome: String in ["asfalto", "concreto", "calcada", "pedra", "grama_rala", "faixa", "ao_longe", "anuncios", "anuncios_acesos", "terreo", "fachada_tijolo", "pedra_nobre", "vidro"]:
		_tintas[nome] = load(PROPRIOS.get(nome, PASTA + "materiais/%s.tres" % nome))
	var vistas: Array = indice["vistas"].keys()
	var casas: Array = indice["quadras"].keys()
	for qual: int in range(int(fatia[0]), vistas.size() + casas.size(), int(fatia[1])):
		if qual < vistas.size():
			_gravar(_malha(indice["vistas"][vistas[qual]]), "vistas/" + vistas[qual])
			continue
		var casa: String = casas[qual - vistas.size()]
		var quadra: DadosQuadra = DadosQuadra.new()
		quadra.chao = _malha(indice["chaos"].get(casa, []))
		quadra.detalhes = _malha(indice["detalhes"].get(casa, []))
		quadra.solo = _fatia(indice["duros"][casa][0]).to_vector3_array()
		quadra.paredes = _fatia(indice["duros"][casa][1]).to_vector3_array()
		_gravar(quadra, "quadras/" + casa)
	if int(fatia[0]) > 0:
		quit()
		return
	var cidade: DadosCidade = DadosCidade.new()
	cidade.quadras = indice["quadras"]
	cidade.pisos = _fatia(indice["pisos"])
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
	cidade.credito = indice["credito"]
	_gravar(cidade, "manhattan")
	print("%d quadras, %d vistas" % [indice["quadras"].size(), indice["vistas"].size()])
	quit()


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
		a[Mesh.ARRAY_TEX_UV] = _fatia(parte["uv"]).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = _fatia(parte["i"]).to_int32_array()
		if parte.has("t"):
			a[Mesh.ARRAY_TANGENT] = _fatia(parte["t"]).to_float32_array()
		if parte.has("uv2"):
			a[Mesh.ARRAY_TEX_UV2] = _fatia(parte["uv2"]).to_vector2_array()
		if parte.has("c"):
			a[Mesh.ARRAY_COLOR] = _fatia(parte["c"]).to_color_array()
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		malha.surface_set_material(malha.get_surface_count() - 1, _tintas[parte["m"]])
	return malha


func _gravar(coisa: Resource, nome: String) -> void:
	var erro: Error = ResourceSaver.save(coisa, PASTA + nome + ".res", ResourceSaver.FLAG_COMPRESS)
	assert(erro == OK, nome)
