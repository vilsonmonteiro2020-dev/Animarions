extends TesteBase
## Fase 3 na floresta: sentidos, tipos de zumbi, partes do corpo, agarrão, desgaste, reserva e veículos.

const CENA: PackedScene = preload("res://mundo/floresta/floresta.tscn")
const LENTO: DadosZumbi = preload("res://zumbis/lento.tres")

var _floresta: Floresta
var _horda: Horda


func _ready() -> void:
	await _preparar(CENA)
	_floresta = _area as Floresta
	_horda = _floresta.horda
	Configuracoes.definir(&"ajuste_automatico", false)
	await _testar_reserva()
	for zumbi: Zumbi in _horda.zumbis:
		zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	_horda.set_physics_process(false)
	_floresta.jipe.process_mode = Node.PROCESS_MODE_DISABLED
	await _testar_sentidos()
	await _testar_passos()
	await _testar_partes()
	await _testar_furtivo()
	await _testar_agarrao()
	await _testar_desgaste()
	await _testar_tipos()
	await _testar_veiculos()
	_terminar()


func _tipo(nome: String) -> DadosZumbi:
	return load("res://zumbis/%s.tres" % nome) as DadosZumbi


## Um zumbi sozinho na estrada, a esta distância e olhando para o jogador (ou de costas).
func _duelo(longe: float, tipo: DadosZumbi = LENTO, de_costas: bool = false) -> Zumbi:
	for outro: Zumbi in _horda.zumbis:
		outro.process_mode = Node.PROCESS_MODE_DISABLED
	var zumbi: Zumbi = _horda.zumbis.filter(func(z: Zumbi) -> bool: return z.aparencia in tipo.aparencias)[0]
	var centro: Vector3 = Estrada.ponto(0.27)
	var rumo: Vector3 = (Estrada.ponto(0.275) - centro).normalized()
	_jogador.sobrevivencia.vida = 100.0
	_jogador.sobrevivencia.stamina = 100.0
	await _levar(centro + Vector3.UP * 0.1, atan2(-rumo.x, -rumo.z))
	zumbi.renascer(tipo, centro + rumo * longe + Vector3.UP * 0.1, Zumbi.Estado.PARADO)
	zumbi.rotation.y = atan2(rumo.x, rumo.z) + (PI if de_costas else 0.0)
	zumbi._tempo = 60.0
	zumbi.visible = true
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	return zumbi


func _testar_reserva() -> void:
	print("Reserva de zumbis")
	_checar(_horda.fichas.size() == 25, "há 25 zumbis no mapa")
	_checar(_horda.ativos() < 25 and _horda.ativos() > 0, "só os de perto têm corpo (%d)" % _horda.ativos())
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.ALTA)
	_horda.alcance = 500.0
	_horda.alcance_de_sumir = 600.0
	_horda.atualizar()
	_checar(_horda.ativos() == 25, "cabem 25 ao mesmo tempo na qualidade alta")
	var corpos: int = _horda.zumbis.size()
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.BAIXA)
	_checar(_horda.ativos() == Horda.LIMITE[0], "na baixa ficam %d" % _horda.ativos())
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.MEDIA)
	_checar(_horda.ativos() == Horda.LIMITE[1] and _horda.zumbis.size() == corpos, "os corpos são reaproveitados, sem criar outros")
	var ficha: Horda.Ficha = _horda.fichas.filter(func(f: Horda.Ficha) -> bool: return f.zumbi != null)[0]
	ficha.zumbi.levar_golpe(500.0, Combate.PUNHOS, _jogador.global_position)
	_horda.alcance_de_sumir = 0.0
	_horda.alcance = 0.0
	_horda.atualizar()
	_checar(_horda.ativos() == 0 and ficha.estado == Zumbi.Estado.MORTO, "quem morreu continua morto ao sumir ao longe")
	ficha.morto_ha = Horda.TEMPO_DE_REPOR + 1.0
	_horda.alcance = 1.0
	_horda._repor_mortos()
	_checar(ficha.estado == Zumbi.Estado.PARADO, "depois de um tempo outro aparece, longe dos olhos")
	_horda.alcance = 500.0
	_horda.alcance_de_sumir = 600.0
	Configuracoes.definir(&"qualidade", Graficos.Qualidade.ALTA)
	_horda.atualizar()
	await _fisica(5)


