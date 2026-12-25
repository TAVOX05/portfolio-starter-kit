class_name Hud
extends Control
## Todo lo que flota sobre el puesto durante el turno.

const GREET := ["¿Qué va a llevar, joven?", "Pásele, ¿de qué le doy?", "¿De qué va a querer, güerita?", "¿Con todo, jefe?"]

const TANK_STEPS := ["1 de 3 · Toca: cierra la llave", "2 de 3 · Toca: cambia el tanque", "3 de 3 · Toca: préndele"]
const EDGE := 100.0        ## nada que se toque queda en la mera orilla

signal skip_practice
signal pause_pressed

var view: PuestoView
var touch: TouchInput
var shift: Shift
var _bubbles := {}
var _overlay := CookOverlay.new()
var _cobro := CobroPanel.new()
var _list := NextList.new()
var _status: HBoxContainer
var _skip: Button
var _clock: Label
var _cash: Label
var _jar: Label
var _streak: Label
var _heat: ColorRect
var _hint: Label
var _hint_left := 0.0
var _coach: Label
var _steps: Array[Dictionary] = []   ## lo que sigue según el compadre
var _think := 0.0
var _trash: PanelContainer
var _event: PanelContainer
var _event_title: Label
var _event_text: Label
var _event_bar: ProgressBar
var _event_row: HBoxContainer
var _tank: Label                     ## el paso del tanque que sigue
var _swipe_from := Vector2.ZERO
var _prices: PanelContainer

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	add_child(_list)
	_build_status()
	_build_event()
	_cobro.visible = false
	add_child(_cobro)

func _build_status() -> void:
	# Franja inferior: el pulgar no la tapa y el humo tampoco.
	var bar := Ui.hbox(26)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bar.position = Vector2(EDGE + 90.0, -56)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_status = bar
	_skip = Ui.button("Saltar tutorial", func() -> void: skip_practice.emit(), 24, Ui.PAPEL, Vector2(190, 56))
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_skip.position = Vector2(EDGE + 90.0, -74)
	add_child(_skip)
	var stop := Ui.button("", func() -> void: pause_pressed.emit(), 24, Ui.PAPEL, Vector2(72, 60))
	stop.name = "Pausa"
	stop.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stop.position = Vector2(EDGE, -76)
	stop.draw.connect(func() -> void:
		for x: float in [24.0, 40.0]:
			stop.draw_rect(Rect2(x, 16, 9, 28), Ui.TINTA))
	add_child(stop)
	_clock = Ui.label("", 38, Ui.PAPEL, true)
	_cash = Ui.label("", 38, Ui.FOSFO, true)
	_jar = Ui.label("", 26, Ui.PAPEL)
	_streak = Ui.label("", 30, Ui.NARANJA, true)
	for l: Label in [_clock, _cash, _jar, _streak]:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_child(l)
	_trash = Ui.panel(Color(0.10, 0.09, 0.09, 0.82))
	_trash.add_child(Ui.label("Basura", 24, Ui.PAPEL, true))
	_trash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trash)
	_hint = Ui.label("", 30, Ui.PAPEL, true)
	_hint.add_theme_constant_override("outline_size", 10)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-300, -150)
	_hint.custom_minimum_size = Vector2(600, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	_coach = Ui.label("", 30, Ui.TINTA)
	_coach.add_theme_stylebox_override("normal", Ui.box(Ui.FOSFO, 6, 16, 8))
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_coach)

func _build_event() -> void:
	_event = Ui.panel(Color(0.12, 0.03, 0.03, 0.95))
	_event.custom_minimum_size = Vector2(620, 0)
	_event.mouse_filter = Control.MOUSE_FILTER_STOP
	_event.gui_input.connect(_on_event_input)
	var v := Ui.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_title = Ui.label("", 36, Ui.FOSFO, true)
	_event_text = Ui.label("", 24)
	_event_bar = ProgressBar.new()
	_event_bar.show_percentage = false
	_event_bar.custom_minimum_size = Vector2(0, 10)
	_event_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.15), 4, 0, 0))
	_event_bar.add_theme_stylebox_override("fill", Ui.box(Ui.NARANJA, 4, 0, 0))
	_event_row = Ui.hbox(10)
	_event_row.add_child(Ui.button("Guardar todo (12 s)", func() -> void: shift.event_action("esconder"), 24))
	_event_row.add_child(Ui.button("Darle su «refresco» ($%d)" % int(Shift.BRIBE), func() -> void: shift.event_action("mochada"), 24, Ui.NARANJA))
	_tank = Ui.label("", 32, Ui.TINTA, true)
	_tank.add_theme_stylebox_override("normal", Ui.box(Ui.FOSFO, 6, 16, 14))
	_tank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n: Control in [_event_title, _event_text, _tank, _event_bar, _event_row]:
		if n is Label:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(n)
	_event.add_child(v)
	_event.visible = false
	add_child(_event)

