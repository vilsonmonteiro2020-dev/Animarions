class_name Gente
extends Node3D
## Todas as pessoas do mundo, menos o jogador. Só quem está perto tem corpo e pensa; longe, é uma ficha.
##
## Também guarda a reputação e responde o que um grupo precisa saber para lutar junto.

const CENA: PackedScene = preload("res://humanos/humano.tscn")
const LIMITE: Array[int] = [5, 8, 11]
const INTERVALO: float = 0.5
## Distância em que ganham corpo, e em que o perdem (m).
const ALCANCE: float = 72.0
const ALCANCE_DE_SUMIR: float = 86.0
## Até onde um grito de guerra chega aos companheiros (m).
const COMPANHEIROS: float = 40.0
## Dias de jogo até quem troca coisas renovar o que tem.
const RENOVA_ESTOQUE: float = 2.0
const DIA: float = 1440.0
## Distância em que alguém de mudança pode sumir de um lugar e surgir no outro (m).
const SAI_DE_VISTA: float = 30.0
const CHEGA_SEM_SER_VISTO: float = 7.0
const SOM_LONGE: float = 0.45


class Ficha:
	## Vazio = passageiro: some quando ninguém está olhando.
	var id: StringName
	var bando: StringName
	var dados: DadosHumano
	var aparencia: StringName
	var lugar: Vector3
	var casa: Vector3
	var giro: float
	var estado: Humano.Estado = Humano.Estado.PARADO
	var vida: float
	var arma: PilhaItem
	var municao: int
	var itens: Inventario = Inventario.new()
	var estoque: Inventario = Inventario.new()
	var estoque_ate: float = -1.0
	var provocado: bool = false
	var em_paz: bool = false
	var fingindo: bool = false
	## Onde está quem espera a isca funcionar.
	var cumplice: Vector3 = Vector3.INF
	var rota: PackedVector3Array = []
	var passo: int = 0
	var cumprimentou: bool = false
	## Já foi embora: sai do mundo quando ninguém estiver vendo.
	var sumiu: bool = false
	var vencido: bool = false
	var conhecido: bool = false
	var caiu_em: float = -1.0
	## Mora no abrigo do jogador.
	var mora: bool = false
	## Casa de quem tem posto, para poder voltar a ela.
	var origem: Vector3
	## Minuto em que chega à casa nova. -1 = não está de mudança.
	var chega_em: float = -1.0
	## Último minuto em que ajudou no abrigo, e em que cuidou do jogador.
	var ajudou_em: float = -10000.0
	var cuidou_em: float = -10000.0
	var humano: Humano

	## Segue pela estrada; no fim, volta pelo mesmo caminho.
	func proximo_ponto(aqui: Vector3) -> Vector3:
		while passo < rota.size() and Vector2(rota[passo].x - aqui.x, rota[passo].z - aqui.z).length() < 3.0:
			passo += 1
		if passo >= rota.size():
			rota.reverse()
			passo = 0
		return aqui + (rota[passo] - aqui).limit_length(24.0)

	func morta() -> bool:
		return estado == Humano.Estado.MORTO if humano == null else humano.morto()


@export var postos: Array[DadosPosto] = []

var reputacao: Reputacao = Reputacao.new()
var fichas: Array[Ficha] = []
var jogador: Jogador
var missoes: Missoes
var carregador: Carregador

var _reserva: Dictionary[StringName, Array] = {}
var _espera: float = 0.0
var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()


