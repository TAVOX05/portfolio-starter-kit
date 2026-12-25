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

func _init() -> void:
	# El pedido del ejemplo: 2 de tripa bien dorada con todo, 1 campechano sin cilantro, limones.
	var want := func() -> Order: return order([item("tripa", "bien_dorada", ["cebolla", "cilantro"]), item("tripa", "bien_dorada", ["cebolla", "cilantro"]), item("campechano", "jugoso_sellado", ["cebolla"])], ["limon"])
	var good := OrderEvaluator.evaluate(want.call(), plate([taco("campechano", "jugoso_sellado", ["cebolla"]), taco("tripa", "bien_dorada", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cilantro", "cebolla"])], ["limon"]))
	ok(good["perfect"] and is_equal_approx(good["tip_mult"], 1.25) and good["reputation"] == 10, "pedido exacto: +25 % de propina y +10 de fama")
	var raw := OrderEvaluator.evaluate(want.call(), plate([taco("tripa", "chiclosa", ["cebolla", "cilantro"])], []))
	ok(raw["reputation"] == -15 and raw["rejected"].size() == 1 and "Está chiclosa, carnal." in raw["quotes"], "tripa cruda: -15 y se tira")
	var cil := OrderEvaluator.evaluate(want.call(), plate([taco("campechano", "jugoso_sellado", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cebolla", "cilantro"]), taco("tripa", "bien_dorada", ["cilantro", "cebolla"])], ["limon"]))
	ok(is_equal_approx(cil["tip_mult"], 0.6) and cil["breaks_streak"], "cilantro donde no iba: -40 % y se rompe la racha")
	# Ventanas de la tripa.
	ok(CookModel.window("tripa", "bien_dorada").is_equal_approx(Vector2(14.0, 18.5)), "ventana bien dorada 14.0-18.5 s")
	for pair: Array in [[3.0, "chiclosa"], [8.0, "suave"], [12.0, "a_medias"], [16.0, "bien_dorada"], [19.5, "pasada"], [25.0, "quemada"]]:
		ok(CookModel.phase("tripa", pair[0]) == pair[1], "tripa a %.1f s = %s" % pair)
	# Caja: el cambio sale de piezas reales.
	var box := CashBox.new()
	box.add(100, 1)
	box.add(20, 2)
	ok(box.make_change(40) == {20: 2} or box.make_change(40).get(20, 0) == 2, "cambio exacto con dos de 20")
	ok(box.make_change(30).has("imposible"), "30 no sale con 100 y 20s")
	ok(not box.give({50: 1}) and box.total() == 140, "no se puede dar un billete que no hay")
	# Los pesos no se crean ni se destruyen al cobrar, y nadie regala un $500 por hartarse.
	var career := Career.new()
	var s := Shift.new(career, Db.level(5), {"suadero": 10, "tortilla": 20}, 3)
	var c := s.spawn_customer()
	c.phase = Customer.Phase.PAYING
	c.due = 100
	c.eaten = 4
	c.data = c.data.duplicate()
	c.data["billetes"] = [500.0]
	var before := s.cash.total()
	s.cash = CashBox.new()
	before = 0
	ok(s.collect(c) == "sin_feria" and c.bill == 500 and s.served == 0, "paga con 500 y no hay cambio")
	s._walk_out(c)
	ok(s.cash.total() - before - s.fines == 0, "si se harta, recoge su billete")
	var c2 := s.spawn_customer()
	c2.phase = Customer.Phase.PAYING
	c2.due = 87
	c2.eaten = 4
	c2.data = c2.data.duplicate()
	c2.data["billetes"] = [500.0]
	before = s.cash.total()
	ok(s.collect(c2) == "sin_feria", "otro de 500 sin cambio")
	s.fetch_change()
	ok(s.collect(c2) == "ok" and s.cash.total() - before == 87 and s.served == 4, "ir por feria alcanza y cobra exacto")
	ok(s.collect(c2) == "" and s.cash.total() - before == 87, "no se cobra dos veces")
	for day in 3:
		var easy := Shift.new(Career.new(), Db.level(day + 1), {}, day)
		var c3 := easy.spawn_customer()
		c3.phase = Customer.Phase.PAYING
		c3.due = 44
		ok(easy.collect(c3) == "ok", "los primeros días el cambio siempre alcanza")
	# La lista «Siguen» descuenta lo que ya está en el plato y avisa cuando toca entregar.
	var q := Shift.new(Career.new(), Db.level(6), {"suadero": 9}, 2)
	for i in 2:
		q.spawn_customer().order = order([item("suadero", "jugoso_sellado", ["cebolla"]), item("tripa", "suave", []), item("suadero", "jugoso_sellado", ["cebolla"])], ["limon"])
	ok(TacoQueue.build(q).size() == 5 and TacoQueue.build(q)[0]["customer"] == q.customers[0], "cinco tacos, primero el que llegó primero")
	q.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", ["cebolla"]), taco("tripa", "bien_dorada", [])])
	ok(TacoQueue.build(q)[0]["item"].meat == "tripa", "el suadero listo sale de la lista; la tripa en otro término no cuenta")
	q.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", ["cebolla"]), taco("tripa", "suave", []), taco("suadero", "jugoso_sellado", [])])
	ok(TacoQueue.build(q)[0]["served"] and TacoQueue.build(q)[0]["missing"] == ["cebolla"], "con carne pero sin cebolla sigue en la lista")
	q.kitchen.plates[0].tacos[2].add_topping("cebolla")
	ok(TacoQueue.build(q)[0]["deliver"] and TacoQueue.build(q)[0]["extras"] == ["limon"], "todo listo: faltan los limones y entregar")
	# Refrescos: se cobran al entregar, lo que nadie pidió vuelve al hielo y nadie pide lo que no hay.
	var r := Shift.new(Career.new(), Db.level(6), {"refresco": 2}, 2)
	r.spawn_customer().order = order([item("suadero", "jugoso_sellado", [])], ["refresco_cola"])
	r.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", [])])
	TacoQueue.assign(r)
	ok(not TacoQueue.is_ready(r, 0) and TacoQueue.plate_for_extra(r, "refresco_cola") == 0, "falta el refresco")
	r.kitchen.add_extra(0, "refresco_cola")
	r.kitchen.add_extra(0, "refresco_manzana")
	ok(int(r.kitchen.stock["refresco"]) == 0 and TacoQueue.is_ready(r, 0), "dos botellas fuera del hielo")
	ok(r.deliver(0, r.customers[0])["perfect"] and r.customers[0].due == Order.price_of("suadero", "con_copia") + Db.DRINK_PRICE and int(r.kitchen.stock["refresco"]) == 1, "cobra uno y regresa el que sobró")
	var dry := OrderGenerator.new(RandomNumberGenerator.new())
	ok(range(60).all(func(_i: int) -> bool: return dry.make(Db.level(6), Db.archetypes["godin"], false, 0).extras.all(func(x: String) -> bool: return x not in Db.DRINKS)), "sin refrescos nadie los pide")
	# Suadero solo y campechano en el mismo pedido no se revuelven antes de tiempo.
	var mix := Shift.new(Career.new(), Db.level(6), {"suadero": 9, "longaniza": 9, "tortilla": 9}, 2)
	mix.spawn_customer().order = order([item("campechano", "jugoso_sellado", []), item("suadero", "jugoso_sellado", [])], [])
	ok(TacoQueue.to_start(mix, 9).get("longaniza", 0) == 0 and TacoQueue.to_start(mix, 9)["suadero"] == 1, "primero el que se pidió solo")
	mix.customers[0].order.pending.pop_back()
	mix.kitchen.piles[0].add("suadero", 1, "jugoso_sellado")
	ok(TacoQueue.pile_for(mix, "longaniza", "jugoso_sellado") == 0, "luego la longaniza cae sobre el suadero")
	# Se acabaron las tortillas dobles: se sirve en la sencilla que haya, y sin ninguna se avisa.
	mix.kitchen.stock["tortilla"] = 0
	mix.customers[0].order.pending.assign([item("suadero", "jugoso_sellado", [])])
	ok(mix.is_missing_stock(mix.customers[0]), "sin tortillas hay que avisar")
	mix.kitchen.plates[0].tacos.assign([taco("", "", [], "sencilla")])
	ok(not mix.is_missing_stock(mix.customers[0]) and TacoQueue.wanted_taco(mix, "suadero", "jugoso_sellado") != null, "la sencilla saca del apuro")
	# Tanque: tres toques; si ya se apagó, la manteca vuelve en segundos y lo avanzado cuenta.
	var gas := Shift.new(Career.new(), Db.level(3), {"suadero": 5, "tortilla": 9}, 4)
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
	# Compras y banca.
	ok(career.purchase({"lengua": 999}).is_empty() and career.money == Career.START_MONEY, "sin dinero no hay mandado")
	var st := career.purchase({"suadero": 10, "tortilla": 20})
	ok(st == {"suadero": 10, "tortilla": 20} and is_equal_approx(career.money, 700.0 - 75.0 - 14.0), "el mandado cuesta lo que dice")
	var copy := Career.new()
	career.upgrades.append("focos_led")
	copy.from_dict(JSON.parse_string(JSON.stringify(career.to_dict())))
	ok(copy.to_dict()["upgrades"] == career.to_dict()["upgrades"] and is_equal_approx(copy.money, career.money), "la partida guardada regresa igual")
	# Todos los pedidos generados se pueden cocinar ese día.
	for day in range(1, 13):
		var lv := Db.level(day)
		var rng := RandomNumberGenerator.new()
		rng.seed = day
		var gen := OrderGenerator.new(rng)
		for i in 60:
			for id: String in Db.archetypes:
				if lv["turno"] in Db.archetypes[id]["turnos"]:
					var o := gen.make(lv, Db.archetypes[id], i % 5 == 0)
					var bad := o.pending.filter(func(u: Order.Item) -> bool: return u.meat not in lv["carnes"])
					if o.pending.is_empty() or not bad.is_empty() or o.dialogue == "":
						ok(false, "pedido imposible el día %d: %s" % [day, o.dialogue])
	print("%d comprobaciones, %d fallas" % [_n, _fails])
	quit(1 if _fails > 0 else 0)
