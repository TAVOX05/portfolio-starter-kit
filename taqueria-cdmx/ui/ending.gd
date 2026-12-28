class_name Ending
extends Control
## El final del camino: el último día salió con el puesto completo. Se ve la taquería llena, lo que
## juntaste, y se puede seguir vendiendo.

signal done

const LOOK := 6.5                      ## lo que se ve el puesto completo antes de que entre el cuadro
const IN := [6.8, 7.2, 7.7, 8.4]       ## cuándo entra cada renglón

var _t := 0.0
var _rows: Array[Control] = []
var _juice := Juice.new()
var _burst := 0.0
var _head: Label
var _box := Ui.vbox(10)

func _init() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_head = Ui.label("¡Taquería de leyenda!", 100, Ui.FOSFO, true)
	_head.add_theme_constant_override("outline_size", 22)
	_head.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05))
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_head.offset_top = -170.0
	_head.offset_bottom = -40.0
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_head)
	visible = false
	add_child(_juice)

func open(career: Career) -> void:
	_box.queue_free()
	_rows.clear()
	_juice.clear()
	_t = 0.0
	_burst = 0.0
	var shade := PanelContainer.new()
	shade.add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.88), 18, 44, 22))
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = Ui.vbox(8)
	_box.add_child(shade)
	add_child(_box)
	var v := Ui.vbox(8)
	shade.add_child(v)
	_row(v, Ui.label("¡Lo lograste!", 92, Ui.FOSFO, true))
	_row(v, Ui.label("De un puesto de banqueta a la taquería más famosa de la ciudad.", 30))
	var h := Ui.hbox(44)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for t: Array in [[str(career.total_stars()), "estrellas"], ["%d / %d" % [career.upgrades.size(), Career.all_buys()], "del puesto"], ["x%d" % career.best_combo, "mejor combo"], [str(roundi(career.fame)), "de fama"]]:
		var c := Ui.vbox(-8)
		for l: Label in [Ui.label(t[0], 64, Juice.GOLD, true), Ui.label(t[1], 26, Color(Ui.PAPEL, 0.8))]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.add_child(l)
		h.add_child(c)
	_row(v, h)
	var last := Ui.vbox(10)
	var note := Ui.label("Tu taquería sigue abierta: junta las tres estrellas de cada día.", 26, Color(Ui.PAPEL, 0.85))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last.add_child(note)
	var b := Ui.button("Seguir vendiendo", finish, 38, Ui.FOSFO, Vector2(380, 82))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	last.add_child(b)
	_row(v, last)
	move_child(_juice, -1)
	visible = true
	Sfx.play("star", -2.0, 1.0)
	Ajustes.buzz(120)

func _row(v: VBoxContainer, c: Control) -> void:
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.modulate.a = 0.0
	_rows.append(c)
	v.add_child(c)

func finish() -> void:
	if visible:
		visible = false
		Sfx.party(false)
		done.emit()

## Quien ya lo vio toca y pasa al cuadro.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 1.0:
		_t = maxf(_t, LOOK)

func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_burst -= dt
	if _burst <= 0.0 and _t < 14.0:
		_burst = 1.3
		_juice.confetti(70)
	for i in _rows.size():
		_rows[i].modulate.a = clampf((_t - IN[i]) * 3.0, 0.0, 1.0)
	_head.modulate.a = clampf((_t - 0.6) * 3.0, 0.0, 1.0) * clampf((LOOK - _t) * 4.0, 0.0, 1.0)
	_box.visible = _t > LOOK
	_box.modulate.a = clampf((_t - LOOK) * 4.0, 0.0, 1.0)
	_box.reset_size()
	_box.position = Vector2((size.x - _box.size.x) * 0.5, size.y - _box.size.y - 34.0)
