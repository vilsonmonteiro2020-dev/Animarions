shader_type canvas_item;
// Bordas escuras e grão de filme. Não lê a tela, então quase não pesa.
uniform float borda : hint_range(0.0, 1.0) = 0.5;
uniform float grao : hint_range(0.0, 0.2) = 0.045;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float escuro = smoothstep(0.55, 1.75, length(p * vec2(0.95, 1.05))) * borda;
	vec2 ponto = floor(FRAGCOORD.xy * 0.75);
	float ruido = fract(sin(dot(ponto, vec2(12.9898, 78.233)) + fract(TIME * 7.0) * 91.7) * 43758.5453);
	COLOR = vec4(vec3(step(0.5, ruido) * grao * 2.0), escuro + abs(ruido - 0.5) * grao * 2.0);
}
