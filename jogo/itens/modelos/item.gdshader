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
// Sangue na ponta da arma. cabo: onde a mão segura, ao longo do modelo.
uniform float sangue : hint_range(0.0, 1.0) = 0.0;
uniform float cabo = 0.0;
// Esconde o que passa desta altura: a tampa de quem está bebendo.
uniform float corta = 100.0;
uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float lente = 0.0;

varying vec3 lugar;

void vertex() {
	lugar = VERTEX;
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
	if (lugar.y > corta) {
		discard;
	}
	vec3 tinta = texture(cor, UV).rgb;
	vec3 mapa = texture(orm, UV).rgb;
	float aspero = mix(mapa.g, mapa.g * 0.45, molhado);
	if (lente > 0.0) {
		// Nas mãos, de perto: veio fino, marcas de uso e gordura dos dedos, que quebram o brilho.
		float veio = texture(manchas, lugar.xy * vec2(3.0, 26.0) + lugar.z * 19.0).r;
		float uso = texture(manchas, lugar.xy * 7.0 + lugar.z * 5.0 + 0.4).g;
		tinta *= mix(0.80, 1.12, veio) * mix(0.90, 1.08, uso);
		aspero = clamp(aspero * mix(0.62, 1.12, uso) + (veio - 0.5) * 0.10, 0.08, 1.0);
	}
	NORMAL_MAP = texture(relevo, UV).rgb;
	vec3 n = normalize(NORMAL_MAP * 2.0 - 1.0);
	n = normalize(TANGENT * n.x + BINORMAL * -n.y + NORMAL * n.z);
	float beira = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	vec3 r = reflect(-VIEW, n);

	float liso = 1.0 - aspero;
	float ceu = smoothstep(-0.25, 0.9, r.y) * 0.42 + 0.05;
	float luz = janela(r, normalize(vec3(-0.45, 0.62, 0.55)), aspero)
		+ 0.6 * janela(r, normalize(vec3(0.75, 0.25, 0.45)), aspero);
	vec3 visto = vec3(0.72, 0.84, 1.0) * ceu + vec3(1.0, 0.96, 0.88) * luz * 1.8;
	// Metal reflete na própria cor; plástico, vidro e água refletem branco e só na beirada.
	vec3 quanto = mix(vec3(0.04 + 0.5 * beira) * liso, tinta * (0.35 + 0.65 * liso) + beira * 0.3, mapa.b);

	ALBEDO = tinta * mix(1.0, 0.8, molhado * (1.0 - mapa.b));
	// Verniz da madeira: uma camada lisa por cima do veio.
	float verniz = lente > 0.0 ? (1.0 - mapa.b) * smoothstep(0.75, 0.35, aspero) : 0.0;
	visto += vec3(1.0, 0.95, 0.86) * janela(r, normalize(vec3(-0.45, 0.62, 0.55)), aspero * 0.5) * verniz;
	METALLIC = mapa.b * 0.55;
	ROUGHNESS = aspero;
	SPECULAR = 0.6;
	EMISSION = visto * quanto * reflexo * 0.55 + tinta * brilho_no_escuro;
	if (sangue > 0.0) {
		float ponta = smoothstep(0.03, 0.16, lugar.x - cabo);
		vec4 nuvem = texture(manchas, lugar.xy * vec2(2.2, 5.0) + lugar.z * 3.0);
		float corte = mix(0.85, 0.06, min(sangue * 1.8, 1.0) * ponta);
		float coberto = smoothstep(corte, corte + 0.14, nuvem.r * 0.75 + nuvem.g * 0.25) * step(0.01, ponta);
		ALBEDO = mix(ALBEDO, mix(vec3(0.42, 0.010, 0.009), vec3(0.17, 0.004, 0.004), nuvem.g), coberto * 0.95);
		METALLIC *= 1.0 - coberto;
		ROUGHNESS = mix(ROUGHNESS, 0.10, coberto);
		EMISSION *= 1.0 - coberto * 0.8;
	}
}
