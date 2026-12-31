class_name Encontros
extends Node3D
## Cenas com gente na estrada: pedido de socorro, emboscada, tiroteio, patrulha e viajante.
##
## A emboscada imita o pedido de socorro, mas sempre deixa pistas: não há sangue no chão, a isca olha para o
## esconderijo, há um pano preto amarrado numa estaca e um fio de fumaça de cigarro onde os outros esperam.

const CORVO: DadosHumano = preload("res://humanos/dados/corvo.tres")
const GRALHA: DadosHumano = preload("res://humanos/dados/gralha.tres")
const CORVA: DadosHumano = preload("res://humanos/dados/corva.tres")
const VIAJANTE: DadosHumano = preload("res://humanos/dados/viajante.tres")
const FERIDO: DadosHumano = preload("res://humanos/dados/ferido.tres")
const FERIDA: DadosHumano = preload("res://humanos/dados/ferida.tres")
const ISCA: DadosHumano = preload("res://humanos/dados/isca.tres")
const RECOMPENSA: TabelaSaque = preload("res://mundo/cidade/saque/rastro.tres")
const CHANCE_DE_EMBOSCADA: float = 0.42
## A esta distância da isca a armadilha se fecha (m), se der tempo de chegar.
const PERTO_DEMAIS: float = 5.0
const FECHA_EM: float = 7.0
## Um tiroteio sem ninguém para ver se resolve sozinho (s).
const TIROTEIO_DURA: float = 110.0


class Cena:
	var tipo: StringName
	var lugar: Vector3
	var fichas: Array[Gente.Ficha] = []
	var mortos: Array[Horda.Ficha] = []
	var pistas: Node3D
	var tempo: float = 0.0
	var fechou: bool = false
	var acabou: bool = false
	var proximo_tiro: float = 0.0


var jogador: Jogador
var gente: Gente
var horda: HordaCidade
var cenas: Array[Cena] = []

var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()


func iniciar(quem: Jogador, pessoas: Gente, zumbis: HordaCidade) -> void:
	jogador = quem
	gente = pessoas
	horda = zumbis
	_sorte.randomize()


func _physics_process(delta: float) -> void:
	for cena: Cena in cenas:
		cena.tempo += delta
		match cena.tipo:
			&"emboscada":
				_vigiar_a_isca(cena, delta)
			&"tiroteio":
				_seguir_o_tiroteio(cena)
			&"socorro":
				_ver_se_salvou(cena)
	for cena: Cena in cenas:
		if cena.pistas != null and cena.lugar.distance_to(jogador.global_position) > 240.0:
			cena.pistas.queue_free()
			cena.pistas = null
			cena.acabou = true
	cenas = cenas.filter(func(cena: Cena) -> bool: return not cena.acabou)


## A cena em que esta pessoa está, ou null.
func cena_de(humano: Humano) -> Cena:
	for cena: Cena in cenas:
		if cena.fichas.has(humano.ficha):
			return cena
	return null


func _nova(tipo: StringName, lugar: Vector3) -> Cena:
	var cena: Cena = Cena.new()
	cena.tipo = tipo
	cena.lugar = lugar
	cenas.append(cena)
	return cena


func _no_chao(ponto: Vector3) -> Vector3:
	return Vector3(ponto.x, PlantaCidade.altura(ponto) + 0.05, ponto.z)


# --- Socorro e emboscada -----------------------------------------------------

## Alguém caído na beira da estrada. De verdade, ou não.
func socorro(lugar: Vector3, armadilha: bool = _sorte.randf() < CHANCE_DE_EMBOSCADA) -> Cena:
	var rua: Vector3 = PlantaCidade.rumo_da_rua(lugar)
	var beira: Vector3 = _no_chao(lugar + rua.cross(Vector3.UP) * 2.6)
	var giro: float = atan2(rua.x, rua.z) + PI * 0.5
	if armadilha:
		return _emboscada(beira, rua, giro)
	var cena: Cena = _nova(&"socorro", beira)
	var ficha: Gente.Ficha = gente.fichar(FERIDO if _sorte.randf() < 0.5 else FERIDA, beira, giro, Humano.Estado.PEDINDO)
	ficha.vida = ficha.dados.vida * 0.45
	cena.fichas.append(ficha)
	cena.pistas = Node3D.new()
	add_child(cena.pistas)
	for vez: int in 3:
		var de: Vector3 = _no_chao(beira + rua.rotated(Vector3.UP, _sorte.randf_range(-0.6, 0.6)) * _sorte.randf_range(11.0, 17.0) * (1.0 if vez % 2 == 0 else -1.0))
		cena.mortos.append(horda.chamar(de, HordaCidade.LENTO))
	return cena


