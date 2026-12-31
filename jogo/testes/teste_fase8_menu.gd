extends Node
## Menu inicial, vagas, dificuldades, salvar pela pausa e morte permanente, passando pelas telas de verdade.

var _falhas: int = 0
var _total: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Configuracoes.caminho = "user://opcoes_teste_%d.cfg" % OS.get_process_id()
	Configuracoes.restaurar_padroes()
	Partida.pasta = "user://partida_menu_%d" % OS.get_process_id()
	Partida.abrir_vaga(0)
	_continuar.call_deferred()


func _continuar() -> void:
	# Sem isto, a troca de cena apagaria este teste junto.
	get_tree().current_scene = null
	_checar(ProjectSettings.get_setting("application/run/main_scene") == MenuPausa.INICIO, "o jogo abre no menu")
	get_tree().change_scene_to_file(MenuPausa.INICIO)
	var menu: MenuInicial = await _menu()
	_checar(_botao(menu, &"MENU_CONTINUAR") == null and _botao(menu, &"MENU_CARREGAR") == null, "sem partida, não há o que continuar")
	_botao(menu, &"MENU_CREDITOS").pressed.emit()
	await _quadros(3)
	_checar(_textos(menu).contains("Godot Engine contributors") and _textos(menu).contains("Poly Haven"), "os créditos mostram a licença da Godot e os autores")
	_botao(menu, &"MENU_VOLTAR").pressed.emit()
	_botao(menu, &"MENU_OPCOES").pressed.emit()
	await _quadros(2)
	_checar(menu.tela == MenuInicial.Tela.OPCOES and menu._opcoes.is_visible_in_tree(), "as opções abrem daqui também")
	menu._recuar()

	print("Novo jogo")
	_botao(menu, &"MENU_NOVO").pressed.emit()
	_botao(menu, &"DIFICULDADE_FACIL").pressed.emit()
	var cidade: Cidade = await _cidade()
	_checar(cidade != null and Partida.dificuldade.id == &"facil" and cidade.acampamento.abertura.acontecendo(), "escolher a dificuldade começa a partida")
	_checar(not Entrada.em_cena or cidade.acampamento.abertura.acontecendo(), "o menu devolve o ponteiro")
	cidade.acampamento.abertura.pular()
	await _quadros(5)
	var pausa: MenuPausa = cidade.interface.menu
	pausa._abrir(MenuPausa.Tela.PAUSA)
	var salvar: Button = pausa.get_node(^"%Salvar")
	_checar(salvar.visible and salvar.text == "MENU_SALVAR", "a pausa tem o botão de salvar")
	cidade.horda.fichas.clear()
	salvar.pressed.emit()
	_checar(salvar.text == "AVISO_SALVO" and FileAccess.file_exists(Partida.caminho_da_vaga(0)), "salvar grava na primeira vaga")
	cidade.jogador.sobrevivencia.fome = 63.0
	(pausa.get_node(^"%Inicio") as Button).pressed.emit()
	menu = await _menu()
	_checar(menu != null and not get_tree().paused, "a pausa leva ao menu inicial")
	var como: Dictionary = Partida.resumo(0)
	_checar((como["dificuldade"] as DadosDificuldade).id == &"facil" and Partida.mais_recente() == 0 and Partida.vaga_livre() == 1, "a vaga mostra a dificuldade certa")
	_checar(not _textos(menu).contains("LUGAR_") and not _textos(menu).contains("DIFICULDADE_"), "e o nome do lugar, por extenso")
	_botao(menu, &"MENU_CONTINUAR").pressed.emit()
	cidade = await _cidade()
	_checar(absf(cidade.jogador.sobrevivencia.fome - 63.0) < 1.0 and Partida.dificuldade.id == &"facil", "continuar volta de onde parou")

	print("Morte permanente")
	cidade.interface.menu.ir_ao_inicio()
	menu = await _menu()
	_botao(menu, &"MENU_NOVO").pressed.emit()
	_botao(menu, &"DIFICULDADE_PERMANENTE").pressed.emit()
	cidade = await _cidade()
	cidade.acampamento.abertura.pular()
	await _quadros(5)
	cidade.salvar()
	_checar(FileAccess.file_exists(Partida.caminho_da_vaga(1)) and FileAccess.file_exists(Partida.caminho_da_vaga(0)), "a segunda partida usa outra vaga")
	cidade.jogador.sobrevivencia.ferir(9999.0, &"MORTE_FOME")
	await _quadros(5)
	_checar(not FileAccess.file_exists(Partida.caminho_da_vaga(1)), "morrer apaga a partida na hora")
	cidade.notification(NOTIFICATION_APPLICATION_PAUSED)
	_checar(not FileAccess.file_exists(Partida.caminho_da_vaga(1)), "e sair do aplicativo nesta tela não a traz de volta")
	_checar(cidade.interface.mensagem._botoes.get_child_count() == 1, "só resta voltar ao menu")
	(cidade.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	menu = await _menu()
	_checar(menu != null and Partida.mais_recente() == 0, "a outra partida continua lá")

	print("Vagas")
	var arquivo: PackedByteArray = FileAccess.get_file_as_bytes(Partida.caminho_da_vaga(0))
	for qual: int in [1, 2]:
		var copia: FileAccess = FileAccess.open(Partida.caminho_da_vaga(qual), FileAccess.WRITE)
		copia.store_buffer(arquivo)
		copia.close()
	menu.mostrar(MenuInicial.Tela.PARTIDAS)
	_checar(_botoes(menu, &"MENU_JOGAR").size() == 3, "três partidas para escolher")
	menu.mostrar(MenuInicial.Tela.DIFICULDADE)
	_botao(menu, &"DIFICULDADE_DIFICIL").pressed.emit()
	_checar(menu.tela == MenuInicial.Tela.ESCOLHER_VAGA, "com tudo cheio, pergunta qual partida apagar")
	menu.mostrar(MenuInicial.Tela.PARTIDAS)
	var apagar: Button = _botoes(menu, &"MENU_APAGAR")[2]
	apagar.pressed.emit()
	_checar(FileAccess.file_exists(Partida.caminho_da_vaga(2)), "um toque só não apaga")
	apagar.pressed.emit()
	_checar(not FileAccess.file_exists(Partida.caminho_da_vaga(2)) and _botoes(menu, &"MENU_JOGAR").size() == 2, "o segundo apaga")

	print("Partida de versões antigas")
	var velho: Dictionary = Partida._ler(Partida.caminho_da_vaga(0))
	velho.erase("dificuldade")
	velho.erase("jogado")
	for retrato: String in ["agora", "cama"]:
		(velho[retrato] as Dictionary).erase("abrigo")
		for ficha: Dictionary in _fichas(velho[retrato]["gente"]):
			for campo: String in ["casa", "mora", "chega_em", "ajudou_em", "cuidou_em"]:
				ficha.erase(campo)
	var bruto: PackedByteArray = var_to_bytes(velho)
	var saida: FileAccess = FileAccess.open(Partida.caminho_da_vaga(0), FileAccess.WRITE)
	saida.store_64(hash(bruto))
	saida.store_buffer(bruto)
	saida.close()
	_checar((Partida.resumo(0)["dificuldade"] as DadosDificuldade).id == &"normal", "conta como normal")
	menu.jogar(0)
	cidade = await _cidade()
	_checar(cidade != null and cidade.abrigo.montador != null and absf(cidade.jogador.sobrevivencia.fome - 63.0) < 2.0 and cidade.gente.pessoa(&"celia_0").casa != Vector3.ZERO, "e abre normalmente")

	for qual: int in Partida.VAGAS:
		Partida.apagar_vaga(qual)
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


## Todas as fichas de pessoas, onde quer que estejam no retrato.
func _fichas(onde: Variant) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if onde is Dictionary:
		if (onde as Dictionary).has("vencido"):
			lista.append(onde)
		for valor: Variant in (onde as Dictionary).values():
			lista.append_array(_fichas(valor))
	elif onde is Array:
		for valor: Variant in onde:
			lista.append_array(_fichas(valor))
	return lista


func _menu() -> MenuInicial:
	await _quadros(8)
	return get_tree().current_scene as MenuInicial


func _cidade() -> Cidade:
	await _quadros(30)
	return get_tree().current_scene as Cidade


func _botoes(menu: MenuInicial, texto: StringName) -> Array[Button]:
	var lista: Array[Button] = []
	for no: Node in menu.find_children("*", "Button", true, false):
		if (no as Button).text == texto and (no as Button).is_visible_in_tree():
			lista.append(no as Button)
	return lista


func _botao(menu: MenuInicial, texto: StringName) -> Button:
	var lista: Array[Button] = _botoes(menu, texto)
	return null if lista.is_empty() else lista[0]


func _textos(menu: MenuInicial) -> String:
	var tudo: String = ""
	for no: Node in menu.find_children("*", "Label", true, false):
		tudo += tr((no as Label).text) + "\n"
	return tudo


func _checar(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame
