extends TesteBase
## Corpos que caem com física, sons gravados, música do perigo e o medidor de desempenho.

const ZUMBI: PackedScene = preload("res://zumbis/zumbi.tscn")
## Parado, um joelho dobra para trás e um cotovelo para a frente. Folga em graus.
const FOLGA_JUNTA: float = 22.0

var _cidade: Cidade
var _chao: Vector3


func _ready() -> void:
	await _preparar(load("res://mundo/cidade/cidade.tscn") as PackedScene)
	_cidade = _area as Cidade
	_cidade.acampamento.abertura.pular()
	_cidade.eventos.process_mode = Node.PROCESS_MODE_DISABLED
	_cidade.gente.set_physics_process(false)
	_sem_zumbis()
	_checar(not _interface.medidor.is_processing(), "o medidor só roda quando pedem")
	_chao = _frente_do_posto()
	_jogador.global_position = _chao + Vector3(0.0, 0.2, 8.0)
	_cidade.carregador.montar_agora()
	await _fisica(40)
	await _corpos()
	await _corpo_na_parede()
	_sons()
	await _musica()
	await _medidor()
	_terminar()


## Rua plana, longe de móveis.
func _frente_do_posto() -> Vector3:
	for casa: Vector2i in PlantaCidade.casas():
		for predio: Array in PlantaCidade.montar(casa).predios:
			if predio[0] != "posto":
				continue
			var janela: Dictionary = BlocoCidade.dados_de("posto").janelas[0]
			var onde: Transform3D = PlantaCidade.no_mundo(predio[1], casa) * Transform3D(Basis(Vector3.UP, janela["giro"] as float), janela["onde"] as Vector3)
			var ponto: Vector3 = onde.origin + onde.basis.z * 22.0
			ponto.y = PlantaCidade.altura(ponto)
			return ponto
	return Vector3.ZERO


func _nascer(onde: Vector3) -> Zumbi:
	var zumbi: Zumbi = ZUMBI.instantiate()
	zumbi.dados = load("res://zumbis/lento.tres")
	zumbi.jogador = _jogador
	zumbi.position = onde
	_area.add_child(zumbi)
	return zumbi


func _matar(zumbi: Zumbi, de_onde: Vector3) -> void:
	zumbi.abrir_ferida(zumbi.global_position + Vector3.UP * 1.2, Alvo.Parte.TRONCO, 0.6)
	zumbi.vida = 0.0
	zumbi._morrer(de_onde)