func bind(p_shift: Shift, p_view: PuestoView, p_touch: TouchInput) -> void:
	shift = p_shift
	view = p_view
	touch = p_touch
	_event.visible = false
	_cobro.close()
	_hint_left = 0.0
	_steps.clear()
	_think = 0.0
	_status.visible = not shift is Practice
	_skip.visible = shift is Practice
	_overlay.view = view
	_overlay.shift = shift
	for b: Bubble in _bubbles.values():
		b.queue_free()
	_bubbles.clear()
	shift.customer_arrived.connect(_on_arrived)
	shift.customer_left.connect(_on_left)
	shift.spoke.connect(_on_spoke)
	shift.event_started.connect(_on_event_started)
	shift.event_ended.connect(_on_event_ended)
	shift.streak_changed.connect(func(n: int) -> void: if n == 0: Sfx.play("fail", -10.0))
	shift.kitchen.said.connect(show_hint)
	shift.kitchen.sound.connect(func(id: String) -> void: Sfx.play(id))
	if not touch.customer_tapped.is_connected(_on_customer_tapped):
		touch.customer_tapped.connect(_on_customer_tapped)
		touch.delivered.connect(_on_delivered)
		touch.hint.connect(show_hint)

func show_hint(text: String) -> void:
	_hint.text = text
	_hint_left = 1.8

func _process(dt: float) -> void:
	if shift == null:
		return
	_clock.text = shift.clock_text()
	_cash.text = Ui.money(shift.cash.total())
	_jar.text = "Bote de propinas %s" % Ui.money(shift.tips)
	_streak.text = "Racha x%d" % shift.streak if shift.streak > 1 else ""
	_hint_left -= dt
	_hint.modulate.a = clampf(_hint_left * 2.0, 0.0, 1.0)
	_place_side()
	_place_bubbles(dt)
	_guide()
	if _cobro.visible:
		_cobro.reset_size()
		_cobro.position = Vector2(size.x - _cobro.size.x - 14, maxf(8.0, size.y - _cobro.size.y - 14))
	if _event.visible:
		_event_bar.value = shift.event_left
		_event.position = Vector2((size.x - _event.size.x) * 0.5, size.y * 0.27)

## La lista va arriba a la derecha, que ahí solo se lee; la basura, a un paso del tronco.
func _place_side() -> void:
	_list.refresh(shift)
	_list.position = Vector2(size.x - NextList.WIDTH - 22.0, 8.0)
	var edge := view.screen(Layout.BLOCK + Vector3(Layout.BLOCK_R, 0, 0))
	_trash.position = Vector2(minf(edge.x + 14.0, size.x - _trash.size.x - 26.0), maxf(edge.y + 20.0, _list.position.y + _list.size.y + 16.0))
	touch.trash_rect = _trash.get_global_rect().grow(16)
	_overlay.carry = touch.carry()

## El letrero va junto al marcador de abajo, sin encimarse; el dedo, donde toca.
func _guide() -> void:
	_think -= get_process_delta_time()
	if _think <= 0.0:
		_think = 0.1
		_steps = Coach.steps(shift)
	var step: Dictionary = _steps[0].duplicate() if not _steps.is_empty() else {}
	if touch.is_dragging():
		step["kind"] = "wait"      # ya lo está haciendo: no le tapes la vista
		if step.get("to") != null:
			step["at"] = step["to"]
	_overlay.guide = step if step.has("at") else {}
	_overlay.next = _steps.slice(1)
	_overlay.finger = Coach.is_lesson(shift)
	_overlay.trash = _trash.get_global_rect().get_center()
	_coach.visible = step.has("at") and _hint_left <= 0.0 and not _cobro.visible
	if _coach.visible:
		_coach.text = step["text"]
		_coach.reset_size()
		var left := (_skip if _skip.visible else _status as Control).get_global_rect().end.x + 18.0
		_coach.position = Vector2(clampf((size.x - _coach.size.x) * 0.5, left, maxf(left, size.x - 170.0 - _coach.size.x)), size.y - _coach.size.y - 14.0)

## Cada globo queda sobre su cliente, pero ninguno tapa a otro.
func _place_bubbles(dt: float) -> void:
	var row: Array = _bubbles.keys()
	row.sort_custom(func(a: Customer, b: Customer) -> bool: return Layout.SEATS[a.seat] < Layout.SEATS[b.seat])
	# Con el local de seis lugares los globos se angostan para caber junto a la lista.
	var room := size.x - NextList.WIDTH - 38.0
	var width := minf(Bubble.WIDTH, room / maxf(row.size(), 1.0) - 6.0)
	var step := width + 6.0
	var xs: Array[float] = []
	for i in row.size():
		var c: Customer = row[i]
		(_bubbles[c] as Bubble).set_width(width)
		(_bubbles[c] as Bubble).refresh(dt, _missing_stock(c))
		var x := view.customer_screen(c).x - width * 0.5
		xs.append(maxf(x, 8.0 if i == 0 else xs[i - 1] + step))
	for i in range(row.size() - 1, -1, -1):
		xs[i] = minf(xs[i], room + 8.0 - step * (row.size() - i))
		var b: Bubble = _bubbles[row[i]]
		b.reset_size()
		b.position = Vector2(xs[i], 8)

