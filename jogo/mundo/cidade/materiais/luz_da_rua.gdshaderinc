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
