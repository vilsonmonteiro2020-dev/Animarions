shader_type spatial;
// Vidro de carro: quase invisível de frente, espelhado de lado, com poeira, gotas e trincas.
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;

uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D gotas : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
uniform float barro : hint_range(0.0, 1.0) = 0.5;
// 0 inteiro, 1 todo trincado.
uniform float trincado : hint_range(0.0, 1.0) = 0.0;
// Vidro protegido: uma grade fina por fora.
uniform float grade : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ceu : source_color = vec3(0.62, 0.72, 0.85);
global uniform float noite;

varying vec3 lugar;
varying vec3 virado;

void vertex() {
	lugar = VERTEX;
	virado = NORMAL;
}

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5);
}

// Distância até a divisa entre dois cacos.
float caco(vec2 p) {
	vec2 casa = floor(p);
	float perto = 9.0;
	float segundo = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = casa + vec2(float(x), float(y));
			float d = length(c + vec2(acaso(c), acaso(c + 17.0)) - p);
			if (d < perto) { segundo = perto; perto = d; } else if (d < segundo) { segundo = d; }
		}
	}
	return segundo - perto;
}

void fragment() {
	vec3 lado = abs(virado);
	vec2 chapa = lado.x > lado.z ? lugar.zy : lugar.xy;
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	float beira = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float poeira = barro * smoothstep(0.35, 0.9, texture(manchas, chapa * 0.8).r) * 0.16;
	float gota = texture(gotas, chapa * vec2(3.0, 2.0)).b * molhado;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	vec3 visto = ceu * mix(1.0, 0.14, noite) * (0.35 + 0.65 * smoothstep(-0.1, 0.7, r.y));
	float risco = 0.0;
	if (trincado > 0.01) {
		// Uma batida em cada vidro; as trincas correm a partir dela.
		vec2 meio = vec2(0.32, 1.62) + (lado.x > lado.z ? vec2(0.35, 0.0) : vec2(0.0));
		float alcance = smoothstep(trincado * 1.7, trincado * 0.5, length(chapa - meio));
		risco = (1.0 - smoothstep(0.0, 0.05, caco(chapa * 9.0))) * alcance;
	}
	float ferro = 0.0;
	if (grade > 0.01) {
		vec2 malha = abs(fract(chapa * 14.0) - 0.5);
		ferro = smoothstep(0.40, 0.44, max(malha.x, malha.y));
	}
	ALBEDO = mix(mix(vec3(0.05, 0.07, 0.07), vec3(0.4, 0.36, 0.3), poeira * 4.0), vec3(0.05), ferro);
	EMISSION = (visto * (0.06 + 0.5 * beira) + ceu * mix(1.0, 0.14, noite) * (risco * 0.6 + gota * 0.12)) * (1.0 - ferro);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.06, 0.6, max(risco, ferro));
	ALPHA = clamp(max(0.06 + 0.45 * beira + poeira + risco * 0.75 + gota * 0.2, ferro), 0.0, 1.0);
}
