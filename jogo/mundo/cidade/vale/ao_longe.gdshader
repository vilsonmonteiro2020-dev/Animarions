shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// Árvores e pés de lavoura vistos de longe: um cartão que vira para a câmera. Some onde a planta de verdade já aparece.
uniform sampler2D foto : source_color, repeat_enable, filter_linear_mipmap;
// Largura e altura do cartão, e quanto ele desce para dentro do chão.
uniform vec3 medida = vec3(10.0, 11.0, 0.3);
uniform float tipos = 3.0;
uniform float repete = 1.0;
uniform float perto = 44.0;
uniform float ralo = 170.0;
uniform vec3 tom : source_color = vec3(1.0);
varying float claro;

void vertex() {
	vec3 pe = MODEL_MATRIX[3].xyz;
	float t = length(MODEL_MATRIX[1].xyz);
	// A largura do cartão traz também o tipo da árvore; de 3 em diante são pinheiros, mais altos.
	float qual = round(length(MODEL_MATRIX[0].xyz) / max(t, 0.001) - 1.0);
	float estica = qual > 2.5 ? 1.4 : 1.0;
	vec3 olho = CAMERA_POSITION_WORLD;
	float longe = distance(pe.xz, olho.xz);
	// A mesma conta dos grupos de 16 m do BlocoCidade: quem troca é o grupo inteiro.
	vec2 grupo = floor(pe.xz / 16.0);
	float some = step(distance((grupo + 0.5) * 16.0, olho.xz), perto - 1.5);
	float sorte = fract(sin(dot(floor(pe.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
	// Bem longe, metade das árvores basta: as que ficam engordam um pouco.
	float fina = step(sorte, 0.5) * step(ralo, longe);
	t *= (1.0 - max(some, fina)) * (1.0 + 0.3 * step(ralo, longe));
	vec2 rumo = normalize(olho.xz - pe.xz + vec2(0.001));
	vec3 lado = vec3(rumo.y, 0.0, -rumo.x);
	vec3 p = pe + (lado * (UV.x - 0.5) * medida.x * estica + vec3(0.0, (1.0 - UV.y) * medida.y * estica - medida.z, 0.0)) * t;
	claro = mix(0.82, 1.16, sorte);
	UV.x = tipos > 1.0 ? (qual + (sorte > 0.4 ? UV.x : 1.0 - UV.x)) / tipos : UV.x * repete + sorte;
	vec3 fora = vec3(rumo.x, 0.0, rumo.y) * 0.5 + lado * (UV.y * 0.0 + (VERTEX.x) * 1.2) + vec3(0.0, 0.75, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(fora, 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(foto, UV);
	// Longe, a foto se repete em cima e o pé da árvore apareceria solto no céu.
	if (c.a < 0.4 || (tipos > 1.0 && UV.y < 0.07)) { discard; }
	ALBEDO = c.rgb * tom * claro;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	BACKLIGHT = c.rgb * tom * 0.35;
}
