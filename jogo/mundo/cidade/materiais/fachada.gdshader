shader_type spatial;
// Paredes da cidade: a janela é desenhada aqui, com fundura de verdade, e não modelada.
// UV em metros (altura negativa para cima, zero no alto do térreo); UV2 = largura de cada vão e altura do andar;
// COLOR = tinta da parede e, no alfa, um número sorteado por prédio.
uniform sampler2D cor_base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relevo : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float metros = 1.6;
uniform float escuro = 1.0;
// Parte do vão e do andar que é janela.
uniform vec2 janela = vec2(0.46, 0.56);
uniform float fundo = 0.2;
// 0: alvenaria com janela de guilhotina. 1: prédio de vidro.
uniform float vidraca : hint_range(0.0, 1.0) = 0.0;

float sorteio(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Iguais no retângulo inteiro: sem isso, o sorteio treme de um ponto da tela para outro.
varying flat vec4 ficha;

void vertex() {
	ficha = vec4(UV2, COLOR.a, 0.0);
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 m = vec2(UV.x, -UV.y);
	vec3 parede = texture(cor_base, UV / metros).rgb;
	float mancha = texture(cor_base, UV * 0.031 + ficha.z).g;
	parede *= escuro * COLOR.rgb * mix(0.72, 1.18, smoothstep(0.2, 0.7, mancha));
	vec3 n = texture(relevo, UV / metros).rgb;
	float aspero = 0.9;
	float brilho = 0.35;
	if (ficha.x > 0.01) {
		vec2 vao = m / ficha.xy;
		vec2 qual = floor(vao);
		vec2 f = (fract(vao) - 0.5) * ficha.xy;
		vec2 meia = janela * ficha.xy * 0.5;
		vec2 fio = fwidth(m) * 0.75 + 0.001;
		// Longe demais, uma janela vale menos que um ponto: tudo vira a média.
		float perto = 1.0 - smoothstep(0.25, 0.7, max(fio.x / ficha.x, fio.y / ficha.y));
		vec2 dentro = smoothstep(meia + fio, meia - fio, abs(f));
		float furo = dentro.x * dentro.y;
		// O olhar entra pelo furo e bate no vidro, que fica recuado.
		vec3 olho = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.12));
		vec2 g = f - olho.xy / olho.z * fundo;
		vec2 no_vidro = smoothstep(meia + fio, meia - fio, abs(g));
		float vidro = no_vidro.x * no_vidro.y;
		float um = sorteio(qual + ficha.z * 57.0);
		float dois = sorteio(qual.yx + ficha.z * 91.0 + 3.1);
		vec2 borda = meia - abs(g);
		float caixilho = max(step(min(borda.x, borda.y), 0.055), (1.0 - vidraca) * step(abs(g.y + meia.y * 0.06), 0.03));
		vec3 cor = mix(vec3(0.035, 0.042, 0.05), COLOR.rgb * 0.34, vidraca) * mix(0.6, 1.3, um);
		float liso = mix(0.1, 0.06, vidraca);
		// Persiana ou cortina, puxada até uma altura qualquer.
		float cortina = step(0.45, um) * step(meia.y - dois * meia.y * 1.9, g.y) * (1.0 - vidraca * 0.55);
		cor = mix(cor, mix(vec3(0.34, 0.32, 0.27), vec3(0.18, 0.17, 0.19), dois), cortina * 0.8);
		// Vidro quebrado: buraco preto de contorno torto.
		float furado = step(dois, 0.12) * step(length((g / meia - vec2(um - 0.5, 0.1)) * vec2(1.0, 0.8)) + 0.3 * sin(atan(g.y, g.x) * 3.0 + um * 40.0) + 0.16 * sin(atan(g.y, g.x) * 8.0 + um * 90.0), 0.72);
		cor = mix(cor, vec3(0.008), furado);
		// Tábuas pregadas, só em alvenaria.
		float tapada = step(0.94, dois) * (1.0 - vidraca);
		float ripa = fract(g.y * 4.2 + um);
		vec3 tabua = vec3(0.27, 0.20, 0.13) * mix(0.55, 1.15, sorteio(vec2(floor(g.y * 4.2 + um), um))) * step(0.1, ripa);
		cor = mix(cor, tabua, tapada);
		cor = mix(cor, mix(vec3(0.24, 0.23, 0.21), vec3(0.1, 0.11, 0.12), max(vidraca, step(0.5, ficha.z))), caixilho * (1.0 - tapada));
		liso = mix(liso, 0.75, max(max(caixilho, tapada), max(furado, cortina * 0.4)));
		// Lado do furo, na sombra.
		vec3 lado = parede * mix(0.34, 0.2, vidraca);
		vec3 aberta = mix(lado, cor, vidro);
		// Peitoril e verga claros, e a sujeira que escorre deles.
		float peitoril = (1.0 - vidraca) * smoothstep(meia.x + 0.12 + fio.x, meia.x + 0.12 - fio.x, abs(f.x)) * max(smoothstep(0.09 + fio.y, 0.09 - fio.y, abs(f.y + meia.y + 0.08)), smoothstep(0.12 + fio.y, 0.12 - fio.y, abs(f.y - meia.y - 0.12)));
		parede = mix(parede, vec3(0.42, 0.4, 0.36) * mix(0.8, 1.1, mancha), peitoril * 0.75);
		float escorre = (1.0 - vidraca) * smoothstep(meia.x, meia.x * 0.6, abs(f.x)) * smoothstep(-meia.y - 1.1, -meia.y - 0.1, f.y) * step(f.y, -meia.y);
		parede *= 1.0 - escorre * 0.35 * um;
		// Painel entre os andares de vidro.
		parede = mix(parede, COLOR.rgb * 0.45, vidraca);
		float alto = step(0.0, m.y);
		furo *= alto;
		vec3 media = mix(parede, mix(vec3(0.07, 0.075, 0.08), COLOR.rgb * 0.3, vidraca), janela.x * janela.y * 0.85 * alto);
		parede = mix(media, mix(parede, aberta, furo), perto);
		float vidro_visto = mix(janela.x * janela.y * alto, furo * vidro, perto);
		aspero = mix(mix(0.9, 0.5, vidraca), liso, vidro_visto);
		brilho = mix(0.35, 0.65, vidro_visto);
		n = mix(n, vec3(0.5, 0.5, 1.0), max(furo * perto, vidraca));
	}
	ALBEDO = parede;
	NORMAL_MAP = n;
	ROUGHNESS = aspero;
	SPECULAR = brilho;
}
