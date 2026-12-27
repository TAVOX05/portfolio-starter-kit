shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Todo el equipo del puesto en un material. COLOR: r rugosidad, g metal, b luz propia, a parpadeo (1 = fija).
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float ritmo = 6.5;           // qué tan rápido corren las luces: sube en la Fiesta y con la banda
varying vec4 v_c;
void vertex() { v_c = COLOR; }
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	float ola = smoothstep(0.30, 0.70, 0.5 + 0.5 * sin(TIME * ritmo + v_c.a * 12.566));
	float luz = v_c.b * (v_c.a > 0.95 ? 1.0 : mix(0.22, 1.0, ola));
	ALBEDO = t; ROUGHNESS = v_c.r; METALLIC = v_c.g;
	EMISSION = t * luz * (v_c.b > 0.9 ? 1.9 : 1.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
