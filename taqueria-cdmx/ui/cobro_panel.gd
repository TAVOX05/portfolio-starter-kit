class_name CobroPanel
extends PanelContainer
## «¿Cuántos fueron, güero?» Primero cobras de memoria; luego das cambio con lo que
## de veras hay en el bote. El turno no se detiene mientras haces cuentas.

signal closed

var shift: Shift
var customer: Customer
var _typed := ""
var _hand := {}
var _root: VBoxContainer

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Ui.NOCHE, 12, 20, 16))
	custom_minimum_size = Vector2(430, 0)

func open(p_shift: Shift, c: Customer) -> void:
	shift = p_shift
	customer = c
	_typed = ""
	_hand = {}
	visible = true
	_rebuild()

func close() -> void:
	visible = false
	customer = null
	closed.emit()

func _process(_dt: float) -> void:
	if visible and (customer == null or customer.phase != Customer.Phase.PAYING):
		close()

func _rebuild() -> void:
	if _root != null:
		_root.queue_free()
	_root = Ui.vbox(10)
	add_child(_root)
	if customer.bill == 0:
		_build_charge()
	else:
		_build_change()

func _build_charge() -> void:
	var top := Ui.hbox()
	var t := Ui.label("¿Cuántos fueron, güero?", 34, Ui.FOSFO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(Ui.button("Luego", close, 22, Ui.PAPEL))
	_root.add_child(top)
	if shift.level["cobro_asistido"]:
		_root.add_child(Ui.label("Se comió %d. Son %s." % [customer.eaten, Ui.money(customer.due)], 26, Ui.VERDE))
	var show := Ui.label("$" + (_typed if _typed != "" else "0"), 60, Ui.PAPEL, true)
	show.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(show)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Borra", "0", "Cobra"]:
		var b := Ui.button(key, _key.bind(key), 34 if key.length() == 1 else 28, Ui.PAPEL if key != "Cobra" else Ui.FOSFO, Vector2(124, 66))
		grid.add_child(b)
	_root.add_child(grid)

func _key(key: String) -> void:
	if key == "Borra":
		_typed = _typed.left(-1)
	elif key == "Cobra":
		if shift.charge(customer, int(_typed)):
			Sfx.play("bill")
			if shift.change_due(customer) == 0:
				_give()
				return
		else:
			Sfx.play("fail")
			_typed = ""
			if customer == null:
				return
	elif _typed.length() < 4:
		_typed += key
	_rebuild()

func _build_change() -> void:
	_root.add_child(Ui.label("Te dio %s" % Ui.money(customer.bill), 38, Ui.FOSFO, true))
	_root.add_child(Ui.label("Cobraste %s%s" % [Ui.money(customer.due), ". Dale %s." % Ui.money(shift.change_due(customer)) if shift.level["cobro_asistido"] else ""], 26))
	var sum := 0
	for d: int in _hand:
		sum += d * int(_hand[d])
	var hand := Ui.label("En la mano: %s" % Ui.money(sum), 34, Ui.PAPEL, true)
	_root.add_child(hand)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for d: int in [200, 100, 50, 20, 10, 5, 2, 1]:
		var left := int(shift.cash.count[d]) - int(_hand.get(d, 0))
		var b := Ui.button("$%d\nx%d" % [d, left], _pick.bind(d), 24, Ui.PAPEL if d >= 20 else Color("d9b65a"), Vector2(124, 70))
		b.disabled = left <= 0
		grid.add_child(b)
	grid.add_child(Ui.button("Borra", func() -> void: _hand = {}; _rebuild(), 26, Ui.PAPEL, Vector2(124, 70)))
	_root.add_child(grid)
	var row := Ui.hbox()
	var give := Ui.button("Dar cambio", _give, 30, Ui.FOSFO, Vector2(200, 64))
	give.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(give)
	row.add_child(Ui.button("Ir por feria", _fetch, 24, Ui.NARANJA, Vector2(150, 64)))
	_root.add_child(row)

func _pick(d: int) -> void:
	if int(_hand.get(d, 0)) >= int(shift.cash.count[d]):
		return
	_hand[d] = int(_hand.get(d, 0)) + 1
	Sfx.play("bill" if d >= 20 else "coin", -10.0)
	_rebuild()

func _give() -> void:
	var r := shift.give_change(customer, _hand)
	if r == "ok":
		Sfx.play("coin")
		close()
	else:
		Sfx.play("fail")
		_hand = {}
		if customer != null:
			_rebuild()

func _fetch() -> void:
	shift.fetch_change()
	_rebuild()
