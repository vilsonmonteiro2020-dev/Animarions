class_name Frota
extends Node3D
## Os carros que dá para dirigir no mapa inteiro. De longe cada um é só uma ficha; de perto ganha corpo.

const JIPE: DadosVeiculo = preload("res://veiculos/dados/jipe_trilha.tres")
const CHAVE: DadosItem = preload("res://itens/dados/chave_jipe.tres")
const PERTO: float = 85.0
const LONGE: float = 112.0
const INTERVALO: float = 0.3
## A esta distância o carro passa a constar no mapa.
const CONHECE: float = 28.0
## O primeiro carro fica perto do acampamento e tem a chave no chão, ao lado do catre.
const PRIMEIRO: String = "mata"
## Onde cada um foi largado: x, z e para onde aponta. O teste da Fase 6 confere se há espaço.
const VAGAS: Dictionary[String, Vector3] = {
	"mata": Vector3(-853.0, -828.2, -2.16),
	"araucaria": Vector3(-604.0, -621.7, -1.69),
	"sao_jorge": Vector3(-347.0, -359.6, -1.35),
	"ventania": Vector3(426.5, -327.8, -2.83),
	"estacao": Vector3(-637.0, -190.0, 0.25),
	"centro": Vector3(22.6, 78.5, -1.32),
	"redes": Vector3(743.0, 10.0, -1.32),
	"base": Vector3(643.0, -826.0, 0.25),
	"maresia": Vector3(-897.0, 31.0, 0.25),
}

signal descobriu(id: String)

var jogador: Jogador
var carregador: Carregador
## O filme do atropelamento: um só para todos os carros.
var cena: CenaAtropelo
var estados: Dictionary[String, EstadoVeiculo] = {}
var vivos: Dictionary[String, VeiculoVivo] = {}
var conhecidos: Dictionary[String, bool] = {}

var _espera: float = 0.0


## antes é o que retrato() devolveu, ou vazio em um jogo novo.
func iniciar(quem: Jogador, blocos: Carregador, antes: Dictionary) -> void:
	jogador = quem
	carregador = blocos
	cena = CenaAtropelo.new()
	add_child(cena)
	for id: String in VAGAS:
		var estado: EstadoVeiculo = EstadoVeiculo.new(JIPE, id)
		var vaga: Vector3 = VAGAS[id]
		var lugar: Vector3 = Vector3(vaga.x, 0.0, vaga.y)
		lugar.y = PlantaCidade.altura(lugar) + 0.05
		estado.onde = Transform3D(Basis(Vector3.UP, vaga.z), lugar)
		if id == PRIMEIRO:
			_preparar_o_primeiro(estado)
		else:
			estado.sortear(12.0, 85.0)
		if (antes.get("carros", {}) as Dictionary).has(id):
			estado.restaurar(antes["carros"][id] as Dictionary)
		estados[id] = estado
	for id: String in antes.get("conhecidos", []):
		conhecidos[id] = true
	_procurar()
	var no_volante: String = antes.get("no_volante", "")
	if estados.has(no_volante):
		if not vivos.has(no_volante):
			_criar(no_volante)
		vivos[no_volante].entrar(jogador, true)


## Roda, mas com um pneu vazio e pouca gasolina. O que falta está no próprio porta-malas.
func _preparar_o_primeiro(estado: EstadoVeiculo) -> void:
	estado.pecas = {&"motor": 62.0, &"lataria": 78.0, &"tanque": 90.0, &"bateria": 45.0,
		&"pneu_fe": 70.0, &"pneu_fd": 66.0, &"pneu_te": 0.0, &"pneu_td": 72.0}
	estado.gasolina = 7.0
	estado.barro = 0.35
	for nome: String in ["pneu", "galao_gasolina", "fita"]:
		estado.porta_malas.adicionar(PilhaItem.new(load("res://itens/dados/%s.tres" % nome) as DadosItem))


func _process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0 and jogador != null:
		_espera = INTERVALO
		_procurar()


func lugar_de(id: String) -> Vector3:
	return vivos[id].global_position if vivos.has(id) else estados[id].onde.origin


func _procurar() -> void:
	var aqui: Vector3 = jogador.global_position
	for id: String in estados:
		var longe: float = lugar_de(id).distance_to(aqui)
		if not vivos.has(id) and longe < PERTO and carregador.pronto_em(estados[id].onde.origin):
			_criar(id)
		elif vivos.has(id) and longe > LONGE and vivos[id].motorista == null:
			vivos[id].queue_free()
			vivos.erase(id)
		if longe < CONHECE and not conhecidos.has(id):
			conhecidos[id] = true
			descobriu.emit(id)
	var com_a_chave: VeiculoVivo = vivos.get(PRIMEIRO)
	if com_a_chave != null and jogador.dirigindo == com_a_chave and not com_a_chave.estado.com_chave and jogador.inventario.gastar(CHAVE.id):
		com_a_chave.estado.com_chave = true
		jogador.aviso.emit(&"AVISO_CHAVE_SERVIU")


func _criar(id: String) -> void:
	var carro: VeiculoVivo = VeiculoVivo.new(estados[id])
	carro.carregador = carregador
	carro.cena = cena
	vivos[id] = carro
	add_child(carro)


func retrato() -> Dictionary:
	var carros: Dictionary = {}
	var no_volante: String = ""
	for id: String in estados:
		if vivos.has(id):
			estados[id].onde = vivos[id].global_transform
			if vivos[id].motorista != null:
				no_volante = id
		carros[id] = estados[id].retrato()
	return {"carros": carros, "conhecidos": conhecidos.keys(), "no_volante": no_volante}
