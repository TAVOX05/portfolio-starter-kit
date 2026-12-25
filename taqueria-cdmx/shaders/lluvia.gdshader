shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float fuerza : hint_range(0.0, 1.0) = 0.0;
uniform vec3 color : source_color = vec3(0.55, 0.66, 0.85);
float hash(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float e = 70.0 + float(i) * 45.0; float c = floor(UV.x * e); float h = hash(c + float(i) * 31.0);
		float y = fract(UV.y * (1.2 + h) - TIME * -1.0 * -(2.3 + h) + h * 9.0);
		a += smoothstep(0.93, 1.0, y) * smoothstep(0.5, 0.1, abs(fract(UV.x * e) - 0.5)) * step(0.55, h);
	}
	ALBEDO = color; ALPHA = a * 0.30 * fuerza;
}
