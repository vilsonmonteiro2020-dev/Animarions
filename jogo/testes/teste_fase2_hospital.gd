extends TesteBase
## Fase 2, parte 2: joga o hospital do começo ao fim, andando de verdade.

var _objetivos: Objetivos


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	await _testar_abertura()
	_ir_ao_hospital()
	await _fisica(3)
	_objetivos = (_area as Cidade).objetivos
	Entrada.dispositivo = Entrada.Dispositivo.TECLADO_MOUSE
	# O percurso confere o cenário; os zumbis têm teste próprio.
	_sem_zumbis()
	await _testar_sons()
	await _testar_oeste()
	await _testar_leste()
	await _testar_garagem_e_saida()
	_testar_alcance()
	_terminar()


func _testar_abertura() -> void:
	print("Abertura")
	_objetivos = (_area as Cidade).objetivos
	_checar(_jogador.bloqueado and not _interface.hud.visible, "a cena começa sem HUD e sem controle")
	_checar(_jogador.camera.global_position.y - PlantaCidade.altura(_jogador.global_position) < 1.1, "a câmera começa deitada no catre")
	_checar(_interface.visao.palpebra > 0.9, "os olhos começam fechados")
	Input.action_press(&"mover_frente")
	var espera: int = 0
	while _jogador.bloqueado and espera < 2400:
		await _fisica(1)
		espera += 1
	Input.action_release(&"mover_frente")
	_checar(not _jogador.bloqueado, "a abertura termina sozinha em %.0f segundos" % (espera / 60.0))
	_checar(_interface.hud.visible and _interface.visao.palpebra == 0.0, "a HUD aparece e os olhos abrem")
	_quase(_jogador.camera.global_position.y - PlantaCidade.altura(_jogador.global_position), 1.67, 0.2, "o jogador fica de pé")
	_checar(_objetivos.atual().id == &"bilhete", "o primeiro objetivo é descobrir onde está")


## Abrir e fechar têm gravações próprias, e a batida cai quando a folha encosta.
func _testar_sons() -> void:
	print("Sons de porta e gaveta")
	var porta: Porta = _hospital.get_node(^"Corredor/Porta")
	porta._mover(_jogador, Porta.BARULHO)
	_checar(_tocando("porta_abre"), "a porta tem som de abrir")
	await _fisica(70)
	porta._mover(_jogador, Porta.BARULHO)
	_checar(_tocando("porta_range") and not _tocando("porta_fecha"), "fechando, primeiro range a dobradiça")
	await _fisica(roundi((Porta.DURACAO - Porta.ANTES_DA_BATIDA) * 60.0) + 2)
	_checar(_tocando("porta_fecha"), "a batida vem quando a porta encosta")
	await _fisica(40)
	var criado: Recipiente = _hospital.get_node(^"Quarto/Criado")
	criado.animar(true)
	_checar(_tocando("gaveta_madeira_abre"), "a gaveta de madeira tem som de abrir")
	criado.animar(false)
	_checar(_tocando("gaveta_madeira_fecha"), "a gaveta de madeira tem som de fechar")
	await _fisica(40)


func _tocando(nome: String) -> bool:
	return Sons._mundo.any(func(voz: AudioStreamPlayer3D) -> bool:
		return voz.playing and voz.stream.resource_path.get_file().begins_with(nome))


