class_name Bancada
extends Interagivel
## Mesa de trabalho com torno e caixa de ferramentas: conserta, instala peças e fabrica. Frente em +Z.

const TAMANHO: Vector3 = Vector3(1.7, 0.9, 0.7)

@export var tampo: Material = preload("res://mundo/materiais/madeira.tres")
@export var ferro: Material = preload("res://mundo/materiais/metal_escuro.tres")


func _ready() -> void:
	foco = Vector3(0.0, 1.0, TAMANHO.z * 0.4)
	var corpo: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = TAMANHO
	colisao.shape = caixa
	colisao.position.y = TAMANHO.y * 0.5
	corpo.add_child(colisao)
	add_child(corpo)
	var y: float = TAMANHO.y
	add_child(PecaMalha.nova_caixa(Vector3(TAMANHO.x, 0.06, TAMANHO.z), Vector3(0.0, y - 0.03, 0.0), tampo))
	add_child(PecaMalha.nova_caixa(Vector3(TAMANHO.x - 0.16, 0.03, TAMANHO.z - 0.12), Vector3(0.0, 0.24, 0.0), tampo))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			add_child(PecaMalha.nova_caixa(Vector3(0.06, y - 0.06, 0.06),
				Vector3(x * (TAMANHO.x * 0.5 - 0.07), (y - 0.06) * 0.5, z * (TAMANHO.z * 0.5 - 0.06)), ferro))
	add_child(PecaMalha.nova_caixa(Vector3(TAMANHO.x - 0.14, 0.05, 0.03), Vector3(0.0, y - 0.09, TAMANHO.z * 0.5 - 0.06), ferro))
	_por(&"parte_torno_bancada", Vector3(0.58, y, 0.10), 0.0)
	_por(&"parte_caixa_ferramentas", Vector3(-0.52, y, -0.08), PI * 0.5 + 0.12)
	_por(&"fita", Vector3(-0.10, y, 0.16), 0.4)
	_por(&"pecas", Vector3(0.18, y, 0.06), 0.9)
	_por(&"sucata", Vector3(0.05, 0.255, 0.0), 0.3)


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_BANCADA"


func interagir(jogador: Jogador) -> void:
	jogador.bancada_aberta.emit(self)


func _por(nome: StringName, onde: Vector3, giro: float) -> void:
	var malha: MeshInstance3D = VisualItem.criar_malha(nome)
	malha.position = onde
	malha.rotation.y = giro
	add_child(malha)
