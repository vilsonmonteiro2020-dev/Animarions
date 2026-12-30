shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Poste aceso: mancha de luz no chão, clarão em volta da lâmpada e o feixe no ar úmido. De dia não é desenhado.
global uniform float noite;
uniform vec3 cor : source_color = vec3(1.0, 0.72, 0.42);
varying flat float tipo;

void vertex() {
	tipo = COLOR.r;
	if (noite < 0.05) {
		// Tudo no mesmo ponto: a placa de vídeo descarta.
		VERTEX = vec3(0.0);
	} else if (tipo > 0.9) {
		vec3 centro = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		centro.xy += (UV - 0.5) * 3.4;
		centro.z += 0.4;
		VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(centro, 1.0)).xyz;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float forca;
	if (tipo > 0.9) {
		float r = length(p);
		forca = smoothstep(1.0, 0.0, r);
		forca = forca * forca * 0.55 + smoothstep(0.16, 0.05, r) * 1.6;
	} else if (tipo < 0.1) {
		forca = smoothstep(1.0, 0.0, length(p));
		forca *= forca * 0.2;
	} else {
		// As duas placas do feixe se cruzam; de lado, cada uma some.
		float de_frente = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
		forca = smoothstep(1.0, 0.1, abs(p.x)) * pow(1.0 - UV.y, 1.6) * 0.085 * de_frente;
	}
	float longe = length(VERTEX);
	ALBEDO = cor * noite * forca * (1.0 - smoothstep(110.0, 150.0, longe));
}
