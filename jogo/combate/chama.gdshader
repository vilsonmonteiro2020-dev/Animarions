shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Língua de fogo: o ruído sobe e come a borda. Fica sempre de frente para a câmera, em pé.

uniform sampler2D manchas : filter_linear_mipmap, repeat_enable;
varying float sorte;

void vertex() {
	sorte = INSTANCE_CUSTOM.z + float(INSTANCE_ID) * 0.37;
	float tamanho = length(MODEL_MATRIX[0].xyz);
	vec3 lado = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_DIRECTION_WORLD));
	mat4 m = mat4(vec4(lado * tamanho, 0.0), vec4(0.0, tamanho, 0.0, 0.0), vec4(cross(lado, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float ruido = texture(manchas, vec2(UV.x * 0.5 + sorte, UV.y * 0.6 + TIME * 0.9 + sorte)).r;
	float larga = mix(0.85, 0.15, p.y) * sqrt(smoothstep(0.0, 0.30, p.y));
	float corpo = 1.0 - smoothstep(larga * 0.45, larga, abs(p.x + (ruido - 0.5) * 0.9 * p.y));
	float fogo = clamp(corpo * smoothstep(p.y - 0.25, p.y + 0.30, ruido + 0.25), 0.0, 1.0) * COLOR.a;
	// O pé da chama some aos poucos, sem corte reto.
	fogo *= smoothstep(0.02, 0.32, p.y);
	ALBEDO = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.75, 0.30), fogo * (1.0 - p.y * 0.6)) * fogo * 1.25;
	ALPHA = fogo;
}
