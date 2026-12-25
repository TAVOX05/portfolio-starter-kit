shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Vapor en un plano tipo cartelera. Ruido precalculado: dos lecturas, nada de fbm por pixel.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float densidad : hint_range(0.0, 1.0) = 0.5;
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.70);
uniform float velocidad = 0.16;
void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	m[0].xyz *= length(MODEL_MATRIX[0].xyz); m[1].xyz *= length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}
void fragment() {
	vec2 uv = UV; float sube = 1.0 - uv.y;
	float d = texture(ruido, uv * vec2(0.7, 0.45) + vec2(0.0, TIME * velocidad * 0.5)).r - 0.5;
	uv.x += d * 0.55 * sube;
	float n = texture(ruido, uv * vec2(1.0, 0.6) + vec2(0.13, TIME * velocidad)).r;
	float forma = smoothstep(0.5, 0.05, abs(uv.x - 0.5) / (0.40 + 0.6 * sube)) * smoothstep(0.0, 0.12, sube) * smoothstep(1.0, 0.25, sube);
	ALBEDO = color;
	ALPHA = smoothstep(0.42, 0.95, n) * forma * densidad;
}
