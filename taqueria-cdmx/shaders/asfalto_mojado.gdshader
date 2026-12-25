shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Calle húmeda: el agua se junta donde el asfalto está hundido. El reflejo sale de la
// ReflectionProbe horneada una vez; el renderer Mobile no tiene SSR.
uniform sampler2D tex_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float humedad : hint_range(0.0, 1.0) = 0.55;
uniform float lluvia : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_mundo;
void vertex() { v_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 gotas(vec2 p, float t) {
	vec2 id = floor(p); vec2 f = fract(p) - 0.5;
	float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453); float k = fract(t + h);
	float d = length(f); float on = sin((d - k * 0.5) * 55.0) * smoothstep(0.09, 0.0, abs(d - k * 0.5)) * (1.0 - k);
	return normalize(f + 1e-4) * on;
}
void fragment() {
	vec3 a = texture(tex_albedo, UV).rgb;
	float bajo = texture(ruido, v_mundo.xz * 0.085).r;
	float charco = smoothstep(1.02 - humedad, 0.90 - humedad * 0.75, bajo + a.g * 0.4);
	ALBEDO = a * mix(1.0, 0.38, max(charco, humedad * 0.7));
	ROUGHNESS = mix(mix(0.88, 0.42, humedad), 0.035, charco);
	SPECULAR = mix(0.5, 0.36, charco);
	NORMAL_MAP = texture(tex_normal, UV).rgb; NORMAL_MAP_DEPTH = mix(1.0, 0.04, charco);
	vec2 r = (gotas(v_mundo.xz * 5.0, TIME * 1.3) + gotas(v_mundo.xz * 7.3 + 4.0, TIME * 1.7)) * lluvia;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(r.x, 0.0, r.y, 0.0)).xyz * 0.35);
}
