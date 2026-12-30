class_name Horda
extends Node3D
## Cuida de todos os zumbis do cenário e reaproveita os corpos.
##
## Só quem está perto do jogador tem corpo. Quem fica longe vira uma ficha com lugar, vida e estado,
## e o corpo volta para a reserva. Nunca há mais que o limite da qualidade gráfica.

const CENA: PackedScene = preload("res://zumbis/zumbi.tscn")
const LIMITE: Array[int] = [9, 16, 25]
const INTERVALO: float = 0.5
## Segundos até um morto longe dos olhos dar lugar a outro zumbi.
const TEMPO_DE_REPOR: float = 60.0

## Zumbis espalhados pelo chão da floresta: x e z.
@export var lugares: Array[Vector2] = []
## Tipos usados em lugares, em rodízio.
@export var tipos: Array[DadosZumbi] = []
## Distância em que ganham corpo, e em que o perdem (m).
@export var alcance: float = 32.0
@export var alcance_de_sumir: float = 40.0
## Mortos longe dos olhos voltam como outro zumbi, para o lugar nunca ficar vazio.
@export var repor: bool = false


class Ficha:
	var lugar: Vector3
	var giro: float
	var tipo: DadosZumbi
	var aparencia: StringName
	var estado: Zumbi.Estado
	var vida: float
	var zumbi: Zumbi
	var morto_ha: float = 0.0


var fichas: Array[Ficha] = []
## Todos os corpos já criados, em uso ou não.
var zumbis: Array[Zumbi] = []

var _jogador: Jogador
var _jipe: Jipe
var _reserva: Dictionary[StringName, Array] = {}
var _espera: float = 0.0


func montar(jogador: Jogador, terreno: Terreno = null, jipe: Jipe = null) -> void:
	_jogador = jogador
	_jipe = jipe
	for indice: int in lugares.size():
		_fichar(Vector3(lugares[indice].x, terreno.altura(lugares[indice]) + 0.05, lugares[indice].y),
			randf() * TAU, tipos[indice % tipos.size()], &"", Zumbi.Estado.PARADO)
	for no: Node in get_children():
		if no is Nascimento:
			var nasce: Nascimento = no
			_fichar(nasce.global_position, nasce.global_rotation.y, nasce.tipo, nasce.aparencia, nasce.estado)
	Configuracoes.mudou.connect(atualizar)
	atualizar()


func _physics_process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0 and _jogador != null:
		_espera = INTERVALO
		if repor:
			_repor_mortos()
		atualizar()


func ativos() -> int:
	return fichas.reduce(func(soma: int, ficha: Ficha) -> int:
		return soma + int(ficha.zumbi != null), 0) as int


## Dá corpo aos mais próximos e recolhe os distantes.
func atualizar() -> void:
	var aqui: Vector3 = _jogador.global_position
	for ficha: Ficha in fichas:
		if ficha.zumbi != null:
			ficha.lugar = ficha.zumbi.global_position
	# Na cidade são centenas: só entra na conta quem está perto ou já tem corpo.
	var ordem: Array[Ficha] = fichas.filter(func(ficha: Ficha) -> bool:
		return ficha.zumbi != null or ficha.lugar.distance_squared_to(aqui) < alcance * alcance)
	ordem.sort_custom(func(a: Ficha, b: Ficha) -> bool:
		return a.lugar.distance_squared_to(aqui) < b.lugar.distance_squared_to(aqui))
	var limite: int = LIMITE[clampi(Configuracoes.obter_int(&"qualidade"), 0, LIMITE.size() - 1)]
	for indice: int in ordem.size():
		var ficha: Ficha = ordem[indice]
		var longe: float = ficha.lugar.distance_to(aqui)
		if ficha.zumbi != null and (indice >= limite or longe > alcance_de_sumir):
			_recolher(ficha)
	for indice: int in mini(limite, ordem.size()):
		if ordem[indice].zumbi == null and ordem[indice].lugar.distance_to(aqui) < alcance and _tem_chao(ordem[indice].lugar):
			_dar_corpo(ordem[indice])


## O lugar já está montado para alguém pisar nele?
func _tem_chao(_lugar: Vector3) -> bool:
	return true


func _fichar(lugar: Vector3, giro: float, tipo: DadosZumbi, aparencia: StringName, estado: Zumbi.Estado) -> Ficha:
	var ficha: Ficha = Ficha.new()
	ficha.lugar = lugar
	ficha.giro = giro
	ficha.tipo = tipo
	ficha.aparencia = aparencia if aparencia != &"" else tipo.aparencias[fichas.size() % tipo.aparencias.size()]
	ficha.estado = estado
	ficha.vida = tipo.vida
	fichas.append(ficha)
	return ficha


func _dar_corpo(ficha: Ficha) -> void:
	var livres: Array = _reserva.get_or_add(ficha.aparencia, [])
	var zumbi: Zumbi
	if livres.is_empty():
		zumbi = CENA.instantiate()
		zumbi.aparencia = ficha.aparencia
		zumbi.dados = ficha.tipo
		zumbi.jogador = _jogador
		zumbi.jipe = _jipe
		zumbi.position = ficha.lugar
		add_child(zumbi)
		zumbis.append(zumbi)
	else:
		zumbi = livres.pop_back()
	zumbi.process_mode = Node.PROCESS_MODE_INHERIT
	zumbi.renascer(ficha.tipo, ficha.lugar, ficha.estado)
	zumbi.vida = ficha.vida
	zumbi.rotation.y = ficha.giro
	zumbi.visible = true
	ficha.zumbi = zumbi


func _recolher(ficha: Ficha) -> void:
	var zumbi: Zumbi = ficha.zumbi
	ficha.giro = zumbi.rotation.y
	ficha.vida = zumbi.vida
	if zumbi.morto() or zumbi.estado == Zumbi.Estado.COMENDO:
		ficha.estado = zumbi.estado
	else:
		ficha.estado = Zumbi.Estado.PARADO
	ficha.zumbi = null
	zumbi.visible = false
	zumbi.process_mode = Node.PROCESS_MODE_DISABLED
	_reserva[zumbi.aparencia].append(zumbi)


func _repor_mortos() -> void:
	for ficha: Ficha in fichas:
		var morto: bool = ficha.estado == Zumbi.Estado.MORTO if ficha.zumbi == null else ficha.zumbi.morto()
		ficha.morto_ha = ficha.morto_ha + INTERVALO if morto else 0.0
		if ficha.morto_ha > TEMPO_DE_REPOR and ficha.lugar.distance_to(_jogador.global_position) > alcance * 0.8:
			if ficha.zumbi != null:
				_recolher(ficha)
			ficha.morto_ha = 0.0
			ficha.estado = Zumbi.Estado.PARADO
			ficha.vida = ficha.tipo.vida
