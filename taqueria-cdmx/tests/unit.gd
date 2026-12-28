extends SceneTree
## godot --headless --path . -s tests/unit.gd   (sale con código 1 si algo falla)
var _fails := 0
var _n := 0

func ok(cond: bool, what: String) -> void:
	_n += 1
	if not cond:
		_fails += 1
		printerr("FALLA: ", what)

func item(meat: String, state: String, tops: Array, tortilla := "con_copia") -> Order.Item:
	var i := Order.Item.new()
	i.meat = meat
	i.state = state
	i.tortilla = tortilla
	i.toppings.assign(tops)
	return i

func taco(meat: String, state: String, tops: Array, tortilla := "con_copia") -> Taco:
	var t := Taco.new()
	t.meat = meat
	t.state = state
	t.tortilla = tortilla
	t.toppings.assign(tops)
	t.chop_quality = 1.0
	t.suadero_ratio = 0.5
	return t

func order(items: Array, extras: Array) -> Order:
	var o := Order.new()
	o.pending.assign(items)
	o.extras.assign(extras)
	return o

func plate(tacos: Array, extras: Array) -> Plate:
	var p := Plate.new()
	p.tacos.assign(tacos)
	p.extras.assign(extras)
	return p

## El puesto con lo que ya tendría quien va en ese día.
func _rich(day: int) -> Career:
	var c := Career.new()
	c.upgrades.assign(Career.usual(day) + (["tercer_plato"] if day > 5 else []))
	return c