func iniciar(quem: Jogador, blocos: Carregador, pedidos: Missoes, antes: Dictionary) -> void:
	jogador = quem
	carregador = blocos
	missoes = pedidos
	_sorte.randomize()
	for posto: DadosPosto in postos:
		var predio: Transform3D = posto.onde()
		for vez: int in posto.pessoas.size():
			var lugar: Vector3 = predio * posto.pontos[vez]
			lugar.y = maxf(lugar.y, PlantaCidade.altura(lugar)) + 0.05
			var ficha: Ficha = fichar(posto.pessoas[vez], lugar, predio.basis.get_euler().y + PI)
			ficha.id = StringName("%s_%d" % [posto.id, vez])
			ficha.bando = posto.id
			ficha.origem = ficha.casa
			for missao: DadosMissao in ficha.dados.missoes:
				missoes.registrar(missao)
	if not antes.is_empty():
		_restaurar(antes)
	atualizar()


func _physics_process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0 and jogador != null:
		_espera = INTERVALO
		atualizar()


## Uma pessoa nova no mundo, ainda sem corpo.
func fichar(dados: DadosHumano, lugar: Vector3, giro: float, estado: Humano.Estado = Humano.Estado.PARADO) -> Ficha:
	var ficha: Ficha = Ficha.new()
	ficha.dados = dados
	ficha.aparencia = dados.aparencias[fichas.size() % dados.aparencias.size()]
	ficha.lugar = lugar
	ficha.casa = lugar
	ficha.giro = giro
	ficha.estado = estado
	_encher(ficha)
	fichas.append(ficha)
	return ficha


func _encher(ficha: Ficha) -> void:
	var dados: DadosHumano = ficha.dados
	ficha.vida = dados.vida
	ficha.itens.sem_limite = true
	ficha.itens.pilhas = []
	ficha.estoque.sem_limite = true
	ficha.municao = 0
	if dados.arma != null:
		ficha.arma = PilhaItem.new(dados.arma)
		ficha.arma.durabilidade = _sorte.randf_range(45.0, 90.0)
		if dados.arma.arma is DadosArmaFogo:
			ficha.arma.municao = ficha.arma.capacidade()
			ficha.municao = dados.municao
	if dados.bolsos != null:
		for pilha: PilhaItem in dados.bolsos.sortear(_sorte):
			ficha.itens.adicionar(pilha)


func atualizar() -> void:
	var aqui: Vector3 = jogador.global_position
	for ficha: Ficha in fichas:
		if ficha.humano != null:
			ficha.lugar = ficha.humano.global_position
	fichas = fichas.filter(func(ficha: Ficha) -> bool:
		if ficha.id != &"" or not _pode_sumir(ficha, aqui):
			return true
		if ficha.humano != null:
			_recolher(ficha)
		return false)
	_repovoar()
	_mudar_se(aqui)
	var ordem: Array[Ficha] = fichas.filter(func(ficha: Ficha) -> bool:
		return ficha.humano != null or (ficha.chega_em < 0.0 and ficha.lugar.distance_squared_to(aqui) < ALCANCE * ALCANCE))
	ordem.sort_custom(func(a: Ficha, b: Ficha) -> bool:
		return a.lugar.distance_squared_to(aqui) < b.lugar.distance_squared_to(aqui))
	var limite: int = LIMITE[clampi(Configuracoes.obter_int(&"qualidade"), 0, LIMITE.size() - 1)]
	for vez: int in ordem.size():
		var longe: float = ordem[vez].lugar.distance_to(aqui)
		if ordem[vez].humano != null and (vez >= limite or longe > ALCANCE_DE_SUMIR or (ordem[vez].sumiu and longe > 45.0)):
			_recolher(ordem[vez])
	for vez: int in mini(limite, ordem.size()):
		var ficha: Ficha = ordem[vez]
		if ficha.humano == null and not ficha.sumiu and ficha.lugar.distance_to(aqui) < ALCANCE and carregador.pronto_em(ficha.lugar):
			_dar_corpo(ficha)


## Quem está só de passagem some quando está longe, ou fora das vistas depois de fugir.
func _pode_sumir(ficha: Ficha, aqui: Vector3) -> bool:
	var longe: float = ficha.lugar.distance_to(aqui)
	return longe > 230.0 or (ficha.sumiu and longe > 45.0)


