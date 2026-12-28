class_name EventCard
extends Control
## Lo que pasa de repente y pide tus manos: la camioneta, la lluvia, el tanque. Un solo botón enorme dice
## qué hacer y un dedo enseña cómo. Con la camioneta y la lluvia lo demás se oscurece y cualquier parte
## de la pantalla sirve de botón: no hay forma de tocar en el lugar equivocado.
## Se guía solo por el turno: no hay que abrirlo ni cerrarlo.

signal acted                      ## el jugador hizo el gesto una vez

const W := 780.0
const GRACE := 0.45               ## al salir no cuenta el toque que ya venías dando
const SWIPE := 90.0
const BUTTON := {"tap": "¡Toca aquí, rápido!", "swipe": "Desliza el dedo"}
const MORE := {"tap": "¡Síguele! Faltan %d", "swipe": "¡Otra vez! Faltan %d"}
const LAST := {"tap": "¡Uno más!", "swipe": "¡La última!"}
const TANK := ["1 de 3 · Cierra la llave", "2 de 3 · Cambia el tanque", "3 de 3 · Préndele"]

var shift: Shift
var waiting := false              ## la primera vez que sale: el turno se detiene hasta el primer toque
var keep_free: Control            ## la pausa siempre se puede tocar
var _mode := ""                   ## tap | swipe | steps | busy
var _t := 0.0
var _press := 0.0
var _pop := {}
var _from := {}                   ## dedo -> dónde empezó a deslizar

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func bind(s: Shift) -> void:
	shift = s
	waiting = false
	_mode = ""
	visible = false

## Llega algo nuevo. La primera vez en la vida se espera a que entiendas.
func start(id: String) -> void:
	waiting = "evento_" + id not in shift.career.learned
	shift.career.learn("evento_" + id)

func _now() -> String:
	if shift == null:
		return ""
	if shift.needs_tank():
		return "steps"
	if shift.event != "":
		return Db.events[shift.event]["gesto"]
	return "busy" if shift.busy > 0.0 else ""

func _process(dt: float) -> void:
	var now := _now()
	if now != _mode:
		_mode = now
		_t = 0.0
		_press = 0.0
		_pop.clear()
		_from.clear()
	visible = _mode != ""
	if not visible:
		waiting = false
		return
	_t += dt
	_press = move_toward(_press, 0.0, dt * 7.0)
	for i: int in _pop:
		_pop[i] += dt
	queue_redraw()

func covers() -> bool:
	return _mode in ["tap", "swipe"]

func _has_point(p: Vector2) -> bool:
	if covers():
		return keep_free == null or not keep_free.get_rect().has_point(p)
	return _mode == "steps" and card().grow(12.0).has_point(p)

