shader_type spatial;
// Asfalto de rua velha. Seco, brilha onde os pneus poliram, no piche das emendas, no óleo e nas pedrinhas.
// Encharcado, tem poças que refletem o céu e tremem com os pingos.
global uniform float relevo_das_texturas;
uniform sampler2D cor_base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 reflexo_ceu : source_color = vec3(0.42, 0.47, 0.51);
uniform float molhado : hint_range(0.0, 1.0) = 1.0;
uniform float pingando : hint_range(0.0, 1.0) = 1.0;
uniform float clarao = 0.0;
// Quanto o asfalto seco brilha.
uniform float lustro : hint_range(0.0, 1.0) = 1.0;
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
	vec3 gasto = textureLod(manchas, mundo.xz * 0.019 + 0.4, 3.0).rgb;
	base *= mix(0.72, 1.35, gasto.g) * mix(1.0, 0.7, smoothstep(0.5, 0.9, textureLod(manchas, mundo.xz * 0.11, 1.5).b));
	// Remendos de piche: as linhas de nível de uma mancha viram riscos pretos e tortos pela rua.
	float curva = texture(manchas, mundo.xz * 0.043 + 0.17).g + (texture(manchas, mundo.xz * 0.17).r - 0.5) * 0.03;
	float largo = max(fwidth(curva), 0.004);
	float piche = smoothstep(largo * 2.6, largo * 0.4, abs(curva - 0.5)) * min(1.0, 0.012 / largo) * smoothstep(0.35, 0.55, gasto.b) * 0.85 * lustro;
	float oleo = smoothstep(0.55, 0.95, textureLod(manchas, mundo.xz * 0.083 + 0.6, 2.0).b) * lustro;
	// Grão polido: só as pontas das pedras alisam; as covas ficam foscas.
	float grao = texture(cor_base, uv * 2.0).g;
	float polido = clamp(smoothstep(0.3, 0.62, gasto.r) * 0.75 + 0.25, 0.0, 1.0) * mix(0.88, 1.06, smoothstep(0.1, 0.7, grao)) * lustro;
	base *= mix(1.0, 0.28, piche) * mix(1.0, 0.45, oleo);
	float liso = clamp(max(max(polido * 0.62, piche * 0.6), oleo * 0.9), 0.0, 1.0);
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
	NORMAL_MAP_DEPTH = relevo_das_texturas;
	ALBEDO = base * mix(1.0, 0.5, molhado) * mix(1.0, 0.5, poca);
	ROUGHNESS = mix(mix(mix(0.92, 0.3, liso), 0.34, molhado), 0.05, poca);
	SPECULAR = mix(0.5, 0.75, liso);
	// Reflexo do céu fingido: mais forte quanto mais rasante o olhar. Não usa nenhuma câmera extra.
	float rasante = pow(1.0 - clamp(dot(normalize(NORMAL + vec3(onda, 0.0) * 0.5), VIEW), 0.0, 1.0), 4.0);
	// Pedrinhas que faíscam uma a uma conforme se anda.
	vec2 pedra = floor(mundo.xz * 70.0);
	float qual = sorteio(mod(pedra, 911.0));
	float de_perto = 1.0 - smoothstep(2.0, 9.0, length(VERTEX));
	vec3 de_onde = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float faisca = step(0.955, qual) * pow(0.5 + 0.5 * sin(qual * 900.0 + dot(de_onde, vec3(31.0, 17.0, 23.0))), 10.0) * de_perto * (1.0 - poca) * lustro;
	vec3 seco = reflexo_ceu * ((0.02 + 0.3 * rasante) * (0.35 + 0.65 * liso) + faisca * 0.55) * (1.0 - molhado);
	EMISSION = seco + reflexo_ceu * (1.0 + clarao * 4.0) * mix((0.10 + 0.5 * rasante) * molhado, max(0.24 + 0.62 * rasante + (onda.x + onda.y) * 0.55, 0.0), poca);
}
