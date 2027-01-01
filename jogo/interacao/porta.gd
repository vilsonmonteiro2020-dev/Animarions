class_name Porta
extends Interagivel
## Porta de dobradiça. A origem é o canto da dobradiça; a folha se estende em +X.

const DURACAO: float = 0.7
## Agachado, a porta vai devagar para não bater.
const DURACAO_AGACHADO: float = 1.1
## Nas gravações de fechar, a batida vem este tempo depois do começo.
const ANTES_DA_BATIDA: float = 0.12
const BATIDAS: int = 5
## Até onde se ouve abrir de pé e agachado (m).
const BARULHO: float = 6.0
const BARULHO_AGACHADO: float = 1.5
const ABERTURA: float = 1.65
const VIDRO: Material = preload("res://mundo/materiais/vidro_escuro.tres")

@export var largura: float = 1.08
@export var altura: float = 2.12
@export var material: Material
## Id do item que destranca. Vazio = porta comum.
@export var chave: StringName = &""

var aberta: bool = false
## Batidas que ainda aguenta antes de ceder.
var resiste: int = BATIDAS
## Tábuas pregadas pelo jogador, no meio do vão.
var tabuas: Tabuas
## Só se prega tábua em porta cuja memória alguém guarda.
var aceita_tabuas: bool = false
var _movendo: bool = false

var _folha: AnimatableBody3D
var _colisao: CollisionShape3D
var _passagem: NavigationLink3D


func _ready() -> void:
	add_to_group(&"portas")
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
	# Maçaneta, espelho, chapa contra batidas de maca e moldura do visor: uma malha só.
	var ferragem: SurfaceTool = SurfaceTool.new()
	ferragem.begin(Mesh.PRIMITIVE_TRIANGLES)
	for peca: Array in [
			[Vector3(largura - 0.11, 1.02, 0.0), Vector3(0.13, 0.025, 0.16)],
			[Vector3(largura - 0.07, 1.02, 0.0), Vector3(0.05, 0.2, 0.062)],
			[Vector3(largura * 0.5, 0.16, 0.0), Vector3(largura - 0.08, 0.24, 0.058)],
			[Vector3(largura - 0.24, 1.55, 0.0), Vector3(0.2, 0.62, 0.056)]]:
		PecaMalha.caixa(ferragem, peca[0] as Vector3, peca[1] as Vector3, 0.005)
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = ferragem.commit()
	malha.material_override = macaneta
	_folha.add_child(malha)
	PecaMalha.so_de_perto(malha, 24.0)
	_acrescentar(Vector3(0.15, 0.57, 0.06), Vector3(largura - 0.24, 1.55, 0.0), VIDRO)
	PecaMalha.so_de_perto(_folha.get_child(-1), 30.0)
	# Liga os dois lados no mapa por onde os zumbis andam.
	_passagem = NavigationLink3D.new()
	_passagem.start_position = Vector3(largura * 0.5, 0.0, -0.75)
	_passagem.end_position = Vector3(largura * 0.5, 0.0, 0.75)
	add_child(_passagem)
	tabuas = Tabuas.new(largura, altura)
	tabuas.position.x = largura * 0.5
	tabuas.mudou.connect(func(_valor: int) -> void: _atualizar_passagem())
	add_child(tabuas)
	_atualizar_passagem()


## Já começa escancarada, sem som. Usada ao recriar uma porta que ficou aberta.
func escancarar() -> void:
	aberta = true
	_folha.rotation.y = ABERTURA
	_atualizar_passagem()


## Volta a ser como estava num jogo salvo.
func refazer(estava_aberta: bool, com_chave: StringName) -> void:
	chave = com_chave
	if estava_aberta:
		escancarar()
	else:
		_atualizar_passagem()


## Fechada e parada: nada do outro lado pode ser visto.
func fechada() -> bool:
	return not aberta and not _movendo


func texto_acao(jogador: Jogador) -> StringName:
	if _movendo:
		return &""
	if tabuas.forca > 0:
		return &"ACAO_ARRANCAR_TABUAS"
	if chave != &"":
		return &"ACAO_DESTRANCAR" if jogador.inventario.tem(chave) else &"ACAO_TRANCADA"
	return &"ACAO_FECHAR_PORTA" if aberta else &"ACAO_ABRIR_PORTA"


