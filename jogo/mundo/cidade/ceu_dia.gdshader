shader_type sky;
// Céu com sol, lua, estrelas e nuvens. As cores chegam prontas do ClimaCidade, a cada segundo.
uniform sampler2D manchas : repeat_enable, filter_linear;
uniform vec3 alto : source_color = vec3(0.2, 0.36, 0.6);
uniform vec3 horizonte : source_color = vec3(0.6, 0.66, 0.7);
uniform vec3 nuvem_clara : source_color = vec3(0.9, 0.9, 0.9);
uniform vec3 astro = vec3(0.0, 1.0, 0.0);
uniform vec3 cor_astro : source_color = vec3(1.0, 0.95, 0.85);
uniform float tamanho_astro = 0.9994;
uniform float nuvens : hint_range(0.0, 1.0) = 0.3;
uniform float estrelas : hint_range(0.0, 1.0) = 0.0;
uniform float vento = 0.0;

float sorteio(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void sky() {
	float subida = max(EYEDIR.y, 0.0);
	vec3 cor = mix(horizonte, alto, pow(subida, 0.55));
	float perto = max(dot(EYEDIR, astro), 0.0);
	cor += cor_astro * (pow(perto, 6.0) * 0.12 + pow(perto, 90.0) * 0.25) * (1.0 - nuvens * 0.8);
	if (estrelas > 0.01) {
		vec2 malha = EYEDIR.xz / (abs(EYEDIR.y) + 0.35) * 70.0;
		float brilho = step(0.988, sorteio(floor(malha))) * smoothstep(0.42, 0.0, length(fract(malha) - 0.5));
		cor += vec3(0.7, 0.8, 1.0) * brilho * estrelas * smoothstep(0.02, 0.3, EYEDIR.y);
	}
	cor += cor_astro * smoothstep(tamanho_astro, tamanho_astro + 0.0003, perto) * 1.6;
	vec2 plano = EYEDIR.xz / (subida + 0.18);
	float massa = texture(manchas, plano * 0.07 + vento).g * 0.62 + texture(manchas, plano * 0.21 - vento * 0.6).r * 0.38;
	float coberto = smoothstep(0.72 - nuvens * 0.62, 0.95 - nuvens * 0.45, massa) * smoothstep(0.0, 0.12, EYEDIR.y);
	vec3 nuvem = nuvem_clara * mix(1.0, 0.62, smoothstep(0.4, 0.8, massa) * nuvens);
	COLOR = mix(cor, nuvem, coberto * (0.55 + 0.45 * nuvens));
}
