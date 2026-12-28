class_name LanguageScreen
extends Control
## Lo primero que se ve al empezar de cero: tu taquero, en su puesto, pregunta en qué idioma te sirve.
## Cada idioma es una cartulina con su propio «¡Pásele!». Tocar una la prueba y todo cambia ahí mismo;
## la estrella la deja escogida. No hay banderas: el idioma no es un país.

signal chosen

const TINT := {"es": Cartulina.PINK, "en": Cartulina.GREEN, "nah": Cartulina.ORANGE, "ja": Cartulina.BLUE, "zh": Cartulina.YELLOW}
const ROWS := [["es", "en", "nah"], ["ja", "zh"]]
const CARD := Vector2(300, 196)
const ASK := "¿En qué idioma le sirvo?"
const LATER := "Lo cambias cuando quieras en Opciones"
const TURN := 2.4              ## cada cuánto repite la pregunta en otro idioma, mientras nadie toca
const BULBS := [Color("ffd21f"), Color("ff4f8b"), Color("52e0ff"), Color("7ddc6a"), Color("ff8a1f")]

var pick := "es"
var _t := 0.0
var _out := -1.0               ## segundos desde que ya escogió; negativo si sigue escogiendo
var _touched := false
var _asking := ""              ## en qué idioma va la pregunta
var _asked_at := 0.0
var _picked_at := 0.0
var _shade := TextureRect.new()
var _logo := Rotulo.new()
var _wire := Control.new()
var _bubble := Control.new()
var _question := Label.new()
var _later := Label.new()
var _cards := {}
var _star: Button
var _go: Label

func _ready() -> void:
	name = "Idiomas"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Se oscurece solo el lado de los papeles; el taquero queda a la luz de su puesto.
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.01, 0.008, 0.012, 0.0), Color(0.01, 0.008, 0.012, 0.0), Color(0.01, 0.008, 0.012, 0.72)])
	g.offsets = PackedFloat32Array([0.0, 0.16, 0.55])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	_shade.texture = tex
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	for c: Control in [_shade, _wire]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wire.draw.connect(_draw_wires)
	_bubble.draw.connect(_draw_bubble)
	for c: Control in [_shade, _logo, _wire, _bubble]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_question.add_theme_color_override("font_color", Ui.TINTA)
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_question.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bubble.add_child(_question)
	for row: Array in ROWS:
		for id: String in row:
			_cards[id] = _card(id)
	_star = Cartulina.button("estrella", Cartulina.YELLOW, 48, Vector2(280, 280), _confirm)
	_star.name = "idioma_listo"
	_star.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_star.z_index = 1
	add_child(_star)
	_later.add_theme_font_override("font", Ui.text_font)
	_later.add_theme_font_size_override("font_size", 23)
	_later.add_theme_color_override("font_color", Ui.PAPEL)
	_later.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_later.add_theme_constant_override("outline_size", 8)
	_later.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_later.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_later)
	visible = false

## Cada cartulina habla su idioma y con su letra, esté el juego en el que esté.
func _card(id: String) -> Button:
	var b := Cartulina.button("cartulina_%d" % (_cards.size() % 2), TINT[id], 56, CARD, _choose.bind(id))
	b.name = "idioma_" + id
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_font_override("font", Idioma.pen(id))
	b.text = Idioma.NAME[id]
	b.add_theme_font_size_override("font_size", Ui.fit(Idioma.pen(id), b.text, 60, CARD.x - 70.0))
	(b.get_theme_stylebox("normal") as StyleBoxTexture).content_margin_top = 66.0
	(b.get_theme_stylebox("hover") as StyleBoxTexture).content_margin_top = 66.0
	(b.get_theme_stylebox("pressed") as StyleBoxTexture).content_margin_top = 66.0
	Cartulina.hang(b)
	var hello := Cartulina.note(b, 30)
	hello.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	hello.add_theme_font_override("font", Idioma.pen(id))
	hello.text = Idioma.say(id, "¡Pásele!")
	hello.add_theme_font_size_override("font_size", Ui.fit(Idioma.pen(id), hello.text, 31, CARD.x - 80.0))
	hello.position = Vector2(0, 40)
	hello.size = Vector2(CARD.x, 44)
	var ring := Control.new()            # el que va, encerrado con plumón rojo
	ring.name = "Anillo"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = CARD
	ring.draw.connect(_draw_ring.bind(ring, id))
	b.add_child(ring)
	add_child(b)
	return b

