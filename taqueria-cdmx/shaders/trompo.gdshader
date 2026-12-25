shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Trompo: 12 caras con dorado propio. Al rebanar, la cara vuelve al rojo del adobo crudo.
uniform float caras[12];
uniform float merma : hint_range(0.0, 1.0) = 0.0;     // 0 = trompo lleno, 1 = pelado
uniform sampler2D tex_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_orm : repeat_enable, filter_linear_mipmap;

varying float v_dorado;

float cara(float u) {
	float x = u * 12.0; int a = int(floor(x)) % 12; int b = (a + 1) % 12;
	return mix(caras[a], caras[b], smoothstep(0.25, 0.75, fract(x)));
}

void vertex() {
	// Blender exporta u en sentido de +ángulo; la cara i está en ángulo i/12.
	v_dorado = cara(fract(UV.x + 1.0));
	float flaco = 1.0 - 0.52 * merma;
	VERTEX.xz *= flaco * (1.0 - 0.025 * smoothstep(0.4, 0.1, v_dorado));
}

void fragment() {
	vec2 uv = UV * vec2(3.0, 1.0);
	vec3 a = texture(tex_albedo, uv).rgb; vec3 orm = texture(tex_orm, uv).rgb;
	float l = v_dorado + (orm.r - 0.75) * 0.6 + (a.r - 0.5) * 0.15;
	vec3 col = a * mix(vec3(1.05, 0.72, 0.62), vec3(1.0), smoothstep(0.1, 0.45, l));
	col = mix(col, vec3(0.42, 0.135, 0.030) * (0.5 + a.r * 1.3), smoothstep(0.45, 0.85, l) * 0.80);
	col = mix(col, vec3(0.028, 0.017, 0.011), smoothstep(0.98, 1.35, l));
	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.42, 0.27, smoothstep(0.3, 0.7, l)) + smoothstep(1.0, 1.35, l) * 0.5 + (orm.g - 0.5) * 0.3, 0.12, 1.0);
	SPECULAR = 0.62; AO = orm.r;
	NORMAL_MAP = texture(tex_normal, uv).rgb; NORMAL_MAP_DEPTH = 0.9;
}
