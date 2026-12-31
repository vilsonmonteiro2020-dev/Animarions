extends TesteBase
## Abrigo: tábuas, móveis, chuva no coletor, moradores, cerco, sono e o salvamento de tudo isso.

var _cidade: Cidade
var _abrigo: Abrigo
var _montador: Montador
## A janela da casa do teste, e o ponto de dentro ao lado dela.
var _janela: Janela
var _dentro: Vector3


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_cidade.acampamento.abertura.pular()
	_abrigo = _cidade.abrigo
	_montador = _abrigo.montador
	_cidade.eventos.process_mode = Node.PROCESS_MODE_DISABLED
	_jogador.sobrevivencia.process_mode = Node.PROCESS_MODE_DISABLED
	await _fisica(10)
	_testar_recompensa()
	await _entrar_na_casa()
	await _testar_moveis()
	_testar_desmontar()
	await _testar_tabuas()
	_testar_coletor()
	await _testar_moradores()
	await _testar_guardar()
	_testar_salvar()
	await _testar_cerco()
	await _testar_janela_quebrada()
	_testar_dificuldade()
	_terminar()


func _item(id: String) -> DadosItem:
	return load("res://itens/dados/%s.tres" % id) as DadosItem


func _dar_material() -> void:
	_jogador.inventario.sem_limite = true
	for id: String in ["madeira", "sucata", "pano", "pecas", "fita"]:
		_jogador.inventario.adicionar(PilhaItem.new(_item(id), 60))


func _testar_recompensa() -> void:
	print("Recompensa")
	var no_chao: int = get_tree().get_nodes_in_group(&"interagivel").filter(func(no: Node) -> bool: return no is ItemNoChao).size()
	Missoes.dar(_jogador, PilhaItem.new(_item("bandagem"), 2))
	var agora: int = get_tree().get_nodes_in_group(&"interagivel").filter(func(no: Node) -> bool: return no is ItemNoChao).size()
	_checar(_jogador.inventario.contar(&"bandagem") == 2 and agora == no_chao, "o que se ganha entra na mochila uma vez só, sem cópia no chão")


## Vai para dentro da primeira casa_a do mapa, ao lado de uma janela.
func _entrar_na_casa() -> void:
	for x: int in 36:
		for z: int in 28:
			var casa: Vector2i = Vector2i(x, z)
			for predio: Array in PlantaCidade.montar(casa).predios:
				if predio[0] != "casa_a":
					continue
				for ficha: Dictionary in BlocoCidade.dados_de("casa_a").janelas:
					if ficha["tipo"] != &"janela":
						continue
					var onde: Transform3D = PlantaCidade.no_mundo(predio[1], casa) * Transform3D(Basis(Vector3.UP, ficha["giro"]), ficha["onde"])
					_dentro = onde * Vector3(0.0, 0.1 - float(ficha["peitoril"]), -1.0)
					_jogador.global_position = _dentro
					_cidade.carregador.montar_agora()
					_sem_zumbis()
					await _fisica(30)
					for no: Node in get_tree().get_nodes_in_group(&"janelas"):
						if (no as Janela).global_position.distance_to(onde.origin) < 0.05:
							_janela = no
					return


## A mesma de sempre: ir longe e voltar a refaz.
func _janela_perto() -> Janela:
	var melhor: Janela = null
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		if melhor == null or (no as Janela).global_position.distance_to(_dentro) < melhor.global_position.distance_to(_dentro):
			melhor = no
	return melhor


func _olhar(ponto: Vector3) -> void:
	var para: Vector3 = ponto - _jogador.global_position
	_jogador.camera.guinada = atan2(-para.x, -para.z)
	_jogador.camera.inclinacao = -0.35
	await _fisica(6)


func _ficha(id: StringName) -> DadosMovel:
	return Abrigo.ficha_de(id)


## Procura em volta um canto livre e monta ali, como faria o jogador.
func _montar(id: StringName, lugares: Array[Vector3]) -> Abrigo.Movel:
	var antes: int = _abrigo.moveis.size()
	for lugar: Vector3 in lugares:
		_jogador.global_position = lugar
		await _fisica(3)
		_montador.comecar(_ficha(id))
		for volta: int in 8:
			_jogador.camera.guinada = volta * TAU / 8.0
			_jogador.camera.inclinacao = -0.5
			await _fisica(2)
			if _montador.motivo == &"":
				_montador.confirmar()
				return _abrigo.moveis[-1] if _abrigo.moveis.size() > antes else null
		_montador.cancelar()
	return null


