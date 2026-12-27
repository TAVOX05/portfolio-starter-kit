class_name BuyLesson
extends Control
## La última lección: comprar. Oscurece la tienda menos lo que hay que tocar, lo señala con el dedo
## y dice para qué sirve. Mientras dura, solo se puede tocar eso.

var target: Control               ## el botón que toca
var _t := 0.0
var _card := PanelContainer.new()
var _head := Ui.label("", 24, Ui.TINTA, true)
var _name := Ui.label("", 46, Ui.PAPEL, true)
var _text := Ui.label("", 30)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047), 14, 26, 18))
	var v := Ui.vbox(6)
	_head.add_theme_stylebox_override("normal", Ui.box(Ui.FOSFO, 5, 10, 2))
	_head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(600, 0)
	for l: Label in [_head, _name, _text]:
		v.add_child(l)
	_card.add_child(v)
	add_child(_card)

func say(p_target: Control, head: String, title: String, text: String) -> void:
	target = p_target
	_head.text = head
	_name.text = title
	_text.text = text

## Deja pasar el toque solo donde está el botón.
func _has_point(p: Vector2) -> bool:
	return is_instance_valid(target) and not _hole().has_point(p)

func _hole() -> Rect2:
	return Rect2(target.global_position - global_position, target.size).grow(8.0)

func _process(dt: float) -> void:
	visible = is_instance_valid(target)
	if not visible:
		return
	_t += dt
	_card.reset_size()
	var h := _hole()
	# A un lado del botón, o arriba si está pegado a la derecha.
	var at := Vector2(h.end.x + 60.0, h.get_center().y - _card.size.y + 40.0)
	if at.x + _card.size.x > size.x:
		at = Vector2(size.x - _card.size.x, h.position.y - _card.size.y - 70.0)
	_card.position = at.max(Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(target):
		return
	var h := _hole()
	var far := 4000.0
	var shade := Color(0, 0, 0, 0.66)
	for r: Rect2 in [Rect2(-far, -far, far * 2.0, far + h.position.y), Rect2(-far, h.end.y, far * 2.0, far), Rect2(-far, h.position.y, far + h.position.x, h.size.y), Rect2(h.end.x, h.position.y, far, h.size.y)]:
		draw_rect(r, shade)
	var pulse := fmod(_t, 1.1) / 1.1
	draw_style_box(_ring(1.0 - pulse), h.grow(4.0 + 18.0 * pulse))
	CookOverlay.draw_fingertip(self, h.get_center() + Vector2(h.size.x * 0.4, h.size.y * 0.24), 1.0 if pulse < 0.35 else 0.0)

static func _ring(a: float) -> StyleBoxFlat:
	var b := Ui.box(Color.TRANSPARENT, 14, 0, 0)
	b.draw_center = false
	b.border_color = Color(Ui.FOSFO, a)
	b.set_border_width_all(6)
	return b
