class_name Carousel
extends MarginContainer
## Tarjetas que se recorren de lado, y que se note: la fila sigue hasta la orilla de la pantalla,
## siempre se asoma cortada la que sigue, una flecha dice cuántas faltan (y lleva a ellas) y una
## barrita abajo marca por dónde vas.

const CARD := Vector2(266, 470)
const GAP := 16.0
const PEEK := Vector2(0.25, 0.7)       ## qué tanto se asoma la que sigue, en tarjetas
const ARROW := Vector2(84, 104)
const OUT := 24.0                      ## lo que la flecha se sale del margen, para tapar menos

var row := Ui.hbox(int(GAP))           ## aquí van las tarjetas
var at: int:                           ## por dónde va
	get: return _scroll.scroll_horizontal
	set(v): _scroll.scroll_horizontal = v
var _edge := 0.0                       ## margen de la pantalla: la fila lo cruza, las tarjetas en reposo no
var _left := 0.0                       ## lo mismo del lado izquierdo; 0 si ahí hay otra cosa
var _scroll := ScrollContainer.new()
var _over := Control.new()
var _arrows := {}                      ## -1 y 1 -> botón
var _slide: Tween
var _t := 0.0
var _tick := 0.0                       ## la flecha se mueve a 30 cuadros: igual se ve y la tienda descansa
var _bar_at := Vector3.ZERO            ## lo que dice la barrita, para no volver a dibujar lo mismo

func _init(edge: float, whole := true) -> void:
	_edge = edge
	_left = edge if whole else 0.0
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 12
	_scroll.scroll_started.connect(_stop)
	_scroll.resized.connect(_fit)
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	for side: String in ["margin_left", "margin_right"]:
		var m := int(_left if side == "margin_left" else edge)
		add_theme_constant_override(side, -m)
		pad.add_theme_constant_override(side, m)
	pad.add_child(row)
	_scroll.add_child(pad)
	add_child(_scroll)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_bar)
	add_child(_over)
	for side: int in [-1, 1]:
		_arrows[side] = _arrow(side)

## Separación para que nunca quepan tarjetas exactas: si no se ve una cortada, nadie sabe que hay más.
static func gap_for(room: float, cards: int) -> float:
	var step := CARD.x + GAP
	if cards * step <= room:
		return GAP
	var fit := room / step
	var part := fmod(fit, 1.0)
	if part < PEEK.x:
		fit = floorf(fit) - 1.0 + PEEK.y
	elif part > PEEK.y:
		fit = floorf(fit) + PEEK.y
	return room / fit - CARD.x

func _fit() -> void:
	row.add_theme_constant_override("separation", roundi(gap_for(_scroll.size.x - _left, row.get_child_count())))

## Cuántas tarjetas no se ven completas de ese lado.
func hidden(side: int) -> int:
	return row.get_children().filter(func(c: Control) -> bool:
		var x := _left + c.position.x - at
		return x < _left * 0.5 - 1.0 if side < 0 else x + c.size.x > _scroll.size.x - _edge * 0.5).size()

func _most() -> int:
	var bar := _scroll.get_h_scroll_bar()
	return maxi(0, int(bar.max_value - bar.page))

## Una pantalla menos una tarjeta: la que ya viste queda a la vista y no te pierdes.
func turn(side: int) -> void:
	var step := CARD.x + row.get_theme_constant("separation")
	var page := maxi(1, int((_scroll.size.x - _left) / step) - 1)
	var to := clampi(roundi((roundf(at / step) + side * page) * step), 0, _most())
	_stop()
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_scroll, "scroll_horizontal", to, 0.4)

func _stop() -> void:
	if _slide != null:
		_slide.kill()

func _arrow(side: int) -> Button:
	var b := Ui.button("", turn.bind(side), 25, Ui.FOSFO, ARROW)
	b.name = "mas" if side > 0 else "menos"
	for state: String in ["normal", "hover", "pressed"]:
		var s := Ui.box(Ui.NARANJA if state == "pressed" else Ui.FOSFO, 14, 4, 6)
		s.border_color = Ui.TINTA
		s.content_margin_top = 58          # el texto va abajo de la flecha
		s.set_border_width_all(4)
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 8
		b.add_theme_stylebox_override(state, s)
	b.draw.connect(func() -> void:
		var c := Vector2(ARROW.x * 0.5 + side * (3.0 + 5.0 * sin(_t * 5.0)), 36)
		b.draw_polyline(PackedVector2Array([c + Vector2(-8 * side, -18), c + Vector2(10 * side, 0), c + Vector2(-8 * side, 18)]), Ui.TINTA, 10.0, true))
	b.visible = false
	_over.add_child(b)
	return b

func _process(dt: float) -> void:
	_t += dt
	_tick -= dt
	var beat := _tick <= 0.0
	if beat:
		_tick = maxf(_tick + 1.0 / 30.0, 0.0)
	var top := (_scroll.size.y - CARD.y) * 0.5
	for side: int in _arrows:
		var b: Button = _arrows[side]
		var n := hidden(side) if _most() > 0 else 0
		b.visible = n > 0
		var more := Idioma.t("%d más") % n
		if more != b.text:
			b.text = more
			b.add_theme_font_size_override("font_size", Ui.fit(Ui.title_font, more, 25, ARROW.x - 18.0))
		b.position = Vector2(maxf(4.0, _left - OUT) if side < 0 else _scroll.size.x - _edge + OUT - ARROW.x, top + 48.0)      # a la altura del dibujo: no tapa precios
		if beat and b.visible:
			b.queue_redraw()
	var bar := Vector3(at, _most(), _scroll.size.x)
	if bar != _bar_at:
		_bar_at = bar
		_over.queue_redraw()

func _draw_bar() -> void:
	var most := _most()
	if most == 0:
		return
	var bar := Rect2((_scroll.size.x - 260.0) * 0.5, (_scroll.size.y + CARD.y) * 0.5 + 8.0, 260, 7)
	_over.draw_style_box(Ui.box(Color(Ui.PAPEL, 0.22), 4, 0, 0), bar)
	var long := bar.size.x * _scroll.size.x / (_scroll.size.x + most)
	_over.draw_style_box(Ui.box(Ui.FOSFO, 4, 0, 0), Rect2(bar.position + Vector2((bar.size.x - long) * at / most, 0), Vector2(long, bar.size.y)))
