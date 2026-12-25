class_name Order
extends RefCounted
## Pedido de un cliente. `items` es lo que dijo; `pending` es lo que falta entregar.

class Item:
	extends RefCounted
	var meat := ""
	var qty := 1
	var state := ""
	var tortilla := "sencilla"
	var toppings: Array[String] = []

	func same_as(o: Item) -> bool:
		return meat == o.meat and state == o.state and tortilla == o.tortilla and toppings == o.toppings

	func to_dict() -> Dictionary:
		var d := {"meat": meat, "qty": qty, "cook_state_required": state, "tortilla": tortilla, "toppings": toppings}
		if meat == "tripa":
			var w := CookModel.window("tripa", state)
			d["cook_window_sec"] = [w.x, w.y]
		if meat == "campechano":
			d["ratio_suadero_longaniza"] = [0.5, 0.5]
		return d

var id := ""
var items: Array[Item] = []
var extras: Array[String] = []
var dialogue := ""
var memory_fade_sec := 0.0      ## 0 = el pedido se queda a la vista
var pending: Array[Item] = []   ## una entrada por taco, qty = 1

func build_pending() -> void:
	pending.clear()
	for it in items:
		for _i in it.qty:
			var u := Item.new()
			u.meat = it.meat
			u.state = it.state
			u.tortilla = it.tortilla
			u.toppings = it.toppings.duplicate()
			pending.append(u)

func taco_count() -> int:
	var n := 0
	for it in items:
		n += it.qty
	return n

static func price_of(meat: String, tortilla: String) -> int:
	return int(Db.meats[meat]["precio"]) + (Db.COPIA_EXTRA if tortilla == "con_copia" else 0)

## Mismo contrato JSON que usa diseño para escribir pedidos a mano.
func to_dict(archetype: String) -> Dictionary:
	var out: Array = []
	for it in items:
		out.append(it.to_dict())
	return {"order_id": id, "archetype": archetype, "dialogue_cdmx": dialogue,
		"memory_fade_sec": memory_fade_sec, "items": out, "extras": extras,
		"payment_trap": {"bill_mxn": int((Db.archetypes[archetype]["billetes"] as Array).max()), "requires_exact_change_minigame": false}}