## Pontos com chão e teto na casa.
func _comodos() -> Array[Vector3]:
	var predio: Array = _cidade.carregador.predio_em(_dentro)
	var lista: Array[Vector3] = [_dentro]
	for area: Rect2 in (predio[2] as DadosPredio).cobertos:
		for x: int in range(1, int(area.size.x)):
			for z: int in range(1, int(area.size.y)):
				var ponto: Vector3 = (predio[1] as Transform3D) * Vector3(area.position.x + x, 0.0, area.position.y + z)
				ponto.y = _dentro.y
				var corpo: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				corpo.shape = CapsuleShape3D.new()
				(corpo.shape as CapsuleShape3D).radius = 0.35
				(corpo.shape as CapsuleShape3D).height = 1.7
				corpo.transform = Transform3D(Basis.IDENTITY, ponto + Vector3.UP * 0.95)
				corpo.collision_mask = 1
				if _cidade.carregador.coberto(ponto) and _area.get_world_3d().direct_space_state.intersect_shape(corpo, 1).is_empty():
					lista.append(ponto)
	return lista


func _testar_moveis() -> void:
	print("Móveis")
	_checar(_janela != null and _cidade.carregador.coberto(_dentro), "o teste está dentro da casa")
	_montador.comecar(_ficha(&"cama"))
	await _fisica(6)
	_checar(_montador.motivo != &"" and _jogador.construindo, "sem madeira não se monta nada")
	_montador.confirmar()
	_checar(_abrigo.moveis.is_empty(), "e confirmar não faz nada")
	_montador.cancelar()
	_checar(not _jogador.construindo and not _montador.ativo(), "cancelar devolve as mãos ao jogador")
	_dar_material()
	var madeira: int = _jogador.inventario.contar(&"madeira")
	var comodos: Array[Vector3] = _comodos()
	var cama: Abrigo.Movel = await _montar(&"cama", comodos)
	_checar(cama != null and cama.no is CamaMontada, "a cama cabe na casa")
	_checar(_jogador.inventario.contar(&"madeira") == madeira - 4 and _jogador.inventario.contar(&"pano") == 54, "e gasta o material")
	var bau: Abrigo.Movel = await _montar(&"bau", comodos)
	var bancada: Abrigo.Movel = await _montar(&"bancada", comodos)
	var outra: Abrigo.Movel = await _montar(&"cama", comodos)
	_checar(bau != null and bancada != null and outra != null, "baú, bancada e mais uma cama também cabem")
	_checar(_abrigo.em(_dentro) != null and _abrigo.lugares().size() == 1, "a casa com cama virou abrigo, um só no mapa")
	_montador.comecar(_ficha(&"coletor"))
	_jogador.global_position = _dentro
	await _fisica(6)
	_checar(_montador.motivo != &"", "o coletor não vai debaixo do teto")
	_montador.cancelar()
	var fora: Array[Vector3] = []
	for vez: int in 40:
		var ponto: Vector3 = _dentro + Vector3.FORWARD.rotated(Vector3.UP, vez * 0.7) * (9.0 + vez * 0.3)
		ponto.y = PlantaCidade.altura(ponto) + 0.1
		if not _cidade.carregador.coberto(ponto):
			fora.append(ponto)
	var coletor: Abrigo.Movel = await _montar(&"coletor", fora)
	_checar(coletor != null and coletor.no is Coletor, "mas vai no quintal")
	bau.dentro.adicionar(PilhaItem.new(_item("lata_feijao"), 3))
	_jogador.global_position = _dentro
	await _fisica(5)


func _de(tipo: DadosMovel.Tipo) -> Abrigo.Movel:
	for movel: Abrigo.Movel in _abrigo.moveis:
		if movel.dados.tipo == tipo:
			return movel
	return null


func _testar_desmontar() -> void:
	print("Desmontar")
	_checar(not _abrigo.pode_desmontar(_de(DadosMovel.Tipo.BAU)), "baú com coisas dentro não se desmonta")
	var pecas: int = _jogador.inventario.contar(&"pecas")
	var sucata: int = _jogador.inventario.contar(&"sucata")
	var bancada: Abrigo.Movel = _de(DadosMovel.Tipo.BANCADA)
	_abrigo.desmontar(bancada)
	_checar(_de(DadosMovel.Tipo.BANCADA) == null and _jogador.inventario.contar(&"pecas") == pecas + 1 and _jogador.inventario.contar(&"sucata") == sucata + 2, "desmontar devolve metade do material")


