class_name CelulaItem
extends Button
## Quadradinho da mochila: nome pequeno em cima, a imagem do item e a quantidade no canto.

const TAMANHO: Vector2 = Vector2(108.0, 128.0)
const ALTURA_NOME: float = 38.0
const LETRA: int = 13
const EM_USO: Color = Color(0.95, 0.72, 0.30)
const ESTRAGADO: Color = Color(0.62, 0.72, 0.42)


## pilha pode ser nula para um item que está em uso no corpo.
func montar(item: DadosItem, pilha: PilhaItem, durabilidade: float, marcada: bool) -> void:
	custom_minimum_size = TAMANHO
	# Deixa o arrasto do dedo chegar à lista, para rolar sem apertar.
	mouse_filter = Control.MOUSE_FILTER_PASS
	var fundo: StyleBoxFlat = StyleBoxFlat.new()
	fundo.bg_color = Color(0.10, 0.11, 0.12, 0.92) if not marcada else Color(0.25, 0.27, 0.29, 0.98)
	fundo.set_corner_radius_all(8)
	fundo.set_border_width_all(2)
	fundo.border_color = Color(1.0, 1.0, 1.0, 0.75) if marcada else Color(1.0, 1.0, 1.0, 0.10)
	if pilha == null:
		fundo.border_color = EM_USO
	for estado: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(estado, fundo)

	var nome: Label = _rotulo(tr(item.nome()), LETRA)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.max_lines_visible = 2
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nome.add_theme_constant_override(&"line_spacing", -4)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nome.position = Vector2(4.0, 3.0)
	nome.size = Vector2(TAMANHO.x - 8.0, ALTURA_NOME)

	var foto: TextureRect = TextureRect.new()
	foto.texture = item.icone()
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foto.position = Vector2(12.0, ALTURA_NOME + 3.0)
	foto.size = Vector2(TAMANHO.x - 24.0, TAMANHO.y - ALTURA_NOME - 9.0)
	add_child(foto)
	if pilha != null and pilha.estado() != PilhaItem.Estado.BOM:
		foto.modulate = Color.WHITE.lerp(ESTRAGADO, 1.0 if pilha.estado() == PilhaItem.Estado.ESTRAGADO else 0.5)

	if pilha != null and pilha.quantidade > 1:
		var quantos: Label = _rotulo("×%d" % pilha.quantidade, 18)
		quantos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		quantos.position = Vector2(TAMANHO.x - 58.0, TAMANHO.y - 30.0)
		quantos.size = Vector2(50.0, 24.0)
	if pilha == null:
		var uso: Label = _rotulo(&"INV_USANDO", 12)
		uso.modulate = EM_USO
		uso.position = Vector2(8.0, TAMANHO.y - 24.0)
	if item.arma != null:
		_barra(durabilidade / 100.0)


func _barra(parte: float) -> void:
	var trilho: ColorRect = ColorRect.new()
	trilho.color = Color(0.0, 0.0, 0.0, 0.6)
	trilho.position = Vector2(8.0, TAMANHO.y - 8.0)
	trilho.size = Vector2(TAMANHO.x - 16.0, 4.0)
	trilho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(trilho)
	var cheio: ColorRect = ColorRect.new()
	cheio.color = Color(0.85, 0.25, 0.20).lerp(Color(0.45, 0.78, 0.42), clampf(parte, 0.0, 1.0))
	cheio.size = Vector2(trilho.size.x * clampf(parte, 0.0, 1.0), 4.0)
	cheio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trilho.add_child(cheio)


func _rotulo(texto: String, letra: int) -> Label:
	var rotulo: Label = Label.new()
	rotulo.text = texto
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotulo.add_theme_font_size_override(&"font_size", letra)
	rotulo.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	rotulo.add_theme_constant_override(&"outline_size", 4)
	add_child(rotulo)
	return rotulo
