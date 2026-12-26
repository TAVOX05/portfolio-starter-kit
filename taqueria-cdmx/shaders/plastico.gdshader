shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// El plástico que tapa la cabeza y la lengua: transparente, arrugado, con brillos en los pliegues.
// Al destapar no se levanta como tapa: se pela desde la orilla del taquero y queda hecho bola atrás.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float abierto : hint_range(0.0, 1.0) = 0.0;
uniform float vaho : hint_range(0.0, 1.0) = 1.0;

varying float v_doblez;

const float FRENTE = 0.20;       // hasta dónde llega hacia el taquero, en metros
const float ATRAS = -0.085;      // donde se queda el doblez ya destapado

void vertex() {
	float linea = mix(FRENTE, ATRAS, abierto);
	float pasa = VERTEX.z - linea;
	v_doblez = 0.0;
	if (pasa > 0.0) {
		// Medio rollo y luego se encima sobre lo de atrás, cada vez más apretado.
		float r = 0.016;
		float vuelta = min(pasa / r, PI);
		float resto = max(0.0, pasa - PI * r);
		float junta = mix(1.0, 0.36, abierto);
		float arruga = textureLod(ruido, UV * vec2(2.3, 1.1), 0.0).r - 0.5;
		float base = mix(VERTEX.y, 0.112, smoothstep(0.0, PI, vuelta));
		VERTEX.z = linea + sin(vuelta) * r - resto * junta;
		VERTEX.y = base + (1.0 - cos(vuelta)) * r + arruga * 0.055 * smoothstep(0.0, 0.08, resto);
		VERTEX.x *= 1.0 - 0.10 * smoothstep(0.0, 0.2, resto);
		v_doblez = smoothstep(0.0, 0.6, vuelta);
	}
}

// Pliegues que salen de donde el plástico se atora o lo jalan: filos delgados y largos.
float pliegues(vec2 uv, vec2 centro, float giro) {
	vec2 d = uv - centro;
	float r = length(d);
	float a = atan(d.y, d.x);
	float n = texture(ruido, vec2(a * 0.75 + giro, r * 0.22 + giro)).r;
	float filo = 1.0 - abs(2.0 * fract(n * 5.0) - 1.0);
	return pow(filo, 9.0) * smoothstep(0.04, 0.16, r) * smoothstep(0.62, 0.20, r);
}

float relieve(vec2 uv) {
	float suave = texture(ruido, uv * vec2(1.7, 1.4)).r;
	float p = pliegues(uv, vec2(0.30, 0.22), 0.13) + pliegues(uv, vec2(0.74, 0.40), 0.61) + pliegues(uv, vec2(0.48, 0.95), 0.37);
	return suave * 0.9 + p * 0.10;
}

void fragment() {
	vec2 e = vec2(0.005, 0.0);
	float a = relieve(UV);
	vec2 g = vec2(relieve(UV + e.xy) - a, relieve(UV + e.yx) - a);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(g * 9.0, 0.0));
	float filo = clamp(pliegues(UV, vec2(0.30, 0.22), 0.13) + pliegues(UV, vec2(0.74, 0.40), 0.61) + pliegues(UV, vec2(0.48, 0.95), 0.37), 0.0, 1.0);
	// Unas cuantas gotas del vapor por dentro; el plástico es transparente, no opaco.
	vec2 c = UV * vec2(62.0, 52.0);
	float h = fract(sin(dot(floor(c), vec2(12.99, 78.23))) * 43758.5);
	vec2 q = fract(c) - 0.5 - (vec2(h, fract(h * 17.0)) - 0.5) * 0.5;
	float gota = smoothstep(0.24 * h, 0.24 * h - 0.10, length(q)) * step(0.72, h) * vaho;
	float canto = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float orilla = smoothstep(0.36, 0.50, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = vec3(0.90, 0.93, 0.95);
	ROUGHNESS = 0.13;
	SPECULAR = 0.9;
	EMISSION = vec3(0.78, 0.86, 0.95) * 0.10 * (filo + 0.5 * orilla);      // que el pliegue brille aunque le dé la sombra
	ALPHA = clamp(0.05 + 0.03 * vaho + 0.40 * filo + 0.17 * canto + 0.12 * gota + 0.18 * orilla + 0.12 * v_doblez, 0.0, 0.75);
}
