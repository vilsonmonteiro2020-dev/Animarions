shader_type spatial;
// Vidro de loja e de janela: deixa ver lá dentro, com o reflexo da rua por cima e a poeira nos cantos.
render_mode depth_draw_never, shadows_disabled, specular_disabled;
#include "luz_da_rua.gdshaderinc"
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
// Além daqui o interior nem é desenhado: o vidro escurece antes, para ninguém ver o vazio (m).
uniform vec2 some = vec2(22.0, 29.0);

varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 de_onde = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float rasante = pow(1.0 - clamp(dot(n, de_onde), 0.0, 1.0), 4.0);
	vec3 sujo = texture(manchas, vec2(mundo.x + mundo.z, mundo.y) * vec2(0.31, 0.19)).rgb;
	float poeira = 0.05 + 0.2 * smoothstep(0.5, 0.85, sujo.g) + 0.14 * smoothstep(1.1, 0.2, mundo.y);
	float espelho = 0.05 + 0.65 * rasante;
	float longe = max(smoothstep(some.x, some.y, length(VERTEX)), smoothstep(0.32, 0.21, dot(n, de_onde)));
	ALBEDO = mix(vec3(0.34, 0.32, 0.28), vec3(0.02), max(espelho, longe)) * fundo_da_rua(mundo.y);
	EMISSION = reflexo_da_rua(reflect(-de_onde, n), sujo.b * 0.3) * (espelho + 0.12 * longe);
	ALPHA = clamp(poeira + espelho * 0.6 + longe, 0.0, 1.0);
	ROUGHNESS = 0.9;
}
