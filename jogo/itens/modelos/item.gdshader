shader_type spatial;
// Itens e armas: cor, relevo e brilho, mais um reflexo calculado na hora.
// Espelhar o cenário de verdade custaria caro no celular; aqui o metal "vê" um céu claro
// e duas janelas de luz, que deslizam pela lâmina quando a mão se mexe.

uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float brilho_no_escuro = 0.0;
uniform float reflexo = 1.0;
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
// Em primeira pessoa: lente própria, em graus, e desenho por cima das paredes. Zero desliga.
uniform float lente = 0.0;

void vertex() {
	if (lente > 0.0) {
		float foco = 1.0 / tan(radians(lente) * 0.5);
		PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * foco;
		PROJECTION_MATRIX[0][0] = foco * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		Z_CLIP_SCALE = 0.3;
	}
}

float janela(vec3 r, vec3 centro, float borrao) {
	return smoothstep(0.90 - borrao * 0.75, 0.97 + borrao * 0.02, dot(r, centro)) * (1.0 - borrao * 0.6);
}

void fragment() {
	vec3 tinta = texture(cor, UV).rgb;
	vec3 mapa = texture(orm, UV).rgb;
	float aspero = mix(mapa.g, mapa.g * 0.45, molhado);
	NORMAL_MAP = texture(relevo, UV).rgb;
	vec3 n = normalize(NORMAL_MAP * 2.0 - 1.0);
	n = normalize(TANGENT * n.x + BINORMAL * -n.y + NORMAL * n.z);
	float beira = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	vec3 r = reflect(-VIEW, n);

	float liso = 1.0 - aspero;
	float ceu = smoothstep(-0.25, 0.9, r.y) * 0.42 + 0.05;
	float luz = janela(r, normalize(vec3(-0.45, 0.62, 0.55)), aspero)
		+ 0.6 * janela(r, normalize(vec3(0.75, 0.25, 0.45)), aspero);
	vec3 visto = vec3(0.72, 0.84, 1.0) * ceu + vec3(1.0, 0.96, 0.88) * luz * 1.5;
	// Metal reflete na própria cor; plástico, vidro e água refletem branco e só na beirada.
	vec3 quanto = mix(vec3(0.04 + 0.5 * beira) * liso, tinta * (0.35 + 0.65 * liso) + beira * 0.3, mapa.b);

	ALBEDO = tinta * mix(1.0, 0.8, molhado * (1.0 - mapa.b));
	METALLIC = mapa.b * 0.55;
	ROUGHNESS = aspero;
	SPECULAR = 0.6;
	EMISSION = visto * quanto * reflexo * 0.55 + tinta * brilho_no_escuro;
}