## Solo cuenta el toque, no el ratón que Android imita: así dos pulgares valen por dos.
func _gui_input(e: InputEvent) -> void:
	if _t < GRACE or _mode in ["", "busy"]:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if _mode == "swipe":
			if t.pressed:
				_from[t.index] = t.position
			else:
				_slide(t.index, t.position)
				_from.erase(t.index)
		elif t.pressed:
			_act()
	elif e is InputEventScreenDrag and _mode == "swipe":
		_slide((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)

func _slide(finger: int, at: Vector2) -> void:
	if _from.has(finger) and (_from[finger] as Vector2).distance_to(at) > SWIPE:
		_from.erase(finger)              # un jalón por dedo: para otro hay que levantarlo
		_act()

func _act() -> void:
	waiting = false
	_press = 1.0
	_pop[_done()] = 0.0
	acted.emit()

func _done() -> int:
	return shift.gas_steps if _mode == "steps" else shift.event_progress

func _need() -> int:
	return int(Db.events["gas" if _mode == "steps" else shift.event]["veces"])

func card() -> Rect2:
	var h: float = {"tap": 424.0, "swipe": 424.0, "steps": 376.0, "busy": 172.0}.get(_mode, 0.0)
	return Rect2((size.x - W) * 0.5, maxf(12.0, (size.y - h) * (0.5 if covers() else 0.42)), W, h)

func button() -> Rect2:
	var r := card()
	return Rect2(r.get_center().x - 290.0, r.end.y - 204.0, 580.0, 108.0)

# --- Dibujo --------------------------------------------------------------------

func _draw() -> void:
	if _mode == "":
		return
	var k := clampf(_t / 0.18, 0.0, 1.0)
	if covers():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.03, 0.66 * k))
	var r := card()
	var back := Ui.box(Color(0.13, 0.03, 0.04, 0.97), 20, 0, 0)
	back.set_border_width_all(5)
	back.border_color = Ui.NARANJA if _mode != "busy" and fmod(_t, 0.7) < 0.35 else Ui.ROJO
	draw_style_box(back, r)
	if _mode == "busy":
		_line("¡Te cayeron!", r.position.y + 58.0, 50, Ui.FOSFO)
		_line("Estás volviendo a poner el puesto. El combo empieza de nuevo.", r.position.y + 96.0, 27, Ui.PAPEL, Ui.text_font)
		_meter(Rect2(r.position + Vector2(60, 122), Vector2(W - 120.0, 16)), 1.0 - shift.busy / Shift.CAUGHT_SEC, Ui.VERDE)
		return
	var gas_out := shift.event == ""
	var e: Dictionary = Db.events["gas" if gas_out else shift.event]
	_line("¡Te quedaste sin gas!" if gas_out else e["titulo"], r.position.y + 60.0, 52, Ui.FOSFO)
	var text: String = "Cámbialo y la manteca agarra calor luego luego." if gas_out else e["texto"]
	_line(text, r.position.y + 98.0, 28, Ui.PAPEL, Ui.text_font)
	var left := 1.0 if waiting else (0.0 if gas_out else clampf(shift.event_left / maxf(0.1, shift.event_total), 0.0, 1.0))
	if shift.event == "inspector":
		_street(Rect2(r.position.x + 50.0, r.position.y + 116.0, W - 100.0, 82.0), 1.0 - left)
	elif not gas_out and not waiting:
		_meter(Rect2(r.position + Vector2(60, 122.0 if _mode == "steps" else 150.0), Vector2(W - 120.0, 16)), left, Ui.NARANJA if left > 0.35 else Ui.ROJO)
	if waiting:
		_line("El reloj te espera hasta que empieces", r.position.y + (164.0 if shift.event == "inspector" else 142.0), 25, Ui.NARANJA, Ui.text_font)
	_push(button())
	_slots(r.end.y - 48.0)

## El botón: late, se hunde al tocarlo y dice cuánto falta. El dedo hace el gesto a su lado.
func _push(r: Rect2) -> void:
	var missing := _need() - _done()
	var text := Idioma.t(TANK[mini(shift.gas_steps, 2)] if _mode == "steps" else BUTTON[_mode])
	if _mode != "steps" and _done() > 0:
		text = Idioma.t(LAST[_mode]) if missing == 1 else Idioma.t(MORE[_mode]) % missing
	var beat := fmod(_t, 0.8) / 0.8
	draw_style_box(_ring(Color(Ui.FOSFO, 0.7 * (1.0 - beat))), r.grow(4.0 + 22.0 * beat))
	var grow := 5.0 * sin(_t * 9.0) - 12.0 * _press
	draw_style_box(Ui.box(Color(0, 0, 0, 0.55), 22, 0, 0), Rect2(r.position + Vector2(0, 9), r.size))
	draw_style_box(Ui.box(Ui.FOSFO.lerp(Ui.NARANJA, _press), 22, 0, 0), r.grow(grow))
	if _mode == "swipe":
		for i in 5:                      # flechas que corren hacia donde va el dedo
			var x := r.position.x + 40.0 + fmod(_t * 190.0 + i * 100.0, 500.0)
			var y := r.end.y - 20.0
			draw_polyline(PackedVector2Array([Vector2(x - 10, y - 10), Vector2(x, y), Vector2(x - 10, y + 10)]), Color(Ui.TINTA, 0.55), 5.0, true)
	_line(text, r.get_center().y + (17.0 if _mode != "swipe" else 5.0), 50, Ui.TINTA, Ui.title_font, r.size.x - 40.0)
	match _mode:
		"swipe":
			var go := smoothstep(0.1, 0.8, fmod(_t, 1.2) / 1.2)
			CookOverlay.draw_fingertip(self, Vector2(lerpf(r.position.x + 60.0, r.end.x - 60.0, go), r.end.y + 6.0), 1.0)
		"tap", "steps":
			var every := 0.34 if _mode == "tap" else 0.8
			var down := fmod(_t, every) < every * 0.45
			CookOverlay.draw_fingertip(self, Vector2(r.end.x - 34.0, r.end.y - (8.0 if down else -8.0)), 1.0 if down else 0.0)

func _ring(c: Color) -> StyleBoxFlat:
	var s := Ui.box(Color.TRANSPARENT, 28, 0, 0)
	s.draw_center = false
	s.set_border_width_all(6)
	s.border_color = c
	return s

