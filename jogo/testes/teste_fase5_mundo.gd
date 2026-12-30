extends TesteBase
## Fase 5: dia e noite, tempo, mortos longe e perto, bandos e eventos.

const CENA: PackedScene = preload("res://mundo/cidade/cidade.tscn")

var _cidade: Cidade


func _ready() -> void:
	Partida.nova()
	await _preparar(CENA)
	Configuracoes.definir(&"ajuste_automatico", false)
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	_cidade = _area as Cidade
	_cidade.eventos.set_physics_process(false)
	_cidade.horda.set_physics_process(false)
	_jogador.sobrevivencia.process_mode = Node.PROCESS_MODE_DISABLED
	await _testar_dia()
	await _testar_tempo()
	await _testar_teto()
	await _testar_horda()
	await _testar_bando()
	await _testar_eventos()
	_terminar()


func _tempo(nome: String) -> DadosTempo:
	return load("res://mundo/cidade/tempos/%s.tres" % nome)


func _hora(quanto: float) -> void:
	# Sem sortear outro tempo no salto das horas.
	_cidade.clima.falta = 99.0
	TempoJogo.minutos = quanto * 60.0
	await _quadros(3)


func _testar_dia() -> void:
	print("Dia e noite")
	var clima: ClimaCidade = _cidade.clima
	clima.definir(_tempo("limpo"), true)
	await _hora(12.0)
	var claro: float = clima.claridade()
	var sol: float = clima.sol.light_energy
	_checar(clima.dia > 0.95 and sol > 0.5, "ao meio-dia há sol")
	_checar(clima.sol.global_basis.z.y > 0.7, "e ele está alto")
	await _hora(23.0)
	_checar(clima.dia < 0.05 and clima.claridade() < claro * 0.35, "à noite escurece")
	_checar(clima.sol.light_energy > 0.05 and clima.sol.light_energy < sol * 0.6, "a lua ilumina pouco, mas ilumina")
	_checar(clima.ambiente.environment.ambient_light_energy > 0.4, "a noite não vira um breu")
	await _hora(32.0)
	_checar(clima.dia > 0.9, "e amanhece de novo")
	await _hora(4.0)
	var madrugada: float = _jogador.sobrevivencia.temperatura_ambiente
	await _hora(14.0)
	_checar(_jogador.sobrevivencia.temperatura_ambiente > madrugada + 6.0, "a madrugada é mais fria que a tarde")


func _testar_tempo() -> void:
	print("Tempo")
	var clima: ClimaCidade = _cidade.clima
	await _hora(12.0)
	clima.definir(_tempo("limpo"), true)
	await _quadros(2)
	var visao: float = clima.fator_visao()
	var som: float = clima.fator_som()
	_checar(not clima.chovendo() and is_equal_approx(visao, 1.0), "tempo limpo: sem chuva e vista livre")
	clima.definir(_tempo("neblina"), true)
	clima.fora = 1.0
	await _quadros(2)
	_checar(clima.fator_visao() < 0.7, "na neblina os mortos enxergam menos (%.2f)" % clima.fator_visao())
	var bruma: float = clima.ambiente.environment.fog_density
	_checar(bruma > 0.02, "e o jogador também: o ar fica espesso")
	clima.definir(_tempo("tempestade"), true)
	await _quadros(3)
	_checar(clima.chovendo() and clima.fator_som() < som * 0.75, "a tempestade abafa os barulhos (%.2f)" % clima.fator_som())
	_checar(clima.tempo.raios and clima.agua > 0.5, "traz raios e molha o chão")
	clima.falta = 0.0
	await _quadros(2)
	_checar(clima.tempo != _tempo("tempestade") and clima.falta > 0.0, "o tempo muda sozinho (agora: %s)" % tr(clima.tempo.nome))
	for opcao: DadosTempo in clima.tempos:
		_checar(tr("AVISO_" + String(opcao.nome)) != "AVISO_" + String(opcao.nome), "há aviso para %s" % tr(opcao.nome))


func _testar_teto() -> void:
	print("Telhados")
	var clima: ClimaCidade = _cidade.clima
	clima.definir(_tempo("chuva"), true)
	await _fisica(90)
	_checar(clima.fora > 0.9, "na rua se está na chuva")
	var casa: Vector2i = PlantaCidade.procurar("s")[0]
	var predio: Array = PlantaCidade.montar(casa).predios[0]
	var sala: Vector3 = PlantaCidade.origem(casa) + (predio[1] as Transform3D) * BlocoCidade.dados_de(predio[0]).tocas[0]
	_jogador.global_position = sala + Vector3.UP * 0.1
	_cidade.carregador.montar_agora()
	await _fisica(120)
	_checar(clima.fora < 0.1, "dentro da escola não chove")
	_checar(not _cidade.carregador.telhados_perto(sala, 24.0).is_empty(), "a chuva sabe onde há telhado")


