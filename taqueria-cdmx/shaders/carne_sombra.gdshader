shader_type spatial;
render_mode unshaded;
// Lo que echa la sombra de la carne: se encoge igual que ella (carne_grasa.gdshader) pero no brinca.
// Un material que se anima solo obliga a repetir todas las sombras del puesto en cada cuadro.
void vertex() {
	VERTEX *= 1.0 - 0.16 * smoothstep(0.35, 1.0, INSTANCE_CUSTOM.x);
}
