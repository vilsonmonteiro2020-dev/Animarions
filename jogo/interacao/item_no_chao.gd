class_name ItemNoChao
extends Interagivel
## Item solto no cenário, que o jogador pega direto.

## Foi todo para a mochila.
signal pego

@export var entrada: ItemQuantidade

var pilha: PilhaItem


func _ready() -> void:
	if pilha == null:
		pilha = PilhaItem.new(entrada.item, entrada.quantidade, entrada.idade_horas * 60.0)
	foco = Vector3(0.0, pilha.item.tamanho.y * 0.5, 0.0)
	add_child(VisualItem.criar_para_o_chao(pilha.item))


## Cria no chão um item que o jogador largou.
static func largar(nova_pilha: PilhaItem, pai: Node, posicao: Vector3) -> void:
	var novo: ItemNoChao = ItemNoChao.new()
	novo.pilha = nova_pilha
	pai.add_child(novo)
	novo.global_position = posicao
	novo.rotation.y = randf() * TAU


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_PEGAR"


func interagir(jogador: Jogador) -> void:
	var sobrou: int = jogador.inventario.adicionar(pilha)
	if sobrou == pilha.quantidade:
		jogador.aviso.emit(&"AVISO_PESADO")
		return
	Sons.tocar(&"pegar_arma" if pilha.item.arma is DadosArmaFogo else &"pegar")
	pilha.quantidade = sobrou
	if sobrou == 0:
		pego.emit()
		queue_free()