func _testar_oeste() -> void:
	print("Quarto e enfermaria")
	await _usar("Quarto/Doc_ficha_rasgada", Vector2(4.6, -4.4))
	_checar(_interface.documento.visible, "a ficha abre na tela")
	_interface.documento.fechar()
	_checar(_objetivos.feitos.has(&"bilhete"), "ler cumpre o primeiro objetivo")
	await _abrir("Quarto/Criado", Vector2(1.3, -4.0))
	var agua: PilhaItem = _jogador.inventario.pilhas[0]
	await _usar("Quarto/Item_pistola", Vector2(1.3, -4.2))
	var na_mao: PilhaItem = _jogador.inventario.na_mao()
	_checar(na_mao != null and na_mao.item.id == &"pistola", "a pistola está ao lado da cama e vai para a mão")
	await _usar("Quarto/Item_municao_pistola", Vector2(2.75, -5.7))
	_checar(_jogador.inventario.contar(&"municao_pistola") == 14, "a munição está do outro lado da cama")
	_jogador.usar(agua)
	_checar(_jogador.sobrevivencia.sede > 60.0 and _jogador.inventario.tem(&"garrafa_vazia"), "beber mata a sede e sobra a garrafa")
	await _abrir("Quarto/Armario", Vector2(3.4, -5.7))
	_checar(_jogador.inventario.tem(&"casaco"), "o casaco está no armário")
	var corpo: Sobrevivencia = _jogador.sobrevivencia
	corpo.sono = 40.0
	var minutos: float = TempoJogo.minutos
	await _usar("Quarto/Cama", Vector2(1.8, -4.4))
	await _fisica(260)
	_checar(corpo.sono > 95.0 and not _jogador.bloqueado, "dormir na cama recupera o sono")
	_quase((TempoJogo.minutos - minutos) / 60.0, 5.0, 0.2, "dormir avança o relógio em 5 horas")
	corpo.sede = 60.0
	corpo.fome = 60.0
	await _usar("Corredor/Porta", Vector2(4.3, -0.95))
	await _fisica(45)
	await _ir(Vector2(4.5, 1.5))
	_checar(_aqui().z > 1.0, "sai do quarto pela porta")
	# Contorna a maca e depois o vidro.
	await _ir(Vector2(8.0, 1.2))
	await _ir(Vector2(12.0, 1.1))
	await _ir(Vector2(12.6, 2.6))
	await _ir(Vector2(15.8, 2.6))
	_checar(not _jogador.sobrevivencia.sangrando, "dá para contornar o vidro sem se cortar")
	await _usar("Corredor/Porta3", Vector2(17.8, 0.95))
	await _fisica(45)
	await _ir(Vector2(18, -3.4))
	await _ir(Vector2(16.0, -3.4))
	await _ir(Vector2(16.0, -4.9))
	await _abrir("Enfermaria/Gaveteiro", Vector2(16.4, -4.9))
	_checar(_jogador.inventario.tem(&"chave_farmacia"), "a chave da farmácia está na gaveta")
	await _abrir("Enfermaria/Armario", Vector2(16.4, -5.75))
	await _abrir("Enfermaria/Armario2", Vector2(19.5, -5.75))
	_equipar(&"mochila_pequena")
	_checar(_jogador.inventario.capacidade() == 15.0, "a mochila pequena está no armário")
	_checar(_objetivos.feitos.has(&"remedios"), "o objetivo dos remédios foi cumprido")
	await _ir(Vector2(20.4, -5.0))
	await _ir(Vector2(20.4, -3.4))
	await _ir(Vector2(18, -2.8))
	await _ir(Vector2(18, 1.6))

	print("Vidro e necrotério")
	await _ir(Vector2(16.0, 1.1))
	await _ir(Vector2(12.6, 1.1))
	_checar(_jogador.sobrevivencia.sangrando, "atravessar o vidro em pé corta")
	for pilha: PilhaItem in _jogador.inventario.pilhas:
		if pilha.item.id == &"bandagem":
			_jogador.usar(pilha)
			break
	_checar(not _jogador.sobrevivencia.sangrando, "a bandagem encontrada resolve")
	await _ir(Vector2(12.4, 1.0))
	await _ir(Vector2(5.2, 1.2))
	await _usar("Corredor/Porta6", Vector2(5.0, 1.95))
	await _fisica(45)
	await _ir(Vector2(5.0, 5.0))
	await _ir(Vector2(5.0, 8.6))
	_checar(_jogador.sobrevivencia.temperatura_ambiente < 10.0, "o necrotério é frio")
	await _abrir("Necroterio/GavetaFria2", Vector2(2.62, 8.9))
	_checar(_jogador.inventario.tem(&"chave_garagem"), "a chave da garagem está na gaveta certa")
	await _ir(Vector2(5.0, 8.2))
	await _ir(Vector2(5.0, 1.5))
	_checar(_jogador.sobrevivencia.temperatura_ambiente > 15.0, "fora dele a temperatura volta ao normal")