## Arruma as coisas e parte assim que ninguém estiver vendo; aparece na casa nova na hora marcada.
func mudar_de_casa(ficha: Ficha, casa: Vector3, quando: float) -> void:
	ficha.casa = casa
	ficha.chega_em = quando


func _mudar_se(aqui: Vector3) -> void:
	for ficha: Ficha in fichas:
		if ficha.chega_em < 0.0 or ficha.morta():
			continue
		if ficha.humano != null and ficha.lugar.distance_to(aqui) > SAI_DE_VISTA:
			_recolher(ficha)
		if ficha.humano == null and TempoJogo.minutos >= ficha.chega_em and ficha.casa.distance_to(aqui) > CHEGA_SEM_SER_VISTO:
			ficha.lugar = ficha.casa
			ficha.chega_em = -1.0


## Um posto vazio volta a ter gente depois de alguns dias.
func _repovoar() -> void:
	for posto: DadosPosto in postos:
		if posto.volta_em <= 0.0:
			continue
		var moradores: Array[Ficha] = fichas.filter(func(ficha: Ficha) -> bool: return ficha.bando == posto.id)
		if not moradores.all(func(ficha: Ficha) -> bool: return ficha.morta() or ficha.sumiu):
			continue
		var ultimo: float = moradores.reduce(func(maior: float, ficha: Ficha) -> float: return maxf(maior, ficha.caiu_em), -1.0) as float
		if ultimo < 0.0:
			for ficha: Ficha in moradores:
				ficha.caiu_em = TempoJogo.minutos
			continue
		if TempoJogo.minutos - ultimo < posto.volta_em * DIA or moradores[0].casa.distance_to(jogador.global_position) < ALCANCE_DE_SUMIR:
			continue
		for ficha: Ficha in moradores:
			if ficha.humano != null:
				_recolher(ficha)
			ficha.lugar = ficha.casa
			ficha.estado = Humano.Estado.PARADO
			ficha.provocado = false
			ficha.em_paz = false
			ficha.sumiu = false
			ficha.vencido = false
			ficha.caiu_em = -1.0
			_encher(ficha)


func _dar_corpo(ficha: Ficha) -> void:
	var livres: Array = _reserva.get_or_add(ficha.aparencia, [])
	var humano: Humano
	if livres.is_empty():
		humano = CENA.instantiate()
		humano.aparencia = ficha.aparencia
		humano.jogador = jogador
		humano.gente = self
		humano.position = ficha.lugar
		add_child(humano)
	else:
		humano = livres.pop_back()
	humano.process_mode = Node.PROCESS_MODE_INHERIT
	humano.visible = true
	humano.encarnar(ficha)
	ficha.humano = humano


func _recolher(ficha: Ficha) -> void:
	var humano: Humano = ficha.humano
	_anotar(ficha)
	_deixar_o_tempo_passar(ficha)
	ficha.humano = null
	humano.inimigo = null
	humano.visible = false
	humano.process_mode = Node.PROCESS_MODE_DISABLED
	_reserva[humano.aparencia].append(humano)


## Longe do jogador, quem mora em algum lugar descansa, recarrega e esquece uma briga, se a fama permitir.
func _deixar_o_tempo_passar(ficha: Ficha) -> void:
	if ficha.id == &"" or ficha.estado != Humano.Estado.PARADO:
		return
	ficha.vida = ficha.dados.vida
	if ficha.arma != null and ficha.arma.item.arma is DadosArmaFogo:
		ficha.municao = maxi(ficha.municao, ficha.dados.municao)
	if ficha.dados.grupo != &"corvos" and not reputacao.hostil(ficha.dados.grupo):
		ficha.provocado = false


