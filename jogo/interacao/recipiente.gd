class_name Recipiente
extends Interagivel
## Armário, gaveta, geladeira ou caixa com itens. A frente fica em +Z.

enum Tipo { PORTA, GAVETA, TAMPA }

@export var tipo: Tipo = Tipo.PORTA
@export var tamanho: Vector3 = Vector3(0.8, 1.8, 0.45)
@export var material: Material
@export var conteudo: Array[ItemQuantidade] = []
## Nome mostrado no alto da lista, como RECIPIENTE_ARMARIO.
@export var nome: StringName = &"RECIPIENTE_ARMARIO"

var inventario: Inventario = Inventario.new()

var _frente: Node3D


func _ready() -> void:
	foco = Vector3(0.0, minf(tamanho.y * 0.6, 1.25), tamanho.z * 0.5)
	inventario.sem_limite = true
	for entrada: ItemQuantidade in conteudo:
		inventario.adicionar(PilhaItem.new(entrada.item, entrada.quantidade, entrada.idade_horas * 60.0))
	_montar()


func texto_acao(_jogador: Jogador) -> StringName:
	return &"ACAO_PROCURAR"


func interagir(jogador: Jogador) -> void:
	Sons.tocar_em(&"gaveta" if tipo == Tipo.GAVETA else &"porta", ponto_foco(), -6.0)
	animar(true)
	jogador.recipiente_aberto.emit(self)


func animar(abrir: bool) -> void:
	# A tela de itens pausa o jogo; o móvel continua se mexendo atrás dela.
	var animacao: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	match tipo:
		Tipo.PORTA:
			animacao.tween_property(_frente, ^"rotation:y", -1.7 if abrir else 0.0, 0.3)
		Tipo.GAVETA:
			animacao.tween_property(_frente, ^"position:z",
				tamanho.z * 0.5 + (0.22 if abrir else 0.0), 0.25)
		Tipo.TAMPA:
			animacao.tween_property(_frente, ^"rotation:x", -1.3 if abrir else 0.0, 0.3)


func _montar() -> void:
	var corpo: Bloco = Bloco.new()
	corpo.tamanho = tamanho
	corpo.material = material
	add_child(corpo)
	var fundo: StandardMaterial3D = StandardMaterial3D.new()
	fundo.albedo_color = Color(0.05, 0.05, 0.05)
	var puxador: StandardMaterial3D = StandardMaterial3D.new()
	puxador.albedo_color = Color(0.2, 0.2, 0.2)
	puxador.metallic = 0.6
	_frente = Node3D.new()
	add_child(_frente)
	if tipo == Tipo.TAMPA:
		_frente.position = Vector3(0.0, tamanho.y, -tamanho.z * 0.5)
		_caixa(self, Vector3(tamanho.x - 0.08, 0.004, tamanho.z - 0.08), Vector3(0, tamanho.y + 0.002, 0), fundo)
		_caixa(_frente, Vector3(tamanho.x, 0.04, tamanho.z), Vector3(0, 0.024, tamanho.z * 0.5), material)
		return
	_caixa(self, Vector3(tamanho.x - 0.08, tamanho.y - 0.1, 0.004),
		Vector3(0, tamanho.y * 0.5, tamanho.z * 0.5 + 0.002), fundo)
	# A porta gira na lateral; a gaveta desliza inteira.
	var recuo: float = tamanho.x * 0.5 if tipo == Tipo.PORTA else 0.0
	_frente.position = Vector3(-recuo, 0.0, tamanho.z * 0.5)
	_caixa(_frente, Vector3(tamanho.x - 0.03, tamanho.y - 0.05, 0.02),
		Vector3(recuo, tamanho.y * 0.5, 0.016), material)
	var altura_puxador: float = tamanho.y * (0.55 if tipo == Tipo.PORTA else 0.75)
	_caixa(_frente, Vector3(0.025, 0.16, 0.03) if tipo == Tipo.PORTA else Vector3(0.2, 0.025, 0.03),
		Vector3(recuo * 1.8, altura_puxador, 0.04), puxador)


func _caixa(pai: Node3D, medida: Vector3, posicao: Vector3, acabamento: Material) -> void:
	var forma: BoxMesh = BoxMesh.new()
	forma.size = medida
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	malha.material_override = acabamento
	malha.position = posicao
	pai.add_child(malha)