func _testar_tabuas() -> void:
	print("Tábuas")
	var conta: Vector2i = _abrigo.protecao(_dentro)
	print("    entradas: ", conta, " risco ", _abrigo.risco(_dentro))
	_checar(conta.y >= 3 and conta.x == 1, "a casa conhece as próprias entradas; só a janela tapada de antes está fechada")
	var risco: float = _abrigo.risco(_dentro)
	_jogador.global_position = _dentro
	await _olhar(_janela.global_position)
	_montador.comecar(_ficha(&"tabuas"))
	await _fisica(6)
	_checar(_montador.motivo == &"", "olhar para a janela deixa pregar nela")
	_montador.confirmar()
	await _fisica(3)
	_checar(_janela.tabuas.forca == Tabuas.DADOS.resistencia and _montador.ativo(), "uma camada pregada, e já dá para pregar outra")
	_montador.confirmar()
	_montador.confirmar()
	await _fisica(3)
	_checar(_janela.tabuas.camadas() == 3 and _montador.motivo == &"MONTAR_JA_FIRME", "três camadas é o máximo")
	_montador.cancelar()
	_checar(_abrigo.protecao(_dentro).x == 2 and _abrigo.risco(_dentro) < risco, "a proteção sobe e o risco cai")
	_checar(_janela.texto_acao(_jogador) == &"ACAO_ARRANCAR_TABUAS" and _jogador.salto.na_frente() == null, "com tábuas não se pula a janela")
	var zumbi: Node3D = Node3D.new()
	_area.add_child(zumbi)
	for vez: int in 10:
		_janela.levar_batida(zumbi)
	_checar(_janela.tabuas.forca == 80 and not _janela.aberta, "cada pancada gasta uma parte das tábuas")
	zumbi.free()
	# Longe e de volta: a força continua a mesma.
	_jogador.global_position += Vector3(260.0, 60.0, 0.0)
	_cidade.carregador.montar_agora()
	await _fisica(40)
	_jogador.global_position = _dentro
	_cidade.carregador.montar_agora()
	_sem_zumbis()
	await _fisica(40)
	_janela = _janela_perto()
	_checar(is_instance_valid(_janela) and _janela.tabuas.forca == 80, "ir embora e voltar não conserta nem estraga")
	_checar(_cidade.carregador.consertar_tabuas(_dentro) == 1 and _janela.tabuas.forca == 90, "consertar devolve a força inteira")
	var madeira: int = _jogador.inventario.contar(&"madeira")
	for vez: int in 9:
		_janela.interagir(_jogador)
	_checar(_janela.tabuas.forca == 0 and _jogador.inventario.contar(&"madeira") == madeira + 3, "arrancar as tábuas devolve madeira")
	var porta: Porta = null
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		if (no as Porta).aceita_tabuas and (porta == null or (no as Porta).global_position.distance_to(_dentro) < porta.global_position.distance_to(_dentro)):
			porta = no
	porta.refazer(false, &"")
	porta.tabuas.pregar(1.0)
	porta.empurrar(_jogador)
	await _fisica(20)
	_checar(porta.fechada() and porta.texto_acao(_jogador) == &"ACAO_ARRANCAR_TABUAS", "porta pregada não abre com empurrão")
	porta.tabuas.por(0)
	porta.tabuas.mudou.emit(0)


func _testar_coletor() -> void:
	print("Coletor")
	var movel: Abrigo.Movel = _de(DadosMovel.Tipo.COLETOR)
	var coletor: Coletor = movel.no
	coletor.interagir(_jogador)
	_checar(coletor.garrafas == 0.0 and coletor.texto_acao(_jogador) == &"ACAO_COLETOR_VAZIO", "começa vazio")
	_cidade.clima.chuva = 1.0
	_abrigo._chover(1.0)
	_checar(absf(coletor.garrafas - 2.5) < 0.01, "uma hora de chuva forte enche duas garrafas e meia")
	_abrigo._chover(10.0)
	_checar(is_equal_approx(coletor.garrafas, 8.0), "e não passa do que cabe")
	_cidade.clima.chuva = 0.0
	_jogador.inventario.adicionar(PilhaItem.new(_item("garrafa_vazia"), 1))
	var agua: int = _jogador.inventario.contar(&"agua_limpa")
	coletor.interagir(_jogador)
	_checar(_jogador.inventario.contar(&"agua_limpa") == agua + 1 and _jogador.inventario.contar(&"garrafa_vazia") == 0 and is_equal_approx(movel.garrafas, 7.0), "a garrafa vazia vira água limpa")