## Passa para a ficha o que mudou no corpo.
func _anotar(ficha: Ficha) -> void:
	var humano: Humano = ficha.humano
	ficha.lugar = humano.global_position
	ficha.giro = humano.rotation.y
	ficha.vida = humano.vida
	ficha.arma = humano.arma.pilha
	ficha.municao = humano.arma.reserva
	ficha.provocado = humano.provocado
	ficha.em_paz = humano.em_paz
	ficha.fingindo = humano.fingindo
	if humano.estado in [Humano.Estado.MORTO, Humano.Estado.PEDINDO, Humano.Estado.ESPREITA, Humano.Estado.RENDIDO]:
		ficha.estado = humano.estado
	else:
		ficha.estado = Humano.Estado.PARADO


func pessoa(id: StringName) -> Ficha:
	for ficha: Ficha in fichas:
		if ficha.id == id:
			return ficha
	return null


## O que a pessoa tem para trocar. Renova-se com os dias.
func estoque_de(ficha: Ficha) -> Inventario:
	if ficha.dados.estoque != null and TempoJogo.minutos > ficha.estoque_ate:
		ficha.estoque_ate = TempoJogo.minutos + RENOVA_ESTOQUE * DIA
		ficha.estoque.pilhas = []
		for pilha: PilhaItem in ficha.dados.estoque.sortear(_sorte):
			ficha.estoque.adicionar(pilha)
	return ficha.estoque


func brigando_com_o_jogador() -> bool:
	return fichas.any(func(ficha: Ficha) -> bool:
		return ficha.humano != null and ficha.humano.estado == Humano.Estado.LUTANDO and ficha.humano.inimigo is Jogador)


# --- Lutar junto -------------------------------------------------------------

func companheiros(de: Humano, raio: float = COMPANHEIROS) -> Array[Humano]:
	var lista: Array[Humano] = []
	for ficha: Ficha in fichas:
		var outro: Humano = ficha.humano
		if outro != null and outro != de and outro.dados.grupo == de.dados.grupo and not outro.morto() \
				and outro.global_position.distance_to(de.global_position) < raio:
			lista.append(outro)
	return lista


## O jogador atacou um: todos os que estão perto tomam as dores.
func provocar(de: Humano) -> void:
	for outro: Humano in companheiros(de):
		outro.provocado = true
		outro.em_paz = false
		if outro.estado == Humano.Estado.ESPREITA:
			outro.sair_da_tocaia()


func avisar_do_pedagio(de: Humano) -> void:
	for outro: Humano in companheiros(de):
		if outro.estado in Humano.CALMOS:
			outro.estado = Humano.Estado.AVISANDO
			outro.prazo_do_pedagio()


## Pagou o pedágio, ou poupou alguém: o bando deixa passar.
func fazer_as_pazes(com: Humano) -> void:
	for outro: Humano in companheiros(com) + ([com] as Array[Humano]):
		outro.em_paz = true
		outro.provocado = false


## Um flanqueia enquanto pelo menos outro segura a atenção.
func pode_flanquear(quem: Humano) -> bool:
	var seguram: int = 0
	for outro: Humano in companheiros(quem):
		if outro.estado == Humano.Estado.LUTANDO and outro.inimigo == quem.inimigo:
			if outro.tatica == Humano.Tatica.FLANCO:
				return false
			seguram += 1
	return seguram > 0


func abrigos_ocupados(quem: Humano) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for outro: Humano in companheiros(quem):
		lista.append(outro.lugar_do_abrigo())
	return lista


## Nenhum amigo no meio do tiro?
func linha_livre(quem: Humano, ate: Vector3) -> bool:
	for outro: Humano in companheiros(quem):
		var peito: Vector3 = outro.global_position + Vector3.UP * 1.1
		if Geometry3D.get_closest_point_to_segment(peito, quem.olhos(), ate).distance_to(peito) < 0.5:
			return false
	return true


# --- Consequências -----------------------------------------------------------

