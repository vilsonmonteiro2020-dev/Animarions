class_name EstadoVeiculo
extends RefCounted
## O que muda em um veículo: cada peça de 0 a 100, gasolina, chave, melhorias, porta-malas e onde ele está.
## Continua existindo quando o carro está longe demais para ser desenhado, e vai para o jogo salvo.

signal mudou

const PNEUS: Array[StringName] = [&"pneu_fe", &"pneu_fd", &"pneu_te", &"pneu_td"]
const PECAS: Array[StringName] = [&"motor", &"lataria", &"tanque", &"bateria", &"pneu_fe", &"pneu_fd", &"pneu_te", &"pneu_td"]
## Abaixo disto o motor engasga na partida.
const MOTOR_FRACO: float = 35.0
## A partida gasta um pouco da bateria; o motor ligado devolve.
const PARTIDA_GASTA: float = 2.5
const TANQUE_MAIOR: float = 1.6

var dados: DadosVeiculo
var id: String
var pecas: Dictionary[StringName, float] = {}
var gasolina: float = 0.0
## Quem tem a chave deste carro abre e liga sem precisar mexer nos fios.
var com_chave: bool = false
var ligacao_direta: bool = false
## Alguém deixou a chave no carro: aparece ao sentar no banco.
var chave_no_quebra_sol: bool = false
var melhorias: Dictionary[StringName, bool] = {}
var porta_malas: Inventario = Inventario.new()
var onde: Transform3D = Transform3D.IDENTITY
var barro: float = 0.5
var rodou: float = 0.0


func _init(novos: DadosVeiculo, qual: String) -> void:
	dados = novos
	id = qual
	porta_malas.limite = dados.porta_malas
	for peca: StringName in PECAS:
		pecas[peca] = 100.0


## Começo da partida: cada carro foi largado de um jeito, sempre igual na mesma partida.
func sortear(pior: float, melhor: float) -> void:
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = hash([Partida.semente, id])
	for peca: StringName in PECAS:
		pecas[peca] = roundf(sorte.randf_range(pior, melhor))
	gasolina = dados.tanque * sorte.randf_range(0.04, 0.12)
	barro = sorte.randf_range(0.25, 0.6)
	chave_no_quebra_sol = sorte.randf() < 0.35
	var tabela: TabelaSaque = load("res://mundo/cidade/saque/porta_malas.tres")
	for pilha: PilhaItem in tabela.sortear(sorte):
		porta_malas.adicionar(pilha)


func cabe_no_tanque() -> float:
	return dados.tanque * (TANQUE_MAIOR if melhorias.has(&"tanque") else 1.0)


func pode_dar_partida() -> bool:
	return com_chave or ligacao_direta


## Por que o motor não pega, ou vazio se pega. É o texto do aviso.
func problema() -> StringName:
	if not pode_dar_partida():
		return &"AVISO_SEM_CHAVE"
	if pecas[&"bateria"] <= 5.0:
		return &"AVISO_SEM_BATERIA"
	if pecas[&"motor"] <= 0.0:
		return &"AVISO_MOTOR_QUEBRADO"
	if gasolina <= 0.0:
		return &"AVISO_TANQUE_VAZIO"
	return &""


## Quanto da força do motor chega ao chão, de 0 a 1.
func forca() -> float:
	return lerpf(0.45, 1.0, clampf(pecas[&"motor"] / 60.0, 0.0, 1.0))


## Pneu murcho segura menos e deixa o carro lento e puxando para o lado.
func aderencia() -> float:
	var soma: float = 0.0
	for pneu: StringName in PNEUS:
		soma += 1.0 if pecas[pneu] > 25.0 else (0.75 if pecas[pneu] > 0.0 else 0.4)
	return soma / PNEUS.size()


## Positivo puxa para a direita.
func puxa() -> float:
	var lado: float = 0.0
	for qual: int in PNEUS.size():
		if pecas[PNEUS[qual]] <= 0.0:
			lado += 0.5 if qual % 2 == 1 else -0.5
	return clampf(lado, -1.0, 1.0)


func gastar(peca: StringName, quanto: float) -> bool:
	var antes: float = pecas[peca]
	pecas[peca] = clampf(antes - quanto, 0.0, 100.0)
	if ceili(antes / 5.0) != ceili(pecas[peca] / 5.0):
		mudou.emit()
	return antes > 0.0 and pecas[peca] <= 0.0


## Anda e gasta: gasolina, pneus e motor; o alternador recarrega a bateria. Tanque furado vaza.
func andar(metros: float, segundos: float, esforco: float) -> void:
	rodou += metros
	var furo: float = clampf((40.0 - pecas[&"tanque"]) / 40.0, 0.0, 1.0)
	gasolina = maxf(gasolina - dados.gasta * metros / 100.0 * lerpf(0.8, 1.3, esforco) - 0.004 * segundos - furo * 0.12 * segundos, 0.0)
	pecas[&"motor"] = maxf(pecas[&"motor"] - metros * 0.0006 - esforco * segundos * 0.002, 0.0)
	for pneu: StringName in PNEUS:
		pecas[pneu] = maxf(pecas[pneu] - metros * 0.0012, 0.0)
	pecas[&"bateria"] = minf(pecas[&"bateria"] + segundos * 0.12, 100.0)


## Uma batida. O golpe da frente fere mais o motor; o de trás, o tanque. A grade frontal segura metade.
func bater(forca_da_batida: float, de_frente: bool) -> void:
	var dano: float = forca_da_batida * 100.0 / dados.casco
	if de_frente and melhorias.has(&"grade"):
		dano *= 0.45
	gastar(&"lataria", dano)
	gastar(&"motor" if de_frente else &"tanque", dano * 0.45)
	mudou.emit()


func retrato() -> Dictionary:
	var partes: Dictionary = {}
	for peca: StringName in pecas:
		partes[String(peca)] = pecas[peca]
	return {"pecas": partes, "gasolina": gasolina, "com_chave": com_chave, "ligacao_direta": ligacao_direta, "chave_no_quebra_sol": chave_no_quebra_sol,
		"melhorias": melhorias.keys().map(func(qual: StringName) -> String: return String(qual)), "onde": onde,
		"barro": barro, "rodou": rodou, "porta_malas": PilhaItem.guardar_varias(porta_malas.pilhas)}


func restaurar(antes: Dictionary) -> void:
	for peca: String in antes["pecas"]:
		pecas[StringName(peca)] = antes["pecas"][peca]
	gasolina = antes["gasolina"]
	com_chave = antes["com_chave"]
	ligacao_direta = antes["ligacao_direta"]
	chave_no_quebra_sol = antes["chave_no_quebra_sol"]
	melhorias = {}
	for qual: String in antes["melhorias"]:
		melhorias[StringName(qual)] = true
	onde = antes["onde"]
	barro = antes["barro"]
	rodou = antes["rodou"]
	porta_malas.pilhas = PilhaItem.refazer_varias(antes["porta_malas"] as Array)