func _testar_leste() -> void:
	print("Barricada, farmácia e cozinha")
	await _ir(Vector2(12.4, 1.0))
	await _ir(Vector2(12.6, 2.6))
	await _ir(Vector2(15.8, 2.6))
	await _ir(Vector2(21.8, 1.65))
	await _ir(Vector2(24.8, 1.65))
	_checar(_aqui().x > 24.4, "a barricada já foi afastada: passa-se em pé")
	await _usar("Corredor/Porta4", Vector2(27.5, 0.95))
	await _fisica(45)
	_checar(not _jogador.inventario.tem(&"chave_farmacia"), "a chave destranca a farmácia")
	await _ir(Vector2(27.5, -1.2))
	await _ir(Vector2(30.0, -1.2), 120)
	await _ir(Vector2(29.5, -1.3))
	await _ir(Vector2(29.45, -5.6))
	await _abrir("Farmacia/Cofre", Vector2(29.5, -5.8))
	_checar(_jogador.inventario.tem(&"soro_raro"), "o soro raro está na farmácia")
	await _abrir("Farmacia/Armario2", Vector2(27.6, -5.75))
	await _ir(Vector2(29.45, -5.6))
	await _ir(Vector2(29.45, -1.3))
	await _ir(Vector2(27.5, -1.2))
	await _ir(Vector2(27.5, 1.4))
	await _usar("Corredor/Porta5", Vector2(34, 0.95))
	await _fisica(45)
	await _ir(Vector2(34.0, -2.2))
	await _usar("Cozinha/Item_faca_cozinha", Vector2(36.1, -2.6))
	_checar(_objetivos.feitos.has(&"arma"), "a faca cumpre o objetivo da arma")
	await _ir(Vector2(33.6, -2.4))
	await _ir(Vector2(33.6, -5.0))
	await _usar("Cozinha/PiaUso", Vector2(35.2, -5.9))
	_checar(_jogador.inventario.tem(&"agua_suja"), "a torneira enche a garrafa com água suja")
	await _abrir("Cozinha/Geladeira", Vector2(37.2, -5.5))
	await _ir(Vector2(33.6, -5.0))
	await _ir(Vector2(33.6, -2.4))
	await _ir(Vector2(34.0, -1.4))
	await _ir(Vector2(34, 1.5))


func _testar_garagem_e_saida() -> void:
	print("Garagem, energia e saída")
	var rede: RedeEletrica = RedeEletrica.de(_hospital)
	await _ir(Vector2(36.6, 2.0))
	await _ir(Vector2(37.6, 11.8))
	var portao: PortaoEletrico = _hospital.portao
	_checar(portao.aberto, "o portão da rua começa aberto: entra e sai quem quer")
	await _usar("Recepcao/Portao", Vector2(37.8, 11.9))
	await _fisica(300)
	_checar(portao.fechado() and _hospital.visibilidade.rua_a_vista == false, "dá para fechar por dentro, à mão, e a rua some")
	await _usar("Recepcao/Portao", Vector2(37.8, 11.9))
	await _fisica(300)
	_checar(portao.aberto and not rede.ligada, "e abrir de novo, mesmo sem energia")
	await _ir(Vector2(36, 5.0))
	await _ir(Vector2(36, 1.5))
	await _ir(Vector2(21.8, 1.65))
	await _usar("Corredor/Porta7", Vector2(20, 1.95))
	await _fisica(45)
	await _ir(Vector2(20, 6.0))
	await _usar("Garagem/Gerador", Vector2(25.0, 6.8))
	_checar(not rede.ligada, "sem gasolina o gerador não liga")
	await _ir(Vector2(18.2, 10.5))
	await _usar("Garagem/Item_galao_gasolina", Vector2(17.6, 11.2))
	_checar(_jogador.inventario.tem(&"galao_gasolina"), "o galão cabe na mochila")
	await _ir(Vector2(20, 9.0))
	await _usar("Garagem/Gerador", Vector2(25.0, 6.8))
	await _fisica(200)
	_checar(rede.ligada, "com gasolina a energia volta")
	var acesas: int = 0
	var total: int = 0
	for no: Node in get_tree().get_nodes_in_group(&"lampadas"):
		if _hospital.is_ancestor_of(no):
			total += 1
			acesas += int((no as Lampada).acesa())
	_checar(acesas == total and total > 5, "todas as %d lâmpadas acendem" % acesas)
	(_hospital.get_node(^"Enfermaria/Interruptor") as Interruptor).interagir(_jogador)
	_checar(not (_hospital.get_node(^"Enfermaria/Lampada") as Lampada).acesa()
		and (_hospital.get_node(^"Cozinha/Lampada") as Lampada).acesa(), "o interruptor apaga só o cômodo dele")
	await _ir(Vector2(20, 5.0))
	await _ir(Vector2(20, 1.6))
	await _ir(Vector2(36, 1.6))
	await _ir(Vector2(37, 11.6))
	await _ir(Vector2(37, 16.4))
	await _quadros(3)
	_checar(not _hospital.dentro(_jogador.global_position) and _jogador.is_on_floor(), "sai andando para a calçada")
	_checar(_objetivos.feitos.has(&"gerador") and _objetivos.feitos.has(&"remedios"), "os objetivos do hospital se cumprem, sem tela de fim")
	_checar((_area as Cidade).carregador.visible and _hospital.visible, "da calçada se vê a rua e a recepção")
	await _ir(Vector2(37, 9.0))
	await _ir(Vector2(36, 5.0))
	_checar(_hospital.dentro(_jogador.global_position), "e volta a entrar quando quiser")
	_checar(not _jogador.sobrevivencia.morto(), "dá para fazer tudo sem morrer")