## Una casilla por toque: se palomea y brinca.
func _slots(y: float) -> void:
	var n := _need()
	for i in n:
		var at := Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 62.0, y)
		var full := i < _done()
		var s := 21.0 * (1.0 + 0.7 * exp(-9.0 * float(_pop.get(i, 9.0))))
		draw_style_box(Ui.box(Ui.VERDE if full else Color(1, 1, 1, 0.16), 9, 0, 0), Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0))
		if full:
			draw_polyline(PackedVector2Array([at + Vector2(-10, 1), at + Vector2(-3, 9), at + Vector2(11, -9)]), Ui.TINTA, 6.0, true)

## La calle: tu puesto a la izquierda y la camioneta que se acerca. Si llega, te cayeron.
func _street(r: Rect2, k: float) -> void:
	draw_style_box(Ui.box(Color(0.20, 0.20, 0.23), 10, 0, 0), r)
	for i in 12:
		var x := r.position.x + 24.0 + i * (r.size.x - 30.0) / 12.0
		draw_rect(Rect2(x, r.end.y - 14.0, 30, 5), Color(1, 1, 1, 0.22))
	var s := Vector2(r.position.x + 20.0, r.end.y - 20.0)        # el puesto: lona roja y mostrador
	draw_rect(Rect2(s + Vector2(6, -44), Vector2(4, 44)), Color(0.75, 0.75, 0.78))
	draw_rect(Rect2(s + Vector2(70, -44), Vector2(4, 44)), Color(0.75, 0.75, 0.78))
	draw_rect(Rect2(s + Vector2(2, -22), Vector2(76, 22)), Color("c4332a"))
	for i in 5:
		draw_rect(Rect2(s + Vector2(i * 16.0, -56), Vector2(16, 14)), Color("e23b30") if i % 2 == 0 else Ui.PAPEL)
	var x := lerpf(r.end.x - 122.0, s.x + 92.0, k)
	var y := s.y - (1.5 * absf(sin(_t * 16.0)) if not waiting else 0.0)
	if not waiting:
		draw_colored_polygon(PackedVector2Array([Vector2(x + 4, y - 14), Vector2(x - 70, y - 2), Vector2(x - 70, y - 26), Vector2(x + 4, y - 22)]), Color(1.0, 0.95, 0.65, 0.20))
	draw_colored_polygon(PackedVector2Array([Vector2(x, y - 6), Vector2(x, y - 26), Vector2(x + 14, y - 30), Vector2(x + 26, y - 50), Vector2(x + 52, y - 50), Vector2(x + 52, y - 6)]), Ui.PAPEL)
	draw_colored_polygon(PackedVector2Array([Vector2(x + 19, y - 30), Vector2(x + 29, y - 45), Vector2(x + 46, y - 45), Vector2(x + 46, y - 30)]), Color(0.16, 0.24, 0.32))
	draw_rect(Rect2(x + 54, y - 34, 54, 28), Color(0.80, 0.77, 0.70))
	for i in 3:
		draw_rect(Rect2(x + 58 + i * 17.0, y - 48, 4, 16), Color(0.80, 0.77, 0.70))
	draw_rect(Rect2(x + 54, y - 50, 54, 5), Color(0.80, 0.77, 0.70))
	draw_rect(Rect2(x, y - 14, 108, 5), Ui.ROSA.darkened(0.25))
	for w: float in [22.0, 86.0]:
		draw_circle(Vector2(x + w, y - 3), 11.0, Color(0.05, 0.05, 0.06))
		draw_circle(Vector2(x + w, y - 3), 4.5, Color(0.6, 0.6, 0.62))
	var on := fmod(_t, 0.4) < 0.2
	draw_circle(Vector2(x + 39, y - 54), 6.0, Ui.NARANJA if on else Ui.NARANJA.darkened(0.6))
	if on:
		draw_circle(Vector2(x + 39, y - 54), 17.0, Color(Ui.NARANJA, 0.28))

func _meter(r: Rect2, k: float, c: Color) -> void:
	draw_style_box(Ui.box(Color(1, 1, 1, 0.16), 8, 0, 0), r)
	if k > 0.02:
		draw_style_box(Ui.box(c, 8, 0, 0), Rect2(r.position, Vector2(maxf(16.0, r.size.x * k), r.size.y)))

## Renglón centrado que se achica si no cabe.
func _line(text: String, y: float, px: int, c: Color, f: Font = Ui.title_font, room := W - 60.0) -> void:
	text = Idioma.t(text)
	px = Ui.fit(f, text, px, room)
	draw_string(f, Vector2(size.x * 0.5 - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
