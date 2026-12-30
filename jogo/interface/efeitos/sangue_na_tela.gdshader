shader_type canvas_item;
// Gota grossa na vista: a mesma folha das poças, com um brilho falso no alto.

varying vec4 estado;

void vertex() {
	estado = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float espessura = t.r * smoothstep(t.g - 0.02, t.g + 0.10, estado.r * 1.12);
	vec2 inclina = t.ba * 2.0 - 1.0;
	float brilho = pow(clamp(dot(normalize(vec3(inclina, 0.55)), normalize(vec3(-0.45, -0.75, 0.6))), 0.0, 1.0), 14.0);
	vec3 tinta = mix(vec3(0.42, 0.010, 0.008), vec3(0.13, 0.002, 0.003), smoothstep(0.2, 0.95, espessura));
	COLOR = vec4(tinta + vec3(0.42, 0.30, 0.28) * brilho * espessura, smoothstep(0.08, 0.32, espessura) * 0.86 * estado.a);
}