func _emboscada(beira: Vector3, rua: Vector3, giro: float) -> Cena:
	var cena: Cena = _nova(&"emboscada", beira)
	var isca: Gente.Ficha = gente.fichar(ISCA, beira, giro, Humano.Estado.PEDINDO)
	isca.fingindo = true
	cena.fichas.append(isca)
	cena.pistas = Node3D.new()
	add_child(cena.pistas)
	var fora: Vector3 = (beira - PlantaCidade.na_rua_mais_perto(beira)) * Vector3(1.0, 0.0, 1.0)
	fora = fora.normalized() if fora.length() > 0.1 else rua.cross(Vector3.UP)
	for vez: int in 2:
		var lado: float = 1.0 if vez == 0 else -1.0
		var onde: Vector3 = _no_chao(beira + fora * _sorte.randf_range(7.0, 10.0) + rua * lado * _sorte.randf_range(5.0, 8.0))
		var ate: Vector3 = beira - onde
		var ficha: Gente.Ficha = gente.fichar([GRALHA, CORVA][vez] as DadosHumano, onde, atan2(-ate.x, -ate.z), Humano.Estado.ESPREITA)
		cena.fichas.append(ficha)
		if vez == 0:
			isca.cumplice = onde
			Pistas.fumaca(cena.pistas, onde + Vector3.UP * 1.0)
	Pistas.estaca(cena.pistas, _no_chao(beira + rua * 5.5), giro)
	Pistas.estaca(cena.pistas, _no_chao(beira - rua * 9.0), giro + 0.5)
	return cena


func _vigiar_a_isca(cena: Cena, delta: float) -> void:
	if cena.fechou:
		return
	var isca: Humano = cena.fichas[0].humano
	if isca == null:
		return
	if isca.morto() or not isca.fingindo:
		fechar_armadilha(cena)
		return
	if isca.global_position.distance_to(jogador.global_position) < PERTO_DEMAIS and jogador.dirigindo == null:
		cena.proximo_tiro += delta
		if cena.proximo_tiro > FECHA_EM:
			fechar_armadilha(cena)


## Todos saem do esconderijo. Se a isca foi desmascarada, perdem a surpresa.
func fechar_armadilha(cena: Cena, desmascarada: bool = false) -> void:
	if cena.fechou:
		return
	cena.fechou = true
	for ficha: Gente.Ficha in cena.fichas:
		ficha.fingindo = false
		ficha.provocado = true
		var humano: Humano = ficha.humano
		if humano == null or humano.morto():
			continue
		humano.fingindo = false
		humano.provocado = true
		if humano == cena.fichas[0].humano:
			if desmascarada and _sorte.randf() < 0.6:
				humano.render_se()
				continue
			humano.falar("ARMADILHA", true)
		humano.sair_da_tocaia()


## O que dá para notar em quem está no chão, para quem para e olha.
func observar(humano: Humano) -> StringName:
	return &"OBSERVA_ISCA" if humano.fingindo else &"OBSERVA_FERIDO"


func _ver_se_salvou(cena: Cena) -> void:
	var ficha: Gente.Ficha = cena.fichas[0]
	if ficha.humano == null:
		return
	if cena.tempo > 1.0 and cena.tempo - get_physics_process_delta_time() <= 1.0 or cena.pistas.get_child_count() == 0:
		# A poça só aparece quando há chão montado ali.
		Sangue.de(self).empocar(cena.lugar + Vector3.UP * 0.2, 1.3, 600.0)
		cena.pistas.add_child(Node3D.new())
	if ficha.morta():
		cena.acabou = true
		return
	if cena.fechou or not cena.mortos.all(func(morto: Horda.Ficha) -> bool: return morto.zumbi != null and morto.zumbi.morto() or morto.estado == Zumbi.Estado.MORTO):
		return
	cena.fechou = true
	ficha.em_paz = true
	gente.reputacao.mudar(&"moradores", 6)
	ficha.humano.falar("OBRIGADO", true)


## Recebeu o curativo: agradece, entrega o que tem e segue viagem.
func curar(humano: Humano) -> void:
	var cena: Cena = cena_de(humano)
	humano.vida = humano.dados.vida
	humano.estado = Humano.Estado.PARADO
	humano.ficha.rota = PlantaCidade.rota(humano.global_position, PlantaCidade.esquina(_sorte))
	humano.ficha.passo = 0
	gente.reputacao.mudar(&"moradores", 10)
	for pilha: PilhaItem in RECOMPENSA.sortear(_sorte).slice(0, 2):
		Missoes.dar(jogador, pilha)
	if cena != null:
		cena.acabou = true


