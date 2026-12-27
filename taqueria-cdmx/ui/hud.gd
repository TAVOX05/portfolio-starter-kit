class_name Hud
extends Control
## Todo lo que flota sobre el puesto durante el turno.

const GREET := ["¿Qué va a llevar, joven?", "Pásele, ¿de qué le doy?", "¿De qué va a querer, güerita?", "¿Con todo, jefe?"]

const TANK_STEPS := ["1 de 3 · Toca: cierra la llave", "2 de 3 · Toca: cambia el tanque", "3 de 3 · Toca: préndele"]
const EDGE := 100.0        ## nada que se toque queda en la mera orilla

## Lo que se lee al sacar algo de la lumbre, por color (Punto).
const POINT_NOTE := ["Cruda", "Medio cruda", "¡En su punto!", "Ya se pasaba", "Se pasó"]

signal skip_practice
signal pause_pressed

var view: PuestoView
var touch: TouchInput
var shift: Shift
var _bubbles := {}
var _overlay := CookOverlay.new()
var juice := Juice.new()
var score := ScoreBar.new()
var _list := NextList.new()
var _skip: Button
var _lesson := LessonCard.new()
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
var _tank: Label                     ## el paso del tanque que sigue
var _swipe_from := Vector2.ZERO

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	add_child(_list)
	add_child(_lesson)
	_build_status()
	_build_event()
	add_child(juice)
	juice.landed.connect(_on_landed)

func _build_status() -> void:
	# Franja inferior: el pulgar no la tapa y el humo tampoco.
	score.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(score)
	_skip = Ui.button("Saltar tutorial", func() -> void: skip_practice.emit(), 24, Ui.PAPEL, Vector2(190, 56))
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_skip)
	var stop := Ui.button("", func() -> void: pause_pressed.emit(), 24, Ui.PAPEL, Vector2(72, 60))
	stop.name = "Pausa"
	stop.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stop.position = Vector2(EDGE, -76)
	stop.draw.connect(func() -> void:
		for x: float in [24.0, 40.0]:
			stop.draw_rect(Rect2(x, 16, 9, 28), Ui.TINTA))
	add_child(stop)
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
	_tank = Ui.label("", 32, Ui.TINTA, true)
	_tank.add_theme_stylebox_override("normal", Ui.box(Ui.FOSFO, 6, 16, 14))
	_tank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n: Control in [_event_title, _event_text, _tank, _event_bar]:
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
	_hint_left = 0.0
	_steps.clear()
	_think = 0.0
	_skip.visible = shift is Practice
	_lesson.bind(shift as Practice)
	juice.clear()
	score.bind(shift)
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
	shift.paid.connect(_on_paid)
	shift.tipped.connect(_on_tipped)
	shift.bonus.connect(_on_bonus)
	shift.charged.connect(_on_charged)
	shift.combo_changed.connect(_on_combo)
	shift.party_changed.connect(_on_party)
	shift.star_won.connect(_on_star)
	shift.rush_started.connect(_on_rush)
	shift.rush_ended.connect(_on_rush_over)
	shift.fame_changed.connect(_on_fame)
	shift.kitchen.judged.connect(_on_judged)
	shift.kitchen.said.connect(show_hint)
	shift.kitchen.sound.connect(func(id: String) -> void: Sfx.play(id))
	if not touch.customer_tapped.is_connected(_on_customer_tapped):
		touch.customer_tapped.connect(_on_customer_tapped)
		touch.delivered.connect(_on_delivered)
		touch.hint.connect(show_hint)
		touch.pressed.connect(_overlay.tapped)

func show_hint(text: String) -> void:
	_hint.text = text
	_hint_left = 1.8

func _process(dt: float) -> void:
	if shift == null:
		return
	_hint_left -= dt
	_hint.modulate.a = clampf(_hint_left * 2.0, 0.0, 1.0)
	_place_side()
	_place_bubbles(dt)
	_guide()
	if _event.visible:
		_event_bar.value = shift.event_left
		_event.position = Vector2((size.x - _event.size.x) * 0.5, size.y * 0.27)

## La lista va arriba a la derecha, que ahí solo se lee; la basura, a un paso del tronco.
func _place_side() -> void:
	var x := EDGE + 86.0
	if _skip.visible:
		_skip.position = Vector2(x, size.y - 76.0)
		x += _skip.size.x + 14.0
	score.position = Vector2(x, size.y - score.size.y - 3.0)
	_list.refresh(shift)
	_list.position = Vector2(size.x - NextList.WIDTH - 22.0, 8.0)
	var edge := view.screen(Layout.BLOCK + Vector3(Layout.BLOCK_R, 0, 0))
	_trash.position = Vector2(minf(edge.x + 14.0, size.x - _trash.size.x - 26.0), maxf(edge.y + 20.0, _list.position.y + _list.size.y + 16.0))
	touch.trash_rect = _trash.get_global_rect().grow(30)
	_overlay.carry = touch.carry()
	_overlay.floor_y = score.position.y

