shader_type spatial;
// O chão do vale: mato, folhas na floresta, barro nas trilhas e terra arada. A foto "cobertura" diz o que há em cada metro:
// r barro, g folhas, b lavoura, a onde a planta pode crescer (0 no asfalto e dentro das casas).
global uniform float relevo_das_texturas;
uniform sampler2D cobertura : repeat_disable, filter_linear_mipmap;
uniform sampler2D mato_cor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D mato_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D folhas_cor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D folhas_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D lama_cor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D lama_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D areia_cor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D pedra_cor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec2 canto = vec2(-1152.0, -1216.0);
uniform vec2 tamanho = vec2(2304.0, 1792.0);
uniform vec3 reflexo_ceu : source_color = vec3(0.42, 0.47, 0.51);
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
// 0 de perto; 1 a versão grossa, que afunda onde a de perto já está montada; 2 as serras em volta.
uniform int longe = 0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (longe == 1) {
		VERTEX.y -= 0.12 + 4.0 * (1.0 - smoothstep(60.0, 124.0, distance(mundo.xz, CAMERA_POSITION_WORLD.xz)));
	}
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec3 borrao = texture(manchas, mundo.xz * 0.013).rgb;
	vec3 miudo = texture(manchas, mundo.xz * 0.19).rgb;
	vec4 c = texture(cobertura, (mundo.xz - canto) / tamanho);
	vec2 uv = mundo.xz * 0.4;
	if (longe == 2) {
		// Serra coberta de mata: tufos de copa e faixas mais claras.
		float copa = texture(manchas, mundo.xz * 0.021).b * 0.6 + texture(manchas, mundo.xz * 0.006).g * 0.6;
		ALBEDO = mix(vec3(0.026, 0.045, 0.018), vec3(0.075, 0.095, 0.038), copa);
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
	} else {
		float solto = (miudo.r - 0.5) * 0.7;
		float barro = smoothstep(0.38, 0.6, c.r + solto * 0.8);
		float folhas = smoothstep(0.35, 0.65, c.g + solto);
		float arado = smoothstep(0.3, 0.7, c.b + solto * 0.5);
		// De longe, só a cor média da foto: sem isto o pasto vira um xadrez.
		float ao_longe = smoothstep(8.0, 38.0, length(VERTEX));
		vec3 mato = mix(texture(mato_cor, uv * 0.8).rgb, textureLod(mato_cor, mundo.xz * 0.11, 5.0).rgb, ao_longe * 0.85);
		// Tufos verdes e secos em manchas largas, para o pasto não ser um tapete só.
		mato *= mix(vec3(0.42, 0.56, 0.28), vec3(0.66, 0.62, 0.38), smoothstep(0.25, 0.75, borrao.g)) * mix(0.8, 1.2, miudo.g);
		vec3 seca = texture(folhas_cor, uv * 1.1).rgb * mix(vec3(0.66, 0.68, 0.56), vec3(0.92, 0.84, 0.7), borrao.r);
		// Folha seca puxa para o marrom apagado, não para o laranja.
		seca = mix(vec3(dot(seca, vec3(0.34))), seca, 0.6) * vec3(0.9, 0.94, 0.8);
		vec3 lama = texture(lama_cor, uv * 0.9).rgb;
		vec3 nm = texture(mato_normal, uv * 0.8).rgb;
		vec3 nf = texture(folhas_normal, uv * 1.1).rgb;
		vec3 nl = texture(lama_normal, uv * 0.9).rgb;
		float sulco = sin(mundo.z * 5.98) * 0.5 + 0.5;
		vec3 terra = lama * vec3(0.8, 0.7, 0.58) * mix(0.62, 1.1, mix(0.7, sulco, 1.0 - smoothstep(12.0, 40.0, length(VERTEX))));
		// De longe, a roça tem a cor do que está plantado.
		terra = mix(terra, vec3(0.17, 0.14, 0.055), smoothstep(30.0, 90.0, length(VERTEX)) * step(0.7, c.b));
		vec3 cor = mix(mato, seca, folhas);
		cor = mix(cor, terra, arado);
		cor = mix(cor, lama * mix(vec3(0.85, 0.74, 0.62), vec3(1.1, 0.96, 0.8), borrao.b), barro);
		// Praia: areia clara, escura e lisa onde a onda molha.
		float areia = 1.0 - smoothstep(-0.95, -0.35, mundo.y + solto * 0.7);
		float onda = 1.0 - smoothstep(-2.0, -1.55, mundo.y + (borrao.g - 0.5) * 0.3);
		vec3 grao = mix(texture(areia_cor, uv * 0.7).rgb, textureLod(areia_cor, mundo.xz * 0.11, 5.0).rgb, ao_longe * 0.7) * mix(vec3(0.72, 0.68, 0.6), vec3(0.9, 0.85, 0.75), borrao.r);
		cor = mix(cor, grao * mix(1.0, 0.45, onda), areia);
		// Barranco íngreme mostra a rocha.
		vec3 cima = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float rocha = 1.0 - smoothstep(0.76, 0.86, cima.y + solto * 0.12);
		cor = mix(cor, mix(texture(pedra_cor, mundo.xy * 0.28).rgb, texture(pedra_cor, mundo.zy * 0.28).rgb, step(abs(cima.z), abs(cima.x))) * vec3(0.8, 0.78, 0.74), rocha);
		vec3 n = mix(mix(mix(nm, nf, folhas), nl, max(barro, arado)), vec3(0.5, 0.5, 1.0), max(areia * 0.6, rocha));
		float poca = smoothstep(0.56, 0.66, borrao.r * 0.5 + miudo.g * 0.5) * barro * molhado * smoothstep(0.96, 0.995, cima.y);
		NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), poca * 0.94);
		NORMAL_MAP_DEPTH = relevo_das_texturas;
		ALBEDO = cor * mix(1.0, 0.62, molhado) * mix(1.0, 0.45, poca);
		ROUGHNESS = mix(mix(0.95, mix(0.62, 0.42, barro), molhado), 0.05, poca);
		ROUGHNESS = mix(ROUGHNESS, 0.3, areia * onda * (1.0 - poca));
		SPECULAR = mix(0.25, 0.5, molhado);
		float rasante = 0.25 + 0.75 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
		EMISSION = reflexo_ceu * (rasante * poca * 0.9 + 0.05 * rasante * molhado);
	}
}
