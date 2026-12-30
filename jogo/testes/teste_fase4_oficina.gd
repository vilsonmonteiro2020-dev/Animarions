extends TesteBase
## Fase 4 no hospital: bancada, conserto, fabricação, traje e onde estão as armas.

const CENA: PackedScene = preload("res://mundo/hospital/hospital.tscn")

var _bolsa: Inventario


func _ready() -> void:
	await _preparar(CENA)
	for zumbi: Node in get_tree().get_nodes_in_group(&"zumbi"):
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	# Sem a cena de abertura: o jogador já começa de pé.
	(_area.get_node(^"Abertura") as Node).queue_free()
	_jogador.bloqueado = false
	_bolsa = _jogador.inventario
	_testar_receitas()
	_testar_conserto()
	await _testar_traje()
	_testar_mordida()
	await _testar_bancada()
	_testar_mapa()
	_testar_texturas()
	_terminar()


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _dar(id: String, quantos: int = 1) -> PilhaItem:
	var pilha: PilhaItem = PilhaItem.new(_item(id), quantos)
	_bolsa.pilhas.append(pilha)
	_bolsa.mudou.emit()
	return pilha


func _testar_receitas() -> void:
	print("Fabricação")
	_checar(Oficina.receitas().size() >= 10, "há %d receitas" % Oficina.receitas().size())
	for receita: DadosReceita in Oficina.receitas():
		_bolsa.pilhas.clear()
		var id: StringName = receita.resultado.item.id
		_checar(not Oficina.fabricar(_bolsa, receita), "%s: sem material não fabrica" % id)
		for parte: ItemQuantidade in receita.ingredientes:
			_dar(parte.item.id, parte.quantidade)
		_checar(Oficina.fabricar(_bolsa, receita) and _bolsa.contar(id) == receita.resultado.quantidade
			and _bolsa.pilhas.size() == 1, "%s: fabrica e gasta o material" % id)
	_bolsa.pilhas.clear()


func _testar_conserto() -> void:
	print("Conserto")
	var pistola: PilhaItem = _dar("pistola")
	pistola.durabilidade = 20.0
	pistola.emperrada = true
	_checar(not Oficina.consertar(_bolsa, pistola), "sem peças não conserta")
	for parte: ItemQuantidade in pistola.item.conserto:
		_dar(parte.item.id, parte.quantidade)
	_checar(Oficina.consertar(_bolsa, pistola) and pistola.durabilidade > 20.0 and not pistola.emperrada, "conserta e desemperra")
	_checar(_bolsa.pilhas.size() == 1, "o material foi gasto")
	_bolsa.pilhas.clear()


func _testar_traje() -> void:
	print("Traje")
	var lugares: Dictionary[DadosItem.Lugar, String] = {
		DadosItem.Lugar.CABECA: "mascara_beisebol", DadosItem.Lugar.PESCOCO: "gola_kevlar",
		DadosItem.Lugar.TRONCO: "colete_tatico", DadosItem.Lugar.BRACOS: "protetor_braco",
		DadosItem.Lugar.MAOS: "luvas_taticas", DadosItem.Lugar.PERNAS: "joelheiras"}
	var nus: float = _bolsa.barulho_do_traje()
	for lugar: DadosItem.Lugar in lugares:
		_bolsa.equipar(_dar(lugares[lugar]))
		var veste: PilhaItem = _bolsa.equipados.get(lugar)
		_checar(veste != null and veste.item.id == StringName(lugares[lugar]), "%s fica no lugar certo" % lugares[lugar])
	await _quadros(4)
	var corpo: CorpoPersonagem = _jogador.find_children("*", "CorpoPersonagem", true, false)[0]
	for lugar: DadosItem.Lugar in lugares:
		_checar(corpo._traje.veste(lugar) == StringName(lugares[lugar]), "%s aparece no corpo" % lugares[lugar])
	_checar(_bolsa.barulho_do_traje() > nus, "o traje faz barulho ao andar")
	for par: Array in [["pano", 0.10], ["couro", 0.35], ["esportiva", 0.50], ["kevlar", 0.65], ["tatico", 0.80]]:
		var dados: DadosProtecao = load("res://traje/dados/%s.tres" % par[0])
		_quase(dados.resistencia, par[1] as float, 0.001, "%s segura %d%%" % [par[0], roundi((par[1] as float) * 100.0)])


