extends TesteBase
## Fase 2, parte 1: corpo, itens, inventário, telas e textos.

const AREA: PackedScene = preload("res://mundo/area_teste/area_teste.tscn")
const DIA: float = 1440.0


func _ready() -> void:
	await _preparar(AREA)
	_testar_necessidades()
	_testar_ferimentos()
	_testar_infeccao()
	_testar_temperatura()
	_testar_inventario()
	_testar_comida()
	await _testar_movimento()
	await _testar_telas()
	await _testar_morte()
	_testar_textos()
	_testar_modelos()
	_terminar()


func _corpo() -> Sobrevivencia:
	var novo: Sobrevivencia = Sobrevivencia.new()
	novo.dados = _jogador.sobrevivencia.dados
	return novo


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id)


func _testar_necessidades() -> void:
	print("Fome, sede e sono")
	var corpo: Sobrevivencia = _corpo()
	corpo.passar_minutos(0.75 * DIA)
	_quase(corpo.sede, 50.0, 1.0, "a sede cai metade em 18 horas")
	_quase(corpo.fome, 75.0, 1.0, "a fome cai um quarto em 18 horas")
	_quase(corpo.sono, 25.0, 1.0, "o sono cai três quartos em 18 horas")
	var sede_antes: float = corpo.sede
	corpo.passar_minutos(6.0 * 60.0, true)
	_quase(corpo.sono, 100.0, 1.0, "dormir 6 horas recupera o sono")
	_quase(sede_antes - corpo.sede, 8.3, 1.0, "dormindo se gasta metade da água")
	corpo.passar_minutos(1.0 * DIA)
	_checar(corpo.sede <= 0.0 and corpo.vida < 100.0, "sem água a vida cai")
	corpo.passar_minutos(3.0 * DIA)
	_checar(corpo.morto(), "sem água por dias o jogador morre")
	corpo.free()


func _testar_ferimentos() -> void:
	print("Ferimentos e tratamentos")
	var corpo: Sobrevivencia = _corpo()
	corpo.sangrar()
	corpo.passar_minutos(30.0)
	_quase(corpo.vida, 88.0, 1.0, "sangrar por 30 minutos tira 12 de vida")
	_checar(corpo.precisa_de(_item("bandagem")), "a bandagem serve para sangramento")
	_checar(not corpo.precisa_de(_item("tala")), "a tala não é gasta sem fratura")
	corpo.aplicar(_item("bandagem"), PilhaItem.Estado.BOM)
	_checar(not corpo.sangrando, "a bandagem estanca")
	corpo.fraturar()
	_quase(corpo.fator_velocidade(), 0.5, 0.01, "a fratura corta a velocidade pela metade")
	_checar(not corpo.pode_correr(), "com fratura não corre")
	corpo.aplicar(_item("analgesico"), PilhaItem.Estado.BOM)
	_quase(corpo.fator_velocidade(), 0.75, 0.01, "o analgésico alivia")
	corpo.aplicar(_item("tala"), PilhaItem.Estado.BOM)
	_quase(corpo.fator_velocidade(), 0.9, 0.01, "a tala permite andar")
	corpo.passar_minutos(2.0 * DIA + 10.0)
	_checar(not corpo.fratura, "a fratura com tala sara em dois dias")
	corpo.free()


func _testar_infeccao() -> void:
	print("Mordida e infecção")
	var corpo: Sobrevivencia = _corpo()
	corpo.levar_mordida()
	_checar(corpo.sangrando and corpo.infectado, "a mordida sangra e infecta")
	corpo.aplicar(_item("bandagem"), PilhaItem.Estado.BOM)
	_checar(not corpo.mordida and corpo.infectado, "a bandagem fecha a ferida, mas não cura a infecção")
	var antes: float = corpo.infeccao
	corpo.passar_minutos(240.0)
	var livre: float = corpo.infeccao - antes
	corpo.aplicar(_item("antibiotico"), PilhaItem.Estado.BOM)
	antes = corpo.infeccao
	corpo.passar_minutos(240.0)
	_quase((corpo.infeccao - antes) / livre, 0.1, 0.02, "o antibiótico segura 90% da infecção")
	corpo.aplicar(_item("soro_raro"), PilhaItem.Estado.BOM)
	_checar(not corpo.infectado and corpo.infeccao == 0.0, "o soro raro cura")
	corpo.levar_mordida()
	corpo.sangrando = false
	corpo.fome = 100.0
	for vez: int in 5:
		corpo.sede = 100.0
		corpo.fome = 100.0
		corpo.passar_minutos(0.45 * DIA)
	_checar(corpo.morto(), "sem tratamento a infecção mata em cerca de dois dias")
	corpo.free()


func _testar_temperatura() -> void:
	print("Temperatura")
	var corpo: Sobrevivencia = _corpo()
	corpo.passar_minutos(300.0)
	_quase(corpo.temperatura, 36.8, 0.1, "no clima normal o corpo fica estável")
	corpo.temperatura_ambiente = 3.0
	corpo.passar_minutos(120.0)
	_checar(corpo.temperatura < Sobrevivencia.FRIO, "no necrotério o corpo esfria")
	corpo.aquecimento_roupa = 9.0
	corpo.passar_minutos(120.0)
	_checar(corpo.temperatura > Sobrevivencia.FRIO, "o casaco resolve")
	corpo.free()


func _testar_inventario() -> void:
	print("Inventário")
	var mochila: Inventario = Inventario.new()
	_quase(mochila.capacidade(), 8.0, 0.01, "sem mochila cabem 8 kg")
	mochila.adicionar(PilhaItem.new(_item("bandagem"), 3))
	mochila.adicionar(PilhaItem.new(_item("bandagem"), 4))
	_checar(mochila.pilhas.size() == 2 and mochila.contar(&"bandagem") == 7, "itens iguais se juntam até 5")
	_checar(mochila.adicionar(PilhaItem.new(_item("galao_gasolina"))) == 0, "um galão de 4 kg cabe")
	_checar(mochila.adicionar(PilhaItem.new(_item("galao_gasolina"))) == 0, "um pouco acima do limite ainda dá")
	_checar(mochila.fator_velocidade() < 1.0, "acima do limite o jogador fica lento")
	_checar(mochila.adicionar(PilhaItem.new(_item("galao_gasolina"))) == 1, "o terceiro galão não cabe")
	mochila.adicionar(PilhaItem.new(_item("mochila_pequena")))
	mochila.equipar(mochila.pilhas.back() as PilhaItem)
	_quase(mochila.capacidade(), 15.0, 0.01, "a mochila pequena leva 15 kg")
	_checar(mochila.fator_velocidade() == 1.0, "com mochila o peso não atrapalha")
	mochila.adicionar(PilhaItem.new(_item("galao_gasolina")))
	_checar(not mochila.desequipar(DadosItem.Lugar.MOCHILA), "mochila cheia não pode ser tirada")
	var armario: Inventario = Inventario.new()
	armario.sem_limite = true
	var antes: int = mochila.contar(&"galao_gasolina")
	mochila.transferir(mochila.pilhas.back() as PilhaItem, armario)
	_checar(armario.contar(&"galao_gasolina") + mochila.contar(&"galao_gasolina") == antes
		and armario.pilhas.size() == 1, "transferir não duplica nem perde itens")


func _testar_comida() -> void:
	print("Comida e água")
	var fresca: PilhaItem = PilhaItem.new(_item("maca"))
	_checar(fresca.estado() == PilhaItem.Estado.BOM, "maçã nova está boa")
	_checar(PilhaItem.new(_item("maca"), 1, 90.0 * 60.0).estado() == PilhaItem.Estado.PASSADO, "com 90 horas está passada")
	_checar(PilhaItem.new(_item("maca"), 1, 130.0 * 60.0).estado() == PilhaItem.Estado.ESTRAGADO, "com 130 horas está estragada")
	_checar(PilhaItem.new(_item("lata_feijao"), 1, 9999.0 * 60.0).estado() == PilhaItem.Estado.BOM, "lata não estraga")
	_checar(not fresca.aceita(PilhaItem.new(_item("maca"), 1, 90.0 * 60.0)), "comida velha não se mistura com nova")
	seed(5)
	var doentes: Dictionary[String, int] = {"suja": 0, "limpa": 0, "podre": 0}
	for vez: int in 200:
		for caso: String in doentes:
			var corpo: Sobrevivencia = _corpo()
			corpo.sede = 20.0
			corpo.fome = 20.0
			if caso == "podre":
				corpo.aplicar(_item("sanduiche"), PilhaItem.Estado.ESTRAGADO)
			else:
				corpo.aplicar(_item("agua_" + caso), PilhaItem.Estado.BOM)
			doentes[caso] += 1 if corpo.minutos_doente > 0.0 else 0
			corpo.free()
	_checar(doentes["limpa"] == 0, "água limpa nunca faz mal")
	_quase(doentes["suja"] / 200.0, 0.35, 0.1, "água suja faz mal em cerca de 35% das vezes")
	_quase(doentes["podre"] / 200.0, 0.8, 0.1, "comida estragada faz mal em cerca de 80% das vezes")


func _testar_movimento() -> void:
	print("Corpo e movimento")
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	await _levar(Vector3(0, 0.05, 24), 0.0)
	corpo.fraqueza = 1.0
	await _segurar_e_medir(0.6, "recém-saído do coma anda a 60%")
	corpo.fraqueza = 0.0
	await _segurar_e_medir(1.0, "recuperado anda normalmente")
	await _levar(Vector3(0, 0.05, 24), 0.0)
	corpo.stamina = 15.0
	Input.action_press(&"correr")
	Input.action_press(&"mover_frente")
	Entrada.dispositivo = Entrada.Dispositivo.TECLADO_MOUSE
	await _fisica(40)
	_checar(_jogador.correndo and corpo.stamina < 12.0, "correr gasta fôlego")
	await _fisica(110)
	_checar(not _jogador.correndo, "sem fôlego para de correr")
	Input.action_release(&"correr")
	Input.action_release(&"mover_frente")
	await _fisica(240)
	_checar(corpo.stamina > 20.0, "o fôlego volta com descanso")
	corpo.vida = 100.0
	await _levar(Vector3(0, 5.5, 20), 0.0)
	await _fisica(90)
	_checar(corpo.vida < 90.0 and corpo.fratura, "cair de 5 metros machuca e quebra a perna")
	corpo.fratura = false
	corpo.vida = 100.0


func _segurar_e_medir(fator: float, descricao: String) -> void:
	Input.action_press(&"mover_frente")
	await _fisica(40)
	_quase(_jogador.velocidade_no_chao(), _jogador.dados.velocidade_andar * fator, 0.08, descricao)
	Input.action_release(&"mover_frente")
	await _fisica(15)


func _testar_telas() -> void:
	print("Telas")
	await _tocar(0, _controles.size * Vector2(0.6, 0.4), true)
	await _tocar(0, _controles.size * Vector2(0.6, 0.4), false)
	var tela: TelaInventario = _interface.inventario
	_jogador.inventario.adicionar(PilhaItem.new(_item("lata_feijao"), 2))
	_jogador.inventario.adicionar(PilhaItem.new(_item("casaco")))
	var ponto: Vector2 = _controles.botao_da_acao(&"mochila").position
	await _tocar(3, ponto, true)
	await _tocar(3, ponto, false)
	await _quadros(4)
	_checar(tela.visible and get_tree().paused, "o botão mochila abre os itens e para o jogo")
	_checar(_interface.get_viewport().get_visible_rect().encloses(tela._painel.get_global_rect()), "a tela de itens cabe na tela")
	_jogador.sobrevivencia.fome = 30.0
	tela._selecionar(_jogador.inventario.pilhas[0])
	tela._usar()
	_checar(_jogador.sobrevivencia.fome > 60.0 and _jogador.inventario.contar(&"lata_feijao") == 1, "usar comida alimenta e gasta um")
	_jogador.sobrevivencia.fome = 100.0
	tela._usar()
	_checar(_jogador.inventario.contar(&"lata_feijao") == 1, "sem fome a comida não é desperdiçada")
	tela._largar()
	_checar(_jogador.inventario.contar(&"lata_feijao") == 0, "largar tira da mochila")
	tela._selecionar(_jogador.inventario.pilhas[0])
	tela._usar()
	_checar(_jogador.sobrevivencia.aquecimento_roupa > 0.0, "vestir o casaco aquece")
	_jogador.sobrevivencia.levar_mordida()
	_jogador.sobrevivencia.fraturar()
	for aba: int in 3:
		tela._trocar_aba(aba)
		await _quadros(3)
		_checar(_interface.get_viewport().get_visible_rect().encloses(tela._painel.get_global_rect()),
			"a aba %d cabe na tela" % (aba + 1))
	Input.action_press(&"pausar")
	await _quadros(1)
	Input.action_release(&"pausar")
	await _quadros(3)
	_checar(not tela.visible and not get_tree().paused, "voltar fecha a tela sem abrir a pausa")
	await _fisica(10)
	_checar(_jogador.detector.alvo is ItemNoChao, "o item largado está no chão, ao alcance")


