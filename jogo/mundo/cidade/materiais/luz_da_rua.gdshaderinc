// O que as paredes da cidade têm em comum: o reflexo do céu nos vidros, a sombra no fundo da rua e a hera.
// As cores do céu e o escuro da noite chegam do ClimaCidade.
global uniform vec4 ceu_alto : source_color;
global uniform vec4 ceu_baixo : source_color;
global uniform float noite;

float acaso(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// O vidro reflete o céu e, embaixo dele, a silhueta escura dos prédios da frente. Não usa câmera nem sonda.
vec3 reflexo_da_rua(vec3 r, float quanto_torto) {
	float volta = atan(r.x, r.z) * 7.0 + quanto_torto;
	float subida = r.y / max(length(r.xz), 0.05);
	float qual = floor(volta);
	float telhado = 0.12 + 0.75 * acaso(vec2(qual, 3.7)) * acaso(vec2(qual, 9.1));
	vec3 ceu = mix(ceu_baixo.rgb, ceu_alto.rgb, pow(clamp(r.y, 0.0, 1.0), 0.55));
	float andares = 0.75 + 0.25 * step(0.4, fract(subida * 22.0)) * step(0.3, fract(volta * 5.0));
	vec3 predio = ceu_baixo.rgb * (0.12 + 0.2 * acaso(vec2(qual, 5.3))) * andares;
	return mix(predio, ceu, smoothstep(telhado - 0.02, telhado + 0.02, subida));
}

// No pé dos prédios chega menos céu.
float fundo_da_rua(float altura) {
	return mix(0.66, 1.0, smoothstep(0.0, 26.0, altura));
}

// Quanto a hera cobre este ponto. Só algumas ruas têm, e ela sobe a partir do chão.
float hera(sampler2D manchas, vec3 mundo) {
	vec2 p = vec2(mundo.x + mundo.z, mundo.y);
	float onde = texture(manchas, mundo.xz * 0.0042 + 0.31).b;
	float corpo = texture(manchas, p * vec2(0.036, 0.021)).g * 0.72 + texture(manchas, p * 0.17).r * 0.28;
	return smoothstep(0.02, 0.09, corpo - 0.47 - mundo.y * 0.011 + (onde - 0.5) * 0.9);
}

// Um cômodo inteiro desenhado atrás do vidro: o olhar entra por p (metros, a partir do canto de baixo), segue rumo
// e bate no piso, no teto, numa parede ou nos móveis. Não há nada lá: é o que se vê nos andares altos.
vec3 comodo_visto(vec2 p, vec2 rumo, vec2 tam, float fundo, vec2 qual, float loja) {
	float a = acaso(qual + 0.7);
	float b = acaso(qual.yx + 5.1);
	vec3 papel = mix(mix(vec3(0.36, 0.33, 0.27), vec3(0.22, 0.29, 0.27), step(0.35, a)), mix(vec3(0.34, 0.24, 0.19), vec3(0.38, 0.37, 0.35), b), step(0.65, a));
	vec2 ate = (mix(vec2(0.0), tam, step(vec2(0.0), rumo)) - p) / (sign(rumo) * max(abs(rumo), vec2(0.0001)));
	float bate = min(fundo, min(ate.x, ate.y));
	vec2 onde = p + rumo * bate;
	vec3 cor = papel;
	if (bate == ate.y) {
		vec2 chao = vec2(onde.x, bate);
		cor = rumo.y > 0.0 ? vec3(0.42, 0.41, 0.38) : vec3(0.17, 0.11, 0.07) * (0.75 + 0.35 * acaso(vec2(floor(chao.x * 7.0), a)));
	} else if (bate == ate.x) {
		cor *= 0.72;
		// Estante ou guarda-roupa encostado na parede do lado.
		float z = bate - 0.5 - b;
		if (z > 0.0 && z < 1.3 && onde.y < 1.95) {
			cor = vec3(0.16, 0.10, 0.06) * (0.6 + 0.6 * step(0.08, fract(onde.y * 2.4)) * acaso(vec2(floor(z * 11.0), floor(onde.y * 2.4))));
		}
	} else {
		// Porta aberta para o escuro, ou quadro.
		vec2 porta = onde - vec2(tam.x * (0.2 + 0.6 * b), 0.0);
		cor = mix(cor, vec3(0.03), step(abs(porta.x), 0.42) * step(porta.y, 2.05) * step(0.4, a));
		vec2 quadro = abs(onde - vec2(tam.x * (0.8 - 0.6 * b), 1.65));
		cor = mix(cor, vec3(0.3, 0.2 + 0.2 * a, 0.1 + 0.3 * b), step(quadro.x, 0.32) * step(quadro.y, 0.24));
	}
	// Um móvel no meio do caminho: mesa, encosto de cadeira, ou prateleiras cheias numa loja.
	float meio = fundo * (0.35 + 0.3 * a);
	if (bate > meio) {
		vec2 m = p + rumo * meio;
		float x = m.x - tam.x * (0.3 + 0.4 * b);
		float larga = 0.55 + 0.4 * a;
		float mesa = step(abs(x), larga) * max(step(abs(m.y - 0.74), 0.035), step(larga - 0.06, abs(x)) * step(m.y, 0.74));
		float cadeira = step(abs(x - 0.25), 0.21) * step(m.y, 0.98) * max(step(0.6, m.y), max(step(abs(m.y - 0.45), 0.04), step(0.17, abs(x - 0.25)) * step(m.y, 0.45)));
		float cheia = step(abs(x), tam.x * 0.36) * step(m.y, 1.85) * step(0.06, m.y);
		float tem = mix(max(mesa, cadeira), cheia, loja);
		vec3 madeira = vec3(0.13, 0.075, 0.04);
		float tabua = fract(m.y * 1.75);
		vec3 lata = 0.3 * vec3(acaso(floor(m * vec2(8.0, 1.75))), acaso(floor(m * vec2(8.0, 1.75)) + 3.0), acaso(floor(m * vec2(8.0, 1.75)) + 9.0));
		lata = mix(vec3(0.04), lata, step(tabua, 0.35 + 0.45 * acaso(floor(m * vec2(8.0, 1.75)) + 20.0)) * step(0.35, acaso(floor(m * vec2(8.0, 1.75)) + 31.0)));
		vec3 prateleira = mix(lata, vec3(0.2, 0.2, 0.19), step(0.93, tabua));
		if (tem > 0.5) {
			cor = mix(madeira, prateleira, loja);
			bate = meio;
		}
	}
	// A luz vem da janela e morre lá no fundo.
	return cor * mix(0.75, 0.2, clamp(bate / fundo, 0.0, 1.0)) * mix(0.7, 1.1, b);
}
