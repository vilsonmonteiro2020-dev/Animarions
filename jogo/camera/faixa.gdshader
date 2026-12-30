shader_type spatial;
// Gaze enrolada: trama de fios, beirada de cada volta e sangue que atravessa o pano.
render_mode cull_disabled;

uniform float lente = 55.0;
// Quantas voltas a faixa dá e quantas já foram dadas. Negativo mostra a peça toda (rolo e tira solta).
uniform float voltas = 5.0;
uniform float enrolado = -1.0;
// Quanto sangue já passou pelo pano.
uniform float sangue : hint_range(0.0, 1.0) = 0.0;
uniform vec2 ferida = vec2(0.25, 0.5);
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
uniform vec2 fios = vec2(110.0, 70.0);
uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;

void vertex() {
	float foco = 1.0 / tan(radians(lente) * 0.5);
	PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * foco;
	PROJECTION_MATRIX[0][0] = foco * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	Z_CLIP_SCALE = 0.299;
}

void fragment() {
	float volta = UV.y * voltas - UV.x;
	float beira = 1.0;
	if (enrolado >= 0.0) {
		// A última passada da faixa por este ângulo cobre até meia largura adiante.
		float ultima = floor(enrolado - UV.x) + UV.x;
		if (UV.y * voltas > ultima + 0.55 || ultima < 0.0) {
			discard;
		}
		float dentro = fract(volta);
		beira = smoothstep(0.0, 0.10, dentro) * mix(1.0, 0.86, smoothstep(0.75, 1.0, dentro));
	}
	vec2 trama = sin(UV * fios * 6.2832) * 0.5 + 0.5;
	float perto = clamp(1.0 - max(fwidth(UV.x) * fios.x, fwidth(UV.y) * fios.y) * 1.6, 0.0, 1.0);
	float fio = mix(0.5, trama.x * 0.5 + trama.y * 0.5, perto);
	vec4 nuvem = texture(manchas, UV * vec2(1.0, 0.7));
	vec3 pano = mix(vec3(0.60, 0.57, 0.50), vec3(0.80, 0.78, 0.72), fio) * mix(0.62, 1.0, beira);
	pano *= mix(0.86, 1.0, nuvem.g);

	vec2 d = vec2(abs(fract(UV.x - ferida.x + 0.5) - 0.5) * 1.5, UV.y - ferida.y);
	float perto_dela = 1.0 - length(d) / (0.10 + 0.42 * sangue);
	float ensopa = smoothstep(-0.15, 0.75, perto_dela + (nuvem.r - 0.45) * 0.9 + (texture(manchas, UV * vec2(3.0, 2.2)).g - 0.45) * 0.5) * smoothstep(0.0, 0.12, sangue);
	vec3 tinto = mix(vec3(0.46, 0.05, 0.03), vec3(0.27, 0.010, 0.008), smoothstep(0.3, 1.0, ensopa));
	ALBEDO = mix(pano, tinto * mix(0.8, 1.15, fio), ensopa * 0.93) * mix(1.0, 0.75, molhado);
	ROUGHNESS = mix(0.95, 0.42, max(ensopa * sangue, molhado * 0.6));
	SPECULAR = 0.35;
	vec2 inclina = vec2(cos(UV.x * fios.x * 6.2832), cos(UV.y * fios.y * 6.2832)) * 0.22 * perto;
	inclina.y += (1.0 - beira) * 0.8;
	NORMAL = normalize(NORMAL + TANGENT * inclina.x + BINORMAL * inclina.y);
}
