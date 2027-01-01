extends TesteBase
## Pular janelas, estradas asfaltadas, sons de arma sem sino, dia claro no carro e a cena do atropelamento.

var _cidade: Cidade


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_cidade.acampamento.abertura.pular()
	await _fisica(10)
	_sem_zumbis()
	_jogador.sobrevivencia.process_mode = Node.PROCESS_MODE_DISABLED
	await _testar_janela()
	await _testar_tabuas()
	await _testar_andar_de_cima()
	_testar_memoria()
	_testar_todas()
	_testar_estradas()
	_testar_sons()
	await _testar_dia_no_carro()
	await _testar_cena()
	_terminar()


## A primeira janela daquele tipo, com o prédio montado. Devolve [janela, lugar].
func _achar(nome: String, tipo: StringName, qual: int = 0) -> Janela:
	for x: int in 36:
		for z: int in 28:
			var casa: Vector2i = Vector2i(x, z)
			var planta: PlantaCidade.Quarteirao = PlantaCidade.montar(casa)
			for predio: int in planta.predios.size():
				if planta.predios[predio][0] != nome:
					continue
				var visto: int = 0
				for janela: Dictionary in BlocoCidade.dados_de(nome).janelas:
					if janela["tipo"] != tipo:
						continue
					if visto < qual:
						visto += 1
						continue
					var onde: Transform3D = PlantaCidade.no_mundo(planta.predios[predio][1], casa) * Transform3D(Basis(Vector3.UP, janela["giro"]), janela["onde"])
					return await _ir_ate(onde, janela, 1.0)
	return null


func _ir_ate(onde: Transform3D, ficha: Dictionary, lado: float) -> Janela:
	var pes: Vector3 = onde * Vector3(0.0, 0.0, 0.75 * lado)
	_jogador.global_position = Vector3(pes.x, onde.origin.y + 1.0, pes.z)
	_cidade.carregador.montar_agora()
	_sem_zumbis()
	_jogador.global_position.y = onde.origin.y - float(ficha["peitoril"]) + 0.15 if lado < 0.0 else onde.origin.y - 0.3
	_jogador.velocity = Vector3.ZERO
	await _fisica(40)
	var para: Vector3 = onde.origin - _jogador.global_position
	_jogador.camera.guinada = atan2(-para.x, -para.z)
	_jogador.camera.inclinacao = -0.2
	await _fisica(10)
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		if (no as Janela).global_position.distance_to(onde.origin) < 0.05:
			return no as Janela
	return null


func _testar_janela() -> void:
	print("Janela com vidro")
	var janela: Janela = await _achar("casa_a", &"janela")
	_checar(janela != null and not janela.aberta, "a casa tem janela por onde se passa")
	if janela == null:
		return
	_checar(_jogador.detector.alvo == janela and _jogador.detector.texto == &"ACAO_PULAR_JANELA", "de frente, o jogo oferece pular a janela")
	var antes: float = janela.lado_de(_jogador.global_position)
	var ouvidos: Array[float] = []
	var escuta: Callable = func(_onde: Vector3, quanto: float, _de: Node) -> void: ouvidos.append(quanto)
	Barulho.aconteceu.connect(escuta)
	var atraves: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(janela.global_transform * Vector3(0.2, 0.6, 0.5), janela.global_transform * Vector3(0.2, 0.6, -0.5), 1)
	_checar(not _area.get_world_3d().direct_space_state.intersect_ray(atraves).is_empty(), "o vidro inteiro barra")
	await _apertar(&"pular")
	_checar(_jogador.salto.ativo, "o botão de pular, na frente da janela, passa por ela")
	await _fisica(110)
	_checar(not _jogador.salto.ativo and janela.lado_de(_jogador.global_position) == -antes, "e sai do outro lado")
	_checar(_jogador.is_on_floor() and _jogador.collision_layer == 2 and not _jogador._colisao.disabled, "de pé no chão, com o corpo de volta")
	_checar(_cidade.carregador.coberto(_jogador.global_position), "dentro da casa")
	Barulho.aconteceu.disconnect(escuta)
	_checar(janela.aberta and ouvidos.max() > 12.0, "o vidro se quebra e faz barulho (%.0f m)" % ouvidos.max())
	_checar(_area.get_world_3d().direct_space_state.intersect_ray(atraves).is_empty(), "o vão fica livre: a vista e o tiro passam")
	# Voltar pela mesma janela, agora com o botão de usar.
	var para: Vector3 = janela.global_position - _jogador.global_position
	_jogador.camera.guinada = atan2(-para.x, -para.z)
	await _fisica(8)
	janela.interagir(_jogador)
	await _fisica(100)
	_checar(janela.lado_de(_jogador.global_position) == antes and _jogador.is_on_floor(), "dá para voltar por ela")


