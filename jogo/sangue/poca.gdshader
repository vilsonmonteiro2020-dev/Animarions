shader_type spatial;
// Respingos, poças e escorridos. Cada cópia guarda em INSTANCE_CUSTOM:
// x = desenho na folha (0 a 7), y = quanto já se espalhou, z = quanto secou, w = opacidade.
render_mode blend_mix, depth_draw_never, cull_back;

#include "res://sangue/liquido.gdshaderinc"

uniform sampler2D folha : filter_linear_mipmap, repeat_disable;

varying flat vec4 dados;

void vertex() {
	dados = INSTANCE_CUSTOM;
}

void fragment() {
	float n = floor(dados.x + 0.5);
	vec2 canto = vec2(mod(n, 4.0), floor(n / 4.0));
	vec4 t = texture(folha, (canto + clamp(UV, 0.004, 0.996)) * vec2(0.25, 0.5));
	float chegou = smoothstep(t.g - 0.02, t.g + 0.10, dados.y * 1.12);
	float espessura = t.r * chegou;
	float forma = smoothstep(0.10, 0.34, espessura);
	if (forma < 0.01) {
		discard;
	}
	// A beira seca primeiro e escurece, como mancha de verdade.
	float seco = clamp(dados.z * 1.25 + dados.z * (1.0 - espessura) * 0.8, 0.0, 1.0);
	ALBEDO = cor_do_sangue(espessura, seco);
	ALPHA = forma * mix(0.90, 0.985, espessura) * dados.w;
	vec2 inclina = (t.ba * 2.0 - 1.0) * vec2(1.0, -1.0) * chegou * (1.0 - 0.7 * seco);
	NORMAL = normalize(NORMAL + (TANGENT * inclina.x + BINORMAL * inclina.y) * 0.9);
	// Brilho contido: ao sol, refletindo o céu inteiro, a poça ficava rosada.
	ROUGHNESS = aspereza_do_sangue(seco) + 0.07;
	SPECULAR = mix(0.2, 0.12, seco);
}