func apanhou_do_jogador(quem: Humano, morreu: bool, rendido: bool, era_hostil: bool) -> void:
	var grupo: StringName = quem.dados.grupo
	if morreu and rendido:
		reputacao.mudar(Reputacao.GERAL, -15)
		if grupo != &"corvos":
			reputacao.mudar(grupo, -30)
	elif morreu:
		reputacao.mudar(grupo, -6 if era_hostil else -30)
		if era_hostil:
			reputacao.mudar(&"moradores", 2)
	elif not era_hostil and not quem.provocado:
		reputacao.mudar(grupo, -15)
	provocar(quem)


## Fora de combate por causa do jogador: morto, rendido ou correndo.
func venceu(quem: Humano) -> void:
	if quem.provocado and quem.dados.grupo == &"corvos" and not quem.ficha.vencido:
		quem.ficha.vencido = true
		missoes.ao_vencer(quem.global_position)


## Ver um companheiro cair abala quem fica.
func caiu(quem: Humano) -> void:
	quem.ficha.caiu_em = TempoJogo.minutos
	venceu(quem)
	var sobram: Array[Humano] = companheiros(quem, 25.0)
	for outro: Humano in sobram:
		if outro.estado == Humano.Estado.LUTANDO and outro.inimigo is not Zumbi and randf() < (0.4 if sobram.size() == 1 else 0.12):
			if randf() < outro.dados.se_rende:
				outro.render_se()
			else:
				outro.comecar_a_fugir(outro.inimigo)


# --- Salvar ------------------------------------------------------------------

func retrato() -> Dictionary:
	var pessoas: Dictionary = {}
	for ficha: Ficha in fichas:
		if ficha.id == &"":
			continue
		if ficha.humano != null:
			_anotar(ficha)
		pessoas[String(ficha.id)] = {
			"estado": int(ficha.estado) if ficha.estado == Humano.Estado.MORTO else 0, "vida": ficha.vida,
			"lugar": ficha.lugar if ficha.estado == Humano.Estado.MORTO else ficha.casa,
			"itens": PilhaItem.guardar_varias(ficha.itens.pilhas), "estoque": PilhaItem.guardar_varias(ficha.estoque.pilhas),
			"estoque_ate": ficha.estoque_ate, "arma": ficha.arma.em_dados() if ficha.arma != null else {}, "municao": ficha.municao,
			"provocado": ficha.provocado, "em_paz": ficha.em_paz, "conhecido": ficha.conhecido, "sumiu": ficha.sumiu,
			"vencido": ficha.vencido, "caiu_em": ficha.caiu_em,
			"casa": ficha.casa, "mora": ficha.mora, "chega_em": ficha.chega_em, "ajudou_em": ficha.ajudou_em, "cuidou_em": ficha.cuidou_em}
	return {"pessoas": pessoas, "reputacao": reputacao.retrato()}


func _restaurar(antes: Dictionary) -> void:
	reputacao.restaurar(antes["reputacao"] as Dictionary)
	for ficha: Ficha in fichas:
		var velha: Dictionary = (antes["pessoas"] as Dictionary).get(String(ficha.id), {})
		if velha.is_empty():
			continue
		ficha.estado = velha["estado"] as Humano.Estado
		for campo: StringName in [&"vida", &"lugar", &"estoque_ate", &"municao", &"provocado", &"em_paz", &"conhecido", &"sumiu", &"vencido", &"caiu_em"]:
			ficha.set(campo, velha[campo])
		# Partidas de antes do abrigo não têm estes.
		for campo: StringName in [&"casa", &"mora", &"chega_em", &"ajudou_em", &"cuidou_em"]:
			ficha.set(campo, velha.get(campo, ficha.get(campo)))
		ficha.itens.pilhas = PilhaItem.refazer_varias(velha["itens"] as Array)
		ficha.estoque.pilhas = PilhaItem.refazer_varias(velha["estoque"] as Array)
		ficha.arma = PilhaItem.de_dados(velha["arma"] as Dictionary) if not (velha["arma"] as Dictionary).is_empty() else null