func _corpos() -> void:
	print("Corpos que caem com física")
	Configuracoes.definir(&"qualidade", 2)
	var lentidao: Array[float] = [1.0, 0.22, 1.6]
	for vez: int in lentidao.size():
		var grupo: Array[Zumbi] = []
		for qual: int in 3:
			grupo.append(_nascer(_chao + Vector3(qual * 2.2 - 2.2, 0.05, 0.0)))
		await _fisica(12)
		for zumbi: Zumbi in grupo:
			_matar(zumbi, zumbi.global_position + Vector3(1.0, 0.0, 2.0))
		_checar(grupo.all(func(z: Zumbi) -> bool: return z._corpo.solto() != null), "ao morrer, o corpo fica solto")
		Engine.time_scale = lentidao[vez]
		var mais_alto: float = 0.0
		var torta: float = 0.0
		var juntas: Dictionary[Zumbi, float] = {}
		var passos: int = 0
		while passos < 2000 and grupo.any(func(z: Zumbi) -> bool: return not z._corpo.assentado()):
			await _fisica(5)
			passos += 5
			for zumbi: Zumbi in grupo:
				var solto: CorpoSolto = zumbi._corpo.solto()
				if solto == null:
					continue
				for corpo: RigidBody3D in solto._corpos.values():
					mais_alto = maxf(mais_alto, corpo.global_position.y - _chao.y)
				juntas[zumbi] = _pior_junta(solto)
				torta = maxf(torta, _pior_junta(solto))
		Engine.time_scale = 1.0
		_checar(grupo.all(func(z: Zumbi) -> bool: return z._corpo.assentado()), "tempo x%.2f: os corpos param no chão" % lentidao[vez])
		_checar(mais_alto < 2.6, "nada dispara para cima (%.2f m)" % mais_alto)
		var final: float = juntas.values().max() if not juntas.is_empty() else 0.0
		_checar(final < FOLGA_JUNTA, "joelhos e cotovelos dobram para o lado certo (%.0f graus fora, no pior momento %.0f)" % [final, torta])
		var cabeca: float = grupo.reduce(func(alto: float, z: Zumbi) -> float: return maxf(alto, z._corpo.ponto_da_cabeca().y - _chao.y), 0.0)
		_checar(cabeca < 0.75, "ninguém fica em pé depois de morto (%.2f m)" % cabeca)
		_checar(grupo.all(func(z: Zumbi) -> bool: return z.global_position.distance_to(_chao) < 6.0), "o corpo fica onde caiu")
		for zumbi: Zumbi in grupo:
			zumbi.queue_free()
		await _fisica(3)
	Configuracoes.definir(&"qualidade", 0)
	var muitos: Array[Zumbi] = []
	for qual: int in 4:
		muitos.append(_nascer(_chao + Vector3(qual * 1.8 - 2.7, 0.05, 0.0)))
	await _fisica(8)
	for zumbi: Zumbi in muitos:
		_matar(zumbi, _chao + Vector3(0.0, 0.0, 4.0))
	var soltos: int = muitos.filter(func(z: Zumbi) -> bool: return z._corpo.solto() != null).size()
	_checar(soltos == CorpoSolto.LIMITE[0], "na qualidade baixa só %d corpos por vez usam física" % soltos)
	await _fisica(240)
	_checar(muitos.all(func(z: Zumbi) -> bool: return z._corpo.ponto_da_cabeca().y - _chao.y < 0.8), "os outros caem com a queda calculada")
	for zumbi: Zumbi in muitos:
		zumbi.queue_free()
	Configuracoes.definir(&"qualidade", 1)
	Configuracoes.definir(&"corpos_soltos", false)
	var antigo: Zumbi = _nascer(_chao)
	await _fisica(8)
	_matar(antigo, _chao + Vector3(0.0, 0.0, 2.0))
	_checar(antigo._corpo.solto() == null, "dá para desligar nas opções")
	antigo.queue_free()
	Configuracoes.definir(&"corpos_soltos", true)


## Quantos graus a pior junta está dobrada para o lado errado.
func _pior_junta(solto: CorpoSolto) -> float:
	var pior: float = 0.0
	for par: Array in [["coxa_", "canela_", 1.0], ["braco_", "antebraco_", -1.0]]:
		for lado: String in EsqueletoHumano.LADOS:
			var baixo: Vector3 = (solto._corpos[(par[0] as String) + lado].global_basis.orthonormalized().inverse()
				* (solto._corpos[(par[1] as String) + lado].global_basis.orthonormalized() * Vector3.DOWN))
			pior = maxf(pior, -rad_to_deg(asin(clampf(baixo.z * (par[2] as float), -1.0, 1.0))))
	return pior


func _corpo_na_parede() -> void:
	var muro: StaticBody3D = StaticBody3D.new()
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(6.0, 3.0, 0.3)
	forma.shape = caixa
	muro.add_child(forma)
	muro.position = _chao + Vector3(0.0, 1.5, -0.9)
	_area.add_child(muro)
	var zumbi: Zumbi = _nascer(_chao + Vector3(0.0, 0.05, 0.0))
	await _fisica(10)
	zumbi.atropelar(500.0, _chao + Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -9.0))
	await _fisica(420)
	var fundo: float = zumbi._corpo.ponto_do_osso("peito").z - _chao.z
	_checar(zumbi.morto() and zumbi._corpo.assentado(), "atropelado contra um muro, o corpo também para")
	_checar(fundo > -0.95, "o corpo não atravessa o muro (%.2f m)" % fundo)
	zumbi.queue_free()
	muro.queue_free()
	await _fisica(2)


func _sons() -> void:
	print("Sons gravados")
	for nome: StringName in [&"gemido", &"zumbi_ataque", &"zumbi_morre", &"vidro", &"passo_concreto", &"passo_azulejo",
			&"passo_madeira", &"passo_mato", &"passo_lama", &"passo_agua"]:
		var achados: Dictionary[AudioStream, bool] = {}
		for vez: int in 40:
			achados[Sons.obter(nome)] = true
		_checar(achados.size() >= 2 and not achados.has(null), "%s tem %d gravações diferentes" % [nome, achados.size()])
	for nome: StringName in [&"grito", &"gerador", &"gerador_partida", &"portao", &"ofegante"]:
		_checar(Sons.obter(nome) != null, "%s existe" % nome)


