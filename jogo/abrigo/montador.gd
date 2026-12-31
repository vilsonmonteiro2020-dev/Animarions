class_name Montador
extends Node3D
## Escolher onde vai um móvel, ou em que porta ou janela vão as tábuas, vendo antes como fica.

signal comecou(dados: DadosMovel)
signal terminou
## O texto que explica por que ali não dá, ou vazio se dá.
signal motivo_mudou(chave: StringName)

const ALCANCE: float = 3.0
const PERTO: float = 1.1
const DO_VAO: float = 3.2
## Passo do botão de girar.
const GIRO: float = PI / 4.0
const LIVRE_DA_PORTA: float = 1.15
const BARULHO: float = 11.0
const PODE: Color = Color(0.35, 0.95, 0.45, 0.42)
const NAO_PODE: Color = Color(1.0, 0.28, 0.2, 0.42)

var abrigo: Abrigo
var jogador: Jogador
var dados: DadosMovel
## Vazio = pode ser aqui.
var motivo: StringName = &""

var _ensaio: Node3D
var _tinta: StandardMaterial3D
var _giro: float = 0.0
var _vao: Tabuas
var _abriu: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_tinta = StandardMaterial3D.new()
	_tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func ativo() -> bool:
	return dados != null


func comecar(qual: DadosMovel) -> void:
	cancelar()
	dados = qual
	_giro = 0.0
	_abriu = Engine.get_physics_frames()
	_ensaio = _criar_ensaio()
	jogador.construindo = true
	jogador.detector.procurar()
	comecou.emit(dados)
	_procurar_lugar()


func cancelar() -> void:
	if dados == null:
		return
	dados = null
	_vao = null
	_ensaio.queue_free()
	_ensaio = null
	jogador.construindo = false
	jogador.detector.procurar()
	terminou.emit()


func girar() -> void:
	_giro += GIRO


## O modelo de verdade, sem colisão nem uso, pintado de verde ou vermelho.
func _criar_ensaio() -> Node3D:
	var no: Node3D = Abrigo.modelo(dados) if dados.tipo != DadosMovel.Tipo.TABUAS else Node3D.new()
	add_child(no)
	if no is Interagivel:
		no.remove_from_group(&"interagivel")
	_despir(no)
	return no


func _despir(no: Node3D) -> void:
	for corpo: Node in no.find_children("*", "CollisionObject3D", true, false):
		(corpo as CollisionObject3D).collision_layer = 0
	for malha: Node in no.find_children("*", "MeshInstance3D", true, false):
		(malha as MeshInstance3D).material_override = _tinta
		(malha as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(_delta: float) -> void:
	if dados == null:
		return
	if jogador.bloqueado or jogador.agarrao.ativo() or jogador.dirigindo != null or jogador.sobrevivencia.morto():
		cancelar()
		return
	_procurar_lugar()
	# O toque que abriu o ensaio não pode servir também para confirmar.
	if Engine.get_physics_frames() - _abriu < 4:
		return
	if Input.is_action_just_pressed(&"interagir"):
		confirmar()
	elif Input.is_action_just_pressed(&"recarregar"):
		girar()
	elif Input.is_action_just_pressed(&"trocar_arma"):
		cancelar()


func confirmar() -> void:
	if dados == null:
		return
	if motivo != &"":
		jogador.aviso.emit(motivo)
		return
	jogador.inventario.consumir_tudo(dados.custo)
	Sons.tocar(&"conserto", -2.0)
	Barulho.fazer(jogador.global_position, BARULHO, jogador)
	jogador.pegou.emit(_ensaio.global_position + Vector3.UP * 0.8)
	Entrada.vibrar(60, 0.5)
	if _vao != null:
		_vao.pregar(_lado_do_jogador())
		abrigo.mudou.emit()
		# Quem prega uma janela costuma pregar a outra.
		if jogador.inventario.tem_tudo(dados.custo):
			return
	else:
		abrigo.montar(dados, _ensaio.global_transform)
	cancelar()


func _procurar_lugar() -> void:
	var antes: StringName = motivo
	motivo = _achar_vao() if dados.tipo == DadosMovel.Tipo.TABUAS else _achar_chao()
	if motivo == &"" and not jogador.inventario.tem_tudo(dados.custo):
		motivo = &"MONTAR_SEM_MATERIAL"
	_tinta.albedo_color = PODE if motivo == &"" else NAO_PODE
	if motivo != antes:
		motivo_mudou.emit(motivo)


# --- Móveis ------------------------------------------------------------------

func _achar_chao() -> StringName:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var olhos: Vector3 = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	var frente: Vector3 = Basis(Vector3.UP, jogador.camera.guinada) * Vector3.FORWARD
	# Olhar para baixo traz o móvel para perto.
	var longe: float = lerpf(ALCANCE, PERTO + dados.tamanho.z * 0.5, clampf(-jogador.camera.inclinacao / 0.9, 0.0, 1.0))
	var reto: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(olhos, olhos + frente * longe, 1))
	if not reto.is_empty():
		longe = maxf(olhos.distance_to(reto[&"position"] as Vector3) - dados.tamanho.z * 0.5 - 0.04, 0.6)
	var alto: Vector3 = olhos + frente * longe
	var chao: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(alto, alto + Vector3.DOWN * 3.2, 1))
	var lugar: Vector3 = chao[&"position"] if not chao.is_empty() else jogador.global_position + frente * longe
	_ensaio.global_transform = Transform3D(Basis(Vector3.UP, _alinhar(lugar) + _giro), lugar)
	if chao.is_empty() or (chao[&"normal"] as Vector3).y < 0.97:
		return &"MONTAR_CHAO_TORTO"
	var coberto: bool = abrigo.carregador.coberto(lugar)
	if dados.debaixo_de_teto and not coberto:
		return &"MONTAR_PRECISA_TETO"
	if not dados.debaixo_de_teto and coberto:
		return &"MONTAR_PRECISA_CEU"
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(dados.tamanho.x, dados.tamanho.y - 0.12, dados.tamanho.z)
	var cabe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	cabe.shape = caixa
	cabe.transform = _ensaio.global_transform.translated_local(Vector3.UP * (dados.tamanho.y * 0.5 + 0.07))
	# Mundo, jogador, zumbis, pessoas e carros.
	cabe.collision_mask = 1 | 2 | 4 | 8 | 16
	if not espaco.intersect_shape(cabe, 1).is_empty():
		return &"MONTAR_SEM_ESPACO"
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		var porta: Porta = no
		var meio: Vector3 = porta.to_global(Vector3(porta.largura * 0.5, 0.0, 0.0))
		var ate: Vector3 = _ensaio.to_local(meio)
		var fora: Vector2 = Vector2(maxf(absf(ate.x) - dados.tamanho.x * 0.5, 0.0), maxf(absf(ate.z) - dados.tamanho.z * 0.5, 0.0))
		if absf(ate.y) < 1.5 and fora.length() < LIVRE_DA_PORTA * 0.75:
			return &"MONTAR_NA_PORTA"
	return &""


