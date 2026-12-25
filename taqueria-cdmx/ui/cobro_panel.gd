class_name CobroPanel
extends PanelContainer
## Solo sale cuando el cliente paga con un billete grande y la caja no tiene cambio.
## Lo demás del cobro es un toque: la cuenta y el cambio los hace el juego.

var shift: Shift
var customer: Customer
var _title := Ui.label("", 38, Ui.FOSFO, true)

func _ready() -> void:
	theme = Ui.theme()
	add_theme_stylebox_override("panel", Ui.box(Ui.NOCHE, 12, 20, 16))
	var v := Ui.vbox(10)
	v.add_child(_title)
	v.add_child(Ui.label("No te alcanza el cambio.", 26))
	var row := Ui.hbox()
	var go := Ui.button("Ir por feria (%d s)" % int(Shift.FETCH_CHANGE_SEC), _fetch, 28, Ui.FOSFO, Vector2(250, 66))
	row.add_child(go)
	row.add_child(Ui.button("Luego", close, 24, Ui.PAPEL, Vector2(110, 66)))
	v.add_child(row)
	add_child(v)

func open(p_shift: Shift, c: Customer) -> void:
	shift = p_shift
	customer = c
	_title.text = "Te dio uno de %s" % Ui.money(c.bill)
	visible = true

func close() -> void:
	visible = false
	customer = null

func _process(_dt: float) -> void:
	if visible and (customer == null or customer.phase != Customer.Phase.PAYING):
		close()

func _fetch() -> void:
	shift.fetch_change()
	Sfx.play("coin")
	if shift.collect(customer) == "ok":
		close()
