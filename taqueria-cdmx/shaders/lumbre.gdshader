shader_type canvas_item;
render_mode blend_add;
// La barra de carga es un quemador: cada boquilla prende cuando le toca.
uniform float avance = 0.0;
uniform float reloj = 0.0;
uniform float boquillas = 36.0;

float azar(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float ruido(float x) { float i = floor(x), f = fract(x); return mix(azar(i), azar(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	float x = UV.x * boquillas, y = 1.0 - UV.y;
	vec3 c = vec3(0.0);
	for (int k = -1; k <= 1; k++) {          // las vecinas también se asoman
		float i = floor(x) + float(k);
		float va = avance * (boquillas + 1.5) - i;
		if (i < 0.0 || i >= boquillas || va <= 0.0) { continue; }
		float prende = smoothstep(0.0, 1.0, va);
		float golpe = exp(-va * 0.9) * prende;                       // la que acaba de prender flamea
		float alto = prende * (0.52 + 0.24 * ruido(reloj * 7.0 + i * 17.3) + 0.10 * ruido(reloj * 17.0 + i * 5.1)) + 0.42 * golpe;
		float v = y / max(alto, 0.001);
		float dx = x - i - 0.5 + 0.30 * v * v * (ruido(reloj * 5.0 + i * 9.7 + y * 2.0) - 0.5);
		float ancho = 0.60 * pow(clamp(1.0 - v, 0.0, 1.0), 0.62) * (0.65 + 0.7 * smoothstep(0.0, 0.25, v));
		float f = smoothstep(ancho, ancho * 0.25, abs(dx)) * step(v, 1.0);
		float halo = exp(-dx * dx * 5.0) * exp(-v * 1.6) * 0.34 * prende;
		vec3 tono = mix(vec3(0.10, 0.35, 1.0), vec3(1.0, 0.46, 0.07), smoothstep(0.10, 0.42, v + 0.25 * golpe));
		tono = mix(tono, vec3(1.0, 0.86, 0.42), smoothstep(0.75, 1.0, f) * smoothstep(0.15, 0.4, v) * (1.0 - smoothstep(0.55, 1.0, v)));
		c += tono * f * 1.05 + vec3(1.0, 0.36, 0.08) * halo;
	}
	COLOR = vec4(c, 1.0);
}