func _testar_sentidos() -> void:
	print("Sentidos")
	var zumbi: Zumbi = await _duelo(9.0)
	await _fisica(20)
	_checar(zumbi.estado != Zumbi.Estado.PERSEGUINDO and zumbi.suspeita > 0.0, "de longe, primeiro ele desconfia")
	await _fisica(150)
	_checar(zumbi.cacando(), "depois tem certeza e persegue")

	zumbi = await _duelo(8.0, LENTO, true)
	Barulho.fazer(_jogador.global_position, 3.0, _jogador)
	_checar(zumbi.estado == Zumbi.Estado.PARADO, "não ouve um barulho baixo e distante")
	Barulho.fazer(_jogador.global_position, 14.0, _jogador)
	_checar(zumbi.estado == Zumbi.Estado.INVESTIGANDO, "um barulho alto o faz investigar")

	zumbi = await _duelo(5.0, LENTO, true)
	_jogador.sobrevivencia.sangrando = false
	await _fisica(30)
	_checar(zumbi.estado == Zumbi.Estado.PARADO, "de costas e sem barulho, não percebe")
	var chuva: float = _jogador.molhado
	_jogador.sobrevivencia.sangrando = true
	_jogador.molhado = 0.0
	await _fisica(20)
	_checar(zumbi.estado == Zumbi.Estado.INVESTIGANDO, "sente o cheiro de sangue")
	_jogador.sobrevivencia.sangrando = false
	_jogador.molhado = chuva

	zumbi = await _duelo(7.0, LENTO, true)
	zumbi.renascer(LENTO, zumbi.global_position, Zumbi.Estado.COMENDO)
	await _fisica(60)
	_checar(zumbi._corpo._come > 0.9, "quem come fica curvado sobre a presa")
	_jogador.furtividade._physics_process(1.0)
	var de_pe: float = _jogador.furtividade.visibilidade()
	_jogador.agachado = true
	_checar(_jogador.furtividade.visibilidade() < de_pe * 0.6, "agachado aparece bem menos")
	_jogador.agachado = false
	TempoJogo.minutos = 23.0 * 60.0
	_jogador.furtividade._physics_process(1.0)
	_checar(TempoJogo.noite() and _jogador.furtividade.luz < 0.5, "à noite há menos luz para ser visto")
	TempoJogo.reiniciar()
	_jogador.furtividade._physics_process(1.0)


func _testar_passos() -> void:
	print("Passos")
	await _duelo(30.0)
	var ouvidos: Array[float] = []
	var anotar: Callable = func(_origem: Vector3, alcance: float, _de: Node) -> void: ouvidos.append(alcance)
	Barulho.aconteceu.connect(anotar)
	_jogador.passos.pisar()
	_checar(_jogador.passos.piso == Passos.Piso.LAMA and ouvidos.size() == 1, "na estrada o passo é na lama e faz barulho")
	_jogador.correndo = true
	_jogador.passos.pisar()
	_jogador.correndo = false
	_jogador.agachado = true
	_jogador.passos.pisar()
	_jogador.agachado = false
	_checar(ouvidos[1] > ouvidos[0] * 2.0 and ouvidos[2] < ouvidos[0] * 0.4, "correr faz muito barulho, agachado quase nada")
	Barulho.aconteceu.disconnect(anotar)
	await _levar(_floresta.jipe.global_position + Vector3(0.0, 0.1, 0.0), 0.0)


func _mirar(ponto: Vector3) -> void:
	var ate: Vector3 = ponto - _olhos()
	_jogador.camera.guinada = atan2(-ate.x, -ate.z)
	_jogador.camera.inclinacao = atan2(ate.y, Vector2(ate.x, ate.z).length())


