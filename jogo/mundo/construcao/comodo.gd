class_name Comodo
extends Node3D
## Junta, ao carregar, os blocos deste cômodo que têm o mesmo material.
##
## No editor cada bloco continua separado e editável; no jogo, dezenas de
## objetos viram poucos, o que alivia muito o celular. A colisão não muda.

const FORMA_SOMBRA: Shader = preload("res://mundo/construcao/sombra_contato.gdshader")
const FOLGA_SOMBRA: float = 0.22
const ALTURA_MAXIMA_SOMBRA: float = 0.9

## Área ocupada (x, z). Sem área, o cômodo nunca é escondido.
@export var area: Rect2 = Rect2()
## Portas que dão para este cômodo. Todas fechadas = dá para esconder o que há dentro.
@export var portas: Array[NodePath] = []

var _conteudo: Array[Node3D] = []
var _mostrando: bool = true


func _ready() -> void:
	var estrutura: Dictionary[Material, Array] = {}
	var moveis: Dictionary[Material, Array] = {}
	var sombra: SurfaceTool = SurfaceTool.new()
	sombra.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tem_sombra: bool = false
	for filho: Node in get_children():
		if filho is Bloco:
			var bloco: Bloco = filho
			var grupo: Dictionary[Material, Array] = estrutura if bloco.estrutural else moveis
			grupo.get_or_add(bloco.material, []).append(bloco)
			if bloco.solido and not bloco.estrutural and bloco.tamanho.y > 0.02:
				tem_sombra = _sombrear(sombra, bloco.transform, bloco.tamanho) or tem_sombra
		elif filho is Recipiente:
			var movel: Recipiente = filho
			tem_sombra = _sombrear(sombra, movel.transform, movel.tamanho) or tem_sombra
		# A porta também é vista do outro lado, então fica sempre.
		if filho is Node3D and not filho is Bloco and not filho is Porta:
			_conteudo.append(filho)
	for material: Material in estrutura:
		_juntar(material, estrutura[material])
	for material: Material in moveis:
		_conteudo.append(_juntar(material, moveis[material]))
	if tem_sombra:
		var malha: MeshInstance3D = MeshInstance3D.new()
		malha.mesh = sombra.commit()
		var tinta: ShaderMaterial = ShaderMaterial.new()
		tinta.shader = FORMA_SOMBRA
		malha.material_override = tinta
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(malha)
		_conteudo.append(malha)


## Esconde móveis e luzes, mas não as paredes, que os vizinhos também usam.
func mostrar(ligado: bool) -> void:
	if ligado == _mostrando:
		return
	_mostrando = ligado
	for no: Node3D in _conteudo:
		if is_instance_valid(no):
			no.visible = ligado


func mostrando() -> bool:
	return _mostrando


func contem(ponto: Vector3) -> bool:
	var local: Vector3 = to_local(ponto)
	return area.grow(0.15).has_point(Vector2(local.x, local.z))


func alguma_porta_aberta() -> bool:
	for caminho: NodePath in portas:
		if not (get_node(caminho) as Porta).fechada():
			return true
	return false


func _juntar(material: Material, blocos: Array) -> MeshInstance3D:
	var construtor: SurfaceTool = SurfaceTool.new()
	for bloco: Bloco in blocos:
		construtor.append_from(bloco.malha_visual().mesh, 0, bloco.transform)
		bloco.malha_visual().queue_free()
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = construtor.commit()
	malha.material_override = material
	add_child(malha)
	return malha


## Retângulo escuro que some nas bordas. Quanto mais alto o objeto, mais fraco.
func _sombrear(construtor: SurfaceTool, onde: Transform3D, tamanho: Vector3) -> bool:
	var altura: float = onde.origin.y
	if altura < -0.05 or altura > ALTURA_MAXIMA_SOMBRA:
		return false
	var forca: float = 0.85 * (1.0 - altura / ALTURA_MAXIMA_SOMBRA)
	var dentro: Vector2 = Vector2(maxf(tamanho.x * 0.5 - 0.05, 0.0), maxf(tamanho.z * 0.5 - 0.05, 0.0))
	var fora: Vector2 = Vector2(tamanho.x, tamanho.z) * 0.5 + Vector2.ONE * FOLGA_SOMBRA
	var colunas: Array[float] = [-fora.x, -dentro.x, dentro.x, fora.x]
	var linhas: Array[float] = [-fora.y, -dentro.y, dentro.y, fora.y]
	for i: int in 3:
		for j: int in 3:
			for canto: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
					Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var coluna: int = i + canto.x
				var linha: int = j + canto.y
				var cheio: bool = coluna in [1, 2] and linha in [1, 2]
				var ponto: Vector3 = onde * Vector3(colunas[coluna], 0.0, linhas[linha])
				ponto.y = 0.012
				construtor.set_color(Color(0, 0, 0, forca if cheio else 0.0))
				construtor.add_vertex(ponto)
	return true