func _musica() -> void:
	print("Música que reage ao perigo")
	var trilha: Trilha = _cidade.trilha
	var tom: Array[Trilha.Tom] = [Trilha.Tom.CALMA]
	var antes: Callable = trilha.sentir
	trilha.sentir = func() -> Trilha.Tom: return tom[0]
	trilha.agora = Trilha.Tom.CALMA
	trilha._ate_mudar = 60.0
	await _fisica(600)
	var calma: float = trilha.volume_de(&"calma")
	_checar(calma > -20.0, "sozinho, às vezes toca uma música calma (%.0f dB)" % calma)
	tom[0] = Trilha.Tom.CACA
	await _fisica(420)
	_checar(trilha.volume_de(&"caca") > -12.0, "perseguido, a música de caça entra (%.0f dB)" % trilha.volume_de(&"caca"))
	_checar(trilha.volume_de(&"calma") < calma - 10.0, "e a calma sai")
	tom[0] = Trilha.Tom.SILENCIO
	await _fisica(1500)
	_checar(trilha.volume_de(&"caca") < -50.0, "passado o perigo, ela some")
	trilha.sentir = antes
	var zumbi: Zumbi = _cidade.horda.zumbis[0]
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	zumbi.global_position = _jogador.global_position + Vector3(0.0, 0.0, -5.0)
	zumbi.estado = Zumbi.Estado.PERSEGUINDO
	_checar(Trilha.pelo_perigo(_jogador, _cidade.horda, _cidade.gente) == Trilha.Tom.CACA, "zumbi correndo atrás é caça")
	zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	zumbi.global_position.y = -50.0
	Configuracoes.definir(&"musica", 0.0)
	_checar(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Musica")) < -60.0, "a música tem volume próprio")
	Configuracoes.definir(&"musica", 0.7)


func _medidor() -> void:
	print("Medidor de desempenho")
	var tempos: PackedFloat32Array = []
	for vez: int in 198:
		tempos.append(0.02)
	tempos.append_array([0.1, 0.1])
	var conta: Vector2 = Medidor.resumir(tempos)
	_quase(conta.x, 200.0 / 4.16, 0.1, "média de quadros")
	_quase(conta.y, 10.0, 0.1, "piores quadros")
	var boa: Dictionary = {&"media": 60.0, &"piores": 40.0}
	var ruim: Dictionary = {&"media": 25.0, &"piores": 9.0}
	_checar(Medidor.recomendada([boa, boa, ruim] as Array[Dictionary]) == 1, "recomenda a melhor que roda bem")
	_checar(Medidor.recomendada([ruim, ruim, ruim] as Array[Dictionary]) == -1, "e avisa se nenhuma roda")
	Configuracoes.definir(&"qualidade", 1)
	var menu: MenuPausa = _interface.menu
	menu._abrir(MenuPausa.Tela.OPCOES)
	var botao: Button = menu._opcoes.get_node(^"%Medir")
	_checar(botao.is_visible_in_tree(), "o botão de medir está nas opções")
	var guinada: float = _jogador.camera.guinada
	botao.pressed.emit()
	await _quadros(3)
	_checar(_interface.medidor.ativo and _jogador.bloqueado and not get_tree().paused, "a medição começa com o jogo rodando")
	_interface.medidor.interromper()
	_checar(not _jogador.bloqueado and Configuracoes.obter_int(&"qualidade") == 1 and Engine.max_fps == 60, "parar devolve tudo como estava")
	await _fisica(20)
	_interface.medidor.comecar()
	await _fisica(1900)
	_checar(not _interface.medidor.ativo and _interface.mensagem.visible, "em meio minuto aparece o resultado")
	_checar(_interface.medidor.medidas.size() == 3 and _interface.medidor.relatorio().count("\n") >= 6, "com as três qualidades")
	_quase(_jogador.camera.guinada, guinada, 0.01, "a câmera volta para onde estava")
	_checar(Configuracoes.obter_int(&"qualidade") == 1 and Configuracoes.obter_bool(&"ajuste_automatico"), "e as opções também")
	_interface.mensagem.fechar()
