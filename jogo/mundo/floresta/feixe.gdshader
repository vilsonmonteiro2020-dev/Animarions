shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Facho macio do farol na neblina. UV.y vai do farol (0) até o fim (1).
uniform vec3 cor : source_color = vec3(1.0, 0.86, 0.62);
uniform float forca = 0.3;

void fragment() {
	float beirada = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float apaga = pow(1.0 - UV.y, 2.0) * smoothstep(0.0, 0.03, UV.y);
	// Some quando a câmera entra no facho.
	apaga *= smoothstep(0.4, 2.5, length(VERTEX));
	ALBEDO = cor;
	ALPHA = beirada * apaga * forca;
	FOG = vec4(0.0);
}
