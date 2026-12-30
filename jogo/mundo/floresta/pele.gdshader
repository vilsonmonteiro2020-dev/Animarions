shader_type spatial;
render_mode diffuse_burley;
// Pele molhada de dinossauro: foto, cor própria da peça e escamas miúdas por cima.
// O corpo respira, balança a cauda e vira a cabeça aqui mesmo, sem esqueleto.
uniform sampler2D foto : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D escamas : filter_linear_mipmap, repeat_enable;
uniform vec3 cor_base : source_color = vec3(1.0);
uniform float escamas_por_metro = 9.0;
uniform float forca_escamas : hint_range(0.0, 1.0) = 0.5;
uniform float aspereza : hint_range(0.0, 1.0) = 0.34;
uniform float molhado : hint_range(0.0, 1.0) = 1.0;
// Medidas do modelo: altura do pescoço, onde começa a cabeça e altura do quadril.
uniform vec3 corpo = vec3(0.95, 0.2, 0.55);
uniform float olhar = 0.0;
uniform float ritmo = 1.0;
varying vec3 aqui;
varying vec3 normal_do_corpo;

void vertex() {
	aqui = VERTEX;
	float tempo = TIME * ritmo;
	float cauda = smoothstep(-0.05, -0.95, VERTEX.z);
	float cabeca = smoothstep(corpo.y, corpo.y + 0.45, VERTEX.z) * smoothstep(corpo.z, corpo.x, VERTEX.y);
	float peito = smoothstep(0.55, 0.1, abs(VERTEX.z - 0.12)) * smoothstep(corpo.z - 0.15, corpo.z + 0.2, VERTEX.y) * (1.0 - cabeca);
	VERTEX.x *= 1.0 + sin(tempo * 1.5) * 0.035 * peito;
	VERTEX.x += sin(tempo * 0.85 + VERTEX.z * 3.2) * 0.13 * cauda * cauda;
	VERTEX.y += sin(tempo * 0.6 + VERTEX.z * 2.0) * 0.03 * cauda * cauda;
	// Peso de uma perna para a outra. Os pés não saem do lugar.
	VERTEX.x += sin(tempo * 0.45) * 0.02 * smoothstep(0.12, corpo.z, VERTEX.y);
	float giro = (olhar + sin(tempo * 0.7) * 0.07) * cabeca;
	mat2 volta = mat2(vec2(cos(giro), -sin(giro)), vec2(sin(giro), cos(giro)));
	VERTEX.xz = volta * (VERTEX.xz - vec2(0.0, corpo.y)) + vec2(0.0, corpo.y);
	NORMAL.xz = volta * NORMAL.xz;
	VERTEX.y += sin(tempo * 1.5 - 0.6) * 0.012 * cabeca;
	normal_do_corpo = NORMAL;
}

vec3 olhar_escamas(vec2 uv) { return texture(escamas, uv).rgb; }

void fragment() {
	// Três projeções: as escamas não esticam nem mostram emenda.
	vec3 peso = pow(abs(normalize(normal_do_corpo)), vec3(4.0));
	peso /= peso.x + peso.y + peso.z;
	vec3 lugar = aqui * escamas_por_metro;
	vec3 ex = olhar_escamas(lugar.zy);
	vec3 ey = olhar_escamas(lugar.xz);
	vec3 ez = olhar_escamas(lugar.xy);
	vec3 empurrao = vec3(0.0, ex.g - 0.5, ex.r - 0.5) * peso.x + vec3(ey.r - 0.5, 0.0, ey.g - 0.5) * peso.y + vec3(ez.r - 0.5, ez.g - 0.5, 0.0) * peso.z;
	float altura = ex.b * peso.x + ey.b * peso.y + ez.b * peso.z;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(empurrao, 0.0)).xyz / length(MODEL_MATRIX[1].xyz) * 1.5 * forca_escamas);
	NORMAL_MAP = texture(relevo, UV).rgb;
	vec3 base = texture(foto, UV).rgb * cor_base;
	base *= mix(1.0, mix(0.55, 1.08, altura), forca_escamas);
	ALBEDO = base * mix(1.0, 0.88, molhado);
	// A água escorre: por cima brilha mais que na barriga.
	float cima = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	ROUGHNESS = mix(aspereza + 0.35, mix(aspereza + 0.2, aspereza + 0.02, cima), molhado);
	SPECULAR = 0.45;
}
