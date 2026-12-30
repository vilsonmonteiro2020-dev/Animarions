class_name ItemNoChao
extends Interagivel
## Item solto no cenário, que o jogador pega direto.

@export var entrada: ItemQuantidade

var pilha: PilhaItem


func _ready() -> void:
	if pilha == null:
		pilha = PilhaItem.new(entrada.item, entrada.quantidade, entrada.idade_horas * 60.0)
	foco = Vector3(0.0, pilha.item.tamanho.y * 0.5, 0.0)
	var forma: BoxMesh = BoxMesh.new()
	forma.size = pilha.item.tamanho
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = pilha.item.cor
	material.roughness = 0.6
	# Brilho leve: item precisa ser visto no escuro, numa tela pequena.
	material.emission_enabled = true
	material.emission = pilha.item.cor
	material.emission_energy_multiplier = 0.12
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	malha.material_override = material
	malha.position.y = pilha.item.tamanho.y * 0.5
	add_child(malha)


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
	Sons.tocar(&"pegar")
	pilha.quantidade = sobrou
	if sobrou == 0:
		queue_free()
