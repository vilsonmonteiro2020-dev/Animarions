// O reflexo do céu nos vidros da cidade.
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
	float telhado = 0.05 + 0.3 * acaso(vec2(qual, 3.7)) * acaso(vec2(qual, 9.1));
	vec3 ceu = mix(ceu_baixo.rgb, ceu_alto.rgb, pow(clamp(r.y, 0.0, 1.0), 0.55));
	float andares = 0.75 + 0.25 * step(0.4, fract(subida * 22.0)) * step(0.3, fract(volta * 5.0));
	vec3 predio = ceu_baixo.rgb * (0.12 + 0.2 * acaso(vec2(qual, 5.3))) * andares;
	return mix(predio, ceu, smoothstep(telhado - 0.02, telhado + 0.02, subida));
}
