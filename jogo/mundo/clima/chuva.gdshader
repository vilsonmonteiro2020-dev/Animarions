shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Milhares de riscos em um só desenho. A placa de vídeo calcula tudo: cada risco cai,
// dá a volta ao chegar embaixo e acompanha a câmera, então a chuva nunca acaba.
uniform vec3 area = vec3(22.0, 11.0, 22.0);
uniform vec3 queda = vec3(1.6, -15.0, 0.7);
uniform vec3 cor : source_color = vec3(0.78, 0.84, 0.90);
uniform float forca : hint_range(0.0, 2.0) = 1.0;
uniform float clarao = 0.0;
// Só chove depois da frente do prédio; a marquise protege a porta.
uniform float inicio_z = 13.35;
uniform vec4 marquise = vec4(32.0, 13.0, 42.0, 15.6);
uniform float altura_marquise = 2.9;
// Telhados perto da câmera, na cidade: x e z do começo e do fim, e a altura de cada um.
uniform int quantos_tetos = 0;
uniform vec4 tetos[8];
uniform float alturas[8];
// Parte dos pingos que cai: garoa ou temporal.
uniform float quanto = 1.0;
// No mundo aberto o chão sobe e desce: um ponto do relevo a cada 4 m.
uniform bool no_vale = false;
uniform sampler2D relevo : repeat_disable, filter_linear;

float chao_em(vec2 p) {
	if (!no_vale) return 0.0;
	// Em cima do mar, a chuva bate na água.
	return max(textureLod(relevo, ((p - vec2(-1152.0, -1216.0)) / 4.0 + 0.5) / vec2(textureSize(relevo, 0)), 0.0).r, -2.2);
}
varying float some;

void vertex() {
	vec3 camera = CAMERA_POSITION_WORLD;
	float sorte = fract(VERTEX.x * 13.7 + VERTEX.z * 7.3);
	vec3 rapidez = queda * (0.85 + 0.3 * sorte);
	vec3 ponto = VERTEX + rapidez * TIME;
	ponto = mod(ponto - camera, area) - area * 0.5 + camera;
	ponto.y += 1.5;
	vec3 direcao = normalize(rapidez);
	vec3 para_camera = camera - ponto;
	float longe = length(para_camera);
	vec3 lado = normalize(cross(direcao, para_camera));
	bool coberto = ponto.x > marquise.x && ponto.x < marquise.z && ponto.z < marquise.w && ponto.y < altura_marquise;
	for (int i = 0; i < quantos_tetos; i++) {
		coberto = coberto || (ponto.x > tetos[i].x && ponto.z > tetos[i].y && ponto.x < tetos[i].z && ponto.z < tetos[i].w && ponto.y < alturas[i]);
	}
	coberto = coberto || fract(sorte * 37.0) > quanto;
	some = (ponto.z < inicio_z || coberto || ponto.y < chao_em(ponto.xz)) ? 0.0 : 1.0;
	some *= smoothstep(0.5, 1.6, longe) * (1.0 - smoothstep(area.x * 0.36, area.x * 0.5, longe));
	ponto += lado * (UV.x - 0.5) * (0.005 + 0.0015 * longe) * step(0.001, some);
	ponto += direcao * (UV.y - 0.5) * mix(0.45, 1.0, sorte) * step(0.001, some);
	VERTEX = (VIEW_MATRIX * vec4(ponto, 1.0)).xyz;
}

void fragment() {
	float risco = (1.0 - abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = cor * (1.0 + clarao * 3.0);
	ALPHA = risco * some * 0.42 * forca;
}