func _testar_partes() -> void:
	print("Partes do corpo")
	var manso: DadosZumbi = LENTO.duplicate() as DadosZumbi
	manso.dano = 0.0
	manso.chance_de_agarrar = 0.0
	manso.chance_de_morder = 0.0
	var zumbi: Zumbi = await _duelo(1.1, manso)
	zumbi.set_physics_process(false)
	await _quadros(3)
	var cabeca: Vector3 = zumbi.ponto_da_cabeca()
	_checar(cabeca.y > 1.35 and cabeca.y < 1.8, "a cabeça está na altura certa (%.2f m)" % cabeca.y)
	_mirar(cabeca)
	_checar(_jogador.combate.parte_mirada(zumbi) == Zumbi.Parte.CABECA, "mirar na cabeça acerta a cabeça")
	_mirar(zumbi.global_position + Vector3.UP * 1.0)
	_checar(_jogador.combate.parte_mirada(zumbi) == Zumbi.Parte.TRONCO, "no peito, o tronco")
	_mirar(zumbi.global_position + Vector3.UP * 0.3)
	_checar(_jogador.combate.parte_mirada(zumbi) == Zumbi.Parte.PERNAS, "embaixo, as pernas")
	_mirar(cabeca + Vector3.UP * 0.18)
	var com_ajuda: bool = _jogador.combate.parte_mirada(zumbi) == Zumbi.Parte.CABECA
	var camera: Vector2 = Vector2(_jogador.camera.guinada, _jogador.camera.inclinacao)
	Configuracoes.definir(&"assistencia_mira", false)
	var sem_ajuda: bool = _jogador.combate.parte_mirada(zumbi) == Zumbi.Parte.CABECA
	Configuracoes.definir(&"assistencia_mira", true)
	_checar(com_ajuda and not sem_ajuda, "a ajuda de mira aceita um erro pequeno")
	_checar(camera == Vector2(_jogador.camera.guinada, _jogador.camera.inclinacao), "e nunca mexe na câmera")
	var punhos: DadosArma = Combate.PUNHOS
	zumbi.levar_golpe(20.0, punhos, _jogador.global_position, Zumbi.Parte.CABECA)
	_checar(is_equal_approx(zumbi.vida, 80.0), "o dano sai da vida")
	zumbi.renascer(_tipo("blindado"), zumbi.global_position, Zumbi.Estado.PARADO)
	zumbi.levar_golpe(40.0, punhos, _jogador.global_position, Zumbi.Parte.TRONCO)
	_checar(is_equal_approx(zumbi.vida, 120.0), "o colete segura quase todo o golpe no tronco")


func _testar_furtivo() -> void:
	print("Golpe furtivo")
	_jogador.inventario.adicionar(PilhaItem.new(load("res://itens/dados/faca_cozinha.tres") as DadosItem))
	var zumbi: Zumbi = await _duelo(1.2, LENTO, true)
	_checar(zumbi.desprevenido(_jogador.global_position), "de costas ele está desprevenido")
	_mirar(zumbi.global_position + Vector3.UP * 1.3)
	_jogador.combate.atacar()
	await _fisica(40)
	_checar(zumbi.morto() and _jogador.combate.ultimo_furtivo, "a faca pelas costas mata de uma vez")
	zumbi = await _duelo(1.2)
	zumbi.estado = Zumbi.Estado.PERSEGUINDO
	_checar(not zumbi.desprevenido(_jogador.global_position), "de frente, não há golpe furtivo")


func _testar_agarrao() -> void:
	print("Agarrão")
	var zumbi: Zumbi = await _duelo(1.0)
	_checar(zumbi.agarrar() and _jogador.agarrao.ativo(), "o zumbi agarra")
	var antes: Vector3 = _jogador.global_position
	Input.action_press(&"mover_tras")
	await _fisica(12)
	Input.action_release(&"mover_tras")
	_checar(_jogador.global_position.distance_to(antes) < 0.1, "agarrado, não dá para andar")
	await _quadros(2)
	_checar(_interface.get_node(^"%Agarrao").is_visible_in_tree() and _jogador.camera.maos.visible, "aparece o anel e as mãos empurram")
	for toque: int in 14:
		if _jogador.agarrao.ativo():
			_jogador.agarrao.tocar()
			await _fisica(4)
	_checar(not _jogador.agarrao.ativo() and zumbi.estado in [Zumbi.Estado.CAIDO, Zumbi.Estado.ATORDOADO], "tocar rápido solta e derruba ou tonteia")
	_checar(_jogador.sobrevivencia.vida == 100.0 and not _jogador.sobrevivencia.infectado, "sem se ferir")
	_checar(not _jogador.agarrao.comecar(zumbi), "há um respiro antes do próximo agarrão")
	_jogador.agarrao._folga = 0.0
	zumbi = await _duelo(1.0)
	zumbi.agarrar()
	await _fisica(200)
	_checar(_jogador.sobrevivencia.vida < 95.0 and not _jogador.agarrao.ativo(), "não reagir termina em mordida")
	_checar(_jogador.sobrevivencia.infectado, "e a mordida infecta")
	_jogador.agarrao._folga = 99.0


