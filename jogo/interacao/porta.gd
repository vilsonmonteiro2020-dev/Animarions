class_name Porta
extends Interagivel
## Porta de dobradiça. A origem é o canto da dobradiça; a folha se estende em +X.

const DURACAO: float = 0.55
const ABERTURA: float = 1.65

@export var largura: float = 1.08
@export var altura: float = 2.12
@export var material: Material
## Id do item que destranca. Vazio = porta comum.
@export var chave: StringName = &""

var aberta: bool = false
var _movendo: bool = false

var _folha: AnimatableBody3D
var _colisao: CollisionShape3D


func _ready() -> void:
	foco = Vector3(largura * 0.8, 1.05, 0.0)
	_folha = AnimatableBody3D.new()
	_folha.sync_to_physics = false
	_folha.collision_mask = 0
	add_child(_folha)
	_colisao = CollisionShape3D.new()
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(largura, altura, 0.05)
	_colisao.shape = forma
	_colisao.position = Vector3(largura * 0.5, altura * 0.5, 0.0)
	_folha.add_child(_colisao)
	_acrescentar(forma.size, _colisao.position, material)
	var macaneta: StandardMaterial3D = StandardMaterial3D.new()
	macaneta.albedo_color = Color(0.55, 0.55, 0.52)
	macaneta.metallic = 0.8
	macaneta.roughness = 0.4
	_acrescentar(Vector3(0.13, 0.025, 0.16), Vector3(largura - 0.11, 1.02, 0.0), macaneta)


func texto_acao(jogador: Jogador) -> StringName:
	if _movendo:
		return &""
	if chave != &"":
		return &"ACAO_DESTRANCAR" if jogador.inventario.tem(chave) else &"ACAO_TRANCADA"
	return &"ACAO_FECHAR_PORTA" if aberta else &"ACAO_ABRIR_PORTA"


func interagir(jogador: Jogador) -> void:
	if _movendo:
		return
	if chave != &"":
		if not jogador.inventario.tem(chave):
			Sons.tocar_em(&"porta_trancada", ponto_foco())
			jogador.aviso.emit(&"AVISO_TRANCADA")
			return
		jogador.inventario.gastar(chave)
		chave = &""
		Sons.tocar_em(&"interruptor", ponto_foco())
		jogador.aviso.emit(&"AVISO_DESTRANCOU")
	_mover(jogador)


func _mover(jogador: Jogador) -> void:
	_movendo = true
	aberta = not aberta
	Sons.tocar_em(&"porta", ponto_foco())
	# Abre sempre para longe de quem empurra.
	var lado: float = 1.0 if to_local(jogador.global_position).z > 0.0 else -1.0
	# Sem colisão durante o giro, para a folha não prender nem empurrar ninguém.
	_colisao.disabled = true
	var animacao: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animacao.tween_property(_folha, ^"rotation:y", ABERTURA * lado if aberta else 0.0, DURACAO) \
		.set_trans(Tween.TRANS_SINE)
	await animacao.finished
	while _alguem_no_caminho(jogador):
		await get_tree().physics_frame
	_colisao.disabled = false
	_movendo = false


func _alguem_no_caminho(jogador: Jogador) -> bool:
	var local: Vector3 = _folha.to_local(jogador.global_position)
	return (local.x > -0.35 and local.x < largura + 0.35 and absf(local.z) < 0.36
		and absf(local.y) < altura)


func _acrescentar(tamanho: Vector3, posicao: Vector3, acabamento: Material) -> void:
	var forma: BoxMesh = BoxMesh.new()
	forma.size = tamanho
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = forma
	malha.material_override = acabamento
	malha.position = posicao
	_folha.add_child(malha)
