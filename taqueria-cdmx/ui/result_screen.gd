class_name ResultScreen
extends Control
## Fin de turno: primero la tentación («la última y nos vamos»), luego las estrellas, la cuenta
## que sube y qué tan cerca queda la siguiente mejora.

signal encore_chosen(go: bool)
signal shop
signal again

const TITLES := ["¡Casi, casi!", "¡Ya salió el día!", "¡Qué turno!", "¡Taquería de culto!"]
const STAR_AT := [0.35, 0.75, 1.15]
const COUNT := [1.5, 2.7]        ## de cuándo a cuándo corre la cuenta

var _panel: PanelContainer
var _juice := Juice.new()
var _r := {}
var _t := 0.0
var _seen := 0                   ## estrellas que ya cayeron
var _ticks := 0
var _stars: Control
var _total: Label
var _late: Array[Control] = []   ## lo que sale cuando acaba la cuenta
var _bar: ProgressBar
var _next_cost := 0.0

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

func _reset(gap := 10) -> VBoxContainer:
	if _panel != null:
		_panel.queue_free()
	if _juice.get_parent() != null:
		remove_child(_juice)
	_r = {}
	_late.clear()
	_juice.clear()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.95), 18, 48, 24))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	add_child(_juice)
	var v := Ui.vbox(gap)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(v)
	visible = true
	return v

static func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func ask_encore(s: Shift) -> void:
	var v := _reset(6)
	var now := s.tips * int(Shift.ENCORE_MULT[s.encore])
	var then := s.tips * int(Shift.ENCORE_MULT[s.encore + 1])
	v.add_child(_center(Ui.label("¿La última y nos vamos?", 66, Ui.FOSFO, true)))
	v.add_child(_center(Ui.label("Aguanta %d segundos más y tu bote crece" % int(Shift.ENCORE_SEC), 30)))
	var h := Ui.hbox(26)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(Ui.label(Ui.money(now), 64, Ui.PAPEL, true))
	h.add_child(Ui.label("»", 64, Ui.NARANJA, true))
	h.add_child(Ui.label(Ui.money(then), 96, Juice.GOLD, true))
	v.add_child(h)
	v.add_child(_center(Ui.label("Si se te van %d clientes, se rompe el bote." % Shift.ENCORE_MAX_LOST, 27, Ui.NARANJA)))
	var row := Ui.hbox(18)
	row.add_child(Ui.button("¡Échale, la última!", func() -> void: visible = false; encore_chosen.emit(true), 38, Ui.NARANJA, Vector2(380, 84)))
	row.add_child(Ui.button("Cerrar y contar", func() -> void: visible = false; encore_chosen.emit(false), 34, Ui.PAPEL, Vector2(290, 84)))
	v.add_child(row)

func show_report(r: Dictionary, career: Career) -> void:
	var v := _reset(8)
	_r = r
	_t = 0.0
	_seen = 0
	_ticks = 0
	var won := int(r["estrellas"])
	v.add_child(_center(Ui.label(TITLES[won], 68, Ui.FOSFO if won > 0 else Ui.NARANJA, true)))
	_stars = Control.new()
	_stars.custom_minimum_size = Vector2(640, 124)
	_stars.draw.connect(_draw_stars)
	v.add_child(_stars)
	_total = _center(Ui.label("$0", 92, Juice.GOLD, true))
	_total.add_theme_constant_override("line_spacing", -20)
	v.add_child(_total)
	var jar := ""
	if r["bote_roto"]:
		jar = "  ·  se rompió el bote"
	elif int(r["propinas"]) > 0:
		jar = "  ·  bote %s%s" % [Ui.money(r["bote"]), " x%d" % int(r["bote_x"]) if int(r["bote_x"]) > 1 else ""]
	v.add_child(_later(_center(Ui.label("Ventas %s%s" % [Ui.money(r["ventas"]), jar], 27))))
	v.add_child(_later(_center(Ui.label("%d tacos  ·  combo x%d  ·  %d %s" % [r["tacos"], r["mejor_combo"], r["fiestas"], "fiesta" if int(r["fiestas"]) == 1 else "fiestas"], 25, Color(Ui.PAPEL, 0.8)))))
	if int(r["regado"]) > 0:
		v.add_child(_later(_center(Ui.label("Lo que regaste: -%s" % Ui.money(r["regado"]), 25, Ui.NARANJA))))
	if won == 0:
		v.add_child(_later(_center(Ui.label("Te faltaron %s para la primera estrella. Lo ganado es tuyo." % Ui.money(r["falta"]), 27, Ui.NARANJA))))
	_add_goal(v, career)
	var row := Ui.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var to_shop := Ui.button("Mejorar el puesto", func() -> void: visible = false; shop.emit(), 36, Ui.FOSFO if won > 0 else Ui.PAPEL, Vector2(330, 78))
	var redo := Ui.button("Otra vez", func() -> void: visible = false; again.emit(), 36 if won == 0 else 30, Ui.PAPEL if won > 0 else Ui.FOSFO, Vector2(330 if won == 0 else 190, 78))
	for b: Button in [to_shop, redo] if won > 0 else [redo, to_shop]:
		row.add_child(b)
	v.add_child(_later(row))

