shader_type spatial;
// Paredes da cidade: a janela é desenhada aqui, com fundura de verdade, e não modelada.
// UV em metros (altura negativa para cima, zero no alto do térreo); UV2 = largura de cada vão e altura do andar;
// COLOR = tinta da parede e, no alfa, um número sorteado por prédio.
#include "luz_da_rua.gdshaderinc"
global uniform float relevo_das_texturas;
uniform sampler2D cor_base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D folhagem : source_color, repeat_enable, filter_linear_mipmap;
uniform float metros = 1.6;
uniform float escuro = 1.0;
// Parte do vão e do andar que é janela.
uniform vec2 janela = vec2(0.46, 0.56);
uniform float fundo = 0.2;
// 0: alvenaria com janela de guilhotina. 1: prédio de vidro.
uniform float vidraca : hint_range(0.0, 1.0) = 0.0;
// Blocos de pedra à vista: largura e altura. Zero = sem.
uniform vec2 blocos = vec2(0.0);

// Iguais no retângulo inteiro: sem isso, o sorteio treme de um ponto da tela para outro.
varying flat vec4 ficha;
varying vec3 mundo;

void vertex() {
	ficha = vec4(UV2, COLOR.a, 0.0);
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 m = vec2(UV.x, -UV.y);
	vec2 fio = fwidth(m) * 0.75 + 0.001;
	vec3 tinta = min(COLOR.rgb, vec3(0.9));
	vec3 parede = texture(cor_base, UV / metros).rgb;
	vec3 sujo = texture(manchas, vec2(m.x * 0.021 + ficha.z, m.y * 0.017)).rgb;
	// Escorridos de anos de chuva, mais fortes no alto.
	float escorrido = texture(manchas, vec2(m.x * 0.33 + ficha.z, m.y * 0.012)).r;
	parede *= escuro * tinta * mix(0.7, 1.12, sujo.g) * mix(1.0, 0.72, smoothstep(0.45, 0.8, escorrido));
	vec3 n = texture(relevo, UV / metros).rgb;
	float aspero = 0.9;
	float brilho = 0.35;
	vec3 luz = vec3(0.0);
	float de_perto = 1.0 - smoothstep(0.03, 0.14, max(fio.x, fio.y));
	if (blocos.x > 0.0) {
		vec2 b = m / blocos;
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 junta = abs(fract(b) - 0.5) * blocos;
		float risco = max(step(blocos.x * 0.5 - 0.022, junta.x), step(blocos.y * 0.5 - 0.022, junta.y));
		parede *= mix(1.0, mix(mix(0.9, 1.06, acaso(floor(b))), 0.55, risco), de_perto);
	}
	if (ficha.x > 0.01) {
		vec2 vao = m / ficha.xy;
		vec2 qual = floor(vao);
		vec2 f = (fract(vao) - 0.5) * ficha.xy;
		// Cada prédio de alvenaria tem o seu tipo de janela: estreita, dupla ou quase quadrada.
		float jeito = floor(ficha.z * 2.99) * (1.0 - vidraca);
		vec2 meia = janela * ficha.xy * 0.5 * (jeito == 1.0 ? vec2(1.32, 1.0) : jeito == 2.0 ? vec2(0.86, 1.14) : vec2(1.0));
		// Longe demais, uma janela vale menos que um ponto: tudo vira a média.
		float perto = 1.0 - smoothstep(0.25, 0.7, max(fio.x / ficha.x, fio.y / ficha.y));
		vec2 dentro = smoothstep(meia + fio, meia - fio, abs(f));
		float furo = dentro.x * dentro.y;
		// O olhar entra pelo furo e bate no vidro, que fica recuado.
		vec3 olho = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.12));
		vec2 rumo = olho.xy / olho.z;
		vec2 g = f - rumo * fundo;
		vec2 no_vidro = smoothstep(meia + fio, meia - fio, abs(g));
		float vidro = no_vidro.x * no_vidro.y;
		float um = acaso(qual + ficha.z * 57.0);
		float dois = acaso(qual.yx + ficha.z * 91.0 + 3.1);
		float tres = acaso(qual + ficha.z * 23.0 + 7.7);
		vec2 borda = meia - abs(g);
		float caixilho = step(min(borda.x, borda.y), 0.055);
		if (vidraca < 0.5) {
			caixilho = max(caixilho, step(abs(g.y + meia.y * 0.06), 0.03));
			caixilho = max(caixilho, float(jeito == 1.0) * step(abs(g.x), 0.05));
		}
		// Atrás do vidro há um cômodo de mentira, com teto e parede do fundo que mexem com o olhar.
		// Prédio de vidro: salas largas, de três vãos. De longe basta uma cor.
		float junta = mix(1.0, 3.0, step(0.5, vidraca));
		vec2 cela = vec2(floor(qual.x / junta), qual.y);
		vec2 canto = vec2(f.x + ficha.x * (0.5 + mod(qual.x, junta)), f.y + ficha.y * 0.5);
		vec3 cor = vec3(0.075, 0.07, 0.062);
		if (de_perto > 0.01) {
			cor = mix(cor, comodo_visto(canto, -rumo, vec2(ficha.x * junta, ficha.y), mix(3.4, 5.5, vidraca), cela + ficha.z * 57.0, 0.0), de_perto);
		}
		cor = mix(cor, cor * (tinta * 0.8 + 0.25), vidraca);
		float comodo = clamp(dot(cor, vec3(5.0)), 0.3, 1.6);
		// Quase toda a cidade está sem luz; uma janela ou outra ainda tem vela ou lampião.
		float acesa = step(0.984, tres) * smoothstep(0.35, 0.9, noite);
		vec3 lume = vec3(1.0, 0.52, 0.2) * comodo * 1.5 * acesa;
		// Persiana ou cortina, puxada até uma altura qualquer.
		float cortina = step(0.68, um) * step(meia.y - dois * meia.y * 1.9, g.y) * (1.0 - vidraca * 0.55);
		float prega = 0.92 + 0.08 * sin(g.x * 38.0 + um * 9.0) * de_perto;
		cor = mix(cor, mix(vec3(0.36, 0.33, 0.27), vec3(0.17, 0.16, 0.18), dois) * prega, cortina * 0.8);
		lume *= mix(1.0, 0.45, cortina);
		// Vidro quebrado: buraco preto de contorno torto.
		float furado = step(dois, 0.12) * step(length((g / meia - vec2(um - 0.5, 0.1)) * vec2(1.0, 0.8)) + 0.3 * sin(atan(g.y, g.x) * 3.0 + um * 40.0) + 0.16 * sin(atan(g.y, g.x) * 8.0 + um * 90.0), 0.72);
		cor = mix(cor, cor * 0.3, furado);
		// Tábuas pregadas, só em alvenaria.
		float tapada = step(0.94, dois) * (1.0 - vidraca);
		float ripa = fract(g.y * 4.2 + um);
		vec3 tabua = vec3(0.27, 0.20, 0.13) * mix(0.55, 1.15, acaso(vec2(floor(g.y * 4.2 + um), um))) * step(0.1, ripa);
		cor = mix(cor, tabua, tapada);
		// Ar-condicionado na metade de baixo de umas poucas.
		float aparelho = step(0.72, tres) * step(tres, 0.86) * (1.0 - vidraca) * step(abs(g.x), 0.34) * step(g.y, -meia.y + 0.44);
		vec3 caixa = vec3(0.42, 0.41, 0.37) * (0.55 + 0.45 * step(0.35, fract(g.y * 16.0))) * mix(0.6, 1.0, um);
		cor = mix(cor, caixa, aparelho);
		cor = mix(cor, mix(vec3(0.24, 0.23, 0.21), vec3(0.07, 0.08, 0.09), max(vidraca, step(0.5, ficha.z))), caixilho * (1.0 - tapada));
		float limpo = (1.0 - max(max(caixilho, tapada), max(furado, aparelho)));
		// Cada vidraça fica um nadinha torta: é o que faz o reflexo de uma fachada de verdade parecer partido.
		vec3 no_mundo = normalize((INV_VIEW_MATRIX * vec4(NORMAL + TANGENT * (um - 0.5) * 0.05 + BINORMAL * (dois - 0.5) * 0.04, 0.0)).xyz);
		vec3 de_onde = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float rasante = pow(1.0 - clamp(dot(no_mundo, de_onde), 0.0, 1.0), 4.0);
		float espelha = mix(0.07, 0.2, vidraca) + mix(0.6, 0.65, vidraca) * rasante;
		vec3 espelho = reflexo_da_rua(reflect(-de_onde, no_mundo), um * 0.4 + ficha.z * 5.0) * mix(vec3(1.0), tinta * 1.7 + 0.25, vidraca);
		espelho *= espelha * mix(0.75, 1.0, sujo.r);
		// Lado do furo, na sombra.
		vec3 lado = parede * mix(0.34, 0.2, vidraca) * mix(0.7, 1.25, step(f.y, 0.0));
		// Peitoril e verga claros, e a sujeira que escorre deles.
		float peitoril = (1.0 - vidraca) * smoothstep(meia.x + 0.12 + fio.x, meia.x + 0.12 - fio.x, abs(f.x)) * max(smoothstep(0.09 + fio.y, 0.09 - fio.y, abs(f.y + meia.y + 0.08)), smoothstep(0.12 + fio.y, 0.12 - fio.y, abs(f.y - meia.y - 0.12)));
		float faixa = (1.0 - vidraca) * step(mod(qual.y + 1.0 + floor(ficha.z * 7.0), 4.0 + floor(ficha.z * 3.0)), 0.5) * smoothstep(ficha.y * 0.5 - 0.42 - fio.y, ficha.y * 0.5 - 0.42 + fio.y, f.y);
		parede = mix(parede, mix(vec3(0.42, 0.4, 0.36), tinta * 0.7, 0.4) * mix(0.75, 1.1, sujo.g), max(peitoril, faixa) * 0.8);
		parede *= 1.0 - faixa * 0.45 * smoothstep(0.1 + fio.y, 0.1 - fio.y, abs(f.y - ficha.y * 0.5 + 0.42));
		// Sombra curta embaixo da verga e do peitoril.
		parede *= 1.0 - 0.4 * (1.0 - vidraca) * de_perto * smoothstep(meia.x + 0.14, meia.x + 0.1, abs(f.x)) * smoothstep(0.16, 0.0, -meia.y - 0.17 - f.y) * step(f.y, -meia.y - 0.17);
		float escorre = (1.0 - vidraca) * smoothstep(meia.x, meia.x * 0.6, abs(f.x)) * smoothstep(-meia.y - 1.1, -meia.y - 0.1, f.y) * step(f.y, -meia.y);
		parede *= 1.0 - escorre * 0.4 * um;
		// Painel entre os andares de vidro.
		parede = mix(parede, tinta * 0.3, vidraca);
		vec3 aberta = mix(lado, cor, vidro);
		float alto = step(0.0, m.y);
		furo *= alto;
		float limpa = furo * vidro * limpo * mix(1.0, 0.35, cortina * (1.0 - vidraca) * 0.6);
		float parte = janela.x * janela.y * alto;
		vec3 media = mix(parede, vec3(0.04), parte * 0.85);
		parede = mix(media, mix(parede, aberta, furo), perto);
		luz = espelho * mix(parte * 0.8, limpa, perto) + lume * mix(parte, furo * vidro * (1.0 - tapada) * (1.0 - caixilho * 0.8), perto);
		float vidro_visto = mix(parte, furo * vidro * limpo, perto);
		// O painel dos prédios de vidro também brilha um pouco.
		luz += espelho * vidraca * (1.0 - vidro_visto) * 0.3 * alto;
		aspero = mix(mix(0.9, 0.45, vidraca), 0.09, vidro_visto);
		brilho = mix(0.35, 0.6, vidro_visto);
		n = mix(n, vec3(0.5, 0.5, 1.0), max(furo * perto, vidraca));
	}
	float verde = hera(manchas, mundo) * (1.0 - vidraca);
	if (verde > 0.01) {
		vec3 folha = texture(folhagem, vec2(mundo.x + mundo.z, mundo.y) * 0.42).rgb;
		float claro = dot(folha, vec3(0.33));
		parede = mix(parede, mix(vec3(0.015, 0.03, 0.008), vec3(0.16, 0.22, 0.05), smoothstep(0.1, 0.55, claro)), verde);
		luz *= 1.0 - verde;
		aspero = mix(aspero, 0.85, verde);
	}
	ALBEDO = parede * fundo_da_rua(mundo.y);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = relevo_das_texturas;
	ROUGHNESS = aspero;
	SPECULAR = brilho;
	EMISSION = luz;
}