func _missing_stock(c: Customer) -> bool:
	return shift.is_missing_stock(c)

func _on_arrived(c: Customer) -> void:
	var b := Bubble.new()
	add_child(b)
	move_child(b, 1)
	b.setup(c, float(shift.level["anillo"]), func() -> void: shift.say_sold_out(c))
	_bubbles[c] = b
	b.modulate.a = 0.0             # pide mientras se va arrimando
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_property(b, "modulate:a", 1.0, 0.4)
	if int(shift.level["dia"]) > 1 and _hint_left <= 0.0 and not Coach.is_on(shift):
		show_hint(GREET[randi() % GREET.size()])

func _on_left(c: Customer, happy: bool) -> void:
	var b: Bubble = _bubbles.get(c)
	_bubbles.erase(c)
	if b != null:
		var tw := create_tween()
		tw.tween_interval(0.2 if happy else 1.4)
		tw.tween_property(b, "modulate:a", 0.0, 0.3)
		tw.tween_callback(b.queue_free)

func _on_spoke(c: Customer, text: String) -> void:
	if _bubbles.has(c):
		(_bubbles[c] as Bubble).say(text)

func _on_customer_tapped(c: Customer) -> void:
	if c.phase == Customer.Phase.PAYING:
		_collect(c)
	elif shift.is_missing_stock(c):
		shift.say_sold_out(c)
	elif c.phase == Customer.Phase.WAITING and TacoQueue.plate_of(shift, c) >= 0 and TacoQueue.is_ready(shift, TacoQueue.plate_of(shift, c)):
		touch._deliver(TacoQueue.plate_of(shift, c), c)
	elif c.phase == Customer.Phase.WAITING and c.memory_alpha() < 1.0:
		shift.ask_repeat(c)

## «¿Cuántos fueron, güero?»: tú ya llevas la cuenta.
func _collect(c: Customer) -> void:
	match shift.collect(c):
		"ok":
			Sfx.play("bill")
			show_hint("Fueron %d%s: %s. Pagó con %s." % [c.eaten, "" if c.drinks == 0 else " y un refresco", Ui.money(c.due), Ui.money(c.bill)])
		"sin_feria":
			Sfx.play("fail", -10.0)
			_cobro.open(shift, c)

func _on_delivered(c: Customer, res: Dictionary) -> void:
	if res["perfect"]:
		Sfx.play("perfect")
		show_hint("¡Sin fallar! Racha x%d" % shift.streak)
	elif not c.order.pending.is_empty():
		show_hint("Le faltan %d." % c.order.pending.size())
	elif not (res["quotes"] as Array).is_empty():
		Sfx.play("fail", -8.0)

# --- Eventos -------------------------------------------------------------------

func _on_event_started(id: String) -> void:
	var e: Dictionary = Db.events[id]
	if e["gesto"] == "none":
		show_hint(e["titulo"])
		return
	_event_title.text = e["titulo"]
	_event_text.text = e["texto"] + {"swipe": "  Desliza aquí x%d." % int(e["veces"]), "steps": "", "tap": ""}[e["gesto"]]
	_event_row.visible = id == "inspector"
	_event_bar.max_value = shift.event_left
	_event_bar.visible = true
	_show_tank()
	_event.visible = true

func _on_event_ended(id: String, ok: bool) -> void:
	show_hint(Db.events[id]["exito" if ok else "falla"])
	if not shift.kitchen.gas_on:
		_event_row.visible = false
		_event_title.text = "¡Sin gas!"
		_event_text.text = "Cámbialo y la manteca agarra calor luego luego."
		_event_bar.visible = false
		_event.visible = true
		_show_tank()
		return
	_event.visible = false
	Sfx.play("coin" if ok else "fail")

## Un toque en cualquier parte del letrero hace el paso que sigue.
func _turn_tank() -> void:
	Sfx.play(["lid", "bottle", "sizzle_drop"][mini(shift.gas_steps, 2)])
	Input.vibrate_handheld(20)
	shift.event_action()
	_show_tank()

func _show_tank() -> void:
	_tank.visible = shift.needs_tank()
	if _tank.visible:
		_tank.text = TANK_STEPS[mini(shift.gas_steps, 2)]
	_event.reset_size()

func _on_event_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.pressed and shift.needs_tank():
			_turn_tank()
		elif e.pressed:
			_swipe_from = e.position
		elif shift.event != "" and Db.events[shift.event]["gesto"] == "swipe" and _swipe_from.distance_to(e.position) > 90.0:
			shift.event_action()
			Input.vibrate_handheld(20)
