shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Névoa com volume: dezenas de véus baixos parados no mundo, que se cruzam conforme se anda por entre eles.
// O celular não calcula névoa volumétrica de verdade; aqui cada véu custa só o seu desenho.
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 area = vec3(52.0, 1.0, 52.0);
uniform vec3 cor : source_color = vec3(0.6, 0.65, 0.68);
uniform float forca : hint_range(0.0, 1.0) = 0.0;
varying float some;
varying float qual;

void vertex() {
	vec3 camera = CAMERA_POSITION_WORLD;
	qual = fract(VERTEX.x * 3.17 + VERTEX.z * 1.71);
	vec3 centro = vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.35, 0.0, 0.2) * TIME;
	centro.xz = mod(centro.xz - camera.xz, area.xz) - area.xz * 0.5 + camera.xz;
	vec2 olhar = centro.xz - camera.xz;
	float longe = length(olhar);
	vec3 lado = vec3(olhar.y, 0.0, -olhar.x) / max(longe, 0.01);
	some = smoothstep(3.0, 9.0, longe) * (1.0 - smoothstep(area.x * 0.36, area.x * 0.5, longe));
	vec3 ponto = centro + lado * (UV.x - 0.5) * mix(9.0, 16.0, qual) * step(0.001, some);
	ponto.y = UV.y * mix(1.8, 4.6, fract(qual * 7.0)) - 0.15;
	VERTEX = (VIEW_MATRIX * vec4(ponto, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = texture(manchas, UV * vec2(0.42, 0.16) + vec2(TIME * 0.008 + qual, qual * 3.0)).g;
	float b = texture(manchas, UV * vec2(0.9, 0.3) - vec2(TIME * 0.013, qual)).r;
	float beira = (1.0 - p.x * p.x) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.25, UV.y);
	ALBEDO = cor;
	ALPHA = beira * beira * smoothstep(0.2, 0.75, a * 0.65 + b * 0.35) * some * forca;
}
