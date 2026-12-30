class_name Esconderijo
extends Interagivel
## Lugar para sumir: armário de vestiário ou embaixo da cama. A frente fica em +Z.

enum Tipo {ARMARIO, CAMA}

const MODELO: PackedScene = preload("res://interacao/modelos/armario_vestiario.glb")
const TINTA: Material = preload("res://interacao/modelos/armario_vestiario.tres")
const TEMPO: float = 0.5

@export var tipo: Tipo = Tipo.ARMARIO

var _dentro: Jogador


func _ready() -> void:
	set_process(false)
	if tipo == Tipo.CAMA:
		foco = Vector3(0.0, 0.3, 0.46)
		return
	foco = Vector3(0.0, 1.2, 0.46)
	var modelo: Node3D = MODELO.instantiate()
	# O modelo olha para -Z.
	modelo.rotation.y = PI
	add_child(modelo)
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		(no as MeshInstance3D).material_override = TINTA
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_mask = 0
	add_child(corpo)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.63, 2.0, 0.86)
	colisao.shape = caixa
	colisao.position.y = 1.0
	corpo.add_child(colisao)


func texto_acao(jogador: Jogador) -> StringName:
	return &"ACAO_SAIR_ESCONDERIJO" if jogador.escondido == self else &"ACAO_ESCONDER"


func interagir(jogador: Jogador) -> void:
	if jogador.escondido == self:
		sair()
		return
	if jogador.agarrao.ativo():
		return
	_dentro = jogador
	get_tree().call_group(&"zumbi", &"viu_esconder")
	jogador.esconder(self)
	Sons.tocar_em(&"armario_metal_abre" if tipo == Tipo.ARMARIO else &"roupa", ponto_foco(), -12.0)
	Barulho.fazer(global_position, 2.0, jogador)
	jogador.camera.pose_cena = _olhar_de_dentro()
	_deslizar(1.0)
	set_process(true)


func sair() -> void:
	if _dentro == null:
		return
	Sons.tocar_em(&"armario_metal_fecha" if tipo == Tipo.ARMARIO else &"roupa", ponto_foco(), -12.0)
	Barulho.fazer(global_position, 2.0, _dentro)
	_deslizar(0.0)
	_dentro.esconder(null)
	_dentro = null
	set_process(false)


## Um zumbi viu o jogador entrar e o puxa para fora.
func arrancar(quem: Zumbi) -> void:
	var presa: Jogador = _dentro
	if presa == null:
		return
	sair()
	quem.agarrar()
	presa.aviso.emit(&"AVISO_ACHADO")


func _process(_delta: float) -> void:
	# Morreu, dormiu ou foi levado para outro lugar: não fica preso aqui.
	if _dentro != null and _dentro.sobrevivencia.morto():
		sair()


func _deslizar(peso: float) -> void:
	create_tween().tween_property(_dentro.camera, ^"peso_cena", peso, TEMPO) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _olhar_de_dentro() -> Transform3D:
	var local: Vector3 = Vector3(0.0, 1.6, 0.2) if tipo == Tipo.ARMARIO else Vector3(0.0, 0.17, -0.25)
	return Transform3D(global_basis.orthonormalized() * Basis(Vector3.UP, PI), global_transform * local)