## El letrero va junto al marcador de abajo, sin encimarse; el dedo, donde toca.
func _guide() -> void:
	_think -= get_process_delta_time()
	if _think <= 0.0:
		_think = 0.1
		_steps = Coach.steps(shift)
		touch.favor.clear()
		for st in _steps:
			if st["at"] is Vector3:
				touch.favor.append(view.screen(st["at"]))
	var step: Dictionary = _steps[0].duplicate() if not _steps.is_empty() else {}
	if touch.is_dragging():
		step["kind"] = "wait"      # ya lo está haciendo: no le tapes la vista
		if step.get("to") != null:
			step["at"] = step["to"]
	_overlay.guide = step if step.has("at") else {}
	_overlay.next = _steps.slice(1)
	_overlay.finger = Coach.is_lesson(shift)
	_overlay.trash = _trash.get_global_rect().get_center()
	_coach.visible = step.has("at") and _hint_left <= 0.0
	if _coach.visible:
		_coach.text = step["text"]
		_coach.reset_size()
		var left := score.get_global_rect().end.x + 16.0
		_coach.add_theme_font_size_override("font_size", 30 if _coach.size.x < size.x - 120.0 - left else 24)
		_coach.reset_size()
		_coach.position = Vector2(clampf((size.x - _coach.size.x) * 0.5, left, maxf(left, size.x - 110.0 - _coach.size.x)), size.y - _coach.size.y - 14.0)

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
		(_bubbles[c] as Bubble).refresh(dt)
		var x := view.customer_screen(c).x - width * 0.5
		xs.append(maxf(x, 8.0 if i == 0 else xs[i - 1] + step))
	for i in range(row.size() - 1, -1, -1):
		xs[i] = minf(xs[i], room + 8.0 - step * (row.size() - i))
		var b: Bubble = _bubbles[row[i]]
		b.reset_size()
		b.position = Vector2(xs[i], 8)

func _on_arrived(c: Customer) -> void:
	var b := Bubble.new()
	add_child(b)
	move_child(b, 1)
	b.setup(c, float(shift.level["anillo"]))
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
	if c.phase == Customer.Phase.WAITING and TacoQueue.plate_of(shift, c) >= 0 and TacoQueue.is_ready(shift, TacoQueue.plate_of(shift, c)):
		touch._deliver(TacoQueue.plate_of(shift, c), c)
	elif c.phase == Customer.Phase.WAITING and c.memory_alpha() < 1.0:
		shift.ask_repeat(c)

func _on_delivered(c: Customer, res: Dictionary) -> void:
	if not c.order.pending.is_empty():
		show_hint("Le faltan %d." % c.order.pending.size())
	elif res["breaks_streak"]:
		Sfx.play("fail", -8.0)

# --- Dinero, combo y Fiesta ------------------------------------------------------

func _chest(c: Customer) -> Vector2:
	return Vector2(view.customer_screen(c).x, size.y * 0.46)

func _on_paid(c: Customer, amount: int, cost: float) -> void:
	juice.money(_chest(c), score.cash_point(), amount, "insumos -%s" % Ui.money(cost))
	score.flying += amount
	# Cada escalón del combo suena más agudo: se oye que vas subiendo.
	Sfx.play("cash", -3.0, pow(2.0, [0, 2, 4, 7, 9][shift.combo() - 1] / 12.0))
	Ajustes.buzz(35)

func _on_landed(amount: int) -> void:
	score.land(amount)
	Sfx.play("coin", -9.0)

## La propina cae un poquito a un lado: es donde se nota el combo.
func _on_tipped(c: Customer, amount: int, tags: Array) -> void:
	var tag := "¡de volada!" if "volada" in tags else ("¡le encantó!" if "vip" in tags else "")
	if "punto" in tags:
		tag = "¡de diez!" if "volada" in tags or "vip" in tags else "¡en su punto!"
	elif "crudo" in tags or "pasado" in tags:
		tag = "medio crudo" if "crudo" in tags else "ya pasado"
	if shift.combo() > 1:
		tag = "x%d %s" % [shift.combo(), tag]
	var at := _chest(c)
	at += Vector2(255 if at.x < size.x * 0.55 else -255, 36)
	juice.money(at, score.cash_point() + Vector2(0, 30), amount, ("propina " + tag).strip_edges(), Ui.ROSA if "fiesta" in tags else Ui.PAPEL)
	score.flying += amount
	Sfx.play("coin", -6.0)

func _on_bonus(amount: int, _why: String) -> void:
	juice.money(size * Vector2(0.5, 0.45), score.cash_point(), amount, "bono")
	score.flying += amount

func _on_charged(amount: float, why: String) -> void:
	juice.loss(score.cash_point() + Vector2(150, -150), amount, why)
	score.hurt()
	Sfx.play("fail", -6.0)
	Ajustes.buzz(70)

