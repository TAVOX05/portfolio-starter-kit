shader_type canvas_item;
// El aro del punto: un rectángulo por comida y todos salen en una sola llamada de dibujo.
// COLOR no es color: r = donde empieza lo amarillo, g = lo verde, b = lo rojo, a = la aguja; de 0 a 1.
// Es una herradura abierta por arriba: ahí va el número del compadre y no tapa la aguja.
uniform vec3 amarillo : source_color = vec3(1.0, 0.82, 0.12);
uniform vec3 verde : source_color = vec3(0.24, 0.87, 0.33);
uniform vec3 oro : source_color = vec3(0.97, 1.0, 0.86);
uniform float perfecto = 0.0;  // qué parte de lo verde es el punto perfecto; 0 = no hay franja
uniform vec3 rojo : source_color = vec3(1.0, 0.24, 0.18);
const float R = 0.74;          // radio del aro; 1 es la orilla del rectángulo
const float DISCO = 0.21;      // el botón que hace de aguja
const float BOCA = 0.105;      // media abertura, en vueltas
varying flat vec4 v_p;

void vertex() { v_p = COLOR; }

float trazo(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q), px = 2.0 / (1.0 / max(fwidth(UV.x), 1e-5));
	float a = (fract(atan(q.x, -q.y) / TAU) - BOCA) / (1.0 - 2.0 * BOCA), t = min(v_p.a, 1.0);
	int nivel = t > 0.996 ? 4 : (t < v_p.r ? 0 : (t < v_p.g ? 1 : (t < v_p.b ? 2 : 3)));
	int zona = a < v_p.r ? 0 : (a < v_p.g ? 1 : (a < v_p.b ? 2 : 3));
	vec3 tono[5] = {vec3(0.92, 0.88, 0.80), amarillo, verde, rojo, vec3(0.30, 0.09, 0.07)};
	float prisa = nivel == 3 ? 0.62 + 0.38 * sin(TIME * 15.0) : 1.0;

	// Fondo oscuro para que se lea sobre lo que sea.
	float punta = min(length(q - R * vec2(sin(BOCA * TAU), -cos(BOCA * TAU))), length(q - R * vec2(-sin(BOCA * TAU), -cos(BOCA * TAU))));
	float carril = a >= 0.0 && a <= 1.0 ? min(abs(d - R), punta) : punta;
	vec4 c = vec4(0.03, 0.028, 0.03, 0.66 * (1.0 - smoothstep(0.135 - px, 0.135 + px, carril)));
	// Las tres franjas; la de ahorita va gruesa y encendida.
	bool viva = zona == nivel && nivel > 0;
	float ancho = viva ? 0.105 : 0.066;
	float corte = min(min(abs(a - v_p.r), abs(a - v_p.g)), abs(a - v_p.b)) * (1.0 - 2.0 * BOCA) * TAU * R;
	float franja = (1.0 - smoothstep(ancho - px, ancho + px, carril)) * smoothstep(0.012, 0.012 + 2.0 * px, corte);
	float fuerza = nivel == 4 ? 0.55 : (zona == 0 ? 0.26 : (viva ? prisa : 0.78));
	c = mix(c, vec4(nivel == 4 ? tono[4] : tono[zona], 1.0), franja * fuerza);
	// El punto perfecto: una franja clara a la mitad de lo verde, más gorda para que se distinga sin color.
	float medio = (v_p.g + v_p.b) * 0.5, alto = (v_p.b - v_p.g) * 0.5 * perfecto;
	bool mero = perfecto > 0.0 && nivel == 2 && abs(t - medio) <= alto;
	if (perfecto > 0.0 && nivel < 3) {
		float largo = (alto - abs(a - medio)) * (1.0 - 2.0 * BOCA) * TAU * R;
		float gordo = mero ? 0.165 : 0.125;
		c = mix(c, vec4(0.03, 0.028, 0.03, 1.0), (1.0 - smoothstep(gordo + 0.03 - px, gordo + 0.03 + px, abs(d - R))) * smoothstep(-0.04 - px, -0.04 + px, largo));
		c = mix(c, vec4(oro, 1.0), (1.0 - smoothstep(gordo - px, gordo + px, abs(d - R))) * smoothstep(-px, px, largo));
	}
	// En verde brilla para afuera: es el momento.
	if (nivel == 2) {
		float luz = 0.55 * exp(-max(carril - 0.11, 0.0) * 13.0) * (0.70 + 0.30 * sin(TIME * 6.0)) * (1.0 - smoothstep(0.9, 1.0, d));
		luz *= mero ? 1.6 : 1.0;
		c = vec4(mix(mero ? oro : verde, c.rgb, c.a), c.a + luz * (1.0 - c.a));
	}
	// La aguja es un botón con su seña, para quien no distingue los colores: espera, ya, córrele.
	float giro = (BOCA + t * (1.0 - 2.0 * BOCA)) * TAU;
	vec2 s = (q - R * vec2(sin(giro), -cos(giro))) / (nivel == 0 ? 0.62 * DISCO : DISCO);
	float e = px / DISCO, b = length(s);
	c = mix(c, vec4(0.03, 0.028, 0.03, 1.0), 1.0 - smoothstep(1.22 - e, 1.22 + e, b));
	c = mix(c, vec4(nivel == 4 ? rojo : (mero ? oro : tono[nivel]), 1.0), 1.0 - smoothstep(1.0 - e, 1.0 + e, b));
	float m = 9.0;
	if (nivel == 1) { m = min(length(s), min(length(s - vec2(0.48, 0.0)), length(s + vec2(0.48, 0.0)))) - 0.17; }
	if (nivel == 2) { m = min(trazo(s, vec2(-0.46, 0.04), vec2(-0.12, 0.40)), trazo(s, vec2(-0.12, 0.40), vec2(0.50, -0.36))) - 0.15; }
	if (nivel == 3) { m = min(trazo(s, vec2(0.0, -0.58), vec2(0.0, 0.10)) - 0.17, length(s - vec2(0.0, 0.52)) - 0.18); }
	if (nivel == 4) { m = min(trazo(s, vec2(-0.40), vec2(0.40)), trazo(s, vec2(-0.40, 0.40), vec2(0.40, -0.40))) - 0.15; }
	c.rgb = mix(c.rgb, vec3(0.05, 0.045, 0.04), 1.0 - smoothstep(-e, e, m));
	COLOR = c;
}
