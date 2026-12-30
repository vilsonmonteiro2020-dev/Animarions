shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, diffuse_lambert_wrap, specular_disabled;
// Grãos de poeira no ar em volta da câmera. Recebem a luz e a sombra do lugar: aparecem no sol, no facho da
// lanterna e embaixo dos postes, e somem no escuro.
uniform vec3 area = vec3(9.0, 4.5, 9.0);
uniform float forca : hint_range(0.0, 1.0) = 1.0;
varying float some;

void vertex() {
	vec3 camera = CAMERA_POSITION_WORLD;
	float sorte = fract(VERTEX.x * 13.7 + VERTEX.z * 7.3 + VERTEX.y * 3.1);
	vec3 anda = vec3(sin(TIME * 0.31 + sorte * 40.0), 0.6 * sin(TIME * 0.23 + sorte * 70.0) - 0.25, cos(TIME * 0.27 + sorte * 55.0)) * 0.28;
	vec3 ponto = VERTEX + anda + vec3(0.05, -0.02, 0.03) * TIME;
	ponto = mod(ponto - camera, area) - area * 0.5 + camera;
	vec3 olho = (VIEW_MATRIX * vec4(ponto, 1.0)).xyz;
	float longe = length(olho);
	some = smoothstep(0.35, 1.0, longe) * (1.0 - smoothstep(area.x * 0.3, area.x * 0.5, longe)) * mix(0.35, 1.0, sorte);
	olho.xy += (UV - 0.5) * mix(0.006, 0.015, fract(sorte * 9.0)) * step(0.001, some);
	VERTEX = olho;
	NORMAL = normalize(-olho);
}

void fragment() {
	float grao = smoothstep(0.5, 0.1, length(UV - 0.5));
	ALBEDO = vec3(0.95, 0.88, 0.76);
	ALPHA = grao * some * forca * 0.6;
}
