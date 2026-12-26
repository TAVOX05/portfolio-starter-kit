shader_type canvas_item;
// Fondo de la pantalla de carga: el puesto de noche, desenfocado, con humo y chispas.
// `fuera` lo aclara y enfoca hasta empatar con la primera toma del inicio.
uniform sampler2D foto : source_color, filter_linear_mipmap;
uniform sampler2D grano : filter_linear, repeat_enable;     // azar de 64x64: más barato que calcularlo
uniform float reloj = 0.0;
uniform float fuera = 0.0;
uniform float prendido = 0.0;      // qué tanto ya alumbran los focos del rótulo
uniform float formato = 2.222;     // ancho / alto de la pantalla

float azar(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ruido(vec2 p) { return texture(grano, p / 64.0).r; }
float humo(vec2 p) { return ruido(p) * 0.55 + ruido(p * 2.1 + 7.0) * 0.30 + ruido(p * 4.3 + 3.0) * 0.15; }

float chispas(vec2 p, float n, float vel, float semilla) {
	p.y += reloj * vel;
	p.x += 0.05 * sin(p.y * 5.0 + reloj + semilla);
	vec2 q = p * n, c = floor(q);
	float r = azar(c + semilla);
	if (r < 0.72) { return 0.0; }
	vec2 d = fract(q) - vec2(0.25 + 0.5 * azar(c + 3.1), 0.25 + 0.5 * azar(c + 8.7));
	return exp(-dot(d, d) * (300.0 + 900.0 * r)) * (0.55 + 0.45 * sin(reloj * (4.0 + 6.0 * r) + r * 40.0));
}

void fragment() {
	float acerca = mix(1.13 - 0.045 * (1.0 - exp(-reloj * 0.12)), 1.0, fuera);
	vec2 uv = UV - 0.5;
	uv *= formato > 2.222 ? vec2(1.0, 2.222 / formato) : vec2(formato / 2.222, 1.0);
	uv = uv / acerca + 0.5 + vec2(0.006 * sin(reloj * 0.4), 0.0) * (1.0 - fuera);
	float borroso = 1.0 - fuera;
	vec3 c = textureLod(foto, uv, 2.5 * borroso).rgb * 0.24;
	vec2 o = vec2(0.0070, 0.0155) * borroso;
	c += (textureLod(foto, uv + o, 2.5 * borroso).rgb + textureLod(foto, uv - o, 2.5 * borroso).rgb
		+ textureLod(foto, uv + vec2(o.x, -o.y), 2.5 * borroso).rgb + textureLod(foto, uv + vec2(-o.x, o.y), 2.5 * borroso).rgb) * 0.19;
	// Se baja la luz para que mande el rótulo; los focos la devuelven.
	vec2 p = (UV - 0.5) * vec2(formato, 1.0);
	float entra = smoothstep(0.0, 0.8, reloj);
	float parpadeo = 0.94 + 0.06 * ruido(vec2(reloj * 5.0, 2.0));
	float vineta = 1.0 - smoothstep(0.25, 1.25, length(p * vec2(0.85, 1.25)));
	vec3 noche = c * mix(0.20, 0.55 + 0.45 * prendido * parpadeo, entra) * (0.35 + 0.75 * vineta);
	noche += vec3(1.0, 0.42, 0.12) * 0.30 * prendido * parpadeo * exp(-dot(p, p) * 2.0);
	// Humo del comal, de abajo hacia arriba.
	vec2 h = vec2(p.x * 1.5, p.y * 1.1 + reloj * 0.11);
	float hm = smoothstep(0.42, 0.85, humo(h + vec2(humo(h * 1.3 + 4.0), 0.0) * 0.8)) * smoothstep(-0.45, 0.55, p.y);
	noche += mix(vec3(0.20, 0.19, 0.22), vec3(0.62, 0.36, 0.18), 0.35 + 0.4 * prendido) * hm * 0.75 * entra;
	float ch = chispas(p, 6.0, 0.13, 1.0) + 0.8 * chispas(p, 10.0, 0.08, 5.0);
	noche += vec3(1.0, 0.50, 0.14) * ch * 2.0 * entra * smoothstep(-0.55, 0.45, p.y + 0.15);
	COLOR = vec4(mix(noche, c, smoothstep(0.0, 0.75, fuera)), 1.0 - smoothstep(0.55, 1.0, fuera));
}
