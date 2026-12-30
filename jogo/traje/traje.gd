class_name Traje
extends RefCounted
## Peças de proteção vestidas em um corpo com o esqueleto do protagonista.
##
## Malhas de ferramentas/gerar_traje.py. O corpo inteiro veste tudo; em primeira pessoa, só o que
## cobre braços e mãos. Chuva, sangue e estrago aparecem em cada peça.

const CENA: String = "res://traje/modelos/traje.glb"
const MATERIAIS: String = "res://traje/materiais/%s.tres"
const PARTES: Array[DadosItem.Lugar] = [DadosItem.Lugar.CABECA, DadosItem.Lugar.PESCOCO, DadosItem.Lugar.TRONCO,
	DadosItem.Lugar.BRACOS, DadosItem.Lugar.MAOS, DadosItem.Lugar.PERNAS]
## Peças rígidas presas a um osso: modelo, osso, lugar e tamanho medidos no corpo.
const RIGIDAS: Dictionary[StringName, Array] = {
	&"colete_tatico": ["colete_tatico", "peito", Armadura.COLETE, Vector3.ONE],
}
const TOM: Color = Color(0.20, 0.21, 0.20)
## Cobrem o cotovelo: a manga dobrada da camisa apareceria por fora.
const SEM_MANGA: Array[StringName] = [&"jaqueta_couro", &"protetor_braco"]
## Até onde a manga da camisa fica, do ombro (0) ao cotovelo (1): com protetor e com jaqueta.
const FIM_DA_MANGA: Array[float] = [0.86, 0.30]
const FIM_DO_PEITO: float = 1.42
## Partes que a primeira pessoa não mostra.
const SO_NO_CORPO: Array[DadosItem.Lugar] = [DadosItem.Lugar.CABECA, DadosItem.Lugar.PESCOCO, DadosItem.Lugar.PERNAS]


class Peca:
	var id: StringName = &""
	var nos: Array[Node3D] = []
	var materiais: Array[ShaderMaterial] = []
	var estrago: float = -1.0


static var _moldes: Dictionary[StringName, Mesh] = {}
static var _pele: Skin
## Daqui para a ponta do braço (1 é o pulso) a luva cobre a pele.
const COMECO_DA_LUVA: float = 0.95

static var _camisas_cortadas: Dictionary[bool, ArrayMesh] = {}

var _ossos: EsqueletoHumano
var _perto: bool
var _pecas: Dictionary[DadosItem.Lugar, Peca] = {}
var _camisa: MeshInstance3D
var _camisa_inteira: Mesh
var _bracos: MeshInstance3D
var _bracos_inteiros: Mesh
var _bracos_sem_maos: ArrayMesh
var _molhado: float = 0.0
var _sangue: float = 0.0


## camisa: malha da roupa de baixo, para encurtar a manga; null na primeira pessoa.
func _init(ossos: EsqueletoHumano, bracos: MeshInstance3D, camisa: MeshInstance3D = null, perto: bool = false) -> void:
	_ossos = ossos
	_perto = perto
	_camisa = camisa
	_bracos = bracos
	_bracos_inteiros = bracos.mesh
	if camisa != null:
		_camisa_inteira = camisa.mesh
	for lugar: DadosItem.Lugar in PARTES:
		_pecas[lugar] = Peca.new()


## Confere o que está vestido e troca só o que mudou. Devolve se alguma peça foi trocada.
func atualizar(inventario: Inventario, molhado: float, sangue: float = 0.0) -> bool:
	var trocou: bool = false
	var pintar: bool = absf(molhado - _molhado) > 0.02 or absf(sangue - _sangue) > 0.02
	if pintar:
		_molhado = molhado
		_sangue = sangue
	for lugar: DadosItem.Lugar in PARTES:
		var pilha: PilhaItem = inventario.equipados.get(lugar)
		var peca: Peca = _pecas[lugar]
		var id: StringName = pilha.item.id if pilha != null else &""
		if id != peca.id:
			trocou = true
			for no: Node3D in peca.nos:
				no.queue_free()
			peca.nos.clear()
			peca.materiais.clear()
			peca.id = id
			peca.estrago = -1.0
			if id != &"" and not (_perto and lugar in SO_NO_CORPO):
				_vestir(peca)
		var estrago: float = 1.0 - pilha.durabilidade / 100.0 if pilha != null else 0.0
		if pintar or estrago != peca.estrago:
			peca.estrago = estrago
			for material: ShaderMaterial in peca.materiais:
				material.set_shader_parameter(&"molhado", _molhado)
				material.set_shader_parameter(&"estrago", estrago)
				material.set_shader_parameter(&"sangue", _sangue)
				material.set_shader_parameter(&"desgaste", 0.4 + estrago)
	if trocou and _camisa != null:
		_camisa.mesh = sem_mangas(_camisa_inteira, _ossos.esqueleto, veste(DadosItem.Lugar.TRONCO) == &"jaqueta_couro") if cobre_cotovelo() else _camisa_inteira
	if trocou:
		_bracos.mesh = _bracos_inteiros if veste(DadosItem.Lugar.MAOS) == &"" else _sem_maos()
	return trocou


func veste(lugar: DadosItem.Lugar) -> StringName:
	return _pecas[lugar].id


func cobre_cotovelo() -> bool:
	return _pecas.values().any(func(peca: Peca) -> bool: return peca.id in SEM_MANGA)