func _testar_desgaste() -> void:
	print("Desgaste da arma")
	var bolsa: Inventario = _jogador.inventario
	_checar(bolsa.durabilidade_na_mao < 100.0, "cada acerto gasta a arma (%.0f)" % bolsa.durabilidade_na_mao)
	bolsa.adicionar(PilhaItem.new(load("res://itens/dados/cano.tres") as DadosItem))
	var cano: PilhaItem = bolsa.pilhas.filter(func(p: PilhaItem) -> bool: return p.item.id == &"cano")[0]
	var faca: float = bolsa.durabilidade_na_mao
	_jogador.usar(cano)
	_checar(bolsa.durabilidade_na_mao == 100.0, "o cano está novo")
	var guardada: PilhaItem = bolsa.pilhas.filter(func(p: PilhaItem) -> bool: return p.item.id == &"faca_cozinha")[0]
	_checar(is_equal_approx(guardada.durabilidade, faca), "a faca guardada lembra o próprio desgaste")
	var avisou: Array[bool] = [false]
	bolsa.arma_gasta.connect(func() -> void: avisou[0] = true)
	bolsa.gastar_arma(80.0)
	_checar(avisou[0], "avisa quando está quase quebrando")
	bolsa.gastar_arma(30.0)
	await _quadros(2)
	_checar(not bolsa.tem(&"cano") and bolsa.arma() == guardada.item.arma, "a arma quebra e a próxima vai para a mão")


func _testar_tipos() -> void:
	print("Tipos")
	var corredor: Zumbi = await _duelo(12.0, _tipo("corredor"))
	corredor._cacar()
	await _fisica(60)
	var antes: Vector3 = corredor.global_position
	await _fisica(30)
	var rapidez: float = corredor.global_position.distance_to(antes) * 2.0
	_checar(rapidez > _jogador.dados.velocidade_andar and rapidez < _jogador.dados.velocidade_correr, "o corredor só perde para quem corre (%.1f m/s)" % rapidez)
	var rastejante: Zumbi = await _duelo(3.0, _tipo("rastejante"))
	await _quadros(4)
	_checar(rastejante.ponto_da_cabeca().y < 0.75, "o rastejante anda no chão (%.2f m)" % rastejante.ponto_da_cabeca().y)
	var blindado: Zumbi = await _duelo(3.0, _tipo("blindado"))
	_checar(blindado._corpo._armadura != null and blindado.aparencia == &"guarda", "o blindado usa capacete e colete")
	var gritador: Zumbi = await _duelo(12.0, _tipo("gritador"))
	var longe: Zumbi = _horda.zumbis.filter(func(z: Zumbi) -> bool: return z.aparencia == &"faminto")[0]
	longe.renascer(LENTO, gritador.global_position + (gritador.global_position - _jogador.global_position).normalized() * 6.0, Zumbi.Estado.PARADO)
	longe.rotation.y = gritador.rotation.y + PI
	longe.process_mode = Node.PROCESS_MODE_INHERIT
	gritador._cacar()
	_checar(gritador.estado == Zumbi.Estado.GRITANDO and longe.estado == Zumbi.Estado.INVESTIGANDO, "o grito chama os outros")
	await _fisica(120)
	_checar(gritador.estado == Zumbi.Estado.PERSEGUINDO, "depois do grito, persegue")


func _testar_veiculos() -> void:
	print("Veículos")
	var veiculos: Array[Node] = _floresta.get_children().filter(func(n: Node) -> bool: return n is Veiculo)
	_checar(veiculos.size() == 6, "há 6 veículos na floresta")
	var terreno: Terreno = _floresta.get_node(^"Terreno")
	var no_chao: bool = true
	var pintados: bool = true
	for no: Node in veiculos:
		var carro: Veiculo = no
		no_chao = no_chao and absf(carro.position.y - terreno.altura(Vector2(carro.position.x, carro.position.z))) < 0.01
		no_chao = no_chao and Estrada.distancia(Vector2(carro.position.x, carro.position.z), Estrada.eixo()) > 4.5
		pintados = pintados and carro._tinta.get_shader_parameter(&"cor") is Texture2D and carro._tinta.get_shader_parameter(&"gotas") is Texture2D
	_checar(no_chao, "todos no chão e fora da pista do jipe")
	_checar(pintados, "todos com pintura, relevo e gotas")
	var com_alarme: Veiculo = veiculos.filter(func(n: Node) -> bool: return (n as Veiculo).tem_alarme)[0]
	var zumbi: Zumbi = await _duelo(30.0)
	zumbi.renascer(LENTO, com_alarme.global_position + Vector3(0.0, 1.0, 11.0), Zumbi.Estado.PARADO)
	com_alarme.interagir(_jogador)
	await _fisica(10)
	_checar(com_alarme.apitando() and zumbi.estado == Zumbi.Estado.INVESTIGANDO, "o alarme atrai quem está longe")
	_checar(com_alarme.texto_acao(_jogador) == &"", "não dá para disparar de novo enquanto toca")
	await _fisica(int(Veiculo.DURACAO * 60.0))
	_checar(not com_alarme.apitando(), "o alarme para sozinho")
