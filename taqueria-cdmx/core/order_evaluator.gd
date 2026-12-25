class_name OrderEvaluator
extends RefCounted
## Compara un plato con lo que falta del pedido. Devuelve qué se acepta, qué se
## regresa y qué dice el cliente. Función pura: la usan el juego, los bots y los tests.

const REJECT_STATES := {
	"cruda": "Está crudo, jefe.", "crudo": "Este pastor está crudo, carnal.",
	"chiclosa": "Está chiclosa, carnal.", "deshecha": "Se te deshizo la longaniza, joven.",
	"quemada": "Esto ya es carbón, jefe.",
}

static func evaluate(order: Order, plate: Plate) -> Dictionary:
	var res := {"accepted": [], "rejected": [], "unasked": [], "tip_mult": 1.0, "reputation": 0,
		"perfect": false, "breaks_streak": false, "complete": false, "quotes": []}
	var specs := order.pending.duplicate()
	var tacos := plate.tacos.duplicate()
	# Emparejamiento voraz: siempre la pareja taco/pedido con menos fallas.
	while not specs.is_empty() and not tacos.is_empty():
		var best := INF
		var bs := -1
		var bt := -1
		for s in specs.size():
			for t in tacos.size():
				var c := _distance(specs[s], tacos[t])
				if c < best:
					best = c
					bs = s
					bt = t
		if best >= 100.0:
			break
		_judge(specs[bs], tacos[bt], res)
		specs.remove_at(bs)
		tacos.remove_at(bt)
	for t: Taco in tacos:
		res["unasked"].append(t)
		_fault(res, 0.85, -2, "Yo no pedí ese." if t.is_filled() else "¿Y esta tortilla pelona?")
	res["complete"] = order.pending.size() == (res["accepted"] as Array).size()
	if res["complete"]:
		for e in order.extras:
			if e not in plate.extras:
				_fault(res, 0.85, -1, "¿Y mi refresco?" if e in Db.DRINKS else ("¿Y los limones?" if e == "limon" else "Esa no era la salsa, joven."))
	var clean: bool = (res["quotes"] as Array).is_empty()
	res["perfect"] = res["complete"] and clean
	if res["perfect"]:
		res["reputation"] = 10
		res["tip_mult"] = 1.25
	return res

static func _distance(spec: Order.Item, t: Taco) -> float:
	if t.meat != spec.meat:
		return 1000.0
	var d := 0.0
	if t.state != spec.state:
		d += 5.0
	if t.tortilla != spec.tortilla:
		d += 1.0
	for x: String in Taco.TOPPINGS:
		if (x in t.toppings) != (x in spec.toppings):
			d += 1.5
	return d

static func _judge(spec: Order.Item, t: Taco, res: Dictionary) -> void:
	if REJECT_STATES.has(t.state):
		res["rejected"].append(t)
		_fault(res, 0.6, -15, REJECT_STATES[t.state])
		return
	if t.tortilla_state != "caliente":
		res["rejected"].append(t)
		_fault(res, 0.7, -6, "La tortilla está %s." % ("fría y se rompió" if t.tortilla_state == "fria" else "quemada"))
		return
	res["accepted"].append(spec)
	if t.state != spec.state:
		if spec.meat == "tripa":
			var q := "La pedí bien dorada." if spec.state == "bien_dorada" else "La quería suave, no dorada."
			_fault(res, 0.5, -8, q)
		else:
			_fault(res, 0.75, -4, "Está medio seca, ¿no?")
	for x: String in Taco.TOPPINGS:
		if x in t.toppings and x not in spec.toppings:
			_fault(res, 0.6, -5, "Te dije sin %s." % ("piña" if x == "pina" else x))
		elif x in spec.toppings and x not in t.toppings:
			_fault(res, 0.8, -2, "Le faltó %s." % ("piña" if x == "pina" else x))
	if t.tortilla != spec.tortilla:
		_fault(res, 0.85, -2, "Era con copia, joven." if spec.tortilla == "con_copia" else "Era sencilla.")
	if spec.meat == "campechano" and absf(t.suadero_ratio - 0.5) > 0.18:
		_fault(res, 0.85, -2, "Este campechano trae pura longaniza." if t.suadero_ratio < 0.5 else "¿Y la longaniza?")
	if t.chop_quality < 0.6:
		_fault(res, 0.85, -2, "Viene mal picado.")
	if t.age > 40.0:
		_fault(res, 0.85, -2, "Ya está frío.")
	if t.pina_cachada:
		res["tip_mult"] *= 1.06

static func _fault(res: Dictionary, mult: float, rep: int, quote: String) -> void:
	res["tip_mult"] *= mult
	res["reputation"] += rep
	res["breaks_streak"] = true
	if quote not in res["quotes"]:
		res["quotes"].append(quote)