## Qué tan cerca queda la siguiente mejora: con lo que hoy cayó, la barra avanza a la vista.
func _add_goal(v: VBoxContainer, career: Career) -> void:
	_bar = null
	var id := career.next_upgrade()
	if id == "":
		return
	var u: Dictionary = Db.upgrades[id]
	_next_cost = float(u["precio"])
	var text := "¡Ya te alcanza!  %s" % u["nombre"] if career.money >= _next_cost else "Te faltan %s para: %s" % [Ui.money(_next_cost - career.money), u["nombre"]]
	v.add_child(_later(_center(Ui.label(text, 28, Ui.VERDE if career.money >= _next_cost else Ui.PAPEL))))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.max_value = _next_cost
	_bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.15), 8, 0, 0))
	_bar.add_theme_stylebox_override("fill", Ui.box(Ui.VERDE, 8, 0, 0))
	v.add_child(_later(_bar))

func _later(c: Control) -> Control:
	c.modulate.a = 0.0
	_late.append(c)
	return c

## Quien ya tiene prisa toca y ve todo de una vez.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not _r.is_empty():
		_t = maxf(_t, COUNT[1])

func _process(dt: float) -> void:
	if not visible or _panel == null:
		return
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5
	if _r.is_empty():
		return
	_t += dt
	var won := int(_r["estrellas"])
	while _seen < won and _t >= STAR_AT[_seen]:
		_seen += 1
		Sfx.play("star", -2.0, pow(2.0, [0, 4, 7][_seen - 1] / 12.0))
		Input.vibrate_handheld(40)
		_juice.confetti(26 * _seen)
	var k := clampf((_t - COUNT[0]) / (COUNT[1] - COUNT[0]), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 2.4)
	_total.text = "+%s" % Ui.money(float(_r["total"]) * eased)
	if int(k * 14.0) > _ticks and k < 1.0:
		_ticks = int(k * 14.0)
		Sfx.play("tick", -8.0, 1.0 + 0.5 * k)
	if k >= 1.0 and _late[0].modulate.a == 0.0:
		Sfx.play("cash", -2.0, 1.0)
		if _r["record"]:
			_juice.shout("¡Récord!", "", Ui.ROSA, 120, 1.4)
			_juice.confetti(80)
	if k >= 1.0:
		for c in _late:
			c.modulate.a = move_toward(c.modulate.a, 1.0, maxf(dt, 0.001) * 5.0)
	if _bar != null:
		_bar.value = float(_r["antes"]) + float(_r["total"]) * clampf((_t - COUNT[1]) / 0.8, 0.0, 1.0)
	_stars.queue_redraw()

func _draw_stars() -> void:
	for i in 3:
		var at := Vector2(_stars.size.x * 0.5 + (i - 1) * 150.0, 66.0 - (12.0 if i == 1 else 0.0))
		var r := 56.0 if i == 1 else 46.0
		Juice.draw_star(_stars, at, r, false)
		if i < _seen:
			var age: float = _t - STAR_AT[i]
			Juice.draw_star(_stars, at, r * (1.0 + 1.6 * exp(-age * 9.0) * cos(age * 12.0)), true)
