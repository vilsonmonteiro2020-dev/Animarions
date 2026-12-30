shader_type spatial;
// Asfalto encharcado: poças que refletem o céu e tremem com os pingos.
uniform sampler2D cor_base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 reflexo_ceu : source_color = vec3(0.42, 0.47, 0.51);
uniform float molhado : hint_range(0.0, 1.0) = 1.0;
uniform float pingando : hint_range(0.0, 1.0) = 1.0;
uniform float clarao = 0.0;
varying vec3 mundo;

float sorteio(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Um anel por célula, cada um no seu tempo e lugar.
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
}

void fragment() {
	vec2 uv = mundo.xz * 0.25;
	// A foto do asfalto tem manchas fortes demais, que se repetiam: fica o grão, e as manchas passam a ser grandes e raras.
	vec3 base = mix(texture(cor_base, uv).rgb, textureLod(cor_base, uv, 8.0).rgb, 0.62);
	vec3 gasto = texture(manchas, mundo.xz * 0.019 + 0.4).rgb;
	base *= mix(0.72, 1.35, gasto.g) * mix(1.0, 0.7, smoothstep(0.62, 0.8, texture(manchas, mundo.xz * 0.11).b));
	float nivel = texture(manchas, mundo.xz * 0.055).r;
	float poca = smoothstep(0.52, 0.66, nivel) * molhado;
	vec2 onda = vec2(0.0);
	if (pingando > 0.0) {
		onda = (anel(mundo.xz * 3.1, TIME * 1.5) + anel(mundo.xz * 4.7 + 11.3, TIME * 1.9)) * pingando;
		// Longe, os anéis ficam menores que um ponto da tela e só cintilariam.
		onda *= 1.0 - smoothstep(3.0, 11.0, length(VERTEX));
	}
	vec3 n = texture(relevo, uv).rgb;
	n = mix(n, vec3(0.5, 0.5, 1.0), poca * 0.92);
	n.xy += onda * mix(0.05, 0.26, poca);
	NORMAL_MAP = n;
	ALBEDO = base * mix(1.0, 0.5, molhado) * mix(1.0, 0.5, poca);
	ROUGHNESS = mix(mix(0.9, 0.42, molhado), 0.05, poca);
	SPECULAR = 0.5;
	// Reflexo do céu fingido: mais forte quanto mais rasante o olhar. Não usa nenhuma câmera extra.
	float rasante = pow(1.0 - clamp(dot(normalize(NORMAL + vec3(onda, 0.0) * 0.5), VIEW), 0.0, 1.0), 4.0);
	EMISSION = reflexo_ceu * (1.0 + clarao * 4.0) * mix((0.10 + 0.5 * rasante) * molhado, max(0.24 + 0.62 * rasante + (onda.x + onda.y) * 0.55, 0.0), poca);
}