func _testar_mordida() -> void:
	print("Mordidas")
	seed(7)
	var passou: int = 0
	for vez: int in 300:
		for pilha: PilhaItem in _bolsa.equipados.values():
			pilha.durabilidade = 100.0
		if _jogador.ser_mordido(false, true):
			passou += 1
	_checar(passou > 30 and passou < 170, "com o traje inteiro a maioria das mordidas não passa (%d de 300)" % passou)
	_bolsa.equipados.clear()
	passou = 0
	for vez: int in 50:
		passou += int(_jogador.ser_mordido(false, true))
	_checar(passou == 50, "sem traje toda mordida passa")
	_bolsa.equipar(_dar("cachecol"))
	_bolsa.gastar_peca(DadosItem.Lugar.PESCOCO, 200.0)
	_checar(not _bolsa.equipados.has(DadosItem.Lugar.PESCOCO), "a peça gasta se rasga")
	_jogador.sobrevivencia.vida = 100.0


func _testar_bancada() -> void:
	print("Bancada")
	_bolsa.pilhas.clear()
	_dar("pistola").durabilidade = 30.0
	_dar("silenciador")
	_dar("sucata", 5)
	(_area.get_node(^"Garagem/Bancada") as Bancada).interagir(_jogador)
	await _quadros(3)
	var tela: TelaBancada = _interface.bancada
	_checar(tela.visible and get_tree().paused, "a bancada abre e pausa o jogo")
	for aba: int in TelaBancada.Aba.size():
		tela._trocar_aba(aba)
		await _quadros(2)
		_checar(tela.find_children("*", "Button", true, false).size() > 3, "a aba %d tem o que tocar" % aba)
	tela.fechar()
	await _quadros(2)
	_checar(not get_tree().paused, "fechar volta ao jogo")


func _testar_mapa() -> void:
	print("Onde as coisas estão")
	var achados: Dictionary[StringName, bool] = {}
	for no: Node in _area.find_children("*", "Node3D", true, false):
		if no is Recipiente:
			for entrada: ItemQuantidade in (no as Recipiente).conteudo:
				achados[entrada.item.id] = true
		elif no is ItemNoChao:
			achados[(no as ItemNoChao).entrada.item.id] = true
	for id: StringName in [&"pistola", &"revolver", &"escopeta", &"municao_pistola", &"municao_revolver", &"cartucho_escopeta",
			&"taco", &"machado", &"facao", &"lanterna", &"mascara_beisebol", &"jaqueta_couro", &"colete_tatico", &"sucata", &"pecas"]:
		_checar(achados.has(id), "%s está no hospital" % id)


## Textura de modelo sem compressão gasta quatro vezes mais memória do celular, e sem versões menores cintila.
func _testar_texturas() -> void:
	print("Texturas")
	for pasta: String in ["itens/modelos", "traje/modelos", "zumbis/modelos", "jogador/personagem", "veiculos/modelos"]:
		var pesadas: PackedStringArray = []
		for arquivo: String in DirAccess.get_files_at("res://" + pasta):
			if arquivo.ends_with(".png.import"):
				var ajuste: ConfigFile = ConfigFile.new()
				ajuste.load("res://%s/%s" % [pasta, arquivo])
				if ajuste.get_value("params", "compress/mode") != 2 or not ajuste.get_value("params", "mipmaps/generate"):
					pesadas.append(arquivo)
		_checar(pesadas.is_empty(), "%s: tudo comprimido %s" % [pasta, pesadas])
