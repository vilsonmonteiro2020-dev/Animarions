shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Água e lama que as rodas jogam para trás. Cada gota nasce no pneu, sobe e cai em arco.
uniform float velocidade = 0.0; // m/s do carro
uniform vec3 cor : source_color = vec3(0.60, 0.60, 0.58);
varying float vida;
varying float nevoa;

float sorteio(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	// VERTEX: posição do pneu. CUSTOM no UV2: número da gota.
	float gota = UV2.x;
	nevoa = step(0.62, sorteio(gota + 0.3));
	float duracao = mix(0.55, 1.1, nevoa);
	float quando = TIME / duracao + sorteio(gota);
	vida = fract(quando);
	float volta = mod(floor(quando), 83.0);
	float a = sorteio(gota + volta * 1.7);
	float b = sorteio(gota * 1.3 + volta);
	float c = sorteio(gota * 2.1 + volta * 0.7);
	float t = vida * duracao;
	float impeto = clamp(velocidade / 6.0, 0.0, 1.5);
	vec3 ponto = VERTEX;
	ponto.x += (a - 0.5) * 0.22 + (a - 0.5) * 1.3 * t * impeto;
	ponto.y += 0.08 + (1.3 + 2.8 * b) * t * impeto - 4.4 * t * t * mix(1.0, 0.18, nevoa);
	ponto.z += (0.6 + 1.6 * c + velocidade * mix(0.45, 0.8, nevoa)) * t;
	float some = step(0.2, velocidade) * step(0.0, ponto.y);
	vec3 olho = (MODELVIEW_MATRIX * vec4(ponto, 1.0)).xyz;
	float grande = mix(mix(0.02, 0.055, a), mix(0.22, 0.85, vida), nevoa) * some;
	olho.xy += (UV - 0.5) * 2.0 * grande * vec2(1.0, mix(1.7, 1.0, nevoa));
	VERTEX = olho;
}

void fragment() {
	float redondo = smoothstep(1.0, 0.1, length(UV * 2.0 - 1.0));
	ALBEDO = cor * mix(0.75, 1.0, nevoa);
	ALPHA = redondo * mix(0.85, 0.2, nevoa) * (1.0 - vida) * clamp(velocidade / 4.0, 0.0, 1.0);
}
