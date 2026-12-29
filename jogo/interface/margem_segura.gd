class_name MargemSegura
extends MarginContainer
## Afasta a interface do notch, dos cantos redondos e da barra de gestos.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_atualizar)
	_atualizar()


func _atualizar() -> void:
	var margens: Vector4 = Vector4.ZERO
	if OS.has_feature("mobile"):
		margens = calcular(
			DisplayServer.get_display_safe_area(), DisplayServer.window_get_size(),
			get_viewport().get_visible_rect().size)
	add_theme_constant_override(&"margin_left", roundi(margens.x))
	add_theme_constant_override(&"margin_top", roundi(margens.y))
	add_theme_constant_override(&"margin_right", roundi(margens.z))
	add_theme_constant_override(&"margin_bottom", roundi(margens.w))


## Converte a área segura (pixels do aparelho) em margens da interface:
## esquerda, topo, direita, base.
static func calcular(segura: Rect2i, janela: Vector2i, interface: Vector2) -> Vector4:
	if janela.x <= 0 or janela.y <= 0 or segura.size.x <= 0 or segura.size.y <= 0:
		return Vector4.ZERO
	var escala: Vector2 = interface / Vector2(janela)
	return Vector4(
		maxf(segura.position.x, 0.0) * escala.x,
		maxf(segura.position.y, 0.0) * escala.y,
		maxf(janela.x - segura.end.x, 0.0) * escala.x,
		maxf(janela.y - segura.end.y, 0.0) * escala.y)
