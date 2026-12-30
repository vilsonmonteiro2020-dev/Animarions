shader_type spatial;
// Pintura de carro: foto, relevo, verniz com reflexo, barro, poeira, gotas de chuva e lanternas acesas.
// O reflexo é calculado, e não um espelho do cenário: custa pouco e funciona em celular simples.

uniform sampler2D cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D manchas : hint_default_white, filter_linear_mipmap, repeat_enable;
// Vermelho e verde: inclinação da gota. Azul: onde há gota.
uniform sampler2D gotas : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float verniz = 1.0;
uniform float barro : hint_range(0.0, 1.0) = 0.6;
uniform float molhado : hint_range(0.0, 1.0) = 0.0;
// Cor do céu que a pintura reflete: escura de tempestade lá fora, quase nada na garagem.
// De noite a pintura quase não tem o que refletir.
global uniform float noite;
uniform vec3 ceu : source_color = vec3(0.62, 0.72, 0.85);
// Meio de cada luz (o lado direito é o espelho do esquerdo) e, em w, o raio.
uniform vec4 farol = vec4(0.0);
uniform vec4 lanterna = vec4(0.0);
uniform vec4 giroflex = vec4(0.0);
uniform float farol_aceso = 0.0;
uniform float lanterna_acesa = 0.0;
// x: lado azul, y: lado vermelho.
uniform vec2 giro_aceso = vec2(0.0);

varying vec3 lugar;
varying vec3 virado;

void vertex() {
	lugar = VERTEX;
	virado = NORMAL;
}

float dentro(vec4 luz) {
	return luz.w > 0.0 ? smoothstep(1.0, 0.72, length(vec3(abs(lugar.x), lugar.yz) - luz.xyz) / luz.w) : 0.0;
}

float janela(vec3 r, vec3 centro, float borrao) {
	return smoothstep(0.88 - borrao * 0.7, 0.975 + borrao * 0.02, dot(r, centro)) * (1.0 - borrao * 0.6);
}

void fragment() {
	vec3 ceu_agora = ceu * mix(1.0, 0.16, noite);
	vec3 tinta = texture(cor, UV).rgb;
	vec3 mapa = texture(orm, UV).rgb;
	vec3 lado = abs(virado);
	// Projeção pelo lado que a chapa olha: o detalhe não estica nem depende da textura do modelo.
	vec2 chapa = lado.y > max(lado.x, lado.z) ? lugar.xz : (lado.x > lado.z ? lugar.zy : lugar.xy);
	float nuvem = texture(manchas, chapa * 0.45).r;
	float miudo = texture(manchas, chapa * 1.9 + 0.37).r;

	// Barro espirrado embaixo e atrás das rodas; poeira lavada em riscos por cima.
	float espirro = barro * smoothstep(0.95, 0.12, lugar.y + (nuvem - 0.5) * 0.7) * smoothstep(0.30, 0.62, miudo * 0.6 + nuvem * 0.5);
	float poeira = barro * 0.30 * smoothstep(0.35, 0.8, nuvem) * (1.0 - molhado * 0.6);
	vec3 base = mix(tinta, vec3(0.23, 0.19, 0.15), poeira);
	base = mix(base, vec3(0.105, 0.075, 0.048) * (0.7 + 0.6 * miudo), clamp(espirro, 0.0, 0.92));
	float limpo = 1.0 - clamp(espirro + poeira * 0.5, 0.0, 1.0);

	NORMAL_MAP = texture(relevo, UV).rgb;
	vec3 n = normalize(NORMAL_MAP * 2.0 - 1.0);
	vec3 g = texture(gotas, chapa * (lado.y > 0.6 ? vec2(2.6) : vec2(2.6, 1.7))).rgb;
	float gota = g.b * molhado * limpo;
	n.xy += (g.rg - 0.5) * 1.7 * gota;
	n = normalize(TANGENT * n.x + BINORMAL * -n.y + NORMAL * n.z);
	vec3 r = reflect(-VIEW, n);
	vec3 rm = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;

	float aspero = clamp(mapa.g * mix(1.0, 0.45, molhado) - gota * 0.3 + espirro * 0.5, 0.05, 1.0);
	float liso = 1.0 - aspero;
	float beira = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	// Faixa clara no horizonte e céu em cima: é o que faz a lataria parecer lataria.
	float faixa = exp(-pow((rm.y - 0.14) * 5.0, 2.0)) * 0.55;
	float alto = smoothstep(-0.05, 0.9, rm.y) * 0.5;
	vec3 visto = ceu_agora * (faixa + alto) + vec3(1.0, 0.94, 0.84) * (
		janela(rm, normalize(vec3(-0.45, 0.62, 0.55)), aspero) + 0.6 * janela(rm, normalize(vec3(0.7, 0.45, -0.5)), aspero)) * dot(ceu_agora, vec3(0.6));
	vec3 quanto = mix(vec3(0.05 + 0.6 * beira), tinta * 0.8 + beira * 0.3, mapa.b * 0.8);

	ALBEDO = base;
	METALLIC = mapa.b * 0.45 * limpo;
	ROUGHNESS = aspero;
	SPECULAR = 0.65;
	vec3 brilha = visto * quanto * (0.25 + 0.75 * liso) * limpo * verniz + ceu_agora * gota * 0.05;
	brilha += tinta * vec3(1.0, 0.95, 0.82) * dentro(farol) * smoothstep(0.05, 0.3, dot(tinta, vec3(0.33))) * farol_aceso;
	brilha += (tinta + vec3(0.25, 0.0, 0.0)) * vec3(1.0, 0.12, 0.05) * dentro(lanterna) * lanterna_acesa;
	brilha += (tinta + 0.15) * (lugar.x > 0.0 ? vec3(0.12, 0.3, 1.0) * giro_aceso.x : vec3(1.0, 0.08, 0.05) * giro_aceso.y)
		* dentro(giroflex) * smoothstep(0.15, 0.4, max(tinta.r, tinta.b) - min(tinta.r, tinta.b));
	EMISSION = brilha;
}
