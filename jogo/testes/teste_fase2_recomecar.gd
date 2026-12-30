extends Node
## Morrer e tocar em "Tentar de novo" recarrega o hospital limpo.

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
	antigo.jogador.sobrevivencia.ferir(999.0, &"MORTE_FOME")
	await _quadros(5)
	_checar(get_tree().paused and antigo.interface.mensagem.visible, "morrer para o jogo e mostra a tela")
	(antigo.interface.mensagem._botoes.get_child(0) as Button).pressed.emit()
	await _quadros(30)
	var novo: Hospital = get_tree().current_scene as Hospital
	_checar(novo != null and not get_tree().paused, "tentar de novo recarrega o hospital")
	_checar(not novo.jogador.sobrevivencia.morto() and novo.jogador.inventario.pilhas.is_empty(),
		"o jogador volta vivo e sem itens")
	_checar(TempoJogo.minutos < TempoJogo.INICIO + 5.0, "o relógio volta ao início")
	novo.abertura.pular()
	await _quadros(10)
	_checar(not novo.jogador.bloqueado, "dá para jogar de novo")
	novo.queue_free()
	for voz: Node in Sons.get_children():
		voz.queue_free()
	DirAccess.remove_absolute(Configuracoes.caminho)
	await _quadros(3)
	OS.delay_msec(150)
	await _quadros(3)
	print("RESULTADO: %d de 5 verificações passaram" % (5 - _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _checar(condicao: bool, descricao: String) -> void:
	if not condicao:
		_falhas += 1
	print("  %s %s" % ["ok   " if condicao else "FALHA", descricao])


func _quadros(vezes: int) -> void:
	for vez: int in vezes:
		await get_tree().process_frame