func _testar_tabuas() -> void:
	print("Janela pregada")
	var janela: Janela = await _achar("casa_a", &"tapada")
	_checar(janela != null and janela.pregada and _jogador.detector.texto == &"ACAO_ARRANCAR_TABUAS", "com tábuas, primeiro é preciso arrancá-las")
	if janela == null:
		return
	var lado: float = janela.lado_de(_jogador.global_position)
	janela.interagir(_jogador)
	janela.interagir(_jogador)
	_checar(not janela.aberta, "dois puxões ainda não bastam")
	janela.interagir(_jogador)
	_checar(janela.aberta, "no terceiro as tábuas caem")
	await _fisica(5)
	janela.interagir(_jogador)
	await _fisica(100)
	_checar(janela.lado_de(_jogador.global_position) == -lado, "e aí se passa")


func _testar_andar_de_cima() -> void:
	print("Do andar de cima")
	var achou: Array = []
	for x: int in 36:
		for z: int in 28:
			var planta: PlantaCidade.Quarteirao = PlantaCidade.montar(Vector2i(x, z))
			for predio: int in planta.predios.size():
				if planta.predios[predio][0] == "sobrado" and achou.is_empty():
					for janela: Dictionary in BlocoCidade.dados_de("sobrado").janelas:
						if (janela["onde"] as Vector3).y > 3.0 and janela["tipo"] == &"janela" and achou.is_empty():
							achou = [PlantaCidade.no_mundo(planta.predios[predio][1], Vector2i(x, z)) * Transform3D(Basis(Vector3.UP, janela["giro"]), janela["onde"]), janela]
	_checar(not achou.is_empty(), "o sobrado tem janela em cima")
	if achou.is_empty():
		return
	var janela_: Janela = await _ir_ate(achou[0], achou[1], -1.0)
	_checar(janela_ != null and _jogador.global_position.y > janela_.global_position.y - 1.3, "chega-se a ela por dentro")
	if janela_ == null:
		return
	var alto: float = _jogador.global_position.y
	janela_.interagir(_jogador)
	await _fisica(170)
	_checar(_jogador.global_position.y < alto - 2.0 and _jogador.is_on_floor(), "e se cai na rua (%.1f m)" % (alto - _jogador.global_position.y))


func _testar_memoria() -> void:
	print("Memória")
	var quebradas: int = 0
	for chave: String in _cidade.carregador.retrato():
		quebradas += int(chave.contains("_j"))
	_checar(quebradas == 3, "as três janelas quebradas vão para o jogo salvo (%d)" % quebradas)


func _testar_todas() -> void:
	print("Todos os prédios")
	var vaos: int = 0
	for arquivo: String in DirAccess.get_files_at("res://mundo/cidade/predios"):
		var dados: DadosPredio = BlocoCidade.dados_de(arquivo.get_basename().get_basename() if arquivo.ends_with(".remap") else arquivo.get_basename())
		vaos += dados.janelas.size()
		if dados.janelas.is_empty():
			continue
		var nova: ArrayMesh = JanelaQuebrada.recortar(dados.fora, dados.janelas)
		if nova.get_surface_count() < dados.fora.get_surface_count() - 1:
			_checar(false, "%s perde paredes ao quebrar as janelas" % arquivo)
	_checar(vaos > 80, "%d janelas nos modelos de prédio" % vaos)


func _testar_estradas() -> void:
	print("Estradas")
	var asfalto: Array[String] = []
	for via: int in PlantaCidade.dados().nomes.size():
		var nome: String = PlantaCidade.dados().nomes[via]
		if not (nome.begins_with("Estrada") or nome.begins_with("Rodovia") or nome.begins_with("Rua") or nome.begins_with("Avenida")):
			continue
		var ponto: PackedVector2Array = PlantaCidade.dados().linhas[via]
		var ruim: int = 0
		var total: int = 0
		for i: int in ponto.size() - 1:
			for passo: int in 12:
				var p: Vector2 = ponto[i].lerp(ponto[i + 1], passo / 12.0)
				if PlantaCidade.AREA.grow(-2.0).has_point(p):
					total += 1
					ruim += int(PlantaCidade.solo_em(Vector3(p.x, 0.0, p.y)) != 1)
		if ruim > 0:
			asfalto.append("%s (%d de %d)" % [nome, ruim, total])
	_checar(asfalto.is_empty(), "tudo o que se chama rua, avenida, rodovia ou estrada é asfaltado de ponta a ponta %s" % ", ".join(asfalto))


func _testar_sons() -> void:
	print("Sons de arma")
	for nome: StringName in [&"tiro_pistola", &"tiro_revolver", &"tiro_escopeta", &"tiro_rifle", &"tiro_abafado", &"arma_seca", &"pente_fora", &"pente_dentro",
			&"ferrolho_pistola", &"ferrolho_abre", &"ferrolho_fecha", &"bomba", &"cartucho", &"tambor", &"capsulas", &"janela_quebra", &"batida_corpo", &"corpo_cai"]:
		if Sons.obter(nome) == null:
			_checar(false, "falta o som " + nome)
	_checar(not Sons.existe(&"capsula"), "a cápsula não tilinta mais como sino")


