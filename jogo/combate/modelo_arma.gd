class_name ModeloArma
extends Node3D
## Arma de fogo montada peça por peça: corpo, partes que se mexem e acessórios instalados.
##
## O espaço é o do modelo: +X é a ponta do cano, +Y é para cima, +Z é a direita.

const PENTE_CAI: float = 0.16
## O tambor gira em volta deste eixo ao abrir, e a cada tiro em volta do próprio meio.
const DOBRADICA: Vector3 = Vector3(0.03, 0.020, -0.012)
const EIXO_TAMBOR: Vector3 = Vector3(0.0, 0.043, 0.0)
const EIXO_CAO: Vector3 = Vector3(-0.014, 0.060, 0.0)
const EIXO_FERROLHO: Vector3 = Vector3(0.0, 0.0515, 0.0)
const NOMES: Dictionary[DadosPeca.Tipo, StringName] = {
	DadosPeca.Tipo.SILENCIADOR: &"parte_silenciador", DadosPeca.Tipo.MIRA: &"parte_mira_ponto",
	DadosPeca.Tipo.LANTERNA: &"parte_lanterna", DadosPeca.Tipo.CARREGADOR: &"parte_carregador_estendido",
	DadosPeca.Tipo.EMPUNHADURA: &"parte_empunhadura", DadosPeca.Tipo.LAMINA: &"parte_lamina_reforcada",
}
const CLARAO: Shader = preload("res://combate/clarao.gdshader")
const DURA_CLARAO: float = 0.045
const INCLINA_CARREGADOR: float = -0.20

var pilha: PilhaItem
var dados: DadosArmaFogo
var material: ShaderMaterial

## Até onde a coronha vai para trás.
var fundo: float = 0.0

var _partes: Dictionary[StringName, MeshInstance3D] = {}
var _pecas: Dictionary[DadosPeca.Tipo, MeshInstance3D] = {}
var _ponto: MeshInstance3D
var _instaladas: Array[PilhaItem] = []
var _perto: bool = false
var _clarao: MeshInstance3D


func _init(nova: PilhaItem, perto: bool) -> void:
	pilha = nova
	dados = nova.item.arma as DadosArmaFogo
	_perto = perto
	material = VisualItem.MATERIAL_ARMA.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"manchas", Feridas.MANCHAS)
	# O sangue de uma coronhada fica no cano.
	material.set_shader_parameter(&"cabo", dados.gatilho.x)
	if perto:
		material.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE)
	for nome: StringName in dados.partes:
		_partes[StringName(String(nome).get_slice("_", 2))] = _por(nome)
	fundo = _partes[&"corpo"].mesh.get_aabb().position.x
	_criar_clarao()
	montar()


## Mostra as peças instaladas agora.
func montar() -> void:
	if _instaladas == pilha.pecas and not _instaladas.is_empty():
		return
	_instaladas = pilha.pecas.duplicate()
	for velha: MeshInstance3D in _pecas.values():
		velha.queue_free()
	_pecas.clear()
	_ponto = null
	for instalada: PilhaItem in pilha.pecas:
		var tipo: DadosPeca.Tipo = instalada.item.peca.tipo
		var malha: MeshInstance3D = _por(NOMES[tipo])
		malha.position = dados.encaixes[tipo]
		if tipo == DadosPeca.Tipo.CARREGADOR:
			malha.rotation.z = INCLINA_CARREGADOR
		elif tipo == DadosPeca.Tipo.MIRA:
			_por_ponto(malha)
		_pecas[tipo] = malha
	if _partes.has(&"pente"):
		_partes[&"pente"].visible = not _pecas.has(DadosPeca.Tipo.CARREGADOR)


func mudou(nova: PilhaItem) -> bool:
	return nova != pilha


func _por(nome: StringName) -> MeshInstance3D:
	var malha: MeshInstance3D = VisualItem.criar_malha(nome)
	malha.set_surface_override_material(0, material)
	if _perto:
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		malha.extra_cull_margin = 4.0
		if malha.mesh.get_surface_count() > 1:
			var vidro: StandardMaterial3D = MaosPrimeiraPessoa.de_perto(VisualItem.VIDRO)
			vidro.albedo_color = Color(0.35, 0.45, 0.75, 0.10)
			malha.set_surface_override_material(1, vidro)
	add_child(malha)
	return malha


## Ponto vermelho projetado longe: sempre em cima do centro da tela quando a mira está alinhada.
func _por_ponto(mira: MeshInstance3D) -> void:
	_ponto = MeshInstance3D.new()
	var forma: QuadMesh = QuadMesh.new()
	forma.size = Vector2.ONE * 0.0021
	forma.orientation = PlaneMesh.FACE_X
	_ponto.mesh = forma
	var brilho: StandardMaterial3D = StandardMaterial3D.new()
	brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brilho.albedo_color = Color(1.0, 0.10, 0.05)
	brilho.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ponto.material_override = MaosPrimeiraPessoa.de_perto(brilho) if _perto else brilho
	_ponto.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ponto.extra_cull_margin = 4.0 if _perto else 0.0
	_ponto.position = Vector3(0.010, 0.0235, 0.0)
	mira.add_child(_ponto)


