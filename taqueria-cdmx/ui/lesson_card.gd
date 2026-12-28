class_name LessonCard
extends PanelContainer
## La hoja del tutorial: en qué lección vas, qué falta y qué ya quedó. Va arriba a la izquierda,
## donde en el primer día todavía no hay trompo.

const PENDING := Color(1, 1, 1, 0.55)

var _p: Practice
var _title := Ui.label("", 22, Ui.TINTA, true)
var _name := Ui.label("", 32, Ui.PAPEL, true)
var _rows := Ui.vbox(1)
var _shown := -1
var _pops := {}                 ## renglón -> segundos desde que se palomeó

func _init() -> void:
	add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.90), 10, 16, 12))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Ui.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_stylebox_override("normal", Ui.box(Ui.FOSFO, 5, 10, 2))
	_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [_title, _name, _rows, _legend()]:
		v.add_child(c)
	add_child(v)
	visible = false

## Los tres colores del punto, siempre a la vista mientras aprendes.
func _legend() -> Control:
	var h := Ui.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t: Array in [[Punto.AMARILLO, "medio cruda"], [Punto.VERDE, "en su punto"], [Punto.ROJO, "se pasa"]]:
		var l := Ui.label(t[1], 21, Ui.TINTA)
		l.add_theme_stylebox_override("normal", Ui.box(Ui.PUNTO[t[0]], 5, 9, 2))
		h.add_child(l)
	return h

func bind(p: Practice) -> void:
	_p = p
	_shown = -1
	visible = false

func _process(dt: float) -> void:
	if _p == null or _p.tasks.is_empty():
		visible = false
		return
	if _shown != _p.lesson_n():
		_fill()
	visible = true
	position = Vector2(26, 14)
	var current := true
	for i in _p.tasks.size():
		var row := _rows.get_child(i) as Label
		var done: bool = _p.tasks[i][2]
		if done and not _pops.has(i):
			_pops[i] = 0.0
			Sfx.play("coin", -14.0, 1.0 + 0.06 * i)
		if done:
			_pops[i] += dt
		row.text = ("✓  " if done else "%d  " % (i + 1)) + Idioma.t(_p.tasks[i][1])
		var c := Ui.VERDE if done else (Ui.FOSFO if current else PENDING)
		if done:
			c = c.lerp(Color.WHITE, exp(-5.0 * _pops[i]))
		row.add_theme_color_override("font_color", c)
		if not done:
			current = false

## También cuando cambia el idioma.
func write() -> void:
	if _shown > 0:
		_title.text = Idioma.t("Tutorial · lección %d de %d") % [_shown, Practice.LESSONS.size()]
		_name.text = Practice.LESSONS[_shown - 1][0]

func _fill() -> void:
	_shown = _p.lesson_n()
	_pops.clear()
	write()
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for t: Array in _p.tasks:
		var row := Ui.label(t[1], 25)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rows.add_child(row)
	reset_size()
