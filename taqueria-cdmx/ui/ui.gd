class_name Ui
extends RefCounted
## Lenguaje visual: cartulina fosforescente y plumón negro, como la lista de precios
## de cualquier puesto. Lo demás es fondo oscuro para no tapar la comida.

const FOSFO := Color("dcf23a")
const NARANJA := Color("ff8a1f")
const ROSA := Color("ff4f8b")
const TINTA := Color("14120f")
const PAPEL := Color("f3ecdc")
const NOCHE := Color(0.055, 0.052, 0.058, 0.93)
const VERDE := Color("7ddc6a")
const ROJO := Color("ff5a45")
const PUNTO := [Color("ebe0cc"), Color("ffd21f"), Color("3ddd54"), Color("ff3d2e"), Color("8a8078"), Color("f7ffdb")]     ## los colores de Punto: cruda, amarillo, verde, rojo, echada a perder, perfecta

static var title_font: Font = load("res://assets/fonts/PassionOne-Bold.woff2")
static var text_font: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.woff2")

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = text_font
	t.default_font_size = 24
	t.set_color("font_color", "Label", PAPEL)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := FOSFO
		if state == "pressed":
			c = NARANJA
		elif state == "disabled":
			c = Color(0.28, 0.27, 0.27)
		t.set_stylebox(state, "Button", StyleBoxEmpty.new() if state == "focus" else box(c, 6, 16, 8))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", TINTA)
	t.set_color("font_disabled_color", "Button", Color(0.62, 0.60, 0.58))
	t.set_stylebox("panel", "PanelContainer", box(NOCHE, 10, 22, 16))
	return t

static func box(c: Color, radius := 8, pad_x := 14, pad_y := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

static func label(text: String, size := 24, color := PAPEL, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", title_font)
	return l

static func button(text: String, on_press: Callable, size := 26, color := FOSFO, min_size := Vector2(56, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", title_font)
	if color != FOSFO:
		b.add_theme_stylebox_override("normal", box(color, 6, 16, 8))
		b.add_theme_stylebox_override("hover", box(color, 6, 16, 8))
	b.pressed.connect(on_press)
	return b

static func vbox(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func hbox(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h

static func panel(c := NOCHE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(c, 10, 22, 16))
	return p

## El tamaño de letra más grande, hasta `px`, con el que la frase cabe en `room`.
static func fit(f: Font, text: String, px: int, room: float, least := 14) -> int:
	while px > least and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	return px

## Igual, para lo que va en varios renglones: que quepa entera la palabra (o el renglón) más larga.
static func fit_words(f: Font, text: String, px: int, room: float, by := " ") -> int:
	for w in text.split(by):
		px = fit(f, w, px, room)
	return px

## Lo que cuesta poquito se dice en centavos: una tortilla vale 33.
static func cost(v: float) -> String:
	return "$%.2f" % v if v < 10.0 else money(v)

static func money(v: float) -> String:
	var n := absi(roundi(v))
	var s := str(n) if n < 1000 else ("%d,%03d" % [n / 1000, n % 1000] if n < 1000000 else "%d,%03d,%03d" % [n / 1000000, n / 1000 % 1000, n % 1000])
	return ("-$" if v < 0.0 else "$") + s
