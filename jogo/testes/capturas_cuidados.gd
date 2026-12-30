extends Node
## Fotos de sangue, curativos e mochila. Uso: xvfb-run godot --fixed-fps 60 res://testes/capturas_cuidados.tscn
## -- --pasta=/caminho --so=NOME. Nomes: mochila, armario, faixa_30, comprimido_35, tala_50, bandagem_velha,
## corte, golpe_6 (quadros depois do golpe), poca, parede, rastro, ferido.

var _pasta: String = "user://capturas"
var _so: String = ""
var _hospital: Hospital
var _interface: InterfaceJogo
var _horda: Horda
var _jogador: Jogador


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--pasta="):
			_pasta = argumento.trim_prefix("--pasta=")
		elif argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=")
	DirAccess.make_dir_recursive_absolute(_pasta)
	Configuracoes.caminho = "user://opcoes_cuidados_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", 1)
	Entrada.dispositivo = Entrada.Dispositivo.TOQUE
	seed(7)
	Partida.caminho = ""
	Partida.nova()
	var cidade: Cidade = (load("res://mundo/cidade/cidade.tscn") as PackedScene).instantiate()
	cidade.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cidade)
	_hospital = cidade.hospital
	_jogador = cidade.jogador
	_interface = cidade.interface
	_horda = cidade.horda
	_hospital.abertura.pular()
	_interface.visao.desfoque = 0.0
	RedeEletrica.de(_hospital).ligada = true
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.fraqueza = 0.0
	await _esperar(6)
	_horda.set_physics_process(false)
	_por(Vector3(24.0, 0.1, 1.6), -PI * 0.5, -0.05)
	await _esperar(20)
	var nome: String = _so.get_slice("_", 0)
	var numero: int = _so.get_slice("_", 1).to_int()
	match nome:
		"gesto":
			if _so.contains("bandagem"):
				_jogador.sobrevivencia.sangrar()
			await _instantes(_so.split("_"))
		"mochila", "armario":
			for id: String in ["analgesico", "bandagem", "agua_limpa", "lata_feijao", "maca", "cano", "faca_cozinha", "tala",
					"kit_medico", "chave_farmacia", "sanduiche"]:
				_jogador.inventario.adicionar(PilhaItem.new(_item(id), 3 if id in ["bandagem", "maca"] else 1))
			_equipar("mochila_media")
			_equipar("cano")
			_interface.inventario.mostrar(
				_hospital.get_node(^"Cozinha/Despensa") as Recipiente if nome == "armario" else null)
			_interface.inventario._selecionar(_jogador.inventario.pilhas[0])
			await _esperar(6)
		"faixa":
			_jogador.sobrevivencia.sangrar()
			await _gesto("bandagem", numero, 4.8)
		"comprimido":
			await _gesto("analgesico", numero, 3.8)
		"antibiotico":
			await _gesto("antibiotico", numero, 3.8)
		"tala":
			await _gesto("tala", numero, 3.6)
		"beber":
			await _gesto("agua_limpa", numero, 2.0)
		"comer":
			await _gesto("lata_feijao", numero, 2.0)
		"bandagem":
			_jogador.sobrevivencia.sangrar()
			await _gesto("bandagem", 100, 4.8)
			_jogador.mirando = true
			_jogador.set_physics_process(false)
			await _esperar(40)
		"corte":
			_jogador.sobrevivencia.sangrar()
			await _esperar(300)
			_jogador.mirando = true
			_jogador.set_physics_process(false)
			await _esperar(60)
		"rastro":
			_jogador.sobrevivencia.sangrar()
			await _esperar(420)
			_jogador.camera.inclinacao = -0.95
			await _esperar(20)
		"golpe", "poca", "parede", "corpo":
			await _brigar(nome, numero)
		"ferido":
			_jogador.sobrevivencia.ferir(26.0, &"MORTE_ZUMBI")
			await _esperar(numero)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_pasta, _so])
	print("desenhos ", _so, " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	DirAccess.remove_absolute(Configuracoes.caminho)
	get_tree().quit()


## Vários instantes do mesmo gesto, um arquivo por instante. Ex.: --so=gesto_bandagem_20_40_60
func _instantes(partes: PackedStringArray) -> void:
	_jogador.consumiu.emit(_item(partes[1].replace("-", "_")))
	var maos: MaosPrimeiraPessoa = _jogador.camera.maos
	for i: int in range(2, partes.size()):
		maos._tempo_gesto = MaosPrimeiraPessoa.DURACAO_GESTO[maos.gesto_atual()] * partes[i].to_int() / 100.0
		_horda.get_parent().process_mode = Node.PROCESS_MODE_PAUSABLE
		for quadro: int in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_pasta, partes[1], partes[i]])


