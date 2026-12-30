// Cor e brilho do sangue, iguais na poça, na pele, na arma e nas gotas.
// espessura: 0 película, 1 poça funda. seco: 0 acabou de sair, 1 virou crosta.

vec3 cor_do_sangue(float espessura, float seco) {
	// Fino deixa passar luz e fica vermelho vivo; fundo é quase preto.
	vec3 vivo = mix(vec3(0.50, 0.012, 0.010), vec3(0.21, 0.004, 0.005), smoothstep(0.15, 0.95, espessura));
	return mix(vivo, vec3(0.085, 0.016, 0.009), seco * 0.85);
}

float aspereza_do_sangue(float seco) {
	return mix(0.07, 0.72, seco);
}
