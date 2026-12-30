shader_type canvas_item;
// Borrão de movimento: arrasta a imagem no sentido do giro da câmera. Só fica ligado enquanto ela gira depressa.
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 rastro = vec2(0.0);

void fragment() {
	// O centro, para onde se olha, borra menos que as beiradas.
	float quanto = smoothstep(0.0, 0.55, length(UV - 0.5)) * 0.75 + 0.25;
	vec2 passo = rastro * quanto / 6.0;
	float tremido = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	vec3 soma = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		soma += texture(tela, clamp(SCREEN_UV + passo * (float(i) - 3.0 + tremido), vec2(0.001), vec2(0.999))).rgb;
	}
	COLOR = vec4(soma / 7.0, 1.0);
}
