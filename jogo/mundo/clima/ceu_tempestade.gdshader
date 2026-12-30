shader_type sky;
// Nuvens pesadas e paradas. Não usa TIME de propósito: um céu que muda sempre
// obrigaria a refazer a luz do ambiente a cada quadro.
uniform sampler2D manchas : repeat_enable, filter_linear;
uniform vec3 alto : source_color = vec3(0.27, 0.31, 0.35);
uniform vec3 horizonte : source_color = vec3(0.55, 0.59, 0.61);

void sky() {
	float subida = max(EYEDIR.y, 0.0);
	vec2 plano = EYEDIR.xz / (subida + 0.22);
	float nuvem = texture(manchas, plano * 0.09).g * 0.65 + texture(manchas, plano * 0.27).r * 0.35;
	vec3 cor = mix(horizonte, alto, pow(subida, 0.45));
	COLOR = cor * mix(0.62, 1.35, smoothstep(0.25, 0.8, nuvem) * smoothstep(0.0, 0.25, subida) + 0.35 * (1.0 - smoothstep(0.0, 0.25, subida)));
}