func interagir(jogador: Jogador) -> void:
	if _movendo:
		return
	if tabuas.forca > 0:
		tabuas.arrancar(jogador)
		return
	if chave != &"":
		if not jogador.inventario.tem(chave):
			Sons.tocar_em(&"porta_trancada", ponto_foco())
			jogador.aviso.emit(&"AVISO_TRANCADA")
			return
		jogador.inventario.gastar(chave)
		chave = &""
		_atualizar_passagem()
		Sons.tocar_em(&"destranca", ponto_foco())
		jogador.aviso.emit(&"AVISO_DESTRANCOU")
	_mover(jogador, BARULHO_AGACHADO if jogador.agachado else BARULHO)


## Um zumbi do outro lado esmurra a porta até ela ceder. Trancada, aguenta.
func levar_batida(quem: Node3D) -> void:
	if not fechada() or tabuas.bater(quem):
		return
	Sons.tocar_em(&"batida_porta", ponto_foco())
	Barulho.fazer(ponto_foco() + Vector3.DOWN, 9.0, quem)
	var treme: Tween = create_tween()
	treme.tween_property(_folha, ^"rotation:y", 0.035, 0.04)
	treme.tween_property(_folha, ^"rotation:y", 0.0, 0.1)
	if chave != &"":
		return
	resiste -= 1
	if resiste <= 0:
		resiste = BATIDAS
		treme.kill()
		_mover(quem, 12.0)


## Outra pessoa abre a porta com a mão. Trancada, não abre.
func empurrar(quem: Node3D) -> void:
	if fechada() and chave == &"" and tabuas.forca == 0:
		_mover(quem, BARULHO)


func _atualizar_passagem() -> void:
	_passagem.enabled = chave == &""
	# Quem procura um caminho prefere dar a volta a quebrar tábuas.
	_passagem.enter_cost = tabuas.forca * 0.2 if tabuas != null else 0.0
	_passagem.navigation_layers = Zumbi.CAMINHO_LIVRE if aberta else 2


func _mover(quem: Node3D, barulho: float) -> void:
	_movendo = true
	aberta = not aberta
	_atualizar_passagem()
	var de_leve: bool = barulho < 3.0
	var dura: float = DURACAO_AGACHADO if de_leve else DURACAO
	var volume: float = -14.0 if de_leve else 0.0
	if aberta:
		Sons.tocar_em(&"porta_abre", ponto_foco(), volume)
	else:
		Sons.tocar_em(&"porta_range", global_position + Vector3.UP, volume - 7.0)
		get_tree().create_timer(dura - ANTES_DA_BATIDA, false, true).timeout.connect(
			Sons.tocar_em.bind(&"porta_fecha", ponto_foco(), volume))
	Barulho.fazer(ponto_foco() + Vector3.DOWN, barulho, quem)
	# Abre sempre para longe de quem empurra.
	var lado: float = 1.0 if to_local(quem.global_position).z > 0.0 else -1.0
	# Sem colisão durante o giro, para a folha não prender nem empurrar ninguém.
	_colisao.disabled = true
	var animacao: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animacao.tween_property(_folha, ^"rotation:y", ABERTURA * lado if aberta else 0.0, dura) \
		.set_trans(Tween.TRANS_SINE)
	await animacao.finished
	while _alguem_no_caminho():
		await get_tree().physics_frame
	_colisao.disabled = false
	_movendo = false


func _alguem_no_caminho() -> bool:
	for grupo: StringName in [&"jogador", &"zumbi"]:
		for no: Node in get_tree().get_nodes_in_group(grupo):
			if _no_caminho((no as Node3D).global_position):
				return true
	return false


func _no_caminho(ponto: Vector3) -> bool:
	var local: Vector3 = _folha.to_local(ponto)
	return (local.x > -0.35 and local.x < largura + 0.35 and absf(local.z) < 0.36
		and absf(local.y) < altura)


func _acrescentar(tamanho: Vector3, posicao: Vector3, acabamento: Material) -> void:
	_folha.add_child(PecaMalha.nova_caixa(tamanho, posicao, acabamento))