func malhas() -> Array[MeshInstance3D]:
	var todas: Array[MeshInstance3D] = []
	for peca: Peca in _pecas.values():
		for no: Node3D in peca.nos:
			if no is MeshInstance3D:
				todas.append(no as MeshInstance3D)
			for filho: Node in no.find_children("*", "MeshInstance3D", true, false):
				todas.append(filho as MeshInstance3D)
	return todas


func _vestir(peca: Peca) -> void:
	if RIGIDAS.has(peca.id):
		if not _perto:
			var ajuste: Array = RIGIDAS[peca.id]
			var preso: Node3D = Armadura.prender(_ossos, ajuste[0] as String, ajuste[1] as String,
				ajuste[2] as Vector3, ajuste[3] as Vector3, TOM)
			peca.nos.append(preso)
			for malha: MeshInstance3D in preso.find_children("*", "MeshInstance3D", true, false):
				peca.materiais.append(malha.material_override as ShaderMaterial)
		return
	_carregar()
	for nome: StringName in [peca.id, StringName(peca.id + "_manga")]:
		if not _moldes.has(nome) or (_perto and nome == &"jaqueta_couro"):
			continue
		var malha: MeshInstance3D = MeshInstance3D.new()
		malha.mesh = _moldes[nome]
		malha.skin = _pele
		for i: int in malha.mesh.get_surface_count():
			var material: ShaderMaterial = material_de(malha.mesh, i).duplicate() as ShaderMaterial
			material.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE if _perto else 0.0)
			malha.set_surface_override_material(i, material)
			peca.materiais.append(material)
		if _perto:
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			malha.extra_cull_margin = 4.0
		_ossos.esqueleto.add_child(malha)
		malha.skeleton = ^".."
		peca.nos.append(malha)


## O nome da superfície no arquivo diz de que ela é feita.
static func material_de(malha: Mesh, superficie: int) -> ShaderMaterial:
	return load(MATERIAIS % malha.surface_get_material(superficie).resource_name)


static func _carregar() -> void:
	if not _moldes.is_empty():
		return
	var cena: Node = (load(CENA) as PackedScene).instantiate()
	for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
		_moldes[no.name] = (no as MeshInstance3D).mesh
		_pele = (no as MeshInstance3D).skin
	cena.free()


## Com luva a pele da mão não é desenhada: nos dedos dobrados ela furava o couro.
func _sem_maos() -> ArrayMesh:
	if _bracos_sem_maos != null:
		return _bracos_sem_maos
	var partes: Array = _bracos_inteiros.surface_get_arrays(0)
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var fora: PackedByteArray = []
	fora.resize(pontos.size())
	for l: String in EsqueletoHumano.LADOS:
		var cotovelo: Vector3 = _ossos.esqueleto.get_bone_global_rest(_ossos.osso("antebraco_" + l)).origin
		var braco: Vector3 = _ossos.esqueleto.get_bone_global_rest(_ossos.osso("mao_" + l)).origin - cotovelo
		for i: int in pontos.size():
			if signf(pontos[i].x) == signf(cotovelo.x) and (pontos[i] - cotovelo).dot(braco) / braco.length_squared() > COMECO_DA_LUVA:
				fora[i] = 1
	_bracos_sem_maos = _sem_pontos(partes, fora)
	return _bracos_sem_maos


## A mesma camisa sem o que a peça de cima cobre: a ponta da manga ou, com jaqueta, também o colarinho.
static func sem_mangas(inteira: Mesh, esqueleto: Skeleton3D, com_jaqueta: bool) -> ArrayMesh:
	if _camisas_cortadas.has(com_jaqueta):
		return _camisas_cortadas[com_jaqueta]
	var partes: Array = inteira.surface_get_arrays(0)
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var fora: PackedByteArray = []
	fora.resize(pontos.size())
	for l: String in EsqueletoHumano.LADOS:
		var ombro: Vector3 = esqueleto.get_bone_global_rest(esqueleto.find_bone("braco_" + l)).origin
		var braco: Vector3 = esqueleto.get_bone_global_rest(esqueleto.find_bone("antebraco_" + l)).origin - ombro
		for i: int in pontos.size():
			var parte: float = (pontos[i] - ombro).dot(braco) / braco.length_squared()
			if parte > FIM_DA_MANGA[int(com_jaqueta)] and parte < 1.7 and (pontos[i] - ombro - braco * parte).length() < 0.13:
				fora[i] = 1
	# A gola em pé toma o lugar do colarinho; no meio do peito fica a camiseta de baixo.
	for i: int in pontos.size():
		if com_jaqueta and pontos[i].y > FIM_DO_PEITO and not (absf(pontos[i].x) < 0.06 and pontos[i].z < -0.04):
			fora[i] = 1
	_camisas_cortadas[com_jaqueta] = _sem_pontos(partes, fora)
	return _camisas_cortadas[com_jaqueta]


static func _sem_pontos(partes: Array, fora: PackedByteArray) -> ArrayMesh:
	var ficam: PackedInt32Array = []
	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
	for i: int in range(0, indices.size(), 3):
		if fora[indices[i]] + fora[indices[i + 1]] + fora[indices[i + 2]] < 2:
			ficam.append_array([indices[i], indices[i + 1], indices[i + 2]])
	partes[Mesh.ARRAY_INDEX] = ficam
	var cortada: ArrayMesh = ArrayMesh.new()
	cortada.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
	return cortada
