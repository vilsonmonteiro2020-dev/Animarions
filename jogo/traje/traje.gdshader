shader_type spatial;
render_mode cull_disabled;
// Peças do traje: a trama do tecido, a costura, a água da chuva, o barro e o estrago das mordidas.

uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tinta : source_color = vec3(1.0);
uniform float aspero = 0.7;
uniform float metal = 0.0;
// Brilho rasante: alto no couro engraxado e no plástico, baixo no pano.
uniform float verniz = 0.0;
// Pelinhos do tecido contra a luz.
uniform float felpa = 0.0;
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
// 0 = nova, 1 = prestes a rasgar.
uniform float estrago : hint_range(0.0, 1.0) = 0.0;
uniform float sangue : hint_range(0.0, 1.0) = 0.0;
// O que aparece por baixo quando a superfície gasta.
uniform vec3 miolo : source_color = vec3(0.35, 0.27, 0.19);
// Lente própria da primeira pessoa, em graus. Zero desliga.
uniform float lente = 0.0;

varying vec3 repouso;

void vertex() {
	if (lente > 0.0) {
		float foco = 1.0 / tan(radians(lente) * 0.5);
		PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * foco;
		PROJECTION_MATRIX[0][0] = foco * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		Z_CLIP_SCALE = 0.3;
	}
	// A cor do vértice guarda o lugar da peça parada: a mancha não escorrega quando o braço dobra.
	repouso = COLOR.rgb * 2.0;
}

void fragment() {
	vec3 base = texture(cor, UV).rgb * tinta;
	NORMAL_MAP = texture(relevo, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	vec2 chapa = vec2(repouso.x + repouso.z, repouso.y + repouso.z * 0.35);
	vec4 larga = texture(manchas, chapa * 0.9);
	vec4 fina = texture(manchas, chapa * 3.7 + 0.37);
	// Uso: beiradas claras e poeira. A costura (alfa da cor do vértice) afunda e escurece.
	float gasto = smoothstep(0.62 - 0.30 * estrago, 0.86 - 0.22 * estrago, fina.r * 0.6 + larga.g * 0.5);
	base = mix(base, miolo * (0.6 + 0.5 * fina.g), gasto * (0.38 + 0.45 * estrago) * (1.0 - metal));
	float barro = smoothstep(0.50, 0.75, larga.r) * 0.45 * (1.0 - 0.5 * molhado);
	base = mix(base, vec3(0.20, 0.16, 0.115), barro * 0.55);
	base *= mix(0.42, 1.0, smoothstep(0.0, 0.55, COLOR.a));
	// Mordidas: rasgos estreitos com a borda desfiada.
	float corte = texture(manchas, chapa * vec2(2.6, 9.0) + 0.61).r;
	float rasgo = smoothstep(0.73, 0.76, corte) * smoothstep(0.35, 0.60, larga.g) * smoothstep(0.20, 0.55, estrago);
	base = mix(base, vec3(0.035, 0.028, 0.024), rasgo * 0.9);
	float cobre = smoothstep(0.92 - sangue * 0.62, 1.00 - sangue * 0.56, larga.r * 0.55 + fina.g * 0.55) * step(0.01, sangue);
	base = mix(base, vec3(0.20, 0.008, 0.008) * (0.6 + 0.6 * fina.r), cobre * 0.92);
	base *= mix(1.0, 0.62, molhado * (1.0 - max(verniz, metal)));

	// Couro e plástico têm partes lustradas pelo uso: o brilho não é igual na peça toda.
	float lustro = aspero * mix(1.0, mix(0.68, 1.15, fina.g), verniz);
	float r = mix(lustro, 0.95, barro * 0.5 + rasgo * 0.5);
	r = mix(r, 0.28, cobre * 0.8);
	ALBEDO = base;
	ROUGHNESS = mix(r, r * 0.42, molhado);
	METALLIC = metal * (1.0 - cobre);
	SPECULAR = mix(0.45, 0.65, max(verniz, molhado));
	float beira = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	vec3 n = normalize(NORMAL_MAP * 2.0 - 1.0);
	n = normalize(TANGENT * n.x + BINORMAL * -n.y + NORMAL * n.z);
	vec3 v = reflect(-VIEW, n);
	float janela = smoothstep(0.80, 0.98, dot(v, normalize(vec3(-0.45, 0.62, 0.55))));
	EMISSION = (vec3(0.75, 0.85, 1.0) * (beira * 0.16 + janela * 0.20 * (0.6 + 0.6 * fina.g)) * verniz + base * beira * felpa) * (1.0 - barro)
		+ vec3(0.75, 0.85, 1.0) * janela * molhado * 0.06;
}
