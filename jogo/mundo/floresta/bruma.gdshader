shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Faixas de bruma paradas entre as árvores, sempre viradas para a câmera.
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 cor : source_color = vec3(0.31, 0.345, 0.37);
uniform float forca = 0.75;

void vertex() {
	vec3 lado = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	lado = normalize(lado);
	vec3 centro = MODEL_MATRIX[3].xyz;
	vec3 ponto = centro + lado * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(ponto, 1.0)).xyz;
	COLOR.r = fract(centro.x * 0.37 + centro.z * 0.21);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float nuvem = texture(manchas, UV * vec2(0.5, 0.22) + vec2(TIME * 0.006 + COLOR.r, COLOR.r)).g;
	float mole = smoothstep(1.0, 0.15, length(p));
	// Longe é mais densa; perto some, para não ser um cartão na cara do jogador.
	float longe = smoothstep(6.0, 26.0, length(VERTEX));
	ALBEDO = cor;
	ALPHA = mole * smoothstep(0.25, 0.75, nuvem) * longe * forca;
	FOG = vec4(0.0);
}
