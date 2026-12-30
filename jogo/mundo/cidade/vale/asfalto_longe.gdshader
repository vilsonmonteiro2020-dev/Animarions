shader_type spatial;
// Estradas vistas de longe. Perto do jogador afundam junto com o relevo grosso, e a estrada de verdade aparece.
uniform vec3 cor : source_color = vec3(0.17);

void vertex() {
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= 4.0 * (1.0 - smoothstep(60.0, 124.0, distance(mundo.xz, CAMERA_POSITION_WORLD.xz)));
}

void fragment() {
	ALBEDO = cor;
	ROUGHNESS = 0.8;
}
