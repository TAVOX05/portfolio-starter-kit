class_name TitleScreen
extends Control
## Pantalla de inicio: el rótulo del puesto sobre tomas de la taquería viva. Los botones son
## cartulinas fosforescentes, como las de cualquier puesto, y la música sale de un disco quemado.

signal play
signal practice
signal options
signal leave

const EDGE := 96.0
const SAG := 34.0

var career: Career
var _from := Rect2()
var _t := 0.0
var _veil := ColorRect.new()
var _shade := TextureRect.new()
var _logo := Rotulo.new()
var _wire := Control.new()
var _star: Button
var _tag: Label
var _cards: Array[Button] = []
var _disc := TextureRect.new()
var _disc_button: Button
var _next: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for c: Control in [_veil, _shade]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_veil.color = Color(0, 0, 0, 0)
	# Sombra suave solo en las esquinas donde hay letras; al centro manda la escena.
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0.01, 0.008, 0.012, 0.0), Color(0.01, 0.008, 0.012, 0.78)])
	g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.58, 0.50)
	tex.fill_to = Vector2(1.18, 1.06)
	_shade.texture = tex
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_logo)
	_wire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wire.draw.connect(_draw_wire)
	add_child(_wire)
	_star = _paper("estrella", Cartulina.YELLOW, 50, Vector2(336, 336), func() -> void: play.emit())
	_tag = Cartulina.note(_star, 25)
	_cards = [
		_paper("cartulina_0", Cartulina.PINK, 30, Vector2(210, 140), func() -> void: practice.emit()),
		_paper("cartulina_1", Cartulina.GREEN, 28, Vector2(210, 140), func() -> void: options.emit()),
		_paper("cartulina_0", Cartulina.ORANGE, 29, Vector2(192, 124), func() -> void: leave.emit()),
	]
	for c in _cards:
		Cartulina.hang(c)
	_build_disc()

func _paper(tex: String, tint: Color, size_px: int, dim: Vector2, go: Callable) -> Button:
	var b := Cartulina.button(tex, tint, size_px, dim, go)
	add_child(b)
	return b

func _build_disc() -> void:
	_disc.texture = preload("res://assets/ui/disco.png")
	_disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_disc.size = Vector2(150, 150)
	_disc.pivot_offset = _disc.size * 0.5
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_disc)
	_disc_button = _ink(26, func() -> void: Sfx.set_music(not Sfx.music_on))
	_next = _ink(23, func() -> void: Sfx.next_song())

## Texto de plumón blanco sobre la escena, sin caja.
func _ink(size_px: int, go: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", Cartulina.MARKER)
	b.add_theme_font_size_override("font_size", size_px)
	for k: String in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Cartulina.YELLOW)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 9)
	b.pressed.connect(func() -> void: go.call(); write())
	add_child(b)
	return b

## `from`: de dónde viene volando el rótulo, si ya estaba a la vista.
func open(p_career: Career, from := Rect2()) -> void:
	career = p_career
	_from = from
	visible = true
	_t = 0.0
	write()
	_arrange()

## Dónde va el rótulo aquí; la pantalla de carga lo trae volando hasta este lugar.
func logo_rect() -> Rect2:
	return Rect2(EDGE - 24.0, 16.0, 610.0, Rotulo.height_for(610.0))

func lend_logo(on: bool) -> void:
	_logo.visible = not on

func veil(k: float) -> void:
	_veil.color.a = k

## También cuando cambia el idioma.
func write() -> void:
	var fresh := career.day == 1 and career.money == 0.0
	write_on(_star, "¡Pásele!", 60, 236.0)
	_tag.text = Idioma.t("abrir el puesto") if fresh else Idioma.t("día %d · %s") % [career.day, Ui.money(career.money)]
	_tag.add_theme_font_size_override("font_size", Ui.fit(Cartulina.MARKER, _tag.text, 25, 216.0))
	write_on(_cards[0], "Aprende\na taquear", 30, 172.0)
	write_on(_cards[1], "Opciones", 28, 172.0)
	write_on(_cards[2], "Ya me voy", 29, 156.0)
	_disc_button.text = _playing()
	_next.text = "Otra rola »"
	_next.visible = Sfx.music_on

## Escribe en el papel, en el idioma que toca, tan grande como quepa.
static func write_on(b: Button, text: String, px: int, room: float) -> void:
	b.text = text
	for line in Idioma.t(text).split("\n"):
		px = Ui.fit(Cartulina.MARKER, line, px, room)
	b.add_theme_font_size_override("font_size", px)

static func _playing() -> String:
	return Idioma.t("Suena: %s") % Sfx.song_title() if Sfx.music_on else "Música apagada"

func _wire_at(x: float) -> float:
	var from := size.x * 0.50
	var k := (x - from) / (size.x - from)
	return lerpf(-14.0, 30.0, k) + SAG * 4.0 * k * (1.0 - k)

func _arrange() -> void:
	var home := logo_rect()
	var fly := smoothstep(0.0, 1.0, clampf(_t / 0.7, 0.0, 1.0)) if _from.has_area() else 1.0
	_logo.fit(Rect2(_from.position.lerp(home.position, fly), _from.size.lerp(home.size, fly)))
	_star.position = Vector2(size.x - EDGE - _star.size.x + 14.0, size.y - _star.size.y - 26.0)
	_tag.size = Vector2(_star.size.x, 40)
	_tag.position = Vector2(0, _star.size.y * 0.5 + 8)
	var x := size.x - EDGE
	for i in [2, 1, 0]:
		var c := _cards[i]
		if c.visible:
			x -= c.size.x
			c.position = Vector2(x, _wire_at(x + c.size.x * 0.5) + 6.0)
			x -= 22.0
	_disc.position = Vector2(EDGE, size.y - 196.0)
	_disc_button.position = Vector2(EDGE + 158.0, size.y - 170.0)
	_next.position = Vector2(EDGE + 158.0, size.y - 112.0)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	_arrange()
	_wire.queue_redraw()
	if _logo.visible:                    # si no, el reloj lo lleva la pantalla de carga
		Rotulo.clock += dt
	# Entrada: la estrella brota, las cartulinas bajan por el cable y el disco entra rodando.
	var pop := clampf((_t - 0.25) / 0.45, 0.0, 1.0)
	_star.rotation = deg_to_rad(-6.0 + 1.6 * sin(_t * 1.1) - 40.0 * pow(1.0 - pop, 2.0))
	_star.scale = Vector2.ONE * Cartulina.pop(pop) * (1.0 + 0.022 * sin(_t * 3.4)) * (0.94 if _star.button_pressed else 1.0)
	for i in _cards.size():
		_cards[i].position.y -= 260.0 * exp(-6.0 * maxf(_t - 0.12 * i, 0.0))
	var roll := 420.0 * exp(-5.0 * _t)
	for c: Control in [_disc, _disc_button, _next]:
		c.position.x -= roll
	for i in _cards.size():
		_cards[i].rotation = Cartulina.sway(_t, i)
	if Sfx.music_on:
		_disc.rotation += dt * 1.9
	_disc.modulate = Color.WHITE if Sfx.music_on else Color(0.45, 0.45, 0.5)
	if _disc_button.text != _playing():
		write()

func _draw_wire() -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var x := lerpf(size.x * 0.50, size.x + 10.0, i / 32.0)
		pts.append(Vector2(x, _wire_at(x)))
	Cartulina.draw_wire(_wire, pts)
