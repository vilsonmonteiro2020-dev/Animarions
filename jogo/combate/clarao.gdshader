shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Fogo na ponta do cano: um miolo branco com línguas irregulares.

uniform float lente = 0.0;
uniform float sorte = 0.0;

void vertex() {
	if (lente > 0.0) {
		float foco = 1.0 / tan(radians(lente) * 0.5);
		PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * foco;
		PROJECTION_MATRIX[0][0] = foco * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		Z_CLIP_SCALE = 0.3;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float lingua = 0.42 + 0.30 * abs(sin(a * 2.5 + sorte)) + 0.16 * sin(a * 7.0 + sorte * 3.1);
	float fogo = 1.0 - smoothstep(0.0, lingua, r);
	ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.93, 0.75), fogo) * fogo * 2.2;
	ALPHA = fogo;
}
