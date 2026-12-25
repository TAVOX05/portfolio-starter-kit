shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Manteca hirviendo: superficie ámbar casi especular; hierve alrededor de cada tanda.

uniform vec4 tandas[9];            // xy = posición local, z = radio, w = hervor 0..1
uniform float calor : hint_range(0.0, 1.2) = 1.0;
uniform float suciedad : hint_range(0.0, 1.0) = 0.18;
uniform vec3 color_limpia : source_color = vec3(0.44, 0.255, 0.060);
uniform vec3 color_usada : source_color = vec3(0.17, 0.075, 0.022);

varying vec3 v_local;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

// Burbujas que nacen, crecen y truenan. Devuelve (altura, borde).
vec2 burbujas(vec2 p, float escala, float t) {
	vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * escala; q += 0.9 * sin(q.yx * 0.71 + 1.3); vec2 id = floor(q); vec2 f = fract(q) - 0.5;
	float h = hash(id); float fase = fract(t * (0.7 + h) + h * 7.0) * (0.45 + 0.55 * hash(id + 19.0));
	vec2 c = (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.45;
	float r = 0.36 * sqrt(fase) * step(fase, 0.92);
	float d = length(f - c);
	return vec2(sqrt(max(r * r - d * d, 0.0)), smoothstep(0.075, 0.0, abs(d - r)) * step(0.12, r) * (1.0 - fase * 0.5));
}

float hervor(vec2 p) {
	float a = 0.10 * calor;
	for (int i = 0; i < 9; i++) {
		if (tandas[i].w > 0.0) {
			float d = length(p - tandas[i].xy) / max(tandas[i].z, 0.001);
			a += tandas[i].w * smoothstep(1.9, 0.7, d);
		}
	}
	return clamp(a, 0.0, 1.0) * smoothstep(0.35, 0.95, calor);
}

void vertex() { v_local = VERTEX; }

void fragment() {
	vec2 p = v_local.xz;
	float act = hervor(p);
	vec2 b1 = burbujas(p, 96.0, TIME * 1.6);
	vec2 b2 = burbujas(p + 0.37, 46.0, TIME * 1.1);
	float espuma = clamp((b1.y * 0.8 + b2.y) * act, 0.0, 1.0);
	vec3 col = mix(color_limpia, color_usada, suciedad);
	ALBEDO = mix(col, vec3(0.78, 0.62, 0.36), espuma * 0.42);
	ROUGHNESS = mix(0.05, 0.22, espuma);
	SPECULAR = 0.62;
	float h = (b1.x * 0.5 + b2.x) * act;
	vec2 onda = vec2(sin(p.x * 95.0 + TIME * 2.1) + sin(p.y * 63.0 - TIME * 1.7), cos(p.y * 88.0 + TIME * 1.9)) * 0.018 * calor;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(onda.x, 0.0, onda.y, 0.0)).xyz + vec3(dFdx(h), dFdy(h), 0.0) * -1.6);
}
