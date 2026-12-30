shader_type spatial;
// Camada de sangue por cima de um corpo: feridas que abrem e escorrem, mais sujeira geral.
// Cada ferida vem em três linhas de matriz que levam o ponto da pele ao espaço do osso;
// por isso a mancha acompanha o corpo quando ele se mexe.
render_mode blend_mix, depth_draw_never, cull_back;

#include "res://sangue/liquido.gdshaderinc"

const int FERIDAS = 4;

uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 linhas[12];
// raio, comprimento do escorrido, quanto secou, livre
uniform vec4 estado[4];
// Sujeira espalhada pela pele, para as mãos do jogador.
uniform float sujeira : hint_range(0.0, 1.0) = 0.0;
uniform float sujeira_seca : hint_range(0.0, 1.0) = 0.0;
uniform float escala = 7.0;
// Lente própria da primeira pessoa, em graus. Zero desliga.
uniform float lente = 0.0;

varying vec3 lugar;

void vertex() {
	lugar = VERTEX;
	VERTEX += NORMAL * 0.0012;
	if (lente > 0.0) {
		float foco = 1.0 / tan(radians(lente) * 0.5);
		PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * foco;
		PROJECTION_MATRIX[0][0] = foco * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		Z_CLIP_SCALE = 0.2995;
	}
}

float mancha(int i, vec3 p, out float seco) {
	vec4 e = estado[i];
	seco = e.z;
	if (e.x <= 0.0) {
		return 0.0;
	}
	vec4 q = vec4(p, 1.0);
	vec3 d = vec3(dot(linhas[i * 3], q), dot(linhas[i * 3 + 1], q), dot(linhas[i * 3 + 2], q));
	vec2 chao = d.xy + d.zy * 0.7;
	float ruga = texture(manchas, chao * 4.0 + float(i) * 0.37).r * 0.6 + texture(manchas, chao * 13.0).g * 0.4;
	// Rasgo comprido no meio, com a pele suja em volta.
	float longe = length(d * vec3(1.7, 0.75, 1.7)) / e.x;
	float corte = max(smoothstep(0.55, 0.25, longe + (ruga - 0.4) * 0.5), 0.55 * smoothstep(1.25, 0.6, longe + (ruga - 0.4) * 2.0));
	// Fios que descem: estreitos, cada um com seu comprimento.
	float volta = (d.x + d.z * 0.8) / e.x;
	float fio = texture(manchas, vec2(volta * 0.16 + float(i) * 0.21, -d.y * 0.25)).r;
	float comprimento = e.y * smoothstep(0.15, 0.60, fio) * (1.0 - 0.45 * abs(volta));
	float desce = step(d.y, 0.0) * smoothstep(0.0, 0.03, comprimento + d.y)
		* smoothstep(1.0, 0.75, abs(volta)) * smoothstep(0.26, 0.38, fio) * step(length(d.xz), e.x * 2.2);
	return max(corte, desce * 0.8);
}

void fragment() {
	float total = 0.0;
	float seco = 0.0;
	for (int i = 0; i < FERIDAS; i++) {
		float s;
		float m = mancha(i, lugar, s);
		if (m > total) {
			total = m;
			seco = s;
		}
	}
	if (sujeira > 0.0) {
		float grosso = texture(manchas, UV * escala).r;
		float fino = texture(manchas, UV * escala * 3.7 + 0.3).g;
		float campo = grosso * 0.7 + fino * 0.3;
		float corte = mix(0.95, 0.30, sujeira);
		float s = smoothstep(corte, corte + 0.16, campo) * 0.9;
		if (s > total) {
			total = s;
			seco = sujeira_seca;
		}
	}
	if (total < 0.03) {
		discard;
	}
	ALBEDO = cor_do_sangue(total * 0.8, seco);
	ALPHA = smoothstep(0.03, 0.5, total) * 0.94;
	ROUGHNESS = aspereza_do_sangue(seco) + 0.17;
	SPECULAR = mix(0.55, 0.3, seco);
}
