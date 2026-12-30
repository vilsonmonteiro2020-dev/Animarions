extends Node
## Sair do jogo e voltar: mesmo lugar, mesmas coisas. Morrer: de volta à última cama.
##
## Usa um arquivo próprio e passa por ele de verdade, como quem fecha e abre o aplicativo.

var _falhas: int = 0
var _total: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Configuracoes.caminho = "user://opcoes_teste_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	Partida.caminho = "user://partida_teste_%d.dat" % OS.get_process_id()
	Partida.nova()
	_continuar.call_deferred()


func _continuar() -> void:
	# Sem isto, a troca de cena apagaria este teste junto.
	get_tree().current_scene = null
	var cidade: Cidade = await _abrir()
	_checar(cidade.acampamento.abertura.acontecendo(), "a primeira vez começa acordando no acampamento")
	cidade.salvar()
	_checar(not FileAccess.file_exists(Partida.caminho), "durante a abertura não se salva")
	cidade.acampamento.abertura.pular()
	await _quadros(5)
	_checar(not Partida.cama.is_empty(), "o acampamento vira ponto de volta")
	_checar(_soltos(cidade) == ["chave_jipe", "municao_pistola", "pistola"], "a pistola, a munição e a chave do 4x4 esperam ao lado do catre")
	var catre: Vector3 = cidade.jogador.global_position

	print("Fechar dentro do hospital")
	var hospital: Hospital = cidade.hospital
	var jogador: Jogador = cidade.jogador
	jogador.inventario.adicionar(PilhaItem.new(_item("bandagem"), 2))
	var cano: PilhaItem = PilhaItem.new(_item("cano"))
	cano.durabilidade = 41.0
	jogador.inventario.adicionar(cano)
	jogador.sobrevivencia.fome = 71.0
	var porta: Porta = hospital.get_node(^"Corredor/Porta")
	porta.refazer(true, porta.chave)
	(hospital.get_node(^"Quarto/Criado") as Recipiente).inventario.pilhas.clear()
	(hospital.get_node(^"Quarto/Item_pistola") as Node).free()
	hospital.portao.por(false)
	hospital.gerador.ligar_ja()
	cidade.horda.fichas[0].estado = Zumbi.Estado.MORTO
	cidade.horda.fichas[0].vida = 0.0
	if cidade.horda.fichas[0].zumbi != null:
		cidade.horda.fichas[0].zumbi.estado = Zumbi.Estado.MORTO
	jogador.global_position = hospital.to_global(Vector3(5.0, 0.05, 1.2))
	jogador.camera.guinada = 1.1
	ItemNoChao.largar(PilhaItem.new(_item("maca")), cidade, hospital.to_global(Vector3(5.5, 0.05, 1.2)))
	await _quadros(5)
	var onde: Vector3 = jogador.global_position
	var minutos: float = TempoJogo.minutos
	var tempo: DadosTempo = cidade.clima.tempo
	# O aviso que o celular manda ao trocar de aplicativo.
	cidade.notification(NOTIFICATION_APPLICATION_PAUSED)
	_checar(FileAccess.file_exists(Partida.caminho), "sair do aplicativo grava o arquivo")
	cidade = await _abrir()
	hospital = cidade.hospital
	jogador = cidade.jogador
	_checar(jogador.global_position.distance_to(onde) < 0.3 and absf(angle_difference(jogador.camera.guinada, 1.1)) < 0.05, "volta ao mesmo lugar, olhando para o mesmo lado")
	_checar(not cidade.acampamento.abertura.acontecendo() and not jogador.bloqueado and cidade.interface.hud.visible, "sem repetir a abertura")
	_checar(jogador.inventario.contar(&"bandagem") == 2 and jogador.inventario.na_mao() != null and absf(jogador.inventario.na_mao().durabilidade - 41.0) < 0.1, "com a mochila, e o gasto de cada coisa")
	_checar(absf(jogador.sobrevivencia.fome - 71.0) < 1.0 and absf(TempoJogo.minutos - minutos) < 5.0, "a mesma fome e a mesma hora")
	_checar(cidade.clima.tempo == tempo, "e o mesmo tempo lá fora")
	_checar((hospital.get_node(^"Corredor/Porta") as Porta).aberta and hospital.portao.fechado() and hospital.rede.ligada, "portas, portão e gerador ficam como estavam")
	_checar((hospital.get_node(^"Quarto/Criado") as Recipiente).inventario.pilhas.is_empty() and not hospital.has_node(^"Quarto/Item_pistola"), "o que foi pego não reaparece")
	_checar(cidade.get_children().any(func(no: Node) -> bool: return no is ItemNoChao and (no as ItemNoChao).pilha.item.id == &"maca"), "o que foi largado continua no chão")
	_checar(cidade.horda.fichas[0].estado == Zumbi.Estado.MORTO, "quem morreu continua morto")

	print("Fechar na rua")
	jogador.global_position = Vector3(3.0, 0.2, 40.0)
	cidade.carregador.montar_agora()
	await _fisica(10)
	onde = jogador.global_position
	cidade.salvar()
	cidade = await _abrir()
	jogador = cidade.jogador
	_checar(jogador.global_position.distance_to(onde) < 0.4 and jogador.is_on_floor(), "volta à mesma esquina, de pé")
	_checar(cidade.carregador.pronto_em(onde), "com a rua já montada")
	_checar(cidade.objetivos.feitos.has(&"mata") and cidade.objetivos.feitos.has(&"cidade"), "e os objetivos cumpridos")
	var perto: bool = cidade.horda.fichas.any(func(ficha: Horda.Ficha) -> bool: return ficha.estado != Zumbi.Estado.MORTO and ficha.lugar.distance_to(onde) < 12.0)
	_checar(not perto, "sem nenhum morto em cima")

	print("Morrer")
	jogador.sobrevivencia.ferir(999.0, &"MORTE_ZUMBI")
	await _quadros(5)
	cidade.salvar()
	(cidade.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	await _quadros(30)
	cidade = get_tree().current_scene as Cidade
	jogador = cidade.jogador
	_checar(jogador.global_position.distance_to(catre) < 0.5 and not jogador.sobrevivencia.morto(), "quem ainda não dormiu volta ao acampamento")
	jogador.inventario.adicionar(PilhaItem.new(_item("bandagem"), 2))
	jogador.global_position = PlantaCidade.procurar("m")[0] * Vector3(0.0, 0.2, 3.0)
	cidade.carregador.montar_agora()
	await _fisica(10)
	var cama: Vector3 = jogador.global_position
	cidade._ao_acordar()
	jogador.inventario.adicionar(PilhaItem.new(_item("maca")))
	jogador.sobrevivencia.ferir(999.0, &"MORTE_ZUMBI")
	await _quadros(5)
	(cidade.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	await _quadros(30)
	cidade = get_tree().current_scene as Cidade
	jogador = cidade.jogador
	_checar(jogador.global_position.distance_to(cama) < 0.5, "quem dormiu volta à última cama")
	_checar(jogador.inventario.tem(&"bandagem") and not jogador.inventario.tem(&"maca"), "com a mochila daquela hora")

	print("Partida do mapa antigo")
	var antiga: Dictionary = cidade._retrato()
	antiga.erase("mapa")
	antiga["jogador"]["lugar"] = Vector3(300.0, 0.1, 40.0)
	Partida.guardar(antiga)
	cidade = await _abrir()
	_checar(cidade.jogador.global_position.distance_to(catre) < 0.5 and cidade.jogador.inventario.tem(&"bandagem"), "recomeça no acampamento, com a mochila que tinha")
	_checar(cidade.objetivos.feitos.is_empty() and _soltos(cidade).has("pistola"), "e com os objetivos do mapa novo")

	print("Arquivo")
	var arquivo: FileAccess = FileAccess.open(Partida.caminho, FileAccess.WRITE)
	arquivo.store_string("estragado")
	arquivo.close()
	Partida.carregar()
	_checar(not Partida.tem_salvo(), "um arquivo estragado não trava: começa partida nova")
	Partida.nova()
	_checar(not FileAccess.file_exists(Partida.caminho), "novo jogo apaga o arquivo")
	Partida.caminho = ""
	cidade.queue_free()
	for voz: Node in Sons.get_children():
		voz.queue_free()
	DirAccess.remove_absolute(Configuracoes.caminho)
	await _quadros(3)
	OS.delay_msec(150)
	await _quadros(3)
	print("RESULTADO: %d de %d verificações passaram" % [_total - _falhas, _total])
	get_tree().quit(1 if _falhas > 0 else 0)


func _soltos(cidade: Cidade) -> Array:
	var lista: Array = cidade.get_children().filter(func(no: Node) -> bool: return no is ItemNoChao).map(
		func(no: Node) -> String: return String((no as ItemNoChao).pilha.item.id))
	lista.sort()
	return lista


## Como abrir o aplicativo: esquece tudo da memória e lê o arquivo.
func _abrir() -> Cidade:
	Partida.carregar()
	TempoJogo.reiniciar()
	get_tree().change_scene_to_file("res://mundo/cidade/cidade.tscn")
	await _quadros(30)
	return get_tree().current_scene as Cidade


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _checar(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame


func _fisica(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().physics_frame
