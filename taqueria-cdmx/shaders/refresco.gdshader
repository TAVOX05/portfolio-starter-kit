shader_type spatial;
// Botella de vidrio en una sola superficie: corcholata, etiqueta y líquido según la altura.
uniform vec3 tinte : source_color = vec3(0.10, 0.025, 0.012);
varying float alto;
varying float vuelta;

void vertex() {
	alto = VERTEX.y;
	vuelta = atan(VERTEX.x, VERTEX.z);
}

void fragment() {
	float tapa = step(0.205, alto);
	float etiqueta = smoothstep(0.060, 0.062, alto) * (1.0 - smoothstep(0.106, 0.108, alto));
	float franja = etiqueta * smoothstep(0.076, 0.078, alto) * (1.0 - smoothstep(0.090, 0.092, alto));
	float vacio = smoothstep(0.176, 0.180, alto) * (1.0 - tapa);
	float canto = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 liquido = mix(tinte * 0.55, tinte * 0.12, canto);
	vec3 color = mix(liquido, vec3(0.10, 0.13, 0.12), vacio);
	color = mix(color, mix(vec3(0.78, 0.73, 0.62), tinte, franja), etiqueta);
	float dientes = 0.75 + 0.25 * sin(vuelta * 21.0);
	color = mix(color, vec3(0.62, 0.60, 0.55) * dientes, tapa);
	ALBEDO = color;
	METALLIC = tapa * 0.85;
	ROUGHNESS = mix(mix(0.06, 0.75, etiqueta), 0.32, tapa);
	SPECULAR = 0.65;
	// La luz del foco atraviesa el líquido por el centro.
	EMISSION = tinte * 0.16 * (1.0 - canto) * (1.0 - tapa) * (1.0 - etiqueta) * (1.0 - vacio);
}