## De frente para o jogador, no esquadro da casa.
func _alinhar(lugar: Vector3) -> float:
	var predio: Array = abrigo.carregador.predio_em(lugar)
	if predio.is_empty():
		return jogador.camera.guinada
	var base: float = (predio[1] as Transform3D).basis.get_euler().y
	return base + snappedf(angle_difference(base, jogador.camera.guinada), PI / 2.0)


# --- Tábuas ------------------------------------------------------------------

func _lado_do_jogador() -> float:
	return 1.0 if _vao.to_local(jogador.global_position).z >= 0.0 else -1.0


## A porta ou janela mais no centro da vista.
func _achar_vao() -> StringName:
	var melhor: Tabuas = null
	var menor: float = 0.85
	var olhos: Vector3 = jogador.global_position + Vector3.UP * jogador.altura_dos_olhos()
	var vaos: Array[Tabuas] = []
	var aberta: bool = false
	for no: Node in get_tree().get_nodes_in_group(&"portas"):
		if (no as Porta).aceita_tabuas:
			vaos.append((no as Porta).tabuas)
	for no: Node in get_tree().get_nodes_in_group(&"janelas"):
		vaos.append((no as Janela).tabuas)
	for vao: Tabuas in vaos:
		var ate: Vector3 = vao.global_position + Vector3.UP * vao.alto * 0.5 - olhos
		if Vector2(ate.x, ate.z).length() > DO_VAO or absf(ate.y) > 1.6:
			continue
		var lado: float = absf(angle_difference(jogador.camera.guinada, atan2(-ate.x, -ate.z)))
		if lado < menor:
			menor = lado
			melhor = vao
			aberta = vao.get_parent() is Porta and not (vao.get_parent() as Porta).fechada()
	if melhor != _vao:
		_vao = melhor
		for antigo: Node in _ensaio.get_children():
			antigo.queue_free()
		if _vao != null:
			var amostra: Tabuas = Tabuas.new(_vao.largura, _vao.alto)
			_ensaio.add_child(amostra)
			amostra.por(int(dados.resistencia * (_vao.lado if _vao.forca > 0 else _lado_do_jogador())))
			_despir(_ensaio)
	if _vao == null:
		return &"MONTAR_SEM_VAO"
	_ensaio.global_transform = _vao.global_transform
	if aberta:
		return &"MONTAR_PORTA_ABERTA"
	var velha: Janela = _vao.get_parent() as Janela
	if not _vao.aceita_mais() or (velha != null and velha.pregada and not velha.aberta):
		return &"MONTAR_JA_FIRME"
	return &""
