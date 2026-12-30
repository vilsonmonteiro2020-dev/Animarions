class_name ArmaNaMao
extends BoneAttachment3D
## Mostra a arma branca ou o objeto de arremesso preso à mão direita, no corpo ou na primeira pessoa.
## Arma de fogo fica com MaosNaArma.

var _ossos: EsqueletoHumano
var _pilha: PilhaItem
var _malha: MeshInstance3D
var _lamina: MeshInstance3D
var _perto: bool
var _material: ShaderMaterial
var _pegada: Pegada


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


## Os dedos acompanham a grossura do objeto. Só para o que se segura em volta, como a garrafa.
func fechar_dedos(peso: float) -> void:
	if _pegada != null:
		_pegada.aplicar(peso)


func mostrar(pilha: PilhaItem) -> void:
	if pilha != _pilha:
		_pilha = pilha
		_trocar()
	if _malha != null:
		var tem_lamina: bool = pilha.peca(DadosPeca.Tipo.LAMINA) != null
		if tem_lamina and _lamina == null:
			_lamina = _nova(&"parte_lamina_reforcada")
			_lamina.position = pilha.item.arma.encaixes[DadosPeca.Tipo.LAMINA]
			_malha.add_child(_lamina)
		elif not tem_lamina and _lamina != null:
			_lamina.queue_free()
			_lamina = null


func _trocar() -> void:
	if _malha != null:
		_malha.free()
		_malha = null
		_lamina = null
	_pegada = null
	if _pilha == null or _pilha.item.arma == null or _pilha.item.arma is DadosArmaFogo:
		return
	var item: DadosItem = _pilha.item
	_material = (VisualItem.material_de(item.id) as ShaderMaterial).duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"manchas", Feridas.MANCHAS)
	_material.set_shader_parameter(&"cabo", item.arma.cabo)
	if _perto:
		_material.set_shader_parameter(&"lente", MaosPrimeiraPessoa.LENTE)
	_malha = _nova(item.id)
	add_child(_malha)
	var osso: Transform3D = _ossos.esqueleto.get_bone_global_rest(_ossos.osso("mao_R"))
	if item.arma is DadosArremesso:
		# Segura pelo corpo, com o gargalo para cima.
		var grossura: float = (item.arma as DadosArremesso).raio
		_pegada = Pegada.new(_ossos, 1, Pegada.Forma.CILINDRO, Vector3(item.tamanho.y * 0.5, grossura, grossura), 0.006)
		var em_pe: Basis = Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)
		_malha.transform = osso.affine_inverse() * _pegada.lugar * Transform3D(em_pe.inverse(), Vector3.ZERO) * Transform3D(
			Basis.IDENTITY, Vector3(0.0, -item.tamanho.y * 0.42, 0.0))
		return
	# O cabo passa pelo meio da curva dos dedos e sai pelo lado do polegar.
	var altura: float = item.arma.altura_do_cabo if item.arma.altura_do_cabo >= 0.0 else item.tamanho.y * 0.5
	_malha.transform = osso.affine_inverse() * _ossos.lugar_do_cabo(1) * Transform3D(
		Basis.IDENTITY, Vector3(-item.arma.cabo, -altura, 0.0))


func _nova(nome: StringName) -> MeshInstance3D:
	var malha: MeshInstance3D = VisualItem.criar_malha(nome)
	malha.set_surface_override_material(0, _material)
	if _perto:
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		malha.extra_cull_margin = 4.0
		if malha.mesh.get_surface_count() > 1:
			malha.set_surface_override_material(1, MaosPrimeiraPessoa.de_perto(VisualItem.VIDRO))
	return malha