## Tudo que dá para usar precisa ter lugar para ficar em pé por perto.
func _testar_alcance() -> void:
	print("Objetos")
	var espaco: PhysicsDirectSpaceState3D = _jogador.get_world_3d().direct_space_state
	var ruins: Array[String] = []
	var total: int = 0
	for no: Node in get_tree().get_nodes_in_group(&"interagivel"):
		var alvo: Interagivel = no
		if not _hospital.is_ancestor_of(alvo):
			continue
		total += 1
		var achou: bool = false
		for distancia: float in [0.7, 1.0, 1.3]:
			for passo: int in 16:
				var lado: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * passo / 16.0) * distancia
				var pes: Vector3 = Vector3(alvo.ponto_foco().x, _base.origin.y + 0.02, alvo.ponto_foco().z) + lado
				var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				var forma: CapsuleShape3D = CapsuleShape3D.new()
				forma.radius = 0.29
				forma.height = 1.7
				consulta.shape = forma
				consulta.transform.origin = pes + Vector3.UP * 0.9
				consulta.collision_mask = 1
				if (not achou and espaco.intersect_shape(consulta, 1).is_empty()
						and _jogador.detector._tem_visao(pes + Vector3.UP * 1.66, alvo.ponto_foco(), alvo)):
					achou = true
		if not achou:
			ruins.append(str(_hospital.get_path_to(alvo)))
	_checar(ruins.is_empty(), "os %d objetos podem ser alcançados %s" % [total, ruins])


# --- Andar e usar ----------------------------------------------------------

func _ir(destino: Vector2, limite: int = 1500) -> void:
	var tempo: int = 0
	Input.action_press(&"mover_frente")
	while tempo < limite:
		var ate: Vector3 = _base * Vector3(destino.x, 0.0, destino.y) - _jogador.global_position
		var falta: Vector2 = Vector2(ate.x, ate.z)
		if falta.length() < 0.12:
			break
		_jogador.camera.guinada = atan2(-falta.x, -falta.y)
		await _fisica(1)
		tempo += 1
	Input.action_release(&"mover_frente")
	await _fisica(8)
	if tempo >= limite and limite == 1500:
		_checar(false, "ficou preso indo para %s, parou em %s" % [destino, _aqui()])
		# O resto do percurso falharia em cascata.
		_terminar()
		process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().create_timer(1000.0).timeout


func _acao(nome: StringName) -> void:
	Input.action_press(nome)
	await _fisica(3)
	Input.action_release(nome)
	await _fisica(5)


func _usar(caminho: NodePath, de_onde: Vector2) -> void:
	await _ir(de_onde)
	var alvo: Interagivel = _hospital.get_node(caminho)
	var ate: Vector3 = alvo.ponto_foco() - _olhos()
	_jogador.camera.guinada = atan2(-ate.x, -ate.z)
	_jogador.camera.inclinacao = atan2(ate.y, Vector2(ate.x, ate.z).length())
	await _fisica(6)
	_checar(_jogador.detector.alvo == alvo, "%s fica selecionado (%s)" % [caminho, _jogador.detector.alvo])
	await _acao(&"interagir")
	_jogador.camera.inclinacao = 0.0


func _abrir(caminho: NodePath, de_onde: Vector2) -> void:
	await _usar(caminho, de_onde)
	var tela: TelaInventario = _interface.inventario
	_checar(tela.visible, "%s abre a tela de itens" % caminho)
	if tela.visible:
		tela._pegar_tudo()
		tela.fechar()
	await _fisica(3)


func _equipar(id: StringName) -> void:
	for pilha: PilhaItem in _jogador.inventario.pilhas:
		if pilha.item.id == id:
			_jogador.usar(pilha)
			return
