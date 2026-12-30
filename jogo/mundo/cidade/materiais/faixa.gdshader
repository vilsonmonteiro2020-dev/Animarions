shader_type spatial;
// Tinta de rua gasta: falha onde a mancha é clara.
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 tinta : source_color = vec3(0.62, 0.6, 0.52);

void fragment() {
	float falha = texture(manchas, UV * 0.7).r * 0.6 + texture(manchas, UV * 2.3).g * 0.4;
	if (falha > 0.6) {
		discard;
	}
	ALBEDO = tinta * (0.75 + 0.4 * (1.0 - falha));
	ROUGHNESS = 0.6;
}