func _testar_horda() -> void:
	print("Os mortos")
	var horda: HordaCidade = _cidade.horda
	await _levar(Vector3(0.0, 0.1, 0.0), 0.0)
	_cidade.carregador.montar_agora()
	horda.atualizar()
	_checar(horda.fichas.size() > 250, "%d mortos na cidade" % horda.fichas.size())
	_checar(horda.ativos() > 3 and horda.ativos() <= Horda.LIMITE[2], "só %d têm corpo" % horda.ativos())
	var tipos: Dictionary[DadosZumbi, int] = {}
	for ficha: Horda.Ficha in horda.fichas:
		tipos[ficha.tipo] = tipos.get(ficha.tipo, 0) + 1
	_checar(tipos.size() == 5, "os cinco tipos aparecem")
	var antes: int = Time.get_ticks_usec()
	for vez: int in 20:
		horda.atualizar()
	var custo: float = (Time.get_ticks_usec() - antes) / 20000.0
	_checar(custo < 8.0, "cuidar de todos custa %.2f ms a cada meio segundo" % custo)
	Barulho.fazer(Vector3(120.0, 1.0, 0.0), 75.0, _cidade)
	_checar(horda.marchas.size() > 3, "um barulho alto atrai %d que estavam longe" % horda.marchas.size())


func _testar_bando() -> void:
	print("Bandos")
	var horda: HordaCidade = _cidade.horda
	horda.marchas.clear()
	var rota: PackedVector3Array = PlantaCidade.rota(Vector3(-190.0, 0.0, 3.0), Vector3(128.0, 0.0, 130.0))
	var nas_ruas: bool = true
	for ponto: Vector3 in rota:
		nas_ruas = nas_ruas and (is_equal_approx(ponto.x, PlantaCidade.linha_mais_perto(ponto.x)) or is_equal_approx(ponto.z, PlantaCidade.linha_mais_perto(ponto.z)))
	_checar(rota.size() >= 3 and nas_ruas, "o caminho segue as ruas")
	var bando: Array[Horda.Ficha] = horda.juntar_bando(Vector3(-190.0, 0.0, 0.0), Vector3(190.0, 0.0, 0.0))
	_checar(bando.size() >= 8, "um bando de %d se junta" % bando.size())
	var antes: float = bando[0].lugar.x
	for vez: int in 60:
		horda.atualizar()
	_checar(bando[0].lugar.x > antes + 15.0, "e anda pela rua sem gastar processamento de corpo")
	# Chegando perto do jogador, ganham corpo e continuam.
	_jogador.global_position = bando[0].lugar + Vector3(30.0, 0.1, 9.0)
	_cidade.carregador.montar_agora()
	horda.atualizar()
	var com_corpo: Array[Horda.Ficha] = bando.filter(func(ficha: Horda.Ficha) -> bool: return ficha.zumbi != null)
	_checar(com_corpo.size() > 2, "perto do jogador %d deles ganham corpo" % com_corpo.size())
	if com_corpo.is_empty():
		return
	_jogador.global_position += Vector3(0.0, 0.0, 26.0)
	# O mapa de caminhos se refaz em outra linha de execução, em tempo real.
	for vez: int in 25:
		OS.delay_msec(40)
		await _fisica(1)
	var antes_deles: Array[Vector3] = []
	for ficha: Horda.Ficha in com_corpo:
		antes_deles.append(ficha.lugar)
	for vez: int in 6:
		horda.atualizar()
		await _fisica(40)
	horda.atualizar()
	var andaram: int = 0
	for indice: int in com_corpo.size():
		andaram += int(com_corpo[indice].lugar.distance_to(antes_deles[indice]) > 1.0)
	_checar(andaram >= com_corpo.size() * 0.5, "e seguem andando (%d de %d)" % [andaram, com_corpo.size()])


func _testar_eventos() -> void:
	print("Eventos")
	var eventos: EventosCidade = _cidade.eventos
	_jogador.global_position = Vector3(3.0, 0.1, 3.0)
	_cidade.carregador.montar_agora()
	var vistos: Array[StringName] = []
	eventos.aconteceu.connect(func(qual: StringName, _onde: Vector3) -> void: vistos.append(qual))
	eventos.acontecer(&"suprimento")
	var caixa: Recipiente = eventos._caindo as Recipiente
	_checar(caixa != null and caixa.global_position.y > 50.0, "o caixote desce de paraquedas")
	_checar(caixa.inventario.pilhas.size() > 1, "com %d tipos de coisa dentro" % caixa.inventario.pilhas.size())
	for vez: int in 160:
		eventos._physics_process(0.1)
	_checar(is_zero_approx(caixa.global_position.y) and eventos._caindo == null, "e pousa no chão")
	_checar(eventos.marcas.size() == 1, "o mapa mostra onde caiu")
	eventos.acontecer(&"tiroteio")
	_checar(eventos.marcas.size() == 2, "um tiroteio ao longe também")
	eventos.acontecer(&"bando")
	_checar(not _cidade.horda.bandos.is_empty(), "um bando vem na direção do jogador")
	eventos.acontecer(&"alarme")
	_checar(vistos.size() == 4, "aconteceram: %s" % ", ".join(vistos))
	eventos.falta = 0.0
	eventos._physics_process(0.01)
	_checar(eventos.falta > 100.0, "depois vem um intervalo antes do próximo")
	for nome: String in ["SUPRIMENTO", "BANDO", "TIROTEIO", "ALARME"]:
		_checar(tr("EVENTO_" + nome) != "EVENTO_" + nome, "há aviso para " + nome.to_lower())
	for som: StringName in [&"aviao", &"tiroteio", &"vento", &"grilos", &"corvo", &"coruja"]:
		_checar(Sons.existe(som), "som gravado: " + som)
	await _quadros(2)
