class_name ArmaNaMao
extends BoneAttachment3D
## Mostra a arma equipada presa à mão direita, no corpo ou na primeira pessoa.

var _ossos: EsqueletoHumano
var _item: DadosItem
var _malha: MeshInstance3D
var _perto: bool
var _material: ShaderMaterial


func iniciar(ossos: EsqueletoHumano, perto: bool = false) -> void:
	_ossos = ossos
	_perto = perto
	ossos.esqueleto.add_child(self)
	bone_name = "mao_R"


func molhar(quanto: float) -> void:
	if _malha != null:
		_material.set_shader_parameter(&"molhado", quanto)


func sujar(quanto: float) -> void:
	if _malha != null:
		_material.set_shader_parameter(&"sangue", quanto)


func mostrar(item: DadosItem) -> void:
	if item == _item:
		return
	_item = item
	if _malha != null:
		_malha.queue_free()
		_malha = null
	if item == null or item.arma == null:
		return
	_malha = VisualItem.criar(item)
	_material = VisualItem.MATERIAL.duplicate() as ShaderMaterial
	_malha.set_surface_override_material(0, _material)
	_material.set_shader_parameter(&"manchas", Feridas.MANCHAS)
	_material.set_shader_parameter(&"cabo", item.arma.cabo)
	if _perto:
		_material.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE)
		_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_malha.extra_cull_margin = 4.0
	add_child(_malha)
	# O cabo passa pelo meio da curva dos dedos e sai pelo lado do polegar.
	var cabo: Transform3D = _ossos.lugar_do_cabo(1)
	var osso: Transform3D = _ossos.esqueleto.get_bone_global_rest(_ossos.osso("mao_R"))
	_malha.transform = osso.affine_inverse() * cabo * Transform3D(
		Basis.IDENTITY, Vector3(-item.arma.cabo, -item.tamanho.y * 0.5, 0.0))
