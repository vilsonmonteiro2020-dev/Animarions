extends Node
## Sair do hospital a pé, chegar à cidade, dormir, morrer e voltar à cama.

var _falhas: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Configuracoes.caminho = "user://opcoes_teste_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	_continuar.call_deferred()


func _continuar() -> void:
	# Sem isto, a troca de cena apagaria este teste junto.
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://mundo/hospital/hospital.tscn")
	await _quadros(30)
	var antigo: Hospital = get_tree().current_scene as Hospital
	antigo.abertura.pular()
	await _quadros(5)
	antigo.jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/cano.tres") as DadosItem))
	antigo.jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/bandagem.tres") as DadosItem))
	antigo.jogador.sobrevivencia.fome = 71.0
	# A tela do fim oferece a cidade.
	antigo.interface.mostrar_fim()
	await _quadros(3)
	(antigo.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	await _quadros(30)
	var cidade: Cidade = get_tree().current_scene as Cidade
	_checar(cidade != null and not get_tree().paused, "sair do hospital leva à cidade")
	_checar(cidade.jogador.inventario.tem(&"bandagem") and cidade.jogador.inventario.na_mao() != null, "com o que estava na mochila e na mão")
	_checar(absf(cidade.jogador.sobrevivencia.fome - 71.0) < 2.0, "e com a mesma fome")
	_checar(cidade.jogador.is_on_floor() and cidade.carregador.pronto_em(cidade.jogador.global_position), "de pé, em frente ao hospital")
	# Dorme noutro lugar, pega uma coisa e morre.
	cidade.jogador.global_position = PlantaCidade.origem(PlantaCidade.procurar("m")[0]) + Vector3(32.0, 0.2, 50.0)
	await _quadros(10)
	var cama: Vector3 = cidade.jogador.global_position
	cidade._ao_acordar()
	cidade.jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/maca.tres") as DadosItem))
	cidade.jogador.sobrevivencia.ferir(999.0, &"MORTE_ZUMBI")
	await _quadros(5)
	(cidade.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	await _quadros(30)
	var novo: Cidade = get_tree().current_scene as Cidade
	_checar(novo != null and not novo.jogador.sobrevivencia.morto(), "morrer e tentar de novo recarrega a cidade")
	_checar(novo.jogador.global_position.distance_to(cama) < 1.5, "na última cama em que dormiu")
	_checar(novo.jogador.inventario.tem(&"bandagem") and not novo.jogador.inventario.tem(&"maca"), "com a mochila daquela hora")
	_checar(not novo.jogador.bloqueado, "dá para jogar de novo")
	Partida.nova()
	novo.queue_free()
	for voz: Node in Sons.get_children():
		voz.queue_free()
	DirAccess.remove_absolute(Configuracoes.caminho)
	await _quadros(3)
	OS.delay_msec(150)
	await _quadros(3)
	print("RESULTADO: %d de 8 verificações passaram" % (8 - _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _checar(condicao: bool, descricao: String) -> void:
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame
