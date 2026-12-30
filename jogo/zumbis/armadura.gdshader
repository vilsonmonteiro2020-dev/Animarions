shader_type spatial;
// Capacete e colete usados até o fim: tecido fosco, riscos, borda gasta, barro e sangue seco.

uniform sampler2D cor : source_color, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tom : source_color = vec3(0.45, 0.42, 0.36);
// Quanto da cor da foto fica: 0 = só o tom.
uniform float foto = 0.12;
uniform float desgaste = 1.0;
uniform float sangue = 1.0;
// Muda o desenho das manchas de um zumbi para outro.
uniform vec2 semente = vec2(0.0);

varying vec3 lugar;
varying vec3 virado;

void vertex() {
	lugar = VERTEX;
	virado = NORMAL;
}

void fragment() {
	vec3 imagem = texture(cor, UV).rgb;
	vec3 mapa = texture(orm, UV).rgb;
	float luz = dot(imagem, vec3(0.3, 0.6, 0.1));
	vec3 lado = abs(virado);
	vec2 chapa = lado.y > max(lado.x, lado.z) ? lugar.xz : (lado.x > lado.z ? lugar.zy : lugar.xy);
	chapa += semente;
	float grande = texture(manchas, chapa * 2.1).r;
	float medio = texture(manchas, chapa * 5.3 + 0.31).r;
	// Riscos: a mesma mancha esticada em duas direções.
	float risco = smoothstep(0.66, 0.74, texture(manchas, chapa * vec2(1.6, 23.0)).r) * smoothstep(0.45, 0.65, grande)
		+ smoothstep(0.68, 0.76, texture(manchas, chapa * vec2(19.0, 2.3) + 0.6).r) * smoothstep(0.5, 0.7, medio);
	risco = clamp(risco, 0.0, 1.0) * desgaste;

	vec3 base = mix(tom, imagem, foto) * mix(0.55, 1.35, smoothstep(0.05, 0.6, luz));
	base *= 0.72 + 0.5 * grande;
	base = mix(base, vec3(0.30, 0.29, 0.26), risco * 0.55);
	float barro = smoothstep(0.52, 0.72, medio * 0.55 + grande * 0.5) * 0.65;
	base = mix(base, vec3(0.15, 0.115, 0.08), barro);
	float crosta = smoothstep(0.55, 0.62, texture(manchas, chapa * 1.35 + 0.77).r * 0.8 + medio * 0.25) * sangue;
	base = mix(base, vec3(0.10, 0.014, 0.010) * (0.6 + medio), crosta * 0.9);

	NORMAL_MAP = texture(relevo, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ALBEDO = base * mapa.r;
	METALLIC = risco * 0.35 + mapa.b * 0.2;
	ROUGHNESS = clamp(mix(0.78, 0.42, risco) - crosta * 0.32 + barro * 0.15, 0.1, 1.0);
	SPECULAR = 0.45;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