func _brigar(nome: String, quadros: int) -> void:
	_equipar("faca_cozinha")
	if nome == "parede":
		_por(Vector3(24.0, 0.1, 1.3), 0.0, -0.05)
	var frente: Vector3 = Basis(Vector3.UP, _jogador.camera.guinada) * Vector3.FORWARD
	if nome == "parede":
		Sangue.de(self).jorrar(_jogador.global_position + Vector3.UP * 1.5 + frente * 0.4, frente, 1.0)
		Sangue.de(self).jorrar(_jogador.global_position + Vector3.UP * 1.3 + frente * 0.4, frente, 1.0)
		await _esperar(200)
		return
	var ficha: Horda.Ficha = Horda.Ficha.new()
	ficha.lugar = _jogador.global_position + frente * 1.05
	ficha.tipo = load("res://zumbis/lento.tres")
	ficha.aparencia = &"faminto"
	ficha.estado = Zumbi.Estado.PERSEGUINDO
	ficha.vida = 500.0
	_horda._dar_corpo(ficha)
	var zumbi: Zumbi = ficha.zumbi
	zumbi.look_at(_jogador.global_position)
	await _esperar(20)
	zumbi.set_physics_process(false)
	zumbi.vida = 500.0
	var golpes: int = 1 if nome == "golpe" else 3
	for golpe: int in golpes:
		_jogador.camera.inclinacao = -0.05 - 0.12 * golpe
		_jogador.combate.atacar()
		await _esperar(roundi(_jogador.combate.arma.duracao * _jogador.combate.arma.momento * 60.0) + 1)
		if nome != "golpe":
			await _esperar(26)
	if nome == "golpe":
		await _esperar(quadros)
		return
	if nome == "corpo":
		_jogador.camera.inclinacao = -0.12
		await _esperar(60)
		return
	zumbi.set_physics_process(true)
	zumbi.vida = 1.0
	_jogador.combate.atacar()
	await _esperar(600)
	print("estado ", zumbi.estado, " caido ", zumbi.quanto_caido(), " feridas ", zumbi._corpo._feridas.lista.size(), " empocou ", zumbi._corpo._empocou, " manchas ", Sangue.de(self).manchas.size())
	var alvo: Vector3 = zumbi.ponto_da_cabeca()
	_por(alvo * Vector3(1.0, 0.0, 1.0) + Vector3(-1.3, 0.1, 0.5), 0.0, 0.0)
	var ate: Vector3 = alvo - _jogador.global_position - Vector3.UP * _jogador.altura_dos_olhos()
	_jogador.camera.guinada = atan2(-ate.x, -ate.z)
	_jogador.camera.inclinacao = atan2(ate.y, Vector2(ate.x, ate.z).length())
	await _esperar(20)


func _gesto(id: String, parte: int, dura: float) -> void:
	_jogador.consumiu.emit(_item(id))
	if id == "bandagem" and parte == 100:
		_jogador.sobrevivencia.sangrando = false
	await _esperar(roundi(dura * 60.0 * parte / 100.0) + (6 if parte == 100 else 0))


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id)


func _equipar(id: String) -> void:
	var pilha: PilhaItem = PilhaItem.new(_item(id))
	_jogador.inventario.adicionar(pilha)
	for outra: PilhaItem in _jogador.inventario.pilhas:
		if outra.item == pilha.item:
			_jogador.inventario.equipar(outra)
			return


func _por(lugar: Vector3, guinada: float, inclinacao: float) -> void:
	_jogador.global_position = _hospital.to_global(lugar)
	_jogador.reset_physics_interpolation()
	_jogador.camera.guinada = guinada
	_jogador.camera.inclinacao = inclinacao


func _esperar(quantos: int) -> void:
	# Só desenha os últimos quadros, como em capturas_fase3.
	for vez: int in quantos:
		RenderingServer.render_loop_enabled = vez >= quantos - 5
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
