shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Coroa de água que pula quando o pingo bate no chão. Também um só desenho.
uniform float raio = 9.0;
uniform vec3 cor : source_color = vec3(0.80, 0.86, 0.92);
uniform float inicio_z = 13.35;
uniform vec4 marquise = vec4(32.0, 13.0, 42.0, 15.6);
uniform int quantos_tetos = 0;
uniform vec4 tetos[8];
uniform float quanto = 1.0;
uniform float altura = 0.012;
// No mundo aberto o chão sobe e desce: um ponto do relevo a cada 4 m.
uniform bool no_vale = false;
uniform sampler2D relevo : repeat_disable, filter_linear;

float chao_em(vec2 p) {
	if (!no_vale) return 0.0;
	// Em cima do mar, a chuva bate na água.
	return max(textureLod(relevo, ((p - vec2(-1152.0, -1216.0)) / 4.0 + 0.5) / vec2(textureSize(relevo, 0)), 0.0).r, -2.2);
}
varying float vida;
varying float some;

float sorteio(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	float tempo = TIME * 2.6 + VERTEX.y;
	vida = fract(tempo);
	float volta = mod(floor(tempo), 97.0);
	vec2 novo = VERTEX.xz + vec2(sorteio(VERTEX.xz + volta), sorteio(VERTEX.zx - volta)) * raio;
	vec3 camera = CAMERA_POSITION_WORLD;
	vec3 ponto = vec3(0.0, altura, 0.0);
	ponto.xz = mod(novo - camera.xz, vec2(raio * 2.0)) - vec2(raio) + camera.xz;
	ponto.y += chao_em(ponto.xz);
	bool coberto = ponto.x > marquise.x && ponto.x < marquise.z && ponto.z < marquise.w;
	for (int i = 0; i < quantos_tetos; i++) {
		coberto = coberto || (ponto.x > tetos[i].x && ponto.z > tetos[i].y && ponto.x < tetos[i].z && ponto.z < tetos[i].w);
	}
	coberto = coberto || fract(VERTEX.y * 37.0) > quanto;
	some = (ponto.z < inicio_z || coberto) ? 0.0 : 1.0;
	some *= 1.0 - smoothstep(raio * 0.6, raio, distance(ponto, camera));
	float grande = mix(0.025, 0.075, vida) * step(0.001, some);
	vec3 lado = normalize(vec3(camera.z - ponto.z, 0.0, ponto.x - camera.x));
	ponto += lado * (UV.x - 0.5) * 2.0 * grande + vec3(0.0, 1.0, 0.0) * (1.0 - UV.y) * grande * 1.3;
	VERTEX = (VIEW_MATRIX * vec4(ponto, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float arco = abs(p.y - (0.15 + 0.75 * p.x * p.x));
	float gotas = 0.55 + 0.45 * sin(p.x * 22.0);
	ALBEDO = cor;
	ALPHA = smoothstep(0.24, 0.0, arco) * gotas * (1.0 - vida) * some * 0.55;
}