## Con qué color salió de la lumbre: se dice ahí mismo, y se oye.
func _on_judged(meat: bool, level: int, slot: int) -> void:
	juice.note(view.screen(Layout.pot_slot(slot) if meat else Layout.comal_slot(slot)) + Vector2(0, -46), POINT_NOTE[level], Ui.PUNTO[level])
	if level == Punto.VERDE:
		Sfx.play("combo", -13.0, 1.5)
		Ajustes.buzz(16)
	else:
		Sfx.play("tick", -8.0, 0.7)

func _on_fame(delta: float, step: int) -> void:
	score.bump_fame(delta)
	if step > 0:
		juice.shout("¡%s!" % Career.fame_name(shift.fame), "Sube la fama del puesto: llega más gente", Ui.ROSA, 88, 1.5)
		Sfx.play("star", -5.0, 1.2)
	elif step < 0:
		show_hint("Bajó la fama del puesto. Sirve en verde para recuperarla.")

func _on_combo(mult: int, up: bool) -> void:
	score.bump_combo()
	if up:
		juice.shout("¡Combo x%d!" % mult, "", [Ui.VERDE, Ui.VERDE, Ui.FOSFO, Ui.NARANJA, Ui.ROSA][mult - 1], 84, 0.8)
		Sfx.play("combo", -4.0, pow(2.0, [0, 0, 2, 4, 7][mult - 1] / 12.0))
	else:
		show_hint("Se cayó el combo. ¡Levántalo!" if mult == 1 else "Combo x%d. ¡Cuidado!" % mult)
		Sfx.play("fail", -8.0)

func _on_party(on: bool) -> void:
	juice.party = on
	Sfx.party(on)
	if on:
		juice.shout("¡Fiesta!", "Más propina, se cocina volando y todo queda en su punto", Ui.ROSA, 150, 1.9)
		juice.confetti(120)
		Sfx.play("party", -1.0, 1.0)
		Ajustes.buzz(120)

# --- La banda --------------------------------------------------------------------

func _on_rush(first: bool) -> void:
	juice.rush = true
	juice.shout("¡Ya está llegando toda la banda!", "Todo se cocina más rápido: apúrale y ganas más feria" if first else "¡Apúrale para ganar más feria!", Ui.NARANJA, 88, 2.6 if first else 1.9)
	Sfx.play("banda", -2.0, 1.0)
	Sfx.rush(true)
	Ajustes.buzz(140)

func _on_rush_over(ok: bool) -> void:
	juice.rush = false
	Sfx.rush(false)
	if ok:
		juice.shout("¡Despachaste a toda la banda!", "Bono de %s" % Ui.money(Shift.RUSH_BONUS * shift.rush_size), Ui.VERDE, 88, 1.7)
		juice.confetti(90)
		Sfx.play("star", -3.0, 1.1)
		Ajustes.buzz(90)
	else:
		show_hint("Se desesperó la banda. Todavía te pagan los que quedaron.")

func _on_star(n: int) -> void:
	score.bump_star(n)
	juice.shout(["¡Primera estrella!", "¡Dos estrellas!", "¡Tres estrellas!"][n - 1], ["Ya pasaste el día. Va por más.", "", "¡Qué turno, joven!"][n - 1], Juice.GOLD, 92, 1.2)
	juice.confetti(30 * n)
	Sfx.play("star", -3.0, pow(2.0, [0, 2, 4][n - 1] / 12.0))

# --- Eventos -------------------------------------------------------------------

func _on_event_started(id: String) -> void:
	var e: Dictionary = Db.events[id]
	if e["gesto"] == "none":
		show_hint(e["titulo"])
		return
	_event_title.text = e["titulo"]
	_show_event_text()
	_event_bar.max_value = shift.event_left
	_event_bar.visible = true
	_show_tank()
	_event.visible = true

func _on_event_ended(id: String, ok: bool) -> void:
	show_hint(Db.events[id]["exito" if ok else "falla"])
	if not shift.kitchen.gas_on:
		_event_title.text = "¡Sin gas!"
		_event_text.text = "Cámbialo y la manteca agarra calor luego luego."
		_event_bar.visible = false
		_event.visible = true
		_show_tank()
		return
	_event.visible = false
	if not ok:
		Sfx.play("fail")

func _show_event_text() -> void:
	var e: Dictionary = Db.events[shift.event]
	var n := int(e["veces"])
	_event_text.text = e["texto"] + {"swipe": "  Desliza aquí: %d de %d." % [shift.event_progress, n], "steps": "", "tap": "  %d de %d." % [shift.event_progress, n]}[e["gesto"]]

func _act() -> void:
	Ajustes.buzz(20)
	Sfx.play("whoosh", -12.0)
	shift.event_action()
	if shift.event != "":
		_show_event_text()

## Un toque en cualquier parte del letrero hace el paso que sigue.
func _turn_tank() -> void:
	Sfx.play(["lid", "bottle", "sizzle_drop"][mini(shift.gas_steps, 2)])
	Ajustes.buzz(20)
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
			if shift.event != "" and Db.events[shift.event]["gesto"] == "tap":
				_act()
		elif shift.event != "" and Db.events[shift.event]["gesto"] == "swipe" and _swipe_from.distance_to(e.position) > 90.0:
			_act()
