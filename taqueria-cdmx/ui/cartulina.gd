class_name Cartulina
extends RefCounted
## Los papeles del puesto: cartulinas fosforescentes escritas con plumón, colgadas con pinzas de un cable.
## De esto están hechas la pantalla de inicio y la de escoger idioma.

const MARKER: Font = preload("res://assets/fonts/PermanentMarker-Regular.woff2")
const PINK := Color(1.0, 0.36, 0.66)
const GREEN := Color(0.42, 1.0, 0.45)
const ORANGE := Color(1.0, 0.62, 0.16)
const YELLOW := Color(0.93, 1.0, 0.18)
const BLUE := Color(0.32, 0.86, 1.0)
const RED_INK := Color("b3121f")

## Un botón que es un papel: la textura es blanca y aquí se tiñe.
static func button(tex: String, tint: Color, size_px: int, dim: Vector2, go: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxTexture.new()
		s.texture = load("res://assets/ui/%s.png" % tex)
		s.content_margin_top = 30.0 if tex != "estrella" else 0.0
		s.content_margin_bottom = 0.0 if tex != "estrella" else 46.0
		s.modulate_color = tint if state != "pressed" else tint.darkened(0.18)
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", MARKER)
	b.add_theme_font_size_override("font_size", size_px)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Ui.TINTA)
	b.add_theme_constant_override("line_spacing", -10)
	b.size = dim
	b.pivot_offset = dim * 0.5
	b.pressed.connect(func() -> void: Sfx.play("whoosh", -14.0); go.call())
	return b

## Colgada: cuelga de una pinza y se mece desde ahí.
static func hang(b: Button) -> void:
	b.pivot_offset = Vector2(b.size.x * 0.5, -6)
	var peg := TextureRect.new()
	peg.texture = preload("res://assets/ui/pinza.png")
	peg.position = Vector2(b.size.x * 0.5 - 11, -46)
	peg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peg.size = Vector2(22, 54)
	peg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(peg)

## Un renglón con tinta roja encima del papel.
static func note(b: Button, size_px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", MARKER)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", RED_INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return l

static func draw_wire(on: Control, points: PackedVector2Array) -> void:
	on.draw_polyline(points, Color(0, 0, 0, 0.55), 6.0, true)
	on.draw_polyline(points, Color(0.62, 0.56, 0.44), 3.0, true)

## Cómo se mece la número `i`, con el jalón de la entrada que se va calmando.
static func sway(t: float, i: int) -> float:
	return deg_to_rad(2.2 * sin(t * 1.25 + i * 1.9) + 16.0 * exp(-t * 1.6) * sin(t * 5.0 + i))

## La estrella brota: de nada a pasarse tantito y regresar.
static func pop(k: float) -> float:
	return 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)
