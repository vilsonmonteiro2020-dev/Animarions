shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Folhas recortadas que balançam no vento e brilham molhadas.
uniform float brilho = 0.22;
uniform sampler2D cor_folha : source_color, repeat_disable, filter_linear_mipmap;
uniform vec3 tom : source_color = vec3(1.0);
uniform float balanco = 0.12;
uniform float vivo = 1.0;
// Copas têm a luz virada para fora nas duas faces; sem isso metade das folhas fica preta.
uniform bool vira = true;
// Relevo de cada folha; 0 desliga, para plantas que não têm a foto dele.
uniform sampler2D relevo : hint_normal, repeat_disable, filter_linear_mipmap;
uniform float volume = 0.0;
varying flat float sorte;

void vertex() {
	vec3 lugar = MODEL_MATRIX[3].xyz;
	sorte = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 4.0), vec2(12.9898, 78.233))) * 437.5453);
	float solto = COLOR.r; // 0 na raiz, 1 na ponta
	float vento = sin(TIME * 1.7 + lugar.x * 0.4 + VERTEX.y) + 0.5 * sin(TIME * 4.3 + lugar.z + VERTEX.x * 2.0);
	VERTEX.xz += vec2(vento, vento * 0.6) * balanco * solto;
}

void fragment() {
	vec4 foto = texture(cor_folha, UV);
	// COLOR.g: quanto de céu chega ali (o miolo da copa é escuro); COLOR.b: cada ramo num verde.
	vec3 verde = foto.rgb * tom * mix(vec3(0.82, 0.92, 0.9), vec3(1.2, 1.08, 0.85), fract(COLOR.b + sorte));
	verde = mix(vec3(dot(verde, vec3(0.3, 0.6, 0.1))), verde, vivo);
	ALBEDO = verde * COLOR.g;
	// Um ramo visto de lado é uma linha reta de papel: some antes de chegar lá, e os vizinhos cobrem.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALPHA = foto.a * mix(1.0, smoothstep(0.12, 0.42, abs(dot(face, VIEW))), step(0.01, volume));
	// De longe, o recorte médio fica fraco: baixar o corte impede a copa de sumir.
	ALPHA_SCISSOR_THRESHOLD = mix(0.4, 0.26, smoothstep(6.0, 45.0, length(VERTEX)));
	ROUGHNESS = 0.62 + (0.22 - brilho) * 1.5;
	SPECULAR = brilho;
	if (!FRONT_FACING && vira) { NORMAL = -NORMAL; }
	if (volume > 0.0) {
		vec3 n = texture(relevo, UV).rgb * 2.0 - 1.0;
		// Do lado de trás a folha arqueia ao contrário.
		float lado = FRONT_FACING ? 1.0 : -1.0;
		vec3 t = normalize(TANGENT);
		vec3 b = normalize(BINORMAL);
		NORMAL = normalize(NORMAL + (t * n.x * lado + b * n.y) * volume);
	}
	BACKLIGHT = verde * COLOR.g * (0.3 + 0.35 * step(0.01, volume));
}