func _testar_moradores() -> void:
	print("Moradores")
	var celia: Gente.Ficha = _cidade.gente.pessoa(&"celia_0")
	_checar(not _abrigo.pode_convidar(celia), "quem mal conhece o jogador não se muda")
	_cidade.gente.reputacao.mudar(celia.dados.grupo, 60)
	_checar(_abrigo.pode_convidar(celia) and _abrigo.convidar(celia), "com confiança e cama livre, a Célia aceita")
	_checar(_abrigo.cama_livre() == null and _abrigo.moradores().size() == 1, "e fica com uma cama, deixando a do jogador")
	var cama: Abrigo.Movel = _abrigo.cama_de(celia)
	_checar(not _abrigo.pode_desmontar(cama), "cama com dono não se desmonta")
	TempoJogo.avancar(Abrigo.MUDANCA + 1.0)
	_jogador.global_position = _dentro + Vector3(24.0, 1.0, 0.0)
	await _fisica(90)
	_checar(celia.chega_em < 0.0 and celia.lugar.distance_to(cama.onde.origin) < 3.0, "chega ao abrigo na hora combinada, com o jogador fora")
	_jogador.global_position = _dentro
	await _fisica(120)
	_checar(celia.humano != null and _cidade.carregador.coberto(celia.humano.global_position), "e está lá dentro")
	var bau: Abrigo.Movel = _de(DadosMovel.Tipo.BAU)
	var antes: int = bau.dentro.pilhas.size()
	TempoJogo.avancar(Abrigo.DIA + 5.0)
	_abrigo._dar_ajuda()
	_checar(bau.dentro.pilhas.size() > antes, "um dia depois pôs alguma coisa no baú")
	var agora: int = bau.dentro.pilhas.size()
	_abrigo._dar_ajuda()
	_checar(bau.dentro.pilhas.size() == agora, "uma vez por dia, não mais")
	var conversa: TelaConversa = _cidade.interface.conversa
	conversa.pessoa = celia.humano
	conversa.jogador = _jogador
	_jogador.sobrevivencia.vida = 40.0
	_jogador.sobrevivencia.fratura = true
	conversa._pedir_cuidado()
	_checar(is_equal_approx(_jogador.sobrevivencia.vida, 80.0) and _jogador.sobrevivencia.fratura_imobilizada, "a Célia cuida dos ferimentos")
	_jogador.sobrevivencia.vida = 50.0
	conversa._pedir_cuidado()
	_checar(is_equal_approx(_jogador.sobrevivencia.vida, 50.0), "mas só uma vez por dia")
	conversa.fechar()
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.fratura = false


func _testar_guardar() -> void:
	print("Guardar")
	var retrato: Dictionary = bytes_to_var(var_to_bytes(_cidade._retrato()))
	var quantos: int = _abrigo.moveis.size()
	_checar((retrato["abrigo"] as Array).size() == quantos, "o abrigo entra no jogo salvo")
	var outro: Abrigo = Abrigo.new()
	_area.add_child(outro)
	outro.iniciar(_jogador, _cidade.carregador, _cidade.clima, _cidade.gente, _cidade.horda, retrato["abrigo"] as Array)
	outro.process_mode = Node.PROCESS_MODE_DISABLED
	var baus: Array[Abrigo.Movel] = outro.moveis.filter(func(movel: Abrigo.Movel) -> bool: return movel.dentro != null)
	_checar(outro.moveis.size() == quantos and baus.size() == 1 and baus[0].dentro.contar(&"lata_feijao") >= 3, "e volta com o que estava no baú")
	_checar(outro.moveis.any(func(movel: Abrigo.Movel) -> bool: return movel.dono == &"celia_0") and outro.moveis.any(func(movel: Abrigo.Movel) -> bool: return is_equal_approx(movel.garrafas, 7.0)), "o dono de cada cama e a água do coletor")
	outro.free()
	var gente: Dictionary = retrato["gente"]
	_checar(str(gente).contains("\"mora\": true"), "e quem mora no abrigo")
	await _fisica(2)


func _testar_salvar() -> void:
	print("Salvar")
	_sem_zumbis()
	_checar(_cidade.salvar_aqui() == &"AVISO_SALVO" and not Partida.cama.is_empty(), "salvar pelo menu grava também o ponto de volta")
	_jogador.sobrevivencia.sangrando = true
	_checar(_cidade.salvar_aqui() == &"AVISO_SALVAR_PERIGO", "sangrando não se salva")
	_jogador.sobrevivencia.sangrando = false