# --- Tiroteio ----------------------------------------------------------------

## Corvos contra uma porção de mortos, ou contra viajantes.
func tiroteio(lugar: Vector3) -> Cena:
	var cena: Cena = _nova(&"tiroteio", lugar)
	for vez: int in 3:
		var onde: Vector3 = _no_chao(lugar + Vector3(_sorte.randf_range(-3.0, 3.0), 0.0, _sorte.randf_range(-3.0, 3.0)))
		cena.fichas.append(gente.fichar([CORVO, GRALHA, CORVA][vez] as DadosHumano, onde, _sorte.randf() * TAU))
	if _sorte.randf() < 0.4:
		var rua: Vector3 = PlantaCidade.rumo_da_rua(lugar)
		for vez: int in 2:
			cena.fichas.append(gente.fichar(VIAJANTE, _no_chao(lugar + rua * (20.0 + vez * 3.0)), atan2(rua.x, rua.z)))
	for vez: int in 5:
		var de: Vector3 = _no_chao(lugar + Vector3.FORWARD.rotated(Vector3.UP, _sorte.randf() * TAU) * _sorte.randf_range(9.0, 15.0))
		cena.mortos.append(horda.chamar(de, HordaCidade.LENTO if vez > 0 else HordaCidade.CORREDOR))
	return cena


func _seguir_o_tiroteio(cena: Cena) -> void:
	if cena.fichas.any(func(ficha: Gente.Ficha) -> bool: return ficha.humano != null):
		# Com gente de verdade ali, os tiros são os deles.
		if cena.tempo > TIROTEIO_DURA * 2.0:
			cena.acabou = true
		return
	if cena.tempo > cena.proximo_tiro:
		cena.proximo_tiro = cena.tempo + _sorte.randf_range(9.0, 18.0)
		_estampido(cena.lugar)
	if cena.tempo < TIROTEIO_DURA:
		return
	cena.acabou = true
	for ficha: Gente.Ficha in cena.fichas:
		if _sorte.randf() < 0.5:
			ficha.estado = Humano.Estado.MORTO
			ficha.vida = 0.0
	for morto: Horda.Ficha in cena.mortos:
		if morto.zumbi == null and _sorte.randf() < 0.6:
			morto.estado = Zumbi.Estado.MORTO
			morto.vida = 0.0


func _estampido(lugar: Vector3) -> void:
	var voz: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voz.bus = &"Mundo"
	voz.stream = Sons.obter(&"tiroteio")
	voz.max_distance = 700.0
	voz.unit_size = 45.0
	add_child(voz)
	voz.global_position = lugar + Vector3.UP * 1.5
	voz.finished.connect(voz.queue_free)
	voz.play()


# --- Na estrada --------------------------------------------------------------

## Três Corvos passando pela rua do jogador.
func patrulha() -> Vector3:
	var de: Vector3 = _na_estrada(75.0)
	var rota: PackedVector3Array = PlantaCidade.rota(de, PlantaCidade.na_rua_mais_perto(jogador.global_position * 2.0 - de))
	for vez: int in 3:
		var lugar: Vector3 = _no_chao(de + PlantaCidade.rumo_da_rua(de) * vez * 1.8 + Vector3(0.0, 0.0, (vez % 2) * 1.6))
		var ficha: Gente.Ficha = gente.fichar([CORVO, GRALHA, CORVA][vez] as DadosHumano, lugar, 0.0)
		ficha.rota = rota.duplicate()
	return de


## Alguém sozinho, com coisas para trocar.
func viajante() -> Vector3:
	var de: Vector3 = _na_estrada(60.0)
	var ficha: Gente.Ficha = gente.fichar(VIAJANTE, _no_chao(de), 0.0)
	ficha.rota = PlantaCidade.rota(de, PlantaCidade.na_rua_mais_perto(jogador.global_position * 2.0 - de))
	return de


func _na_estrada(longe: float) -> Vector3:
	var aqui: Vector3 = PlantaCidade.na_rua_mais_perto(jogador.global_position)
	return PlantaCidade.na_rua_mais_perto(aqui + PlantaCidade.rumo_da_rua(aqui) * longe * (1.0 if _sorte.randf() < 0.5 else -1.0))