func _init() -> void:
	# El pedido del ejemplo: 2 de tripa bien dorada con todo, 1 campechano sin cilantro, limones.
	var want := func() -> Order: return order([item("tripa", "bien_dorada", ["cebolla", "cilantro"]), item("tripa", "bien_dorada", ["cebolla", "cilantro"]), item("campechano", "jugoso_sellado", ["cebolla"])], ["limon"])
	var good := OrderEvaluator.evaluate(want.call(), plate([taco("campechano", "jugoso_sellado", ["cebolla"]), taco("tripa", "bien_dorada", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cilantro", "cebolla"])], ["limon"]))
	ok(good["perfect"] and is_equal_approx(good["tip_mult"], 1.25), "pedido exacto: +25 % de propina")
	var raw := OrderEvaluator.evaluate(want.call(), plate([taco("tripa", "chiclosa", ["cebolla", "cilantro"])], []))
	ok(raw["rejected"].size() == 1 and "Está chiclosa, carnal." in raw["quotes"], "tripa cruda: se tira")
	var cil := OrderEvaluator.evaluate(want.call(), plate([taco("campechano", "jugoso_sellado", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cilantro", "cebolla"])], ["limon"]))
	ok(is_equal_approx(cil["tip_mult"], 0.6) and cil["breaks_streak"], "cilantro donde no iba: -40 % y baja el combo")
	# Ventanas de la tripa.
	ok(CookModel.window("tripa", "bien_dorada").is_equal_approx(Vector2(14.0, 18.5)), "ventana bien dorada 14.0-18.5 s")
	for pair: Array in [[3.0, "chiclosa"], [8.0, "suave"], [12.0, "a_medias"], [16.0, "bien_dorada"], [19.5, "pasada"], [25.0, "quemada"]]:
		ok(CookModel.phase("tripa", pair[0]) == pair[1], "tripa a %.1f s = %s" % pair)
	_money()
	_supplies()
	_grow()
	_road()
	_gold()
	_carousel()
	_party()
	_tortillas()
	_points()
	_exact()
	_cops()
	_save()
	_phones()
	_band()
	_closet()
	_gear()
	# La lista «Siguen» descuenta lo que ya está en el plato y avisa cuando toca entregar.
	var q := Shift.new(_rich(6), Db.level(6), 2)
	for i in 2:
		q.spawn_customer().order = order([item("suadero", "jugoso_sellado", ["cebolla"]), item("tripa", "suave", []), item("suadero", "jugoso_sellado", ["cebolla"])], ["limon"])
	ok(TacoQueue.build(q).size() == 5 and TacoQueue.build(q)[0]["customer"] == q.customers[0], "cinco tacos, primero el que llegó primero")
	q.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", ["cebolla"]), taco("tripa", "bien_dorada", [])])
	ok(TacoQueue.build(q)[0]["item"].meat == "tripa", "el suadero listo sale de la lista; la tripa en otro término no cuenta")
	q.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", ["cebolla"]), taco("tripa", "suave", []), taco("suadero", "jugoso_sellado", [])])
	ok(TacoQueue.build(q)[0]["served"] and TacoQueue.build(q)[0]["missing"] == ["cebolla"], "con carne pero sin cebolla sigue en la lista")
	q.kitchen.plates[0].tacos[2].add_topping("cebolla")
	ok(TacoQueue.build(q)[0]["deliver"] and TacoQueue.build(q)[0]["extras"] == ["limon"], "todo listo: faltan los limones y entregar")
	# Refrescos: se cobran al entregar, lo que nadie pidió vuelve al hielo.
	var r := Shift.new(_rich(6), Db.level(6), 2)
	r.spawn_customer().order = order([item("suadero", "jugoso_sellado", [])], ["refresco_cola"])
	r.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", [])])
	TacoQueue.assign(r)
	ok(not TacoQueue.is_ready(r, 0) and TacoQueue.plate_for_extra(r, "refresco_cola") == 0, "falta el refresco")
	r.kitchen.add_extra(0, "refresco_cola")
	r.kitchen.add_extra(0, "refresco_manzana")
	ok(TacoQueue.is_ready(r, 0), "ya trae el suyo")
	ok(r.deliver(0, r.customers[0])["perfect"] and r.drinks_sold == 1 and r.earned == 13 + 45 and r.taco_sales == 13 and r.drink_sales == 45, "el taco a 13 y el refresco a 45, uno solo")
	ok(r.costs["refrescos"] == 25.0, "el que nadie pidió vuelve al hielo y no se gasta")
	# Suadero solo y campechano en el mismo pedido no se revuelven antes de tiempo.
	var mix := Shift.new(_rich(6), Db.level(6), 2)
	mix.spawn_customer().order = order([item("campechano", "jugoso_sellado", []), item("suadero", "jugoso_sellado", [])], [])
	ok(TacoQueue.to_start(mix, 9).get("longaniza", 0) == 0 and TacoQueue.to_start(mix, 9)["suadero"] == 1, "primero el que se pidió solo")
	mix.customers[0].order.pending.pop_back()
	mix.kitchen.piles[0].add("suadero", 1, "jugoso_sellado")
	ok(TacoQueue.pile_for(mix, "longaniza", "jugoso_sellado") == 0, "luego la longaniza cae sobre el suadero")
	# Tanque: tres toques; si ya se apagó, la manteca vuelve en segundos y lo avanzado cuenta.
	var gas := Shift.new(Career.new(), Db.level(3), 4)
	gas._schedule.clear()
	gas.start_event("gas")
	gas.event_action()
	gas.event_action()
	ok(gas.event == "gas" and gas.kitchen.gas_on, "dos toques no bastan y la lumbre sigue")
	while gas.event != "":
		gas.tick(0.1)
	ok(not gas.kitchen.gas_on, "sin cambiarlo a tiempo se apaga")
	while gas.kitchen.heat > 0.0:
		gas.kitchen.tick(0.1)
	gas.event_action()
	ok(gas.kitchen.gas_on and gas.kitchen.heat >= 0.7, "el tercer toque prende con la manteca caliente")
	for i in 55:
		gas.kitchen.tick(0.1)
	ok(is_equal_approx(gas.kitchen.heat, 1.0), "en 5 segundos está a punto")
	# Todos los pedidos generados se pueden cocinar con lo que tiene el puesto ese día.
	for day in range(1, 13):
		var lv := (_rich(day) if day % 3 > 0 else Career.new()).outfit(Db.level(day))
		var rng := RandomNumberGenerator.new()
		rng.seed = day
		var gen := OrderGenerator.new(rng)
		for i in 60:
			for id: String in Db.archetypes:
				if lv["turno"] in Db.archetypes[id]["turnos"]:
					var o := gen.make(lv, Db.archetypes[id], i % 5 == 0)
					var bad := o.pending.filter(func(u: Order.Item) -> bool: return u.meat not in lv["carnes"])
					if not lv["refrescos"] and o.extras.any(func(x: String) -> bool: return x in Db.DRINKS):
						ok(false, "pidieron refresco sin hielera el día %d" % day)
					if o.pending.is_empty() or not bad.is_empty() or o.dialogue == "":
						ok(false, "pedido imposible el día %d: %s" % [day, o.dialogue])
	print("%d comprobaciones, %d fallas" % [_n, _fails])
	quit(1 if _fails > 0 else 0)

## Un pedido de `n` suaderos servido como se debe (o mal). Devuelve lo que cayó.
func _serve(s: Shift, n := 1, good := true, slow := true) -> int:
	var c := s.spawn_customer()
	c.data = Db.archetypes["godin"]
	var items := []
	for i in n:
		items.append(item("suadero", "jugoso_sellado", []))
	c.order = order(items, [])
	if slow:
		c.patience = c.patience_max * 0.5
	for i in n:
		s.kitchen.plates[0].tacos.append(taco("suadero", "jugoso_sellado", [] if good else ["cilantro"]))
	var before := s.earned
	s.deliver(0, c)
	c.phase = Customer.Phase.GONE
	s.customers.erase(c)
	return s.earned - before

func _fresh(day := 2) -> Shift:
	var s := Shift.new(_rich(day), Db.level(day), 3)
	s._schedule.clear()
	return s

func _money() -> void:
	var s := _fresh()
	var seen := {"n": 0, "t": 0}
	s.paid.connect(func(_c: Customer, amount: int, _k: float) -> void: seen["n"] += amount)
	s.tipped.connect(func(_c: Customer, amount: int, _t: Array) -> void: seen["t"] += amount)
	ok(_serve(s) == 13 and s.combo() == 1, "el taco cuesta 13")
	for i in Shift.COMBO_STEP - 2:
		_serve(s)
	var jar := s.tips
	ok(_serve(s) == 13 and s.combo() == 2 and s.tips > jar, "con combo cuesta lo mismo; lo que sube es la propina")
	for i in 20:
		_serve(s)
	ok(s.combo() == Shift.COMBO_MAX, "el combo topa en x5")
	s.party_left = 0.0
	s.party = 0.0
	jar = s.tips
	_serve(s, 4)
	var top := s.tips - jar
	ok(top > 4 * 13 * 0.5 and top <= 4 * 13, "la mejor propina no pasa de lo que pagó (%d)" % top)
	ok(_serve(s, 1, false) > 0 and s.combo() == Shift.COMBO_MAX - 1, "un error baja un escalón y aun así se cobra")
	ok(seen["n"] == s.earned and seen["t"] == s.tips, "todo lo cobrado se anuncia en pantalla")
	var had := s.total()
	s._walk_out(s.spawn_customer())
	s.tick(0.01)
	ok(s.combo() == 1 and s.total() == had - Shift.WALK_OUT, "perder un cliente cuesta el combo y su taco")
	var poor := _fresh()
	poor.kitchen.put_tortilla(false)
	poor.kitchen.comal[0].t = 99.0
	poor.kitchen.trash_burnt()
	poor.tick(0.01)
	ok(is_equal_approx(poor.spoiled, Costs.tortilla(false)) and poor.earned == 0, "una tortilla quemada cuesta lo que vale: %.2f" % poor.spoiled)
	poor.taco_sales = 500
	poor.stars = 1
	for pile in 2:
		poor.kitchen.piles[pile].add("suadero", 2, "jugoso_sellado")
		poor.kitchen.trash_pile(pile)
	poor.tick(0.01)
	ok(poor.stars == 1 and is_equal_approx(poor.spoiled, Costs.tortilla(false) + 4.0 * Costs.meat("suadero")) and poor.total() == 500 - roundi(poor.spoiled), "tirar carne se descuenta a lo que costó y no quita estrellas (%.2f)" % poor.spoiled)
	# Nadie espera a que le cobren: come, deja propina y se va.
	var w := _fresh()
	var c := w.spawn_customer()
	c.order = order([item("suadero", "jugoso_sellado", [])], [])
	w.kitchen.plates[0].tacos.append(taco("suadero", "jugoso_sellado", []))
	w.deliver(0, c)
	w.arrivals_open = false
	for i in 80:
		w.tick(0.1)
	ok(c not in w.customers and w.tips > 0 and w.lost == 0, "paga y se va solo, con propina")
	# Eventos: librarlos da bono; fallarlos no quita dinero.
	var e := _fresh(6)
	e.start_event("inspector")
	for i in 8:
		e.event_action()
	ok(e.event == "" and e.earned == Shift.EVENT_BONUS and e.prizes == Shift.EVENT_BONUS, "librarla da bono")
	e.start_event("inspector")
	while e.event != "":
		e.tick(0.1)
	ok(e.earned == Shift.EVENT_BONUS and e.busy > 0.0, "si te agarran pierdes tiempo, no dinero")
	# Se cierra una sola vez: ya sin gente se acaba el día, y lo que deja es lo vendido más la propina.
	var u := _fresh()
	u.taco_sales = 500
	u.tips = 100
	u.spawn_customer()
	u.time = 9999.0
	ok(not u.is_finished(), "con gente en la barra todavía no se cierra")
	u.customers.clear()
	for i in 1200:
		u.tick(0.1)
	ok(u.is_finished() and u.customers.is_empty() and u.total() == 600 and u.close()["total"] == 600, "al cerrar ya no llega nadie y la propina vale lo que es")

func _party() -> void:
	var s := _fresh()
	s.party = 0.99
	s._fill_party(0.25)
	s.tick(0.05)
	ok(s.is_party() and s.kitchen.party, "medidor lleno, arranca la Fiesta")
	var calm := _fresh()
	_serve(calm, 3)
	ok(_serve(s, 3) == 39 and s.tips > calm.tips * 2, "en la Fiesta la propina es más del doble (%d contra %d)" % [s.tips, calm.tips])
	s.kitchen.drop_meat("suadero")
	s.kitchen.drop_meat("tripa")
	s.kitchen.put_tortilla(false)
	var c := s.spawn_customer()
	var patience := c.patience
	s.arrivals_open = false
	for i in 200:
		s.tick(0.05)
	ok(s.kitchen.pieces.all(func(p: MeatPiece) -> bool: return not p.is_ruined()) and s.kitchen.pieces.size() == 2, "nada se quema en la Fiesta")
	ok(s.kitchen.comal.size() == 1 and c.patience == patience, "ni la tortilla, ni se desespera nadie")
	s.kitchen.piles[0].add("suadero", 3, "jugoso_sellado")
	s.kitchen.piles[0].hit()
	ok(s.kitchen.piles[0].is_chopped(s.kitchen.chop_bonus()), "se pica de un golpe")
	for i in 100:
		s.tick(0.05)
	ok(not s.is_party() and not s.kitchen.party and s.party == 0.0, "se acaba y vuelve a empezar de cero")

## La cuenta de los insumos: cada cosa cuesta lo que dice la tabla y el corte cuadra peso por peso.
func _supplies() -> void:
	ok(absf(Costs.each("tortilla") - 22.25 * 0.015) < 0.001 and absf(Costs.each("suadero") - 0.15 * 30.0 / 0.65) < 0.001, "la ración sale del kilo, los gramos y lo que rinde")
	ok(Costs.meat("campechano") > Costs.meat("longaniza") and Costs.meat("campechano") < Costs.meat("suadero"), "el campechano cuesta entre los dos")
	for id: String in Db.supplies:
		ok(Db.supplies[id]["grupo"] in Costs.GROUPS and Costs.each(id) > 0.0, "insumo %s completo" % id)
	for m: String in Db.meats:
		var cost := Costs.full_taco(m)
		ok(cost < Order.price_of(m) - 2.0 and (Order.price_of(m) == 13 or m == "lengua"), "el taco de %s deja algo: cuesta %.2f y se vende a %d" % [m, cost, Order.price_of(m)])
	var s := _fresh(6)
	var c := s.spawn_customer()
	c.order = order([item("suadero", "jugoso_sellado", ["cebolla", "cilantro"]), item("longaniza", "jugoso_sellado", [], "sencilla")], ["limon", "refresco_cola"])
	s.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", ["cebolla", "cilantro"]), taco("longaniza", "jugoso_sellado", [], "sencilla"), taco("longaniza", "jugoso_sellado", [], "sencilla")])
	s.kitchen.plates[0].extras.assign(["limon", "refresco_cola"])
	s.deliver(0, c)
	s.tick(0.01)
	var want := {"carne": Costs.meat("suadero") + Costs.meat("longaniza"), "tortillas": 3.0 * Costs.each("tortilla"), "verdura": Costs.each("cebolla") + Costs.each("cilantro") + Costs.each("limon"), "refrescos": 25.0, "gas": 2.0 * Costs.each("gas"), "platos": Costs.each("plato")}
	for g: String in want:
		ok(is_equal_approx(s.costs[g], want[g]), "%s: %.2f, debía ser %.2f" % [g, s.costs[g], want[g]])
	ok(is_equal_approx(s.spoiled, Costs.meat("longaniza") + Costs.each("tortilla")), "el taco que nadie pidió va a lo regado, no a los insumos")
	s.kitchen.piles[0].add("suadero", 3, "jugoso_sellado")
	var r := s.close()
	ok(r["regado"] == roundi(s.spoiled) and s.spoiled > 3.0 * Costs.meat("suadero"), "lo que sobra al cerrar se pierde")
	ok(s.close()["total"] == r["total"], "cerrar dos veces no cobra doble")
	# Turnos enteros: la nota siempre suma.
	for n in 6:
		var career := _rich(6)
		if n > 2:
			career.upgrades.append("mayoreo")
		var day := Shift.new(career, Db.level(6), n)
		var bot := Bot.new("aprendiz", day, n)
		var sec := 0.0
		while not day.is_finished() and sec < 500.0:
			bot.tick(0.05)
			day.tick(0.05)
			sec += 0.05
		r = day.close()
		var bill: int = r["insumos"].values().reduce(func(a: int, v: int) -> int: return a + v, r["regado"])
		ok(bill == r["gastado"] and r["venta_tacos"] + r["venta_refrescos"] + r["propinas"] + r["premios"] - bill == r["total"], "el corte cuadra (%s)" % r)
		ok(r["venta_tacos"] >= 13 * r["tacos"] and r["venta_refrescos"] == 45 * r["refrescos"], "cada cosa a su precio")
	# El marchante, ya en su tercer nivel, baja todo un 15 %.
	var cheap := _rich(6)
	cheap.upgrades.append_array(["mayoreo", "mayoreo", "mayoreo"])
	var a := _fresh(6)
	var b := Shift.new(cheap, Db.level(6), 3)
	b._schedule.clear()
	_serve(a, 3)
	_serve(b, 3)
	ok(is_equal_approx(b.costs["carne"], a.costs["carne"] * 0.85) and b.earned == a.earned, "por mayoreo se gasta menos y se vende igual")

## Se empieza chico y se crece comprando.
func _grow() -> void:
	var c := Career.new()
	ok(c.menu(1) == ["suadero", "longaniza"] and c.outfit(Db.level(1))["refrescos"] == false and c.playlist().size() == 2, "se empieza con suadero, longaniza y dos canciones")
	ok(c.menu(9) == ["suadero", "longaniza", "campechano"], "sin comprar nada solo se suma el campechano")
	ok(Shift.new(c, Db.level(1), 1).seats() == 3, "y con tres lugares")
	c.money = 99999.0
	ok(c.is_locked("lengua") and not c.buy_upgrade("lengua") and c.next_upgrade() == "hielera", "la lengua necesita su vaporera")
	ok(c.buy_upgrade("hielera") and not c.buy_upgrade("trompo"), "sin estrellas no se compra lo grande, por más dinero que haya")
	for i in 30:
		c.stars.append(3)
	for id: String in ["trompo", "tripa", "vaporera", "lengua"]:
		ok(c.buy_upgrade(id), "se compra %s" % id)
	ok(c.menu(1).size() == 6 and c.outfit(Db.level(1))["refrescos"], "cada estación trae su carne al menú")
	c.buy_upgrade("tercer_plato")
	c.buy_upgrade("taqueria_nocturna")
	ok(Shift.new(c, Db.level(1), 1).seats() == 6, "el local crece a seis lugares")
	# Por niveles: cada uno cuesta más, hace más y se acaban.
	var was := c.money
	for n in Career.max_level("mayoreo"):
		var cost := c.price("mayoreo")
		ok(c.buy_upgrade("mayoreo") and c.money == was - cost and c.level_of("mayoreo") == n + 1, "marchante nivel %d" % (n + 1))
		was = c.money
	ok(not c.buy_upgrade("mayoreo") and c.is_maxed("mayoreo") and is_equal_approx(c.effects()["insumos"], 0.8), "y hasta ahí llega")
	c.money = 99999.0
	ok(c.buy_song("sabor_del_comal") and not c.buy_song("sabor_del_comal") and c.playlist().size() == 3, "la canción se compra una vez")
	c.money = 10.0
	ok(not c.buy_song("fuego_en_el_asfalto") and c.money == 10.0, "sin dinero no hay canción")
	var copy := Career.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	ok(copy.playlist() == c.playlist() and copy.money == 10.0 and copy.upgrades == c.upgrades, "lo comprado y las canciones se guardan")

func _tortillas() -> void:
	var s := _fresh()
	var k := s.kitchen
	s.arrivals_open = false
	s._set_streak(2)
	k.put_tortilla(false)
	k.put_tortilla(false)
	for i in int((k.tortilla_burn + 0.5) / 0.05):
		s.tick(0.05)
	ok(k.comal.size() == 2 and k.comal.all(k.is_burnt) and s.streak == 0, "olvidadas en el comal se queman y cuestan racha")
	ok(not k.plate_tortilla(0) and k.plates[0].tacos.is_empty() and k.comal.is_empty(), "quemada no se sirve: un toque y a la basura")
	k.fx["chalan"] = 1
	k.put_tortilla(false)
	for i in 600:
		k.tick(0.05)
	ok(not k.comal.any(k.is_burnt), "el Chalán no deja que se quemen")

## Los tres colores: qué valen, cómo viajan de la lumbre al plato y qué le hacen a la propina y a la fama.
func _points() -> void:
	for t: Array in [["suadero", 4.0, Punto.CRUDO], ["suadero", 5.3, Punto.AMARILLO], ["suadero", 8.0, Punto.VERDE], ["suadero", 11.0, Punto.ROJO], ["suadero", 12.0, Punto.PASADO],
		["longaniza", 8.0, Punto.AMARILLO], ["longaniza", 10.0, Punto.VERDE], ["longaniza", 12.5, Punto.ROJO], ["tripa", 6.4, Punto.AMARILLO], ["tripa", 8.0, Punto.VERDE], ["tripa", 12.0, Punto.CRUDO], ["tripa", 16.0, Punto.VERDE], ["tripa", 18.0, Punto.ROJO]]:
		var p := MeatPiece.new(t[0], 0)
		p.cook = t[1]
		ok(p.punto() == t[2], "%s a los %.1f es color %d (salió %d)" % [t[0], t[1], t[2], p.punto()])
	var tripa := MeatPiece.new("tripa", 0)
	tripa.cook = 8.0
	ok(tripa.is_ready("suave") and not tripa.is_ready("bien_dorada"), "la tripa suave solo está lista para quien la pidió suave")
	# De la lumbre al taco.
	var k := Kitchen.new({})
	for cook: float in [8.0, 5.5]:
		k.drop_meat("suadero")
		k.pieces[0].cook = cook
		k.pull(k.pieces[0], 0)
	ok(is_equal_approx(k.piles[0].green, 0.5) and k.piles[0].lean < 0.0, "mitad en verde y mitad en amarillo: medio punto")
	k.piles[0].hits = 99
	var w := k.tortilla_window()
	for at: float in [Kitchen.TORTILLA_WARM + 0.1, Punto.green(w).x + 0.1, Punto.green(w).y + 0.1]:
		k.put_tortilla(false)
		k.comal[0].t = at
		k.plate_tortilla(0)
	var levels := k.plates[0].tacos.map(func(t: Taco) -> int: return t.tortilla_punto)
	ok(levels == [Punto.AMARILLO, Punto.VERDE, Punto.ROJO], "la tortilla se acuerda de su color (%s)" % str(levels))
	k.serve_pile(0, k.plates[0].tacos[1])
	ok(is_equal_approx(k.plates[0].tacos[1].punto(), 0.75), "el taco vale mitad carne y mitad tortilla")
	var steamed := taco("cabeza", "al_vapor", [])
	ok(steamed.punto() == 1.0, "la carne al vapor no lleva punto: cuenta la tortilla")
	k.fx["chalan"] = 1
	k.put_tortilla(false)
	k.party = true
	k.drop_meat("longaniza")
	for i in 600:
		k.tick(0.05)
	ok(k.tortilla_punto(k.comal[-1]) == Punto.VERDE and k.pieces[0].punto() == Punto.VERDE, "en la Fiesta y con el Chalán todo se queda en verde")
	# Mismo pedido, distinto color: cambia la propina y cambia la fama.
	var got := {}
	for color: int in [Punto.AMARILLO, Punto.VERDE, Punto.ROJO]:
		var s := _fresh()
		s.fame = 40.0
		var c := s.spawn_customer()
		c.archetype = "vecina"
		c.data = Db.archetypes["vecina"]
		c.order = order([item("suadero", "jugoso_sellado", []), item("suadero", "jugoso_sellado", []), item("suadero", "jugoso_sellado", [])], [])
		for i in 3:
			var t := taco("suadero", "jugoso_sellado", [])
			t.tortilla_punto = color
			t.meat_green = Punto.worth(color)
			t.meat_lean = Punto.lean(color)
			s.kitchen.plates[0].tacos.append(t)
		var tags := []
		s.tipped.connect(func(_c: Customer, _n: int, x: Array) -> void: tags.append_array(x))
		s.deliver(0, c)
		got[color] = [s.tips, s.fame, tags]
	ok(got[Punto.VERDE][0] > 1.8 * got[Punto.AMARILLO][0] and got[Punto.AMARILLO][0] > 0 and got[Punto.ROJO][0] == got[Punto.AMARILLO][0], "en verde dejan más del doble (%s)" % str(got))
	ok(got[Punto.VERDE][1] > 40.0 and got[Punto.AMARILLO][1] < 40.0 and got[Punto.ROJO][1] < 40.0, "el verde sube la fama; lo crudo y lo pasado la bajan")
	ok("punto" in got[Punto.VERDE][2] and "crudo" in got[Punto.AMARILLO][2] and "pasado" in got[Punto.ROJO][2], "y el letrero dice por qué")
	# La fama: escalones, quién llega y que se guarde.
	ok(Career.fame_level(0.0) == 0 and Career.fame_level(15.0) == 1 and Career.fame_level(79.9) == 3 and Career.fame_level(100.0) == 4 and is_equal_approx(Career.fame_progress(25.0), 0.5), "escalones de la fama")
	for f: float in [0.0, 90.0]:
		var s := _fresh()
		s.fame = f
		s.level["turno"] = "noche"
		var vips := 0
		for i in 200:
			vips += int(s.spawn_customer().data["vip"])
			s.customers.clear()
		ok((vips == 0) if f == 0.0 else (vips > 20), "con fama %d llegan %d de los que sí saben" % [f, vips])
	var left := _fresh()
	left.fame = 50.0
	left.spawn_customer().patience = 0.0
	left.tick(0.05)
	ok(left.fame < 50.0, "quien se va enojado lo platica")
	var c2 := Career.new()
	c2.from_dict({"eco": 2, "day": 5, "stars": [3, 2, 2, 1]})
	ok(is_equal_approx(c2.fame, 26.4), "quien ya tenía estrellas llega con fama (%.1f)" % c2.fame)
	var r := c2.settle({"dia": 1, "total": 100, "estrellas": 1, "mejor_combo": 1, "fama": 31.5})
	var copy := Career.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c2.to_dict())))
	ok(is_equal_approx(r["fama_antes"], 26.4) and copy.fame == 31.5, "la fama se guarda al cerrar")
	var edge := _fresh()
	edge.fame = 34.9
	var said := []
	edge.fame_changed.connect(func(_d: float, step: int) -> void: said.append(step))
	for score: float in [100.0, 0.0, 100.0, 0.0]:
		edge._rate(score)
	ok(said == [1, -1, 0, 0] or said == [1, 0, 0, 0], "en la orilla de un escalón no se repite el aviso (%s)" % str(said))
	# En el tutorial solo sale en verde.
	var p := Practice.new(Career.new())
	p.kitchen.drop_meat("suadero")
	p.kitchen.pieces[0].cook = 5.5
	p.kitchen.put_tortilla(false)
	p.kitchen.comal[0].t = 2.6
	ok(not p.kitchen.pull(p.kitchen.pieces[0]) and not p.kitchen.plate_tortilla(0) and p.kitchen.comal.size() == 1 and p.spoiled == 0.0, "aprendiendo, el amarillo no se deja sacar")

## Al comal sale lo que lleva el pedido que sigue, y abajo del plato se ve cómo va.
func _exact() -> void:
	var s := _fresh()
	s.arrivals_open = false
	var a := s.spawn_customer()
	a.order = order([item("suadero", "jugoso_sellado", ["cebolla"], "sencilla"), item("suadero", "jugoso_sellado", [], "sencilla"), item("suadero", "jugoso_sellado", [])], ["limon"])
	var b := s.spawn_customer()
	b.order = order([item("longaniza", "jugoso_sellado", [], "sencilla")], [])
	var k := s.kitchen
	ok(s.warm_tortillas() == 3 and k.comal.filter(func(t: Kitchen.Tortilla) -> bool: return t.copia).size() == 1, "un toque: justo las tres del primero, una con copia")
	ok(s.warm_tortillas() == 1 and k.comal.size() == 4, "otro toque: la del que sigue")
	ok(s.warm_tortillas() == 0 and k.comal.size() == 4, "ya con todas, ni una de más")
	k.comal[0].t = 99.0
	ok(s.warm_tortillas() == 1, "la quemada sí se repone")
	k.comal.clear()
	k.fx["chalan"] = 1
	for i in 300:
		s._chalan(true)
	ok(k.comal.size() == 4, "el Chalán tampoco pone de más (%d)" % k.comal.size())
	var pl := k.plates[TacoQueue.plate_of(s, a)]
	ok(TacoQueue.progress(s, k.plates.find(pl))["tacos"] == [0, 0, 0], "el pedido empieza en ceros")
	pl.tacos.append(taco("", "", [], "sencilla"))
	pl.tacos.append(taco("suadero", "jugoso_sellado", [], "sencilla"))
	pl.tacos.append(taco("suadero", "jugoso_sellado", []))
	var p := TacoQueue.progress(s, k.plates.find(pl))
	ok(p["done"] == 1 and p["tacos"] == [3, 2, 0] and p["extras"] == [["limon", false]] and not p["ready"], "avanza taco por taco (%s)" % p)
	pl.tacos[0] = taco("suadero", "jugoso_sellado", ["cebolla"], "sencilla")
	pl.extras.append("limon")
	p = TacoQueue.progress(s, k.plates.find(pl))
	ok(p["done"] == 3 and p["ready"] and p["extras"] == [["limon", true]], "completo, listo para entregar (%s)" % p)

## Los polis llegan de dos en dos, y con una pareja basta.
func _cops() -> void:
	var pairs := 0
	for seed_n in 60:
		var s := Shift.new(_rich(6), Db.level(6), seed_n)
		for _i in s.seats():
			s.spawn_customer()
		var n := s.customers.filter(func(c: Customer) -> bool: return c.archetype == "policia").size()
		ok(n <= 2, "a lo más una pareja de polis (%d)" % n)
		pairs += int(n == 2)
	ok(pairs > 6 and pairs < 50, "llegan de vez en cuando (%d de 60)" % pairs)

func _save() -> void:
	var c := Career.new()
	ok(not c.buy_upgrade("machete_carbono") and c.money == 0.0, "sin dinero no hay mejora")
	ok(c.next_upgrade() == "hielera" and c.first_buy() == "", "siempre se sabe qué sigue")
	var r := c.settle({"dia": 1, "total": 250, "estrellas": 0, "mejor_combo": 2})
	ok(c.day == 1 and c.money == 250.0 and not r["abre"] and r["nuevas"] == 0, "sin estrella no se pasa, pero lo ganado se queda")
	ok(c.first_buy() == "hielera", "en cuanto alcanza se le enseña a comprar")
	r = c.settle({"dia": 1, "total": 950, "estrellas": 2, "mejor_combo": 3})
	ok(c.day == 2 and r["record"] and c.stars_of(1) == 2 and c.best_of(1) == 950, "con estrella se abre el día 2")
	c.settle({"dia": 1, "total": 400, "estrellas": 1, "mejor_combo": 1})
	ok(c.day == 2 and c.stars_of(1) == 2 and c.best_of(1) == 950 and c.money == 1600.0, "repetir nunca quita estrellas")
	var due := c.price("machete_carbono")
	ok(c.buy_upgrade("machete_carbono") and c.money == 1600.0 - due and c.first_buy() == "" and not c.buy_upgrade("machete_carbono"), "la mejora cuesta lo que dice; el segundo nivel pide más estrellas")
	var copy := Career.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	ok(copy.to_dict() == c.to_dict(), "la partida guardada regresa igual")
	# Partida de la 0.5: con deuda, mandado y reputación.
	var old := Career.new()
	old.from_dict({"money": -120.0, "reputation": 240.0, "day": 5.0, "upgrades": ["machete_carbono", "focos_led"], "carry": {"suadero": 4.0}, "debt": 800.0, "loans": 1.0, "best_streak": 14.0, "best_encore": 2.0, "over": true, "learned": ["tutorial"], "help": false})
	ok(old.day == 5 and old.money == 0.0 and old.total_stars() == 4 and not old.help, "las partidas viejas siguen, sin deudas")
	ok(["machete_carbono", "focos_led", "hielera", "trompo", "tripa", "vaporera"].all(func(id: String) -> bool: return old.is_maxed(id)) and old.upgrades.size() == 7 and old.playlist().size() == 5, "y con las carnes y canciones que ya tenían (%s)" % str(old.upgrades))
	var rich := Career.new()
	rich.from_dict({"money": 12000.0, "day": 3, "stars": [3, 2], "best": [2700, 2100], "upgrades": []})
	ok(rich.money == 1200.0 and rich.best_of(1) == 270, "su dinero baja a los precios nuevos")
	var again := Career.new()
	again.from_dict(JSON.parse_string(JSON.stringify(rich.to_dict())))
	ok(again.money == 1200.0 and again.best_of(1) == 270, "y solo una vez")
	var twelve := Career.new()
	twelve.from_dict({"eco": 2, "money": 500.0, "day": 6, "stars": [3, 3, 3, 3, 3], "upgrades": ["hielera", "bote_grande", "chalan"], "dog_meals": 4, "best_encore": 4})
	ok(is_equal_approx(twelve.effects()["propina"], 1.5) and twelve.effects()["chalan"] == 2 and twelve.money == 500.0, "lo comprado antes de los niveles sirve igual que servía")
	# Metas que suben y mejoras que se pueden pagar.
	for day in range(1, 13):
		var g: Array = Db.level(day)["estrellas"]
		ok(g[0] < g[1] and g[1] < g[2] and (day == 1 or g[0] >= Db.level(day - 1)["estrellas"][0]), "estrellas en orden el día %d" % day)
	ok(float(Db.upgrades["hielera"]["precio"][0]) <= float(Db.level(1)["estrellas"][0]), "con la primera estrella alcanza la primera mejora")
	for id: String in Db.upgrades:
		var u: Dictionary = Db.upgrades[id]
		var n := Career.max_level(id)
		ok(u["estrellas"].size() == n and u["desc"].size() == n and u["efecto"].values().all(func(v: Array) -> bool: return v.size() == n), "%s trae todo en cada nivel" % id)

## El camino: cada etapa se cierra hasta tener su accesorio y sus estrellas, y siempre se puede salir de ahí.
func _road() -> void:
	var c := Career.new()
	for d in range(1, 7):
		ok(c.missing().is_empty(), "la primera etapa no tiene candado")
		c.settle({"dia": d, "total": 300, "estrellas": 1, "mejor_combo": 1})
	ok(c.day == 7 and c.missing() == {"compras": ["trompo"] as Array[String], "estrellas": 8} and c.gate_buy() == "trompo", "el día 7 pide trompo y estrellas: %s" % str(c.missing()))
	c.money = 5000.0
	ok(c.next_upgrade() == "trompo" and c.buy_upgrade("trompo") and int(c.missing()["estrellas"]) == 8, "con el trompo todavía faltan estrellas")
	c.settle({"dia": 1, "total": 500, "estrellas": 3, "mejor_combo": 1})
	ok(c.missing().is_empty() and c.day == 7, "repetir un día junta las que faltan y se abre")
	# Lo que pide cada etapa se puede cumplir antes de llegar.
	var full := Career.new()
	for i in range(1, Db.stages.size()):
		var s: Dictionary = Db.stages[i]
		var was: Dictionary = Db.stages[i - 1]
		ok(int(s["estrellas"]) > int(was["estrellas"]) and int(s["estrellas"]) <= 1.5 * (int(s["dia"]) - 1), "la etapa %d no pide más estrellas de las que hay" % (i + 1))
		var needs := Career.needs(s)
		for id: String in needs:
			for n in int(needs[id]):
				ok(int(Db.upgrades[id]["estrellas"][n]) <= int(s["estrellas"]), "%s se puede comprar antes de la etapa %d" % [id, i + 1])
				if full.level_of(id) <= n:
					ok(not Db.upgrades[id].has("pide") or full.level_of(Db.upgrades[id]["pide"]) > 0 or needs.has(Db.upgrades[id]["pide"]), "%s no pide algo que la etapa no pidió" % id)
					full.upgrades.append(id)
		var a := Db.level(int(was["dia"])) if i > 1 else Db.level(6)
		var b := Db.level(int(s["dia"]))
		ok(b["paciencia"] <= a["paciencia"] and b.get("aros", 1.0) >= a.get("aros", 1.0) and range(3).all(func(k: int) -> bool: return b["estrellas"][k] > a["estrellas"][k]), "la etapa %d es más difícil que la anterior" % (i + 1))
		ok(not b.has("perfecto") or not a.has("perfecto") or b["perfecto"] <= a["perfecto"], "la franja perfecta nunca crece")
	ok(full.upgrades.size() == Career.all_buys(), "al final el puesto está completo (%d)" % full.upgrades.size())
	# El último día.
	full.day = Db.last_day
	full.stars.assign(range(Db.last_day - 1).map(func(_d: int) -> int: return 2))
	full.best.assign(range(Db.last_day - 1).map(func(_d: int) -> int: return 100))
	ok(full.missing().is_empty() and full.next_stage().is_empty() and full.gate_buy() == "", "con todo comprado se abre la gran noche")
	var one_less := Career.new()
	one_less.from_dict(JSON.parse_string(JSON.stringify(full.to_dict())))
	one_less.free_until = 1
	one_less.upgrades.erase("chalan")
	ok(one_less.missing()["compras"] == (["chalan"] as Array[String]), "si falta una sola compra no se abre")
	ok(not full.settle({"dia": Db.last_day, "total": 10, "estrellas": 0, "mejor_combo": 1})["final"] and not full.has_won(), "sin estrella no hay final")
	ok(full.settle({"dia": Db.last_day, "total": 9000, "estrellas": 2, "mejor_combo": 1})["final"] and full.has_won(), "con estrella se acaba el camino")
	ok(not full.settle({"dia": Db.last_day, "total": 9000, "estrellas": 3, "mejor_combo": 1})["final"] and full.day == Db.last_day + 1 and full.missing().is_empty(), "una sola vez, y se puede seguir")
	# A quien ya jugaba no se le cierra el día en el que iba.
	var old := Career.new()
	old.from_dict({"eco": 3, "money": 10.0, "day": 20, "stars": [], "upgrades": ["hielera"]})
	ok(old.missing().is_empty(), "la partida de antes sigue abierta en su día")
	old.settle({"dia": 20, "total": 900, "estrellas": 1, "mejor_combo": 1})
	ok(old.day == 21 and "trompo" in old.missing()["compras"], "y el candado le toca al siguiente")

## El punto perfecto: una franja dentro de lo verde que paga más.
func _gold() -> void:
	var w := Vector2(5.0, 11.5)
	var g := Punto.green(w)
	for size: float in [0.46, 0.26]:
		var p := Punto.perfect(w, size)
		ok(p.x > g.x and p.y < g.y and is_equal_approx((p.y - p.x) / (g.y - g.x), size), "la franja cae dentro de lo verde")
		ok(Punto.is_perfect(Punto.hold(w, size), w, size), "lo que alguien cuida se queda en lo perfecto")
	ok(not Punto.is_perfect((g.x + g.y) * 0.5, w, 0.0) and Shift.new(_rich(6), Db.level(6), 1).kitchen.perfect == 0.0, "antes de su etapa no hay franja")
	var tips := []
	for hit: bool in [false, true]:
		var s := Shift.new(_rich(20), Db.level(20), 5)
		var c := s.spawn_customer()
		c.order = order([item("suadero", "jugoso_sellado", [], "sencilla")], [])
		var k := s.kitchen
		k.drop_meat("suadero")
		var at := Punto.perfect(CookModel.window("suadero", "jugoso_sellado"), k.perfect)
		k.pieces[0].cook = (at.x + at.y) * 0.5 if hit else at.x - 0.3
		var said := []
		k.judged.connect(func(_m: bool, level: int, _s: int) -> void: said.append(level))
		k.pull(k.pieces[0])
		k.put_tortilla(false)
		at = Punto.perfect(k.tortilla_window(), k.perfect)
		k.comal[0].t = (at.x + at.y) * 0.5 if hit else at.x - 0.2
		k.plate_tortilla(0)
		for i in 9:
			k.tick(0.4)
			k.chop(0)
		k.serve_pile(0)
		var got := []
		s.tipped.connect(func(_c: Customer, amount: int, tags: Array) -> void: got.append_array([amount, tags]))
		s.deliver(0, c)
		tips.append(got[0])
		ok(said == ([Punto.PERFECTO, Punto.PERFECTO] if hit else [Punto.VERDE, Punto.VERDE]) and ("perfecto" in got[1]) == hit, "se dice cuándo quedó perfecto: %s %s" % [str(said), str(got)])
	ok(tips[1] > tips[0], "lo perfecto deja más propina: %s" % str(tips))

## En cualquier pantalla se tiene que ver cortada la tarjeta que sigue.
func _carousel() -> void:
	for wide in range(1600, 2400, 8):
		var room := wide - 96.0
		var gap := Carousel.gap_for(room, 12)
		var part := fmod(room / (Carousel.CARD.x + gap), 1.0) * (Carousel.CARD.x + gap) / Carousel.CARD.x
		if gap < Carousel.GAP - 0.01 or gap > 64.0 or part < 0.25 or part > 0.82:
			ok(false, "a %d de ancho no se nota que hay más (se asoma %.2f, separación %.0f)" % [wide, part, gap])
			return
	ok(Carousel.gap_for(1504.0, 5) == Carousel.GAP, "la tarjeta que sigue siempre se asoma, y si caben todas no se separan")

## La banda: se junta la gente, todo se cocina más rápido y despacharla a tiempo paga.
func _band() -> void:
	ok(Db.rushes(Db.level(1)) == 0 and Practice.new(Career.new())._rushes.is_empty(), "ni el tutorial ni el primer día traen banda")
	var by := {}
	for day in range(2, 40):
		var l := Db.level(day)
		if Db.stage_of(day) < 5:             # desde esa etapa cae una más todos los días
			by[l.get("tipo", "normal")] = Db.rushes(l)
		else:
			ok(Db.rushes(l) == mini(Db.RUSH_TOP, by[l.get("tipo", "normal")] + 1), "el día %d trae una banda más" % day)
		if Shift.new(_rich(day), l, day)._rushes.size() != Db.rushes(l):
			ok(false, "el día %d no trae las que dice" % day)
	ok(by.size() == 4 and by["normal"] == 1 and by["finde"] > by["normal"] and by["quincena"] > by["finde"] and by["festivo"] > by["finde"], "en fin de semana, quincena y festivo cae más seguido: %s" % str(by))
	var s := Shift.new(_rich(6), Db.level(6), 3)
	var seen := []
	s.rush_started.connect(func(first: bool) -> void: seen.append(first))
	s.rush_ended.connect(func(good: bool) -> void: seen.append(good))
	s.spawn_customer()
	s.start_rush()
	ok(seen == [true] and s.is_rush() and s.kitchen.hurry > 1.2 and s.rush_pending() == s.rush_size and s.rush_size >= s.seats(), "se junta la gente y la lumbre va más rápido")
	var slow := Shift.new(_rich(6), Db.level(6), 3).kitchen
	var fast := Shift.new(_rich(6), Db.level(6), 3).kitchen
	fast.hurry = s.kitchen.hurry
	for k: Kitchen in [slow, fast]:
		k.put_tortilla(false)
		for _i in 20:
			k.tick(0.1)
	ok(is_equal_approx(fast.comal[0].t, slow.comal[0].t * fast.hurry), "el indicador corre lo mismo que la prisa")
	var had := s.prizes
	while s.is_rush():                   # se van sirviendo en cuanto llegan
		s.customers.clear()
		s.tick(0.1)
	ok(seen == [true, true] and s.prizes == had + Shift.RUSH_BONUS * s.rush_size and s.kitchen.hurry == 1.0 and s.rushes == 1, "despachar a toda la banda da bono y todo vuelve a su paso")
	s.start_rush()
	ok(seen[2] == false, "la explicación larga solo sale la primera vez")
	had = s.prizes
	s.rush_left = 0.05
	s.tick(0.1)
	ok(not s.is_rush() and seen[-1] == false and s.prizes == had and s.kitchen.hurry == 1.0, "si se acaba el tiempo no hay bono, y ya")

## La ropa del taquero: se empieza percudido y sin sombrero, se compra, se pone y se guarda.
func _closet() -> void:
	var c := Career.new()
	ok(c.look() == {"mandil": "mandil_mugroso", "camisa": "camisa_percudida", "pantalon": "pantalon_gastado", "cabeza": "cabeza_nada"}, "empieza con el mandil mugroso y sin sombrero")
	c.money = 500.0
	ok(not c.can_buy_outfit("mandil_nada") and not c.buy_outfit("cabeza_charro"), "lo que ya es suyo no se compra y lo caro no se fía")
	ok(c.buy_outfit("mandil_cuadros") and c.money == 150.0 and c.wearing("mandil") == "mandil_cuadros", "se compra y se estrena")
	c.wear("mandil_mugroso")
	c.wear("cabeza_charro")
	ok(c.wearing("mandil") == "mandil_mugroso" and c.wearing("cabeza") == "cabeza_nada", "se puede volver a poner lo de antes, pero no lo ajeno")
	var copy := Career.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	ok(copy.look() == c.look() and copy.owns("mandil_cuadros"), "la ropa se guarda")
	for piece: String in Career.PIECES:
		var last := -1.0
		var n := 0
		for id: String in Db.outfits:
			var g: Dictionary = Db.outfits[id]
			if g["pieza"] == piece:
				n += 1
				ok(float(g["precio"]) >= last and ResourceLoader.exists("res://assets/ui/ropa/%s.png" % id), "%s va en orden de precio y trae su foto" % id)
				last = float(g["precio"])
		ok(n >= 6 and last >= 5000.0, "de %s hay de lo más sencillo a lo más fino" % piece)

## Cada nivel que se compra pone o cambia algo en el puesto, y cae dentro de lo que ve el taquero.
func _gear() -> void:
	var tall := {}
	for id: String in Db.upgrades:
		for n in range(1, Career.max_level(id) + 1):
			if Equipo.pieces(id, n).is_empty():
				tall[id] = n
			elif Equipo.pieces(id, n) == Equipo.pieces(id, n - 1):
				ok(false, "%s nivel %d no cambia nada en el puesto" % [id, n])
	# Estas no traen pieza: son estaciones, gente o lo que trae en la mano; las pone puesto_view.
	ok(tall.keys().all(func(id: String) -> bool: return id in ["hielera", "trompo", "tercer_plato", "tripa", "vaporera", "lengua", "machete_carbono", "chalan"]), "todo lo que se compra trae su pieza (%s)" % str(tall))

## Qué gráficos se le ofrecen a cada teléfono según su chip y su memoria.
func _phones() -> void:
	for t: Array in [["Adreno (TM) 750", 11.2, 2], ["Adreno (TM) 740", 7.4, 2], ["Adreno (TM) 660", 7.3, 2], ["Adreno (TM) 830", 11.0, 2], ["Mali-G715-Immortalis MC11", 11.0, 2], ["Immortalis-G720", 11.0, 2], ["Mali-G78 MP14", 7.4, 2],
		["Adreno (TM) 650", 7.3, 1], ["Adreno (TM) 720", 7.3, 1], ["Adreno (TM) 810", 7.3, 1], ["Mali-G610 MC6", 7.3, 1], ["Mali-G68 MC4", 5.5, 1], ["Xclipse 540", 7.4, 1],
		["Adreno (TM) 610", 5.6, 0], ["Adreno (TM) 619", 5.5, 0], ["Mali-G57 MC2", 7.5, 0], ["Mali-G52 MC2", 3.6, 0], ["PowerVR Rogue GE8320", 2.8, 0], ["Algo nuevo", 11.0, 1], ["Algo nuevo", 2.7, 0], ["", 0.0, 1]]:
		ok(Calidad.rate(t[0], t[1]) == t[2], "%s con %.0f GB es nivel %d (salió %d)" % [t[0], t[1], t[2], Calidad.rate(t[0], t[1])])
	ok(Calidad.recommended() in Calidad.available() and 60 in Calidad.rates() and 30 in Calidad.rates(), "lo recomendado siempre está entre lo que se ofrece")
	var c := Career.new()
	ok(c.is_new() and "tutorial" not in c.learned, "quien empieza no se sabe el tutorial")
	c.settle({"dia": 1, "total": 950, "estrellas": 1, "mejor_combo": 1})
	ok(not c.is_new(), "ya con una estrella no es nuevo")
	var p := Practice.new(Career.new())
	for _i in 40:
		p.tick(0.05)
	ok(p.tasks.size() == 7 and p.tasks.all(func(t: Array) -> bool: return not t[2]), "la primera lección trae sus siete pasos sin palomear")
	p.kitchen.drop_meat("suadero")
	p.tick(0.05)
	ok(p.tasks[0][2] and not p.tasks[1][2], "al echar la carne se palomea ese paso y nada más")