func _testar_cerco() -> void:
	print("Cerco")
	TempoJogo.minutos = floorf(TempoJogo.minutos / 1440.0) * 1440.0 + 23.0 * 60.0
	_checar(_cidade.eventos.pode_cercar(), "de noite, dentro do abrigo, o bando pode vir")
	_cidade.eventos.acontecer(&"cerco")
	await _fisica(5)
	var vindo: Array[Horda.Ficha] = []
	for ficha: Horda.Ficha in _cidade.horda.fichas:
		if ficha.zumbi != null and not ficha.zumbi.morto() and ficha.zumbi.cercando():
			vindo.append(ficha)
	_checar(vindo.size() >= 2, "chegam %d" % vindo.size())
	var antes: Array = vindo.map(func(ficha: Horda.Ficha) -> float: return ficha.zumbi.global_position.distance_to(_jogador.global_position))
	await _fisica(600)
	var perto: int = 0
	for vez: int in vindo.size():
		if vindo[vez].zumbi != null and vindo[vez].zumbi.global_position.distance_to(_jogador.global_position) < antes[vez] - 3.0:
			perto += 1
	_checar(perto >= 2, "e %d deles já estão mais perto da casa" % perto)
	_sem_zumbis()


## Todas as portas pregadas e uma janela só com vidro: é por ela que o zumbi entra.
func _testar_janela_quebrada() -> void:
	print("Zumbi na janela")
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		var porta: Porta = no
		if porta.aceita_tabuas and porta.global_position.distance_to(_dentro) < 25.0:
			porta.refazer(false, &"")
			porta.tabuas.por(90)
			# Só esta janela: qualquer outra entrada também seria uma escolha boa.
			porta._passagem.enabled = false
	_janela = _janela_perto()
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		if no != _janela:
			for passagem: NavigationLink3D in (no as Janela)._passagens:
				passagem.enabled = false
	_jogador.global_position = _janela.global_transform * Vector3(0.0, 0.1 - _janela.peitoril, -2.2)
	_jogador.camera.guinada = 0.0
	await _fisica(5)
	var rua: Vector3 = _janela.global_transform * Vector3(0.0, 0.0, 3.0)
	rua.y = PlantaCidade.altura(rua) + 0.05
	var ficha: Horda.Ficha = _cidade.horda.chamar(rua, HordaCidade.LENTO)
	_cidade.horda.atualizar()
	await _fisica(5)
	_checar(ficha.zumbi != null and _janela.alcancavel, "um zumbi na rua, em frente à janela")
	if ficha.zumbi == null:
		return
	ficha.zumbi.cercar(_jogador.global_position)
	var entrou: int = -1
	for vez: int in 1500:
		await get_tree().physics_frame
		_jogador.sobrevivencia.vida = 100.0
		if _janela.to_local(ficha.zumbi.global_position).z < -0.6 and ficha.zumbi._travessia.is_empty():
			entrou = vez
			break
	print("    quadros: ", entrou, " janela aberta ", _janela.aberta, " em ", _janela.to_local(ficha.zumbi.global_position))
	_checar(entrou > 60 and _janela.aberta, "quebra o vidro e passa para dentro")
	await _fisica(20)
	_checar(ficha.zumbi != null and _cidade.carregador.coberto(ficha.zumbi.global_position) and absf(ficha.zumbi.global_position.y - _dentro.y) < 0.4, "e fica de pé no chão da casa")
	_checar(_cidade.em_perigo() and _cidade.salvar_aqui() == &"AVISO_SALVAR_PERIGO", "com ele atrás do jogador não se salva")
	_sem_zumbis()


func _testar_dificuldade() -> void:
	print("Dificuldade")
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	var perdeu: Array[float] = []
	for opcao: DadosDificuldade in Partida.DIFICULDADES:
		Partida.dificuldade = opcao
		corpo.vida = 100.0
		corpo.ferir(10.0, &"MORTE_FOME")
		perdeu.append(100.0 - corpo.vida)
	_checar(perdeu[0] < perdeu[1] and perdeu[1] < perdeu[2] and is_equal_approx(perdeu[2], perdeu[3]), "a mesma pancada dói mais no difícil: %s" % str(perdeu))
	var tabela: TabelaSaque = load("res://mundo/cidade/saque/deposito.tres")
	var soma: Array[int] = [0, 0, 0]
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	for qual: int in 3:
		sorte.seed = 5
		for vez: int in 300:
			for pilha: PilhaItem in tabela.sortear(sorte, Partida.DIFICULDADES[qual].itens):
				soma[qual] += pilha.quantidade
	_checar(soma[0] > soma[1] and soma[1] > soma[2], "e há menos itens: %s" % str(soma))
	Partida.dificuldade = Partida.DIFICULDADES[1]
