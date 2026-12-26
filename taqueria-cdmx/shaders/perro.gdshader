shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Perro sin huesos. COLOR trae los pesos: r = nariz y ojos, g = pelo claro, b = pata.
// El modelo mira hacia +X. Las patas giran en el hombro y doblan en la rodilla.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform vec3 pelo : source_color = vec3(0.45, 0.27, 0.13);
uniform vec3 claro : source_color = vec3(0.80, 0.70, 0.55);
uniform float paso = 0.0;       // avance de la zancada, en radianes
uniform float galope = 0.0;     // 0 quieto, 1 corriendo
uniform float olfatea = 0.0;    // baja la cabeza al piso
uniform float mojado = 0.0;
varying vec3 v_p;
void gira(inout vec3 p, inout vec3 n, vec2 eje, float a) {
	float c = cos(a), s = sin(a);
	vec2 d = p.xy - eje;
	p.xy = eje + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
	n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c);
}
void vertex() {
	v_p = VERTEX;
	vec3 p = VERTEX, n = NORMAL;
	bool frente = p.x > -0.05;
	float f = paso + (frente ? 0.0 : 3.6) + (p.z > 0.0 ? 0.0 : 2.7);
	float w = COLOR.b * galope;
	float bajo = smoothstep(0.17, 0.09, p.y) * w;
	gira(p, n, frente ? vec2(0.150, 0.150) : vec2(-0.235, 0.150), bajo * (frente ? -1.0 : 0.8) * max(0.0, cos(f)) * 1.15);
	gira(p, n, frente ? vec2(0.160, 0.350) : vec2(-0.185, 0.360), w * sin(f) * 0.62);
	float cuello = smoothstep(0.17, 0.32, p.x) * smoothstep(0.36, 0.46, p.y);
	gira(p, n, vec2(0.18, 0.40), cuello * (-1.15 * olfatea + 0.07 * sin(paso) * galope));
	float cola = smoothstep(-0.28, -0.40, v_p.x);
	p.z += cola * sin(TIME * 10.0) * 0.05;
	p.y += (1.0 - COLOR.b) * sin(paso + 0.8) * 0.014 * galope;
	VERTEX = p + n * mojado * 0.005 * sin(TIME * 70.0 + v_p.x * 40.0);
	NORMAL = n;
}
void fragment() {
	// Mechones: ruido estirado a lo largo del cuerpo.
	vec2 q = vec2(v_p.x * 5.0 + v_p.y * 2.0, (v_p.y * 1.3 + v_p.z) * 15.0);
	q += (texture(ruido, v_p.xy * 2.3).rg - 0.5) * vec2(0.6, 2.2);          // rompe las vetas parejas
	float hebra = texture(ruido, q).r;
	float fino = texture(ruido, q * vec2(3.1, 3.7)).r;
	float mancha = texture(ruido, v_p.xz * 0.9 + v_p.y * 0.4).r;
	vec3 lomo = pelo * mix(0.55, 1.15, smoothstep(0.35, 0.65, mancha));
	vec3 c = mix(lomo, claro, smoothstep(0.25, 0.75, COLOR.g + (hebra - 0.5) * 0.7));
	c *= 0.62 + 0.26 * hebra + 0.42 * fino;
	c *= mix(1.0, 0.42, mojado);
	float duro = step(0.5, COLOR.r);
	ALBEDO = mix(c, vec3(0.012, 0.010, 0.010), duro);
	ROUGHNESS = mix(mix(0.92, 0.38, mojado), 0.12, duro);
	SPECULAR = mix(0.25, 0.6, duro);
	NORMAL = normalize(NORMAL + (1.0 - duro) * vec3(0.0, (hebra - 0.5) * 0.9, 0.0) + (1.0 - duro) * vec3((fino - 0.5) * 0.5, 0.0, 0.0));
	RIM = 0.35 * (1.0 - duro); RIM_TINT = 0.6;
}
