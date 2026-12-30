shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// Capim, ou samambaia na mata, em volta da câmera. São sempre as mesmas touceiras: quem fica para trás reaparece na frente.
uniform sampler2D foto : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D cobertura : repeat_disable, filter_linear;
uniform sampler2D alturas : repeat_disable, filter_linear;
uniform vec2 canto = vec2(-1152.0, -1216.0);
uniform vec2 tamanho = vec2(2304.0, 1792.0);
uniform float passo = 4.0;
uniform float lado = 34.0;
uniform bool na_mata = false;
uniform vec3 tom : source_color = vec3(1.0);
varying float claro;

void vertex() {
	vec3 olho = CAMERA_POSITION_WORLD;
	vec2 aqui = MODEL_MATRIX[3].xz;
	vec2 p = mod(aqui - olho.xz + lado * 0.5, lado) - lado * 0.5 + olho.xz;
	vec2 parte = (p - canto) / tamanho;
	vec4 c = textureLod(cobertura, parte, 0.0);
	float sorte = fract(sin(dot(floor(aqui * 7.0), vec2(12.9898, 78.233))) * 43758.5453);
	float mata = smoothstep(0.35, 0.6, c.g + (sorte - 0.5) * 0.4);
	float cresce = step(0.9, c.a) * step(c.r, 0.3 + sorte * 0.2) * (na_mata ? mata : (1.0 - mata * step(sorte, 0.8)) * step(c.b, 0.25 + sorte * 0.3));
	float longe = distance(p, olho.xz);
	float t = cresce * (0.45 + 0.6 * sorte) * (1.0 - smoothstep(lado * 0.18, lado * 0.5, longe));
	// Na praia e na pedra nua não nasce nada.
	t *= step(0.0, min(min(parte.x, parte.y), min(1.0 - parte.x, 1.0 - parte.y)));
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * t;
	float solto = max(VERTEX.y, 0.0);
	float vento = sin(TIME * 1.6 + p.x * 0.5 + p.y * 0.3) + 0.4 * sin(TIME * 3.9 + p.y);
	v.xz += vec2(vento, vento * 0.5) * 0.06 * solto * solto * t;
	// Um ponto do relevo por canto da malha de 4 m.
	vec2 malha = (p - canto) / passo + 0.5;
	float y = textureLod(alturas, malha / vec2(textureSize(alturas, 0)), 0.0).r;
	claro = mix(0.75, 1.2, fract(sorte * 7.3)) * mix(0.55, 1.0, smoothstep(0.0, 0.35, VERTEX.y));
	VERTEX = (VIEW_MATRIX * vec4(p.x + v.x, y + v.y - 0.03, p.y + v.z, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(foto, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = c.rgb * tom * claro;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	BACKLIGHT = c.rgb * tom * 0.4;
}
