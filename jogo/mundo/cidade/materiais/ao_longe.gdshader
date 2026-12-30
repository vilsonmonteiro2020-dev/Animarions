shader_type spatial;
// Tudo o que é só pintado: cornijas, toldos, escadas de incêndio, lajes e caixas-d'água. Sem foto, mas gasto e sujo.
#include "luz_da_rua.gdshaderinc"
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 lado = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 p = lado.y > 0.6 ? mundo.xz : vec2(mundo.x + mundo.z, mundo.y);
	vec3 grande = texture(manchas, p * 0.06).rgb;
	vec3 fino = texture(manchas, p * vec2(0.55, 0.21)).rgb;
	vec3 cor = COLOR.rgb * mix(0.62, 1.12, grande.g) * mix(0.8, 1.1, fino.r);
	// Ferrugem e fuligem onde a água para.
	cor = mix(cor, cor * vec3(0.62, 0.45, 0.34), smoothstep(0.55, 0.8, fino.b) * 0.6);
	ALBEDO = cor * fundo_da_rua(mundo.y);
	ROUGHNESS = mix(0.95, 0.7, fino.r);
}
