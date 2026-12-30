shader_type canvas_item;
// Embaça a imagem inteira. Lê a tela, então só fica ligado quando é preciso.
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float forca : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float nivel = forca * 3.2;
	vec2 passo = SCREEN_PIXEL_SIZE * (1.0 + forca * 9.0);
	vec3 soma = textureLod(tela, SCREEN_UV, nivel).rgb * 2.0;
	soma += textureLod(tela, SCREEN_UV + passo * vec2(1.0, 0.6), nivel).rgb;
	soma += textureLod(tela, SCREEN_UV + passo * vec2(-0.6, 1.0), nivel).rgb;
	soma += textureLod(tela, SCREEN_UV + passo * vec2(-1.0, -0.6), nivel).rgb;
	soma += textureLod(tela, SCREEN_UV + passo * vec2(0.6, -1.0), nivel).rgb;
	COLOR = vec4(soma / 6.0, 1.0);
}
