shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// Escurece o chão embaixo dos móveis. É a sombra de contato, muito mais barata que uma sombra real.
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = COLOR.a * COLOR.a;
}
