shader_type spatial;
// Gota no ar: escura no meio, viva na beirada, com um ponto de luz.

#include "res://sangue/liquido.gdshaderinc"

void vertex() {
	// Frente gorda, cauda fina.
	VERTEX.xz *= mix(0.22, 1.0, smoothstep(-1.0, 0.45, VERTEX.y));
}

void fragment() {
	float meio = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = cor_do_sangue(meio * 0.75, 0.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	EMISSION = vec3(0.012, 0.0004, 0.0003);
}
