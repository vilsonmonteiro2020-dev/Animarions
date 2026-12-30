shader_type spatial;
// Pintura brilhante e vidros do jipe. O vidro é reconhecido ponto a ponto: na altura das
// janelas, tudo o que não é azul na foto. Assim a borda acompanha a moldura.
uniform sampler2D foto : source_color, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap;
uniform vec3 cor_pintura : source_color = vec3(1.0);
uniform vec3 cor_vidro : source_color = vec3(0.04, 0.05, 0.055);
uniform vec2 janelas = vec2(1.84, 2.4);
varying vec3 aqui;

void vertex() {
	aqui = VERTEX;
}

void fragment() {
	vec3 cor = texture(foto, UV).rgb;
	float azul = cor.b / max(cor.r, 0.004);
	float vidro = smoothstep(1.34, 1.14, azul);
	vidro *= smoothstep(janelas.x, janelas.x + 0.02, aqui.y) * smoothstep(janelas.y, janelas.y - 0.02, aqui.y);
	ALBEDO = mix(cor * cor_pintura, cor_vidro, vidro);
	NORMAL_MAP = mix(texture(relevo, UV).rgb, vec3(0.5, 0.5, 1.0), vidro);
	METALLIC = mix(0.25, 0.0, vidro);
	ROUGHNESS = mix(0.2, 0.03, vidro);
	SPECULAR = mix(0.5, 0.9, vidro);
	CLEARCOAT = 0.9 * (1.0 - vidro);
	CLEARCOAT_ROUGHNESS = 0.06;
}
