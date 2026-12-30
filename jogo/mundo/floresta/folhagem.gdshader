shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Folhas recortadas que balançam no vento e brilham molhadas.
uniform float brilho = 0.22;
uniform sampler2D cor_folha : source_color, repeat_disable, filter_linear_mipmap;
uniform vec3 tom : source_color = vec3(1.0);
uniform float balanco = 0.12;

void vertex() {
	vec3 lugar = MODEL_MATRIX[3].xyz;
	float solto = COLOR.r; // 0 na raiz, 1 na ponta
	float vento = sin(TIME * 1.7 + lugar.x * 0.4 + VERTEX.y) + 0.5 * sin(TIME * 4.3 + lugar.z + VERTEX.x * 2.0);
	VERTEX.xz += vec2(vento, vento * 0.6) * balanco * solto;
}

void fragment() {
	vec4 foto = texture(cor_folha, UV);
	ALBEDO = foto.rgb * tom;
	ALPHA = foto.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.62 + (0.22 - brilho) * 1.5;
	SPECULAR = brilho;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	BACKLIGHT = foto.rgb * 0.12;
}
