shader_type canvas_item;
// Reflejo que cruza las letras del rótulo. `pasada` va de 0 a 1; fuera de ahí no se ve.
uniform float pasada = -1.0;

void fragment() {
	float x = SCREEN_UV.x + SCREEN_UV.y * 0.22;
	float d = x - mix(-0.15, 1.40, pasada);
	float banda = exp(-d * d * 900.0) + 0.35 * exp(-pow(d + 0.055, 2.0) * 5000.0);
	COLOR.rgb += vec3(1.0, 0.95, 0.80) * banda * 0.62 * step(0.0, pasada) * step(pasada, 1.0);
}