func _testar_dia_no_carro() -> void:
	print("Dia claro no carro")
	var clima: ClimaCidade = _cidade.clima
	TempoJogo.minutos = 12.0 * 60.0
	clima.definir(clima.tempos[0], true)
	_jogador.camera.impor_primeira_pessoa()
	var frota: Frota = _cidade.frota
	var carro: VeiculoVivo = await _entrar_no_jipe(frota)
	await _fisica(120)
	_checar(_jogador.dirigindo == carro and clima.fora > 0.99, "ao meio-dia, dentro do carro continua dia (%.2f)" % clima.fora)
	_checar(_cidade.carregador.telhados_perto(carro.global_position, 4.0).size() > 0, "e a capota ainda segura a chuva")


func _entrar_no_jipe(frota: Frota) -> VeiculoVivo:
	_jogador.global_position = Vector3(-580.0, PlantaCidade.altura(Vector3(-580.0, 0.0, 122.0)) + 0.5, 122.0)
	_cidade.carregador.montar_agora()
	var carro: VeiculoVivo = frota.vivos.values()[0] if not frota.vivos.is_empty() else null
	if carro == null:
		frota._criar("mata")
		carro = frota.vivos["mata"]
	var rua: Array = [Vector3(-860.0, 0.0, 122.0)]
	var lugar: Vector3 = PlantaCidade.na_rua_mais_perto(rua[0] as Vector3)
	carro.global_position = Vector3(lugar.x, PlantaCidade.altura(lugar) + 0.2, lugar.z)
	carro.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	_jogador.global_position = carro.global_position + Vector3(0.0, 0.3, 2.0)
	_cidade.carregador.montar_agora()
	_sem_zumbis()
	carro.set_physics_process(true)
	carro.estado.pecas[&"lataria"] = 100.0
	carro.estado.gasolina = 40.0
	await _fisica(20)
	carro.entrar(_jogador)
	await _fisica(40)
	return carro


func _testar_cena() -> void:
	print("Cena do atropelamento")
	var carro: VeiculoVivo = _jogador.dirigindo
	var cena: CenaAtropelo = _cidade.frota.cena
	var zumbi: Zumbi = (load("res://zumbis/zumbi.tscn") as PackedScene).instantiate()
	zumbi.jogador = _jogador
	_cidade.add_child(zumbi)
	zumbi.renascer(HordaCidade.LENTO, carro.global_transform * Vector3(0.3, 0.1, -9.0), Zumbi.Estado.PARADO)
	var de: Vector3 = zumbi.global_position
	var frente: Vector3 = -carro.global_basis.z
	carro.rapidez = 13.0
	var comecou: bool = false
	var subiu: float = 0.0
	var rolou: float = 0.0
	var devagar: float = 1.0
	for vez: int in 500:
		await get_tree().physics_frame
		comecou = comecou or cena.ativa
		devagar = minf(devagar, Engine.time_scale)
		var solto: CorpoSolto = zumbi._corpo.solto()
		if solto != null:
			# Em pé, o quadril fica a uns 95 cm do chão.
			subiu = maxf(subiu, solto.meio().y - de.y - 0.95)
			rolou += solto._corpos["quadril"].angular_velocity.length() * get_physics_process_delta_time()
		if comecou and not cena.ativa and zumbi._corpo.assentado():
			break
	_checar(comecou and devagar < 0.3, "o tempo fica lento (%.2f) e a vista vai para fora do carro" % devagar)
	_checar(not cena.ativa and is_equal_approx(Engine.time_scale, 1.0) and _jogador.camera.peso_cena == 0.0, "depois tudo volta ao normal")
	_checar(_interface.visible, "com os botões de volta")
	var foi: Vector3 = zumbi.global_position - de
	var lado: float = absf((foi - frente * foi.dot(frente)).length())
	_checar(subiu > 0.25 and rolou > 2.0 and lado > 1.4, "o morto é jogado %.1f m para o lado, sobe %.1f m e rola" % [lado, subiu])
	_checar(zumbi.morto() and not zumbi.sendo_jogado() and absf(zumbi.global_position.y - PlantaCidade.altura(zumbi.global_position)) < 0.4, "e para no chão")
	_checar(not cena.cabe(carro), "não há duas cenas seguidas")
	cena._descanso = 0.0
	Configuracoes.definir(&"cena_atropelo", false)
	carro.rapidez = 13.0
	_checar(not cena.cabe(carro), "dá para desligar nas opções")
	Configuracoes.definir(&"cena_atropelo", true)
	zumbi.renascer(HordaCidade.LENTO, de, Zumbi.Estado.PARADO)
	_checar(zumbi.rolagem() == 0.0 and not zumbi.sendo_jogado(), "o mesmo corpo renasce de pé")
	zumbi.queue_free()
