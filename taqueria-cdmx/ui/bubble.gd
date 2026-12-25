class_name Bubble
extends PanelContainer
## Lo que dijo el cliente. Se borra a los memory_fade_sec: lo demás es memoria tuya.

const WIDTH := 262.0

var customer: Customer
var _text: Label
var _bar: ProgressBar
var _sold_out: Button
var _say_left := 0.0
var _nagged := false

func setup(c: Customer, show_patience: float, on_sold_out: Callable) -> void:
	customer = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	var st := Ui.box(Color(0.05, 0.047, 0.05, 0.86), 10, 11, 7)
	st.border_width_top = 6
	st.border_color = NextList.SEAT_COLOR[c.seat % NextList.SEAT_COLOR.size()]
	add_theme_stylebox_override("panel", st)
	var v := Ui.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_text = Ui.label(c.order.dialogue, 21)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH - 22, 0)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_text)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 7)
	_bar.max_value = c.patience_max
	_bar.modulate.a = show_patience
	_bar.visible = show_patience > 0.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.14), 3, 0, 0))
	_bar.add_theme_stylebox_override("fill", Ui.box(Ui.VERDE, 3, 0, 0))
	v.add_child(_bar)
	_sold_out = Ui.button("Ya no hay, joven", on_sold_out, 20, Ui.NARANJA, Vector2(0, 44))
	_sold_out.visible = false
	v.add_child(_sold_out)

func set_width(w: float) -> void:
	custom_minimum_size.x = w
	_text.custom_minimum_size.x = w - 22.0

func say(text: String) -> void:
	_text.text = text
	_say_left = 2.6

func refresh(dt: float, can_sell_out: bool) -> void:
	_say_left -= dt
	_bar.value = customer.patience
	_sold_out.visible = can_sell_out
	if _say_left > 0.0:
		_text.modulate = Color.WHITE
		return
	match customer.phase:
		Customer.Phase.WAITING:
			var a := customer.memory_alpha()
			if a <= 0.0:
				_text.text = "…"
				_text.modulate = Color(1, 1, 1, 0.55)
			else:
				_text.text = customer.order.dialogue
				_text.modulate = Color(1, 1, 1, a)
			if not _nagged and customer.patience < customer.patience_max * 0.3:
				_nagged = true
				say(["¿Ya mero, jefe?", "¿Le falta mucho, joven?", "Ya llevo rato aquí parado, eh."][customer.seat % 3])
		Customer.Phase.EATING:
			_text.text = "Mmm…"
			_text.modulate = Color(1, 1, 1, 0.5)
		Customer.Phase.PAYING:
			_text.text = "¿Cuánto le debo, jefe?"
			_text.modulate = Ui.FOSFO if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.6 else Ui.PAPEL