func open(start: String) -> void:
	pick = start
	_touched = false
	_t = 0.0
	_out = -1.0
	_picked_at = 0.9                     # el primer círculo se dibuja cuando ya cayeron los papeles
	visible = true
	_ask(start)
	_write()
	_arrange()

## A dónde llega volando el rótulo desde la pantalla de carga.
func logo_rect() -> Rect2:
	var w := 300.0
	return Rect2(size.x - w - 44.0, 14.0, w, Rotulo.height_for(w))

func lend_logo(on: bool) -> void:
	_logo.visible = not on

func _choose(id: String) -> void:
	if _out >= 0.0:
		return
	_touched = true
	if id != pick:
		_picked_at = _t
	pick = id
	Idioma.use(id)
	Sfx.play("plate", -8.0)
	Ajustes.buzz(25)
	_ask(id)
	_write()

func _confirm() -> void:
	if _out >= 0.0:
		return
	_out = 0.0
	Ajustes.put("idioma", pick)
	Sfx.play("star", -4.0)
	Ajustes.buzz(45)

func _ask(id: String) -> void:
	_asking = id
	_asked_at = _t
	_question.text = Idioma.say(id, ASK)
	_question.add_theme_font_override("font", Idioma.pen(id))

func _write() -> void:
	_star.text = Idioma.say(pick, "¡Pásele!")
	_star.add_theme_font_override("font", Idioma.pen(pick))
	_star.add_theme_font_size_override("font_size", Ui.fit(Idioma.pen(pick), _star.text, 50, 194.0))
	_later.text = Idioma.say(pick, LATER)

func _wire_at(row: int, x: float) -> float:
	var k := x / maxf(size.x, 1.0)
	return [208.0, 456.0][row] + [30.0, -16.0][row] * k + 74.0 * k * (1.0 - k)

func _arrange() -> void:
	_logo.fit(logo_rect())
	var left := size.x * 0.345
	var step := (size.x - 40.0 - left) / 3.0
	var n := 0
	for r in ROWS.size():
		for i in ROWS[r].size():
			var c: Button = _cards[ROWS[r][i]]
			var x: float = left + step * (i + 0.5) - CARD.x * 0.5
			var fall := 520.0 * exp(-5.5 * maxf(_t - 0.10 * n, 0.0))
			c.position = Vector2(x, _wire_at(r, x + CARD.x * 0.5) + 6.0 - fall)
			c.rotation = Cartulina.sway(_t, n) * (0.4 if ROWS[r][i] == pick else 1.0)
			n += 1
	_star.position = Vector2(left + step * 2.5 - _star.size.x * 0.5, size.y - _star.size.y + 4.0)
	_later.size = Vector2(step * 2.0, 30)
	_later.position = Vector2(left, size.y - 40.0)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	if _logo.visible:
		Rotulo.clock += dt
	if not _touched and _t - _asked_at > TURN:         # mientras nadie toca, la repite en todos
		_ask(Idioma.ALL[(Idioma.ALL.find(_asking) + 1) % Idioma.ALL.size()])
	_arrange()
	var gone := 0.0
	if _out >= 0.0:
		_out += dt
		gone = clampf(_out / 0.55, 0.0, 1.0)
	for id: String in _cards:
		var c: Button = _cards[id]
		var on := id == pick
		var grow := 1.09 + 0.05 * exp(-6.0 * (_t - _picked_at)) * sin((_t - _picked_at) * 22.0) if on else 1.0
		c.scale = c.scale.lerp(Vector2.ONE * grow * (0.96 if c.button_pressed else 1.0), minf(1.0, dt * 14.0))
		c.modulate = c.modulate.lerp(Color.WHITE if on else Color(0.86, 0.85, 0.87), minf(1.0, dt * 10.0))
		c.z_index = 1 if on else 0
		c.position.y -= 760.0 * gone * gone
		(c.get_node("Anillo") as Control).queue_redraw()
	var ripe := clampf((_t - 0.75) / 0.45, 0.0, 1.0)
	_star.rotation = deg_to_rad(-6.0 + 1.6 * sin(_t * 1.1) - 40.0 * pow(1.0 - ripe, 2.0))
	_star.scale = Vector2.ONE * Cartulina.pop(ripe) * (1.0 + 0.03 * sin(_t * 3.4)) * (0.94 if _star.button_pressed else 1.0) * (1.0 - gone)
	var said := clampf((_t - 0.35) / 0.3, 0.0, 1.0)
	_bubble.scale = Vector2.ONE * maxf(Cartulina.pop(said) + 0.10 * exp(-9.0 * (_t - _asked_at)) * float(_t > 0.7), 0.01) * (1.0 - gone)
	_later.modulate.a = clampf(_t - 1.2, 0.0, 1.0) * (1.0 - gone)
	_place_bubble()
	_wire.modulate.a = 1.0 - gone
	_shade.modulate.a = 1.0 - gone
	_wire.queue_redraw()
	if gone >= 1.0:
		visible = false
		chosen.emit()

