shader_type spatial;
// A frente das lojas e portarias fechadas, um retângulo por loja.
// UV em metros a partir do canto; UV2 = tipo (0 vitrine, 1 porta de aço, 2 portaria, 3 parede, 4 tapume) e largura.
#include "luz_da_rua.gdshaderinc"
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D folhagem : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cor_base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D aco : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tabuas : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grafite : source_color, filter_linear_mipmap;
uniform sampler2D anuncios : source_color, filter_linear_mipmap;

float sorteio(float p) { return fract(sin(p * 78.233 + 1.7) * 43758.5453); }

// Iguais no retângulo inteiro: sem isso, o sorteio treme de um ponto da tela para outro.
varying flat vec4 ficha;
varying vec3 mundo;

void vertex() {
	ficha = vec4(UV2, COLOR.a, 0.0);
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

float faixa(float v, float de, float ate, float fio) {
	return smoothstep(de - fio, de + fio, v) * smoothstep(ate + fio, ate - fio, v);
}

void fragment() {
	vec2 m = vec2(UV.x, -UV.y);
	float larga = ficha.y;
	int tipo = int(ficha.x + 0.5);
	float s = ficha.z;
	float fio = max(fwidth(m.x), fwidth(m.y)) * 0.75 + 0.001;
	vec3 parede = texture(cor_base, UV * 0.4).rgb * COLOR.rgb * 0.62;
	vec3 sujo = texture(manchas, vec2(mundo.x + mundo.z, mundo.y) * vec2(0.23, 0.05)).rgb;
	// Respingo da calçada embaixo, escorrido de cima.
	parede *= mix(0.5, 1.0, smoothstep(0.0, 1.3, m.y + sujo.r * 0.9)) * mix(1.0, 0.66, smoothstep(0.5, 0.85, sujo.g));
	// Rodapé de granito.
	parede = mix(parede, vec3(0.10, 0.095, 0.09) * mix(0.7, 1.2, sujo.b), step(m.y, 0.55) * 0.8);
	parede *= 1.0 - 0.5 * smoothstep(0.03 + fio, 0.03 - fio, abs(m.y - 0.57));
	vec3 n = texture(relevo, UV * 0.4).rgb;
	float aspero = 0.88;
	float espelho = 0.0;
	vec3 olho = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.15));
	float fundura = tipo == 2 ? 0.45 : 0.16;
	vec2 g = m - olho.xy / olho.z * fundura;
	float a = 0.32;
	float b = larga - 0.32;
	float alto = 3.1;
	if (tipo == 2) {
		float meio = larga * 0.5;
		a = max(meio - 1.25, 0.3);
		b = min(meio + 1.25, larga - 0.3);
		alto = 2.75;
	}
	float furo = faixa(m.x, a, b, fio) * step(m.y, alto);
	float no_fundo = faixa(g.x, a, b, fio) * smoothstep(alto + fio, alto - fio, g.y);
	vec3 cor = parede * 0.3;
	float liso = 0.88;
	if (tipo == 0) {
		// Vitrine: mureta, montantes, porta de um lado e o escuro lá dentro.
		float porta_a = s < 0.5 ? a : b - 1.0;
		float porta = faixa(g.x, porta_a, porta_a + 1.0, fio);
		float mureta = (1.0 - porta) * step(g.y, 0.5);
		float passo = (b - a) / max(1.0, floor((b - a) / 1.5));
		float montante = 1.0 - faixa(abs(fract((g.x - a) / passo) - 0.5) * passo, -1.0, passo * 0.5 - 0.04, fio);
		montante = max(montante, max(step(alto - 0.09, g.y), porta * max(step(g.y, 0.25), step(abs(g.x - porta_a - 0.5), 0.5) * step(0.45, abs(g.x - porta_a - 0.5)))));
		// Um cômodo de mentira: o fundo fica 2 m para dentro e mexe com o olhar.
		vec2 sala = m - olho.xy / olho.z * 2.0;
		float estante = step(0.12, fract(sala.y * 1.9)) * step(0.06, fract(sala.x * 0.8));
		vec3 fundo_loja = mix(vec3(0.012), vec3(0.06, 0.055, 0.05) * (0.5 + sorteio(floor(sala.x * 5.0) + floor(sala.y * 1.9) * 17.0)), estante * step(sala.y, 2.0) * step(0.0, sala.y));
		cor = fundo_loja;
		liso = 0.07;
		// Jornal colado por dentro em algumas.
		float jornal = step(0.62, sorteio(s * 9.0)) * step(0.16, sorteio(floor(g.x * 2.2) + floor(g.y * 1.7) * 7.0 + s * 31.0));
		cor = mix(cor, vec3(0.32, 0.30, 0.24) * mix(0.7, 1.0, sorteio(floor(g.y * 34.0) + floor(g.x * 2.2) * 3.0)), jornal);
		// Buraco de pedrada.
		vec2 pedra = g - vec2(mix(a, b, sorteio(s * 3.0)), 1.6);
		float raio = 0.62 + 0.24 * sin(atan(pedra.y, pedra.x) * 3.0 + s * 30.0) + 0.12 * sin(atan(pedra.y, pedra.x) * 10.0 + s * 70.0);
		float quebrado = step(0.55, sorteio(s * 5.0)) * step(length(pedra), raio);
		cor = mix(cor, fundo_loja * 0.6, quebrado);
		liso = mix(liso, 0.9, max(quebrado, jornal * 0.5));
		vec3 madeira = mix(vec3(0.10, 0.10, 0.11), COLOR.rgb * vec3(0.18, 0.24, 0.2), step(0.5, sorteio(s * 13.0)));
		cor = mix(cor, madeira, max(montante, mureta));
		liso = mix(liso, 0.6, max(montante, mureta));
		espelho = (1.0 - max(montante, mureta)) * (1.0 - quebrado) * (1.0 - jornal * 0.4);
	} else if (tipo == 1) {
		cor = texture(aco, vec2(g.x, -g.y) * 0.5).rgb * mix(vec3(0.6), vec3(0.85, 0.82, 0.76), sorteio(s * 7.0));
		cor *= 0.75 + 0.25 * smoothstep(0.0, 0.2, fract(g.y * 9.0));
		liso = 0.55;
		if (s < 0.6 && b - a > 2.0) {
			vec2 q = vec2((g.x - a - 0.2) / (b - a - 0.4), 1.0 - (g.y - 0.2) / (b - a - 0.4));
			if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
				vec4 traco = texture(grafite, vec2((floor(sorteio(s * 41.0) * 3.99) + clamp(q.x, 0.01, 0.99)) * 0.25, q.y));
				cor = mix(cor, traco.rgb * 0.8, traco.a);
			}
		}
	} else if (tipo == 2) {
		float x = g.x - (a + b) * 0.5;
		float folha = max(step(abs(x), 0.025), max(step(1.0, abs(x)), step(2.3, g.y)));
		float vidro = step(0.12, abs(x)) * step(abs(x), 0.88) * step(0.35, g.y) * step(g.y, 2.15);
		cor = mix(vec3(0.10, 0.075, 0.05), vec3(0.012), vidro);
		cor = mix(cor, vec3(0.05), folha);
		liso = mix(0.5, 0.08, vidro);
		espelho = vidro;
	} else if (tipo == 4) {
		cor = texture(tabuas, vec2(g.y, g.x) * 0.5).rgb * vec3(0.9, 0.82, 0.7);
		liso = 0.9;
	} else {
		furo = 0.0;
		// Lambe-lambes repetidos na parede.
		if (s < 0.7 && larga > 2.0) {
			vec2 q = (m - vec2(0.45, 0.75)) / vec2(1.05, 1.25);
			if (q.x > 0.0 && q.y > 0.0 && q.y < 1.6 && m.x < larga - 0.4) {
				vec2 folha = floor(q);
				vec2 f = fract(q);
				float tem = step(0.25, sorteio(folha.x + folha.y * 5.0 + s * 19.0)) * step(0.03, f.x) * step(f.x, 0.97) * step(0.03, f.y) * step(f.y, 0.97);
				float arte = floor(sorteio(s * 23.0 + floor(folha.x * 0.5)) * 10.0);
				vec2 uv = (vec2(mod(arte, 4.0), floor(arte * 0.25)) + vec2(f.x, 1.0 - f.y) * 0.98 + 0.01) * 0.25;
				parede = mix(parede, texture(anuncios, uv).rgb * 0.8, tem);
			}
		}
	}
	vec3 aberta = mix(parede * 0.3, cor, no_fundo);
	parede = mix(parede, aberta, furo);
	aspero = mix(aspero, liso, furo * no_fundo);
	// Faixa do letreiro.
	float testa = step(3.15, m.y) * step(m.y, 4.1) * float(tipo < 2);
	parede = mix(parede, COLOR.rgb * mix(vec3(0.14, 0.13, 0.12), vec3(0.22, 0.2, 0.17), s), testa);
	vec3 no_mundo = normalize((INV_VIEW_MATRIX * vec4(NORMAL + TANGENT * (s - 0.5) * 0.04, 0.0)).xyz);
	vec3 de_onde = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float rasante = pow(1.0 - clamp(dot(no_mundo, de_onde), 0.0, 1.0), 4.0);
	vec3 luz = reflexo_da_rua(reflect(-de_onde, no_mundo), s * 5.0) * (0.22 + 0.6 * rasante) * espelho * furo * no_fundo * mix(0.7, 1.0, sujo.b);
	float verde = hera(manchas, mundo) * (1.0 - 0.55 * furo);
	if (verde > 0.01) {
		vec3 folha = texture(folhagem, vec2(mundo.x + mundo.z, mundo.y) * 0.42).rgb;
		parede = mix(parede, mix(vec3(0.015, 0.03, 0.008), vec3(0.16, 0.22, 0.05), smoothstep(0.1, 0.55, dot(folha, vec3(0.33)))), verde);
		luz *= 1.0 - verde;
	}
	ALBEDO = parede * fundo_da_rua(mundo.y);
	EMISSION = luz;
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), max(furo, testa));
	ROUGHNESS = aspero;
	SPECULAR = 0.5;
}
