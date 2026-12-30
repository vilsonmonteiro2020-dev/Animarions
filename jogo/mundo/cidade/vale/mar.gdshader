shader_type spatial;
// O mar: uma folha lisa e opaca. A cor vem da fundura, lida da mesma foto do relevo; a espuma anda na beira da praia.
uniform sampler2D ondas : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D alturas : repeat_disable, filter_linear;
uniform vec2 canto = vec2(-1152.0, -1216.0);
uniform vec2 tamanho = vec2(2304.0, 1792.0);
uniform float passo = 4.0;
uniform float nivel = -2.2;
uniform vec3 raso : source_color = vec3(0.24, 0.32, 0.29);
uniform vec3 fundo : source_color = vec3(0.045, 0.12, 0.155);
uniform vec3 reflexo_ceu : source_color = vec3(0.42, 0.47, 0.51);
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = mundo.xz;
	vec2 cabe = clamp(p, canto, canto + tamanho);
	float funda = nivel - textureLod(alturas, ((cabe - canto) / passo + 0.5) / vec2(textureSize(alturas, 0)), 0.0).r;
	float longe = length(VERTEX);
	vec3 a = texture(ondas, p * 0.055 + vec2(0.012, 0.02) * TIME).rgb;
	vec3 b = texture(ondas, p.yx * 0.13 + vec2(-0.028, 0.017) * TIME).rgb;
	vec3 n = normalize(vec3((a.xy + b.xy - 1.0) * mix(1.0, 0.35, smoothstep(20.0, 160.0, longe)), 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.7;
	vec3 cor = mix(raso, fundo, smoothstep(0.1, 2.6, funda + n.x * 0.3));
	// A onda chega, abre a espuma e volta.
	float borda = texture(manchas, p * 0.06 + n.xy * 0.02).g;
	float vai = sin(TIME * 0.7 + borda * 4.0) * 0.5 + 0.5;
	float rendada = texture(manchas, p * 0.55 + vec2(0.0, TIME * 0.03)).b * 0.6 + texture(manchas, p * 0.21 - vec2(TIME * 0.02, 0.0)).r * 0.4;
	float espuma = (1.0 - smoothstep(0.02, 0.08 + 0.16 * vai, funda)) * smoothstep(0.3, 0.55, rendada + 0.3 * (1.0 - vai));
	float fila = smoothstep(0.9, 1.0, sin(funda * 7.0 + TIME * 0.7 + borda * 6.0)) * (1.0 - smoothstep(0.4, 1.3, funda)) * smoothstep(0.42, 0.6, rendada);
	espuma = clamp(espuma + fila * 0.55, 0.0, 1.0);
	ALBEDO = mix(cor, vec3(0.5, 0.52, 0.51), espuma) * mix(1.0, 0.7, molhado);
	ROUGHNESS = mix(0.22, 0.8, espuma);
	SPECULAR = 0.3;
	// O mar encrespado nunca vira espelho: de rasante, devolve só parte do céu.
	float rasante = 0.03 + 0.42 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
	EMISSION = reflexo_ceu * rasante * (1.0 - espuma) * (0.6 + 0.4 * n.y);
}
