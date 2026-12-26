shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Carne en manteca: cruda -> suave -> dorada -> carbón, con película de grasa caliente.
// Un solo material para tripa, suadero, longaniza, cabeza, lengua y pastor picado: cada
// trozo es una instancia de MultiMesh y trae su estado en INSTANCE_CUSTOM:
//   x = cocción 0..1   y = grasa 0..1   z = índice de carne / 8   w = semilla
// Lenguaje: Godot Shading Language (dialecto de GLSL ES 3.0 que Godot compila a SPIR-V).

const int CARNES = 6;   // 0 tripa, 1 suadero, 2 longaniza, 3 cabeza, 4 lengua, 5 pastor

uniform vec3 color_crudo[CARNES] : source_color;
uniform vec3 color_suave[CARNES] : source_color;
uniform vec3 color_dorado[CARNES] : source_color;
uniform vec3 color_gordo[CARNES] : source_color;      // la grasita y el nervio: claros, casi translúcidos
uniform vec3 color_carbon : source_color = vec3(0.020, 0.015, 0.012);
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float relieve : hint_range(0.0, 2.0) = 1.0;
uniform float burbujeo : hint_range(0.0, 1.0) = 0.0;   // lo sube la temperatura de la manteca

varying flat vec4 v_estado;
varying flat float v_lote;

void vertex() {
	v_estado = INSTANCE_CUSTOM;
	v_lote = fract(INSTANCE_CUSTOM.w * 7.31);
	// La carne se encoge y se enrosca al dorarse; el carbón ya no brinca en la manteca.
	float encoge = 1.0 - 0.16 * smoothstep(0.35, 1.0, v_estado.x);
	VERTEX *= encoge;
	float brinca = burbujeo * v_estado.y * (1.0 - smoothstep(0.75, 1.0, v_estado.x));
	VERTEX.y += brinca * 0.0011 * sin(TIME * 31.0 + v_estado.w * 57.0);
}

void fragment() {
	float coccion = v_estado.x;
	float grasa = v_estado.y;
	int k = int(v_estado.z * 8.0 + 0.5);
	vec2 uv = UV + v_estado.w * vec2(3.7, 5.3);
	vec3 det = texture(tex_albedo, uv).rgb;
	vec3 orm = texture(tex_orm, uv).rgb;

	// Las crestas se doran antes que los valles: el dorado avanza desigual, no como tinte.
	float cresta = det.g * 0.65 + orm.r * 0.35;
	float orilla = 1.0 - COLOR.r;                              // punta o filo del trozo picado: se tuesta primero
	float local = clamp(coccion + ((cresta - 0.62) * 0.34 + orilla * 0.10) * smoothstep(0.05, 0.5, coccion), 0.0, 1.0);
	vec3 base = mix(color_crudo[k], color_suave[k], smoothstep(0.05, 0.36, local));
	base = mix(base, color_dorado[k], smoothstep(0.40, 0.68, local));
	float carbon = smoothstep(0.76, 0.98, local);
	base = mix(base, color_carbon, carbon);
	// Ningún pedazo es igual a otro: unos más grasos, otros más tostados.
	base = mix(base, color_suave[k] * 1.12, 0.65 * smoothstep(0.45, 0.80, v_lote) * COLOR.r * (1.0 - carbon));
	bool vapor = k == 3 || k == 4;                              // al vapor no hay costra: más lisa y más gordito
	float gordo = smoothstep(k == 3 ? 0.55 : 0.80, k == 3 ? 0.70 : 0.90, v_lote) * smoothstep(0.30, 0.50, coccion) * (1.0 - carbon);
	base = mix(base, color_gordo[k], gordo * mix(0.35, 0.80, COLOR.r));
	base *= mix(1.0, 0.42, orilla * smoothstep(0.35, 0.60, coccion));
	float tono = mix(0.66, 1.18, fract(v_estado.w * 3.17));
	ALBEDO = base * mix(vapor ? 0.80 : 0.55, vapor ? 1.12 : 1.25, det.g) * (k == 4 ? mix(0.86, 1.08, fract(v_estado.w * 3.17)) : tono);

	// Curva de rugosidad pedida por diseño: 0.22 manteca -> 0.35 dorado -> 0.85 carbón.
	float rug = mix(0.58, 0.22, smoothstep(0.02, 0.30, coccion));
	rug = mix(rug, 0.35, smoothstep(0.42, 0.66, local));
	rug = mix(rug, 0.85, carbon);
	rug = mix(mix(0.60, rug, 0.55), rug, grasa);              // sin grasa pierde el brillo
	rug = vapor ? mix(0.66, 0.50, grasa) : rug;               // al vapor va húmeda, no barnizada
	ROUGHNESS = clamp(rug + (orm.g - 0.55) * 0.22, 0.06, 1.0);
	SPECULAR = vapor ? 0.40 : mix(0.45, 0.72, grasa * (1.0 - carbon));       // IOR de la grasa, ~1.46
	METALLIC = 0.0;
	AO = orm.r;

	NORMAL_MAP = texture(tex_normal, uv).rgb;
	// La película de grasa rellena el relieve; lo crujiente lo devuelve con creces.
	NORMAL_MAP_DEPTH = relieve * mix(0.55, 1.45, smoothstep(0.40, 0.85, local)) * (k == 3 ? 0.80 : (k == 4 ? 0.35 : 1.0));

}