func _testar_morte() -> void:
	print("Morte")
	_jogador.sobrevivencia.ferir(500.0, &"MORTE_QUEDA")
	await _quadros(3)
	_checar(_interface.mensagem.visible and _jogador.bloqueado, "morrer mostra a tela de fim")
	Input.action_press(&"pausar")
	await _quadros(2)
	Input.action_release(&"pausar")
	_checar(_interface.mensagem.visible, "não dá para fechar a tela de morte e continuar")
	get_tree().paused = false


func _testar_textos() -> void:
	print("Textos e arquivos")
	var chaves: Array[String] = []
	for arquivo: String in DirAccess.get_files_at("res://itens/dados"):
		var item: DadosItem = load("res://itens/dados/" + arquivo)
		chaves.append(item.nome())
		chaves.append(item.descricao())
		_checar_silencioso(item.id == arquivo.get_basename(), "id de %s não bate com o arquivo" % arquivo)
	for nome: StringName in Sons.VARIACOES:
		_checar_silencioso(Sons.existe(nome), "falta uma gravação de " + nome)
	for tipo: Recipiente.Tipo in [Recipiente.Tipo.PORTA, Recipiente.Tipo.GAVETA, Recipiente.Tipo.TAMPA]:
		for feito_de: String in ["madeira", "metal"]:
			var movel: Recipiente = Recipiente.new()
			movel.tipo = tipo
			movel.material = load("res://mundo/materiais/%s.tres" % feito_de)
			for abrir: bool in [true, false]:
				_checar_silencioso(Sons.existe(movel._som(abrir)), "falta o som %s" % movel._som(abrir))
			movel.free()
	var padrao: RegEx = RegEx.create_from_string(
		"&?\"((?:HUD|AVISO|AJUDA|MENU|EDITOR|PLACA|ACAO|INV|SAUDE|PROBLEMA|DIARIO|MORTE|FIM|TESTE|TIPO|LEGENDA|ABA|RECIPIENTE)_[A-Z0-9_]*[A-Z0-9])\"")
	var padrao_id: RegEx = RegEx.create_from_string("id = &\"(\\w+)\"")
	var padrao_som: RegEx = RegEx.create_from_string("(?:tocar|tocar_em|obter)\\(&\"(\\w+)\"")
	for pasta: String in ["interface", "interface/hud", "interface/telas", "interface/menu_pausa",
			"jogador", "interacao", "sobrevivencia", "mundo/hospital", "mundo/cidade"]:
		for arquivo: String in DirAccess.get_files_at("res://" + pasta):
			if arquivo.get_extension() not in ["gd", "tscn"]:
				continue
			var texto: String = FileAccess.get_file_as_string("res://%s/%s" % [pasta, arquivo])
			for achado: RegExMatch in padrao.search_all(texto):
				chaves.append(achado.get_string(1))
			for achado: RegExMatch in padrao_som.search_all(texto):
				_checar_silencioso(Sons.existe(achado.get_string(1)), "falta o som " + achado.get_string(1))
			if arquivo in ["hospital.tscn", "cidade.tscn"]:
				for achado: RegExMatch in padrao_id.search_all(texto):
					var id: String = achado.get_string(1).to_upper()
					# O mesmo padrão pega documentos e objetivos; um dos dois precisa existir.
					chaves.append("DOC_" + id if tr("OBJ_" + id) == "OBJ_" + id else "OBJ_" + id)
	var faltando: Array[String] = []
	for chave: String in chaves:
		if tr(chave) == chave:
			faltando.append(chave)
	_checar(chaves.size() > 150 and faltando.is_empty(), "todos os %d textos têm tradução %s" % [chaves.size(), faltando])


func _checar_silencioso(condicao: bool, erro: String) -> void:
	if not condicao:
		_checar(false, erro)


func _testar_modelos() -> void:
	print("Modelos dos itens")
	var faltam: PackedStringArray = []
	for arquivo: String in ResourceLoader.list_directory("res://itens/dados"):
		var item: DadosItem = load("res://itens/dados/" + arquivo)
		if not VisualItem.tem(item):
			faltam.append(String(item.id))
	_checar(faltam.is_empty(), "todo item tem modelo e textura próprios %s" % ", ".join(faltam))
