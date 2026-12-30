class_name LuzesDaRua
extends Node3D
## Os poucos postes que ainda acendem à noite, com bateria solar própria.
##
## O clarão e a mancha no chão são desenhados em todos eles; luz de verdade, só nos mais próximos.

const TINTA: ShaderMaterial = preload("res://mundo/cidade/materiais/clarao_poste.tres")
## Quantas luzes de verdade, por qualidade.
const QUANTAS: Array[int] = [2, 4, 6]
## Um em cada tantos ainda funciona.
const UM_EM: int = 2
## A lâmpada, a partir do pé do poste.
const LAMPADA: Vector3 = Vector3(0.0, 8.7, 2.65)
const ALCANCE: float = 55.0
const RAIO: float = 15.0
const ENERGIA: float = 6.0
const COR: Color = Color(1.0, 0.74, 0.45)
const INTERVALO: float = 0.3

static var _malha: ArrayMesh

## De 0 (dia) a 1 (noite fechada).
var noite: float = 0.0

var _luzes: Array[OmniLight3D] = []
var _espera: float = 0.0


func _ready() -> void:
	add_to_group(&"luzes_da_rua")
	for vez: int in QUANTAS[-1]:
		var luz: OmniLight3D = OmniLight3D.new()
		luz.light_color = COR
		luz.omni_range = RAIO
		luz.omni_attenuation = 1.0
		luz.light_energy = 0.0
		luz.visible = false
		add_child(luz)
		_luzes.append(luz)


func _process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0:
		_espera = INTERVALO
		arrumar(get_viewport().get_camera_3d())


func acender(quanto: float) -> void:
	noite = quanto
	# De dia os clarões nem vão para a placa de vídeo. Quadras novas nascem apagadas até a próxima conta.
	get_tree().set_group(&"clarao", &"visible", noite > 0.05)


## Os postes acesos de uma quadra, a partir do canto dela.
static func acesos(planta: PlantaCidade.Quarteirao) -> Array[Transform3D]:
	var lista: Array[Transform3D] = []
	for poste: Transform3D in planta.enfeites.get("poste_rua", []):
		var onde: Vector3i = Vector3i(poste.origin + PlantaCidade.origem(planta.casa))
		if absi(hash(onde)) % UM_EM == 0:
			lista.append(poste)
	return lista


## Clarão da lâmpada, feixe e mancha no chão, para um MultiMesh por quadra.
static func malha() -> ArrayMesh:
	if _malha == null:
		var lapis: SurfaceTool = SurfaceTool.new()
		lapis.begin(Mesh.PRIMITIVE_TRIANGLES)
		# COLOR.r: 0 mancha no chão, 1 clarão que olha para a câmera, 0.5 feixe em cruz.
		_quadro(lapis, 0.0, [Vector3(-7.0, 0.075, -4.4), Vector3(7.0, 0.075, -4.4), Vector3(7.0, 0.075, 9.6), Vector3(-7.0, 0.075, 9.6)])
		_quadro(lapis, 1.0, [LAMPADA, LAMPADA, LAMPADA, LAMPADA])
		for giro: float in [0.0, PI * 0.5]:
			var lado: Vector3 = Vector3(cos(giro), 0.0, sin(giro))
			_quadro(lapis, 0.5, [LAMPADA - lado * 0.3, LAMPADA + lado * 0.3,
				Vector3(0.0, 0.1, LAMPADA.z) + lado * 3.6, Vector3(0.0, 0.1, LAMPADA.z) - lado * 3.6])
		_malha = lapis.commit()
		_malha.surface_set_material(0, TINTA)
	return _malha


static func _quadro(lapis: SurfaceTool, tipo: float, cantos: Array[Vector3]) -> void:
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for indice: int in [0, 1, 2, 0, 2, 3]:
		lapis.set_color(Color(tipo, 0.0, 0.0))
		lapis.set_uv(uvs[indice])
		lapis.set_normal(Vector3.UP)
		lapis.add_vertex(cantos[indice])


func arrumar(camera: Camera3D) -> void:
	var limite: int = QUANTAS[clampi(Configuracoes.obter_int(&"qualidade"), 0, QUANTAS.size() - 1)] if Configuracoes.obter_bool(&"luz_dinamica") else 0
	var perto: Array[Vector3] = []
	if camera != null and noite > 0.05 and is_visible_in_tree():
		var aqui: Vector3 = camera.global_position
		var casa: Vector2i = PlantaCidade.casa_de(aqui)
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				if not PlantaCidade.dentro(casa + Vector2i(x, z)):
					continue
				for poste: Transform3D in acesos(PlantaCidade.montar(casa + Vector2i(x, z))):
					var ponto: Vector3 = PlantaCidade.origem(casa + Vector2i(x, z)) + poste * LAMPADA
					if ponto.distance_squared_to(aqui) < ALCANCE * ALCANCE:
						perto.append(ponto)
		perto.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return a.distance_squared_to(aqui) < b.distance_squared_to(aqui))
	for vez: int in _luzes.size():
		var luz: OmniLight3D = _luzes[vez]
		luz.visible = vez < mini(limite, perto.size())
		if luz.visible:
			luz.global_position = perto[vez] + Vector3.DOWN * 1.2
			# Some aos poucos com a distância, para ninguém ver a luz trocar de poste.
			luz.light_energy = ENERGIA * noite * smoothstep(ALCANCE, ALCANCE * 0.55, perto[vez].distance_to(camera.global_position))


## Quanto os postes acesos clareiam um ponto: embaixo deles o jogador aparece mais.
func clareia(ponto: Vector3) -> float:
	var soma: float = 0.0
	for luz: OmniLight3D in _luzes:
		if luz.visible:
			soma += maxf(1.0 - luz.global_position.distance_to(ponto) / RAIO, 0.0) * noite
	return minf(soma, 0.6)