## Onde o olho se alinha: a mira de ferro ou, se houver, a de ponto vermelho.
func linha_de_mira() -> Vector3:
	if pilha.peca(DadosPeca.Tipo.MIRA) != null:
		return dados.encaixes[DadosPeca.Tipo.MIRA] + Vector3(-0.022, 0.0235, 0.0)
	return dados.mira


## Ponta do cano, contando o silenciador.
func boca() -> Vector3:
	return dados.boca + (Vector3(0.125, 0.0, 0.0) if pilha.peca(DadosPeca.Tipo.SILENCIADOR) != null else Vector3.ZERO)


## Põe cada parte no lugar conforme o que a arma está fazendo.
func animar(acao: PoseArmaFogo) -> void:
	match dados.familia:
		DadosArmaFogo.Familia.PISTOLA:
			_partes[&"ferrolho"].position.x = -0.034 * acao.ferrolho
			var pente: MeshInstance3D = _pecas.get(DadosPeca.Tipo.CARREGADOR, _partes[&"pente"])
			var base: Vector3 = dados.encaixes[DadosPeca.Tipo.CARREGADOR] if _pecas.has(DadosPeca.Tipo.CARREGADOR) else Vector3.ZERO
			var desce: Vector3 = Vector3(-0.20, -0.98, 0.0) * PENTE_CAI * acao.pente
			pente.position = base + desce
			pente.visible = acao.pente < 0.99
		DadosArmaFogo.Familia.REVOLVER:
			var abre: Transform3D = _em_volta(DOBRADICA, Basis(Vector3.RIGHT, -1.45 * acao.tambor))
			_partes[&"tambor"].transform = abre * _em_volta(EIXO_TAMBOR, Basis(Vector3.RIGHT, acao.volta_do_tambor))
			_partes[&"cao"].transform = _em_volta(EIXO_CAO, Basis(Vector3.BACK, 0.75 * acao.cao))
		DadosArmaFogo.Familia.BOMBA:
			_partes[&"bomba"].position.x = -0.080 * acao.ferrolho
			if _pecas.has(DadosPeca.Tipo.EMPUNHADURA):
				_pecas[DadosPeca.Tipo.EMPUNHADURA].position.x = dados.encaixes[DadosPeca.Tipo.EMPUNHADURA].x - 0.080 * acao.ferrolho
		DadosArmaFogo.Familia.FERROLHO:
			_partes[&"ferrolho"].transform = Transform3D(Basis.IDENTITY, Vector3(-0.085 * acao.ferrolho, 0.0, 0.0)) * _em_volta(
				EIXO_FERROLHO, Basis(Vector3.RIGHT, -1.15 * acao.alavanca))
	if _ponto != null:
		_ponto.visible = acao.mirando > 0.6 or not _perto


## A lente da lanterna brilha; a luz de verdade sai da câmera (combate/lanterna.gd).
func iluminar(acesa: bool) -> void:
	var peca: MeshInstance3D = _pecas.get(DadosPeca.Tipo.LANTERNA)
	if peca == null:
		return
	if peca.get_child_count() == 0:
		var lente: MeshInstance3D = MeshInstance3D.new()
		var disco: CylinderMesh = CylinderMesh.new()
		disco.top_radius = 0.0118
		disco.bottom_radius = 0.0118
		disco.height = 0.001
		disco.radial_segments = 14
		disco.rings = 1
		lente.mesh = disco
		var brilho: StandardMaterial3D = StandardMaterial3D.new()
		brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		brilho.albedo_color = Color(1.0, 0.97, 0.88)
		lente.material_override = MaosPrimeiraPessoa.de_perto(brilho) if _perto else brilho
		lente.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lente.position.x = 0.0335
		lente.rotation.z = PI * 0.5
		peca.add_child(lente)
	(peca.get_child(0) as Node3D).visible = acesa


func _criar_clarao() -> void:
	_clarao = MeshInstance3D.new()
	var folha: QuadMesh = QuadMesh.new()
	folha.size = Vector2.ONE * (0.20 if dados.chumbos == 1 else 0.30)
	folha.orientation = PlaneMesh.FACE_X
	_clarao.mesh = folha
	var fogo: ShaderMaterial = ShaderMaterial.new()
	fogo.shader = CLARAO
	fogo.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE if _perto else 0.0)
	_clarao.material_override = fogo
	_clarao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clarao.extra_cull_margin = 4.0
	_clarao.visible = false
	add_child(_clarao)


## Fogo na ponta do cano logo depois do tiro. O silenciador esconde.
func disparar(desde: float) -> void:
	var acende: bool = desde < DURA_CLARAO and pilha.peca(DadosPeca.Tipo.SILENCIADOR) == null
	if acende and not _clarao.visible:
		(_clarao.material_override as ShaderMaterial).set_shader_parameter(&"sorte", randf() * TAU)
		_clarao.position = boca() + Vector3(0.03, 0.0, 0.0)
	_clarao.visible = acende


func molhar(quanto: float) -> void:
	material.set_shader_parameter(&"molhado", quanto)


func sujar(quanto: float) -> void:
	material.set_shader_parameter(&"sangue", quanto * 0.6)


static func _em_volta(ponto: Vector3, giro: Basis) -> Transform3D:
	return Transform3D(giro, ponto - giro * ponto)