## El globo crece desde la boca del taquero.
func _place_bubble() -> void:
	var from := size.x * 0.33
	var room := logo_rect().position.x - 30.0 - from
	var px := Ui.fit(_question.get_theme_font("font"), _question.text, 46, room - 70.0)
	_question.add_theme_font_size_override("font_size", px)
	var w := _question.get_theme_font("font").get_string_size(_question.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_bubble.size = Vector2(w + 70.0, 104.0)
	_bubble.position = Vector2(from, 36.0)
	_bubble.pivot_offset = Vector2(-30.0, 96.0)
	_question.size = _bubble.size
	_bubble.queue_redraw()

func _draw_bubble() -> void:
	var r := Rect2(Vector2.ZERO, _bubble.size)
	var tail := PackedVector2Array([Vector2(12, 58), Vector2(-40, 104), Vector2(44, 90)])
	for shadow: bool in [true, false]:
		var move := Vector2(5, 7) if shadow else Vector2.ZERO
		var c := Color(0, 0, 0, 0.35) if shadow else Ui.PAPEL
		_bubble.draw_style_box(Ui.box(c, 34, 0, 0), Rect2(r.position + move, r.size))
		_bubble.draw_colored_polygon(PackedVector2Array(Array(tail).map(func(p: Vector2) -> Vector2: return p + move)), c)

## Los cables con sus foquitos: prenden de a uno, como en fiesta de la cuadra.
func _draw_wires() -> void:
	for r in ROWS.size():
		var pts := PackedVector2Array()
		var from := size.x * 0.30
		var to := size.x + 10.0 if r == 0 else size.x * 0.80
		for i in 33:
			var x := lerpf(from, to, i / 32.0)
			pts.append(Vector2(x, _wire_at(r, x)))
		Cartulina.draw_wire(_wire, pts)
		for i in 15:
			var x := lerpf(from, to, (i + 0.5) / 15.0)
			var at := Vector2(x, _wire_at(r, x) + 11.0)
			var c: Color = BULBS[(i + r * 2) % BULBS.size()]
			var lit := 0.45 + 0.55 * maxf(0.0, sin(_t * 3.2 - i * 0.8 + r * 1.7))
			lit *= clampf((_t - 0.5 - i * 0.04) * 4.0, 0.0, 1.0)
			_wire.draw_line(at - Vector2(0, 11), at - Vector2(0, 5), Color("1b1815"), 6.0)
			_wire.draw_circle(at, 20.0, Color(c, 0.20 * lit))
			_wire.draw_circle(at, 6.5, c.darkened(0.55).lerp(c.lightened(0.45), lit))

## Un círculo a pulso con plumón rojo: da vuelta y media y no cierra parejo.
func _draw_ring(on: Control, id: String) -> void:
	if id != pick:
		return
	var k := clampf((_t - _picked_at) / 0.42, 0.0, 1.0)
	if k <= 0.0:
		return
	var pts := PackedVector2Array()
	var n := int(52.0 * k) + 2
	for i in n:
		var a := -2.5 + TAU * 1.22 * i / 53.0
		var loose := 1.0 + 0.06 * i / 53.0 + 0.012 * sin(i * 0.7)
		pts.append(Vector2(CARD.x * 0.5, 134.0) + Vector2(cos(a) * 126.0, sin(a) * 47.0) * loose)
	on.draw_polyline(pts, Color(Cartulina.RED_INK, 0.92), 6.0, true)
