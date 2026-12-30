class_name SangueNaTela
extends Control
## Gotas que batem na vista quando o jogador é ferido, escorrem e somem.

const FORMA: Shader = preload("res://interface/efeitos/sangue_na_tela.gdshader")
const DURA: float = 4.0
const MAXIMO: int = 9


class Gota:
	var lugar: Vector2
	var tamanho: float
	var folha: int
	var idade: float


var gotas: Array[Gota] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tinta: ShaderMaterial = ShaderMaterial.new()
	tinta.shader = FORMA
	material = tinta


func bater(dano: float) -> void:
	if not Sangue.ligado():
		return
	for i: int in clampi(roundi(dano / 5.0) + 1, 2, 5):
		var gota: Gota = Gota.new()
		# Longe do meio da tela, para não tapar a mira.
		var rumo: Vector2 = Vector2.from_angle(randf() * TAU)
		gota.lugar = Vector2(0.5, 0.45) + rumo * Vector2(0.44, 0.40) * randf_range(0.65, 1.0)
		gota.tamanho = randf_range(0.10, 0.24)
		gota.folha = [0, 1, 2, 6, 7].pick_random()
		gota.idade = -randf() * 0.08
		gotas.append(gota)
	while gotas.size() > MAXIMO:
		gotas.pop_front()


func _process(delta: float) -> void:
	visible = not gotas.is_empty()
	if not visible:
		return
	for gota: Gota in gotas:
		gota.idade += delta
	gotas = gotas.filter(func(gota: Gota) -> bool: return gota.idade < DURA)
	queue_redraw()


func _draw() -> void:
	for gota: Gota in gotas:
		var lado: float = gota.tamanho * size.y * (1.6 if gota.folha >= 6 else 1.0)
		var parte: float = clampf(gota.idade / DURA, 0.0, 1.0)
		var canto: Vector2 = gota.lugar * size - Vector2.ONE * lado * 0.5
		canto.y += parte * parte * size.y * 0.06
		@warning_ignore("integer_division")
		var recorte: Rect2 = Rect2(Vector2(gota.folha % 4, gota.folha / 4) * 256.0 + Vector2.ONE, Vector2.ONE * 254.0)
		# Vermelho = quanto se espalhou; opacidade = quanto falta para sumir.
		draw_texture_rect_region(Sangue.FOLHA, Rect2(canto, Vector2.ONE * lado), recorte,
			Color(clampf(gota.idade / (1.6 if gota.folha >= 6 else 0.1), 0.0, 1.0), 0.0, 0.0, 1.0 - smoothstep(0.45, 1.0, parte)))
