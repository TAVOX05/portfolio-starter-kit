shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// INSTANCE_CUSTOM: x = calor (0 fría, 0.5 lista, 1 quemada), y = doblez del taco, w = semilla
uniform sampler2D tex_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_normal : hint_normal, repeat_enable, filter_linear_mipmap;
varying flat vec4 v_c;
void vertex() {
	v_c = INSTANCE_CUSTOM;
	float x = VERTEX.x / 0.06;
	// Cóncava: así se sostiene un taco abierto en el plato.
	VERTEX.y += v_c.y * 0.017 * x * x;
	VERTEX.x *= 1.0 - 0.10 * v_c.y;
	NORMAL = normalize(NORMAL - vec3(v_c.y * 0.55 * x, 0.0, 0.0));
	// En su punto se infla; ya pasada se vuelve a bajar.
	vec2 r = VERTEX.xz / 0.06;
	float inflada = smoothstep(0.28, 0.46, v_c.x) * (1.0 - smoothstep(0.52, 0.72, v_c.x)) * (1.0 - v_c.y);
	VERTEX.y += 0.013 * inflada * max(0.0, 1.0 - dot(r, r)) * (0.82 + 0.18 * sin(r.x * 3.0 + v_c.w * 30.0) * cos(r.y * 3.4 + v_c.w * 17.0));
	NORMAL = normalize(NORMAL + vec3(r.x, 0.0, r.y) * 0.42 * inflada);
	VERTEX.y += 0.0035 * smoothstep(0.35, 0.6, v_c.x) * (1.0 - v_c.y) * sin(VERTEX.x * 70.0 + v_c.w * 40.0) * cos(VERTEX.z * 60.0);
}
void fragment() {
	float a = v_c.w * 6.283; vec2 c = UV - 0.5;
	vec2 uv = vec2(c.x * cos(a) - c.y * sin(a), c.x * sin(a) + c.y * cos(a)) + 0.5 + floor(v_c.w * 7.0) * 0.13;
	vec3 t = texture(tex_albedo, uv).rgb;
	float mancha = smoothstep(0.62, 0.25, t.b);
	vec3 fria = mix(t, vec3(0.80, 0.70, 0.50), 0.55 + 0.35 * mancha);
	vec3 col = mix(fria, t, smoothstep(0.08, 0.4, v_c.x));
	ALBEDO = mix(col, vec3(0.035, 0.022, 0.014), smoothstep(0.72, 1.0, v_c.x + mancha * 0.25));
	ROUGHNESS = 0.84; SPECULAR = 0.35;
	NORMAL_MAP = texture(tex_normal, uv).rgb; NORMAL_MAP_DEPTH = 0.7;
}
