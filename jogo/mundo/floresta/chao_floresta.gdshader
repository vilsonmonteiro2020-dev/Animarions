shader_type spatial;
// Lama na estrada, folhas no mato, trilhos de pneu e poças que refletem a cena.
global uniform float relevo_das_texturas;
uniform sampler2D lama_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lama_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D folhas_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D folhas_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D reflexo : source_color, repeat_disable, filter_linear, hint_default_black;
uniform float espelha = 0.0;
uniform vec3 reflexo_ceu : source_color = vec3(0.27, 0.30, 0.33);
uniform float molhado : hint_range(0.0, 1.0) = 1.0;
uniform float pingando : hint_range(0.0, 1.0) = 1.0;
uniform float clarao = 0.0;
varying vec3 mundo;

float sorteio(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec2 anel(vec2 p, float tempo) {
	vec2 celula = floor(p);
	float quando = tempo + sorteio(celula);
	float vida = fract(quando);
	vec2 centro = vec2(sorteio(celula + mod(floor(quando), 61.0)), sorteio(celula.yx + 3.7)) * 0.5 + 0.25;
	vec2 d = fract(p) - centro;
	float longe = length(d);
	float onda = sin((longe - vida * 0.45) * 46.0) * smoothstep(0.09, 0.0, abs(longe - vida * 0.45));
	return d / max(longe, 0.001) * onda * (1.0 - vida);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Relevo plano no mundo: X para a direita e Z para baixo na foto.
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	float longe = COLOR.r * 10.0;
	float borrao = texture(manchas, mundo.xz * 0.05).r;
	float fino = texture(manchas, mundo.xz * 0.31).b;
	float mato = smoothstep(2.3, 4.2, longe + (borrao - 0.5) * 2.2 + (fino - 0.5) * 1.2);
	vec2 uv = mundo.xz * 0.42;
	vec3 lama = texture(lama_cor, uv).rgb;
	vec3 folhas = texture(folhas_cor, uv * 1.15).rgb;
	vec3 n = mix(texture(lama_normal, uv).rgb, texture(folhas_normal, uv * 1.15).rgb, mato);
	// Dois trilhos fundos, onde passam as rodas.
	float trilho = smoothstep(0.42, 0.12, abs(longe - 0.85)) * (1.0 - mato);
	float fundo = borrao + trilho * 0.12 + (fino - 0.5) * 0.12;
	float poca = smoothstep(0.52, 0.56, fundo) * (1.0 - smoothstep(0.1, 0.6, mato)) * molhado;
	poca *= 1.0 - smoothstep(0.0, 0.08, abs(mundo.y));
	vec2 onda = vec2(0.0);
	float distancia = length(VERTEX);
	if (pingando > 0.0) {
		onda = (anel(mundo.xz * 3.1, TIME * 1.5) + anel(mundo.xz * 4.7 + 11.3, TIME * 1.9)) * pingando;
		onda *= 1.0 - smoothstep(4.0, 14.0, distancia);
	}
	n = mix(n, vec3(0.5, 0.5, 1.0), poca * 0.94);
	n.xy += onda * mix(0.03, 0.2, poca);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = relevo_das_texturas;
	ALBEDO = mix(lama, folhas, mato) * mix(1.0, 0.62, molhado) * mix(1.0, 0.72, trilho) * mix(1.0, 0.4, poca);
	ROUGHNESS = mix(mix(0.9, mix(0.38, 0.55, mato), molhado), 0.04, poca);
	SPECULAR = 0.5;
	float cosseno = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	// Água barrenta: mesmo de cima ainda devolve um pouco do céu.
	float rasante = 0.3 + 0.7 * pow(1.0 - cosseno, 2.5);
	// A outra câmera filma de baixo: a imagem dela é a nossa, de ponta-cabeça.
	vec2 onde = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + onda * 0.035;
	vec3 espelho = mix(reflexo_ceu * (1.0 + clarao * 4.0), texture(reflexo, onde).rgb * 1.7, espelha);
	EMISSION = espelho * rasante * poca + reflexo_ceu * (1.0 + clarao * 4.0) * 0.2 * rasante * molhado * (1.0 - poca);
}
