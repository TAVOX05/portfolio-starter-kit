class_name Showcase
extends RefCounted
## Llena un puesto con de todo. Sirve para precompilar pipelines tras la cortina de
## carga y para las capturas de presupuesto gráfico.

static func make_shift() -> Shift:
	var career := Career.new()
	career.upgrades = Career.STATIONS + (["tercer_plato"] as Array[String])
	var s := Shift.new(career, Db.level(6), 11)
	return s

## Todas las mejoras hasta el nivel `n`: el puesto con todo lo que se le puede poner.
static func everything(n := 9) -> Array[String]:
	var out: Array[String] = []
	for id: String in Db.upgrades:
		for _i in mini(n, Career.max_level(id)):
			out.append(id)
	return out

## Solo con lo que ese puesto vende: a la vuelta por tu puesto no le salen carnes que no has comprado.
static func fill(s: Shift) -> void:
	var k := s.kitchen
	for _i in mini(4, s.seats()):
		s.spawn_customer()
	for m: String in ["tripa", "tripa", "suadero", "suadero", "suadero"]:
		k.drop_meat(_or(s, m, "suadero"))
	for p in k.pieces:
		p.age = 3.0
	for m: String in ["tripa", "tripa", "longaniza", "longaniza"]:
		k.drop_meat(_or(s, m, "longaniza"))
	var ages := [17.6, 8.0, 3.0, 8.4]          # rojo, verde, cruda y amarillo
	for i in k.pieces.size():
		k.pieces[i].cook = ages[i % 4]
	k.piles[0].add("suadero", 2, "jugoso_sellado")
	k.piles[0].add("longaniza", 2, "jugoso_sellado")
	k.piles[1].add(_or(s, "tripa", "longaniza"), 2, "bien_dorada" if _sells(s, "tripa") else "jugoso_sellado")
	k.piles[2].add("suadero", 2, "jugoso_sellado")
	for pair: Array in [[0, 11], [1, 6], [2, 2]]:
		k.piles[pair[0]].hits = pair[1]
		k.piles[pair[0]].good_hits = pair[1]
	for i in 5:
		k.put_tortilla(i == 1)
		k.comal[i].t = [0.8, 3.0, 4.6, 7.6, 5.4][i]
	var recipe := [["campechano", "jugoso_sellado", ["cebolla"]], ["tripa", "bien_dorada", ["cebolla", "cilantro"]],
		["pastor", "dorado", ["cebolla", "cilantro", "pina"]], ["suadero", "jugoso_sellado", ["cilantro"]],
		["longaniza", "jugoso_sellado", ["cebolla", "cilantro"]], ["", "", []]]
	for pi in 2:
		for i in 6 if pi == 0 else 3:
			var t := Taco.new()
			t.tortilla = "con_copia" if i % 3 == 0 else "sencilla"
			var r: Array = recipe[(i + pi * 2) % 6]
			t.meat = _or(s, r[0], "longaniza") if r[0] != "" else ""
			t.state = r[1] if t.meat == r[0] else "jugoso_sellado"
			t.toppings.assign(r[2].filter(func(x: String) -> bool: return x != "pina" or t.meat == "pastor"))
			t.suadero_ratio = 0.5
			k.plates[pi].tacos.append(t)
	k.add_extra(0, "limon")
	if s.level["refrescos"]:
		k.add_extra(1, "refresco_toronja")
	k.heat = 1.0
	k.trompo.faces = PackedFloat32Array([0.9, 0.8, 0.7, 0.2, 0.12, 0.3, 0.5, 0.7, 0.85, 1.0, 0.95, 0.9])

static func _sells(s: Shift, meat: String) -> bool:
	return meat == "campechano" or meat in s.level["carnes"]

static func _or(s: Shift, meat: String, instead: String) -> String:
	return meat if _sells(s, meat) else instead
