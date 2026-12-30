shader_type canvas_item;
// Pálpebras fechando e bordas avermelhadas. Não lê a tela, então é barato.
uniform float palpebra : hint_range(0.0, 1.0) = 0.0;
uniform float dor : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float abertura = (1.0 - palpebra) * 1.75;
	float borda = abs(p.y) + p.x * p.x * 0.45 * step(0.001, palpebra);
	float fechado = palpebra <= 0.0 ? 0.0 : smoothstep(abertura - 0.35, abertura + 0.02, borda);
	fechado = palpebra >= 0.999 ? 1.0 : fechado;
	float vermelho = smoothstep(0.5, 1.5, length(p)) * dor;
	COLOR = vec4(vec3(0.35, 0.0, 0.0) * (1.0 - fechado), max(fechado, vermelho));
}
