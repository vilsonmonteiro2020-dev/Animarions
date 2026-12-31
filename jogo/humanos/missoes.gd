class_name Missoes
extends Node
## Os pedidos que o jogador aceitou, o que já fez de cada um e a paga.

signal mudou
signal avancou(missao: DadosMissao)

enum Situacao {ACEITA, PRONTA, PAGA}

var todas: Dictionary[StringName, DadosMissao] = {}
var situacao: Dictionary[StringName, Situacao] = {}
## Zumbis, saqueadores ou recados já contados.
var conta: Dictionary[StringName, int] = {}


func _ready() -> void:
	add_to_group(&"missoes")


func registrar(missao: DadosMissao) -> void:
	todas[missao.id] = missao


func aberta(missao: DadosMissao, pontos: int) -> bool:
	return not situacao.has(missao.id) and pontos >= missao.reputacao and (
		missao.depois_de == &"" or situacao.get(missao.depois_de) == Situacao.PAGA)


func ativa(id: StringName) -> bool:
	return situacao.has(id) and situacao[id] != Situacao.PAGA


func aceitar(missao: DadosMissao) -> void:
	situacao[missao.id] = Situacao.ACEITA
	conta[missao.id] = 0
	mudou.emit()


func pode_entregar(missao: DadosMissao, mochila: Inventario) -> bool:
	if not ativa(missao.id):
		return false
	return mochila.tem_tudo(missao.itens) if missao.tipo == DadosMissao.Tipo.TRAZER else situacao[missao.id] == Situacao.PRONTA


## Entrega o que foi pedido e recebe a paga. O que não couber na mochila cai no chão.
func entregar(missao: DadosMissao, jogador: Jogador, reputacao: Reputacao, grupo: StringName) -> void:
	if missao.tipo == DadosMissao.Tipo.TRAZER:
		jogador.inventario.consumir_tudo(missao.itens)
	situacao[missao.id] = Situacao.PAGA
	for parte: ItemQuantidade in missao.paga:
		dar(jogador, PilhaItem.new(parte.item, parte.quantidade))
	reputacao.mudar(grupo, missao.ganha)
	mudou.emit()


static func dar(jogador: Jogador, pilha: PilhaItem) -> void:
	var inteira: PilhaItem = pilha.copiar()
	var entrou: int = jogador.inventario.adicionar(pilha)
	if entrou < inteira.quantidade:
		ItemNoChao.largar(inteira.copiar(inteira.quantidade - entrou), jogador.get_parent(), jogador.global_position)


## Falou com alguém: pode ser quem esperava um recado.
func falou_com(id: StringName) -> DadosMissao:
	for missao: DadosMissao in todas.values():
		if missao.tipo == DadosMissao.Tipo.RECADO and missao.para == id and situacao.get(missao.id) == Situacao.ACEITA:
			_concluir(missao)
			return missao
	return null


func ao_morrer(quem: Alvo) -> void:
	if quem is Zumbi:
		_contar(DadosMissao.Tipo.LIMPAR, quem.global_position)


## Um saqueador morto, rendido ou posto para correr pelo jogador.
func ao_vencer(onde: Vector3) -> void:
	_contar(DadosMissao.Tipo.VENCER, onde)


func _contar(tipo: DadosMissao.Tipo, onde: Vector3) -> void:
	for missao: DadosMissao in todas.values():
		if missao.tipo != tipo or situacao.get(missao.id) != Situacao.ACEITA:
			continue
		if missao.lugar != "":
			var centro: Vector3 = lugar_de(missao)
			if Vector2(centro.x - onde.x, centro.z - onde.z).length() > missao.raio:
				continue
		conta[missao.id] += 1
		if conta[missao.id] >= missao.quantos:
			_concluir(missao)
		else:
			mudou.emit()


func _concluir(missao: DadosMissao) -> void:
	situacao[missao.id] = Situacao.PRONTA
	avancou.emit(missao)
	mudou.emit()


static func lugar_de(missao: DadosMissao) -> Vector3:
	return PlantaCidade.procurar(missao.lugar)[0].origin if missao.lugar != "" else Vector3.INF


func retrato() -> Dictionary:
	var saida: Dictionary = {}
	for id: StringName in situacao:
		saida[String(id)] = [int(situacao[id]), conta.get(id, 0)]
	return saida


func restaurar(antes: Dictionary) -> void:
	for id: String in antes:
		if todas.has(StringName(id)):
			situacao[StringName(id)] = antes[id][0] as Situacao
			conta[StringName(id)] = antes[id][1]
