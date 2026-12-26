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
	_party()
	_tortillas()
	_dog()
	_exact()
	_cops()
	_save()
	_phones()
	# La lista «Siguen» descuenta lo que ya está en el plato y avisa cuando toca entregar.
	var q := Shift.new(Career.new(), Db.level(6), 2)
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
	var r := Shift.new(Career.new(), Db.level(6), 2)
	r.spawn_customer().order = order([item("suadero", "jugoso_sellado", [])], ["refresco_cola"])
	r.kitchen.plates[0].tacos.assign([taco("suadero", "jugoso_sellado", [])])
	TacoQueue.assign(r)
	ok(not TacoQueue.is_ready(r, 0) and TacoQueue.plate_for_extra(r, "refresco_cola") == 0, "falta el refresco")
	r.kitchen.add_extra(0, "refresco_cola")
	r.kitchen.add_extra(0, "refresco_manzana")
	ok(TacoQueue.is_ready(r, 0), "ya trae el suyo")
	ok(r.deliver(0, r.customers[0])["perfect"] and r.drinks_sold == 1 and r.earned == roundi((Order.price_of("suadero", "con_copia") + Db.DRINK_PRICE) * Shift.FAST_PAY), "cobra uno, y de volada paga más")
	# Suadero solo y campechano en el mismo pedido no se revuelven antes de tiempo.
	var mix := Shift.new(Career.new(), Db.level(6), 2)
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
	var s := Shift.new(Career.new(), Db.level(day), 3)
	s._schedule.clear()
	return s

func _money() -> void:
	var one := Order.price_of("suadero", "con_copia")
	var s := _fresh()
	var seen := {"n": 0}
	s.paid.connect(func(_c: Customer, amount: int, _t: Array) -> void: seen["n"] += amount)
	ok(_serve(s) == one and s.combo() == 1, "el primero paga el precio")
	for i in Shift.COMBO_STEP - 2:
		_serve(s)
	ok(_serve(s) == one * 2 and s.combo() == 2, "el que completa el escalón ya cobra combo x2")
	for i in 20:
		_serve(s)
	ok(s.combo() == Shift.COMBO_MAX, "el combo topa en x5")
	s.party_left = 0.0
	s.party = 0.0
	ok(_serve(s, 1, false) > 0 and s.combo() == Shift.COMBO_MAX - 1, "un error baja un escalón y aun así se cobra")
	ok(seen["n"] == s.earned, "todo lo cobrado se anuncia en pantalla")
	var had := s.earned
	s._walk_out(s.spawn_customer())
	s.tick(0.01)
	ok(s.combo() == 1 and s.earned < had and s.spoiled == had - s.earned, "perder un cliente cuesta el combo y dinero")
	var poor := _fresh()
	poor.kitchen.put_tortilla(false)
	poor.kitchen.comal[0].t = 99.0
	poor.kitchen.trash_burnt()
	poor.tick(0.01)
	ok(poor.earned == 0 and poor.spoiled == 0, "nunca quedas debiendo")
	poor.earned = 500
	poor.stars = 1
	for pile in 2:
		poor.kitchen.piles[pile].add("suadero", 2, "jugoso_sellado")
		poor.kitchen.trash_pile(pile)
	poor.tick(0.01)
	ok(poor.earned == 445 and poor.stars == 1 and poor.close()["regado"] == 55, "tirar carne se descuenta junto y no quita estrellas (%d)" % poor.earned)
	ok(_serve(_fresh(), 1, true, false) == roundi(one * Shift.FAST_PAY), "de volada paga más")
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
	ok(e.event == "" and e.earned == Shift.EVENT_BONUS, "librarla da bono")
	e.start_event("inspector")
	while e.event != "":
		e.tick(0.1)
	ok(e.earned == Shift.EVENT_BONUS and e.busy > 0.0, "si te agarran pierdes tiempo, no dinero")
	# La última: el bote se multiplica o se rompe; lo vendido no se toca.
	var u := _fresh()
	u.earned = 500
	u.tips = 100
	u.time = 9999.0
	u.arrivals_open = false
	ok(u.can_encore() and u.close()["total"] == 600, "sin la última, el bote vale lo que trae")
	u.start_encore()
	ok(u.close()["total"] == 700 and u.total() == 600, "aguantar una vez lo hace doble")
	u.encore_lost = Shift.ENCORE_MAX_LOST
	ok(u.close()["total"] == 500, "bote roto: quedan las ventas")

func _party() -> void:
	var s := _fresh()
	s.party = 0.99
	s._fill_party(0.25)
	s.tick(0.05)
	ok(s.is_party() and s.kitchen.party, "medidor lleno, arranca la Fiesta")
	var one := Order.price_of("suadero", "con_copia")
	ok(_serve(s) == one * Shift.PARTY_PAY, "en la Fiesta todo vale doble")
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
		s._chalan()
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
		var s := Shift.new(Career.new(), Db.level(6), seed_n)
		for _i in s.seats():
			s.spawn_customer()
		var n := s.customers.filter(func(c: Customer) -> bool: return c.archetype == "policia").size()
		ok(n <= 2, "a lo más una pareja de polis (%d)" % n)
		pairs += int(n == 2)
	ok(pairs > 6 and pairs < 50, "llegan de vez en cuando (%d de 60)" % pairs)

func _dog() -> void:
	# Ni a media Fiesta, ni recién acabada, ni cuando ya casi empieza.
	var f := _fresh()
	f.arrivals_open = false
	f._schedule = [{"id": "perro", "at": 0.0}]
	f.kitchen.on_floor = 3
	f.start_party()
	while f.is_party():
		f.tick(0.05)
		ok(f.chase == null and f.event == "", "en la Fiesta no llega el perro") if f.event != "" else null
	for i in int((Shift.DOG_CALM - 0.5) / 0.05):
		f.tick(0.05)
	ok(f.chase == null, "ni recién acabada la Fiesta")
	for i in 40:
		f.tick(0.05)
	ok(f.event == "perro", "ya pasada la Fiesta, sí llega")
	var full := _fresh()
	full.arrivals_open = false
	full.party = Shift.CALM_FULL
	full._schedule = [{"id": "perro", "at": 0.0}]
	full.tick(0.05)
	ok(full.event == "", "con la Fiesta por empezar, el perro se espera")
	for day in range(1, 9):
		var plan := Shift.new(Career.new(), Db.level(day), day)._schedule.filter(func(e: Dictionary) -> bool: return e["id"] == "perro")
		ok(plan.size() == (1 if day < 5 else 2), "el día %d llega el perro" % day)
	# Quien calcula lo corre; quien no hace nada pierde comida y combo, no dinero.
	var s := _fresh()
	s._set_streak(Shift.COMBO_STEP * 2)
	s.earned = 100
	var c := s.spawn_customer()
	var patience := c.patience
	s.start_event("perro")
	var sec := 0.0
	while s.chase != null and sec < 40.0:
		if s.chase.can_throw():
			s.chase.throw_at(s.chase.lead())
		s.tick(0.02)
		sec += 0.02
	ok(s.event == "" and s.earned > 100 and sec < 14.0, "con puntería se va y deja bono (%.0f s)" % sec)
	ok(c.patience == patience, "mientras, nadie se desespera")
	for i in 3:
		s.kitchen.plates[0].tacos.append(taco("suadero", "jugoso_sellado", []))
	var had := s.earned
	s.start_event("perro")
	sec = 0.0
	while s.chase != null and sec < 40.0:
		s.tick(0.02)
		sec += 0.02
	s.tick(0.02)
	ok(s.kitchen.plates[0].tacos.size() == 1 and s.combo() == 2 and s.earned < had, "si llega se lleva dos tacos, su precio y un escalón (%.0f s)" % sec)
	var miss := DogChase.new(6, false, RandomNumberGenerator.new())
	while miss.state == DogChase.State.READY:
		miss.tick(0.02)
	ok(miss.throw_at(Vector2(3, -6)) and not miss.throw_at(Vector2(3, -6)), "hay que volver a llenar la jícara")
	# Tirarle a donde está, sin calcular, casi nunca alcanza cuando ya corre.
	var lazy := 0
	for n in 40:
		var r := RandomNumberGenerator.new()
		r.seed = n
		var d := DogChase.new(6, false, r)
		while not d.is_over():
			if d.can_throw():
				d.throw_at(d.pos)
			d.tick(0.02)
		lazy += int(d.won)
	ok(lazy < 34, "tirarle a donde está no basta (%d de 40)" % lazy)

func _save() -> void:
	var c := Career.new()
	ok(not c.buy_upgrade("machete_carbono") and c.money == 0.0, "sin dinero no hay mejora")
	ok(c.next_upgrade() == "machete_carbono", "siempre se sabe qué sigue")
	var r := c.settle({"dia": 1, "total": 250, "estrellas": 0, "mejor_combo": 2, "ultimas": 0})
	ok(c.day == 1 and c.money == 250.0 and not r["abre"], "sin estrella no se pasa, pero lo ganado se queda")
	r = c.settle({"dia": 1, "total": 950, "estrellas": 2, "mejor_combo": 3, "ultimas": 1})
	ok(c.day == 2 and r["record"] and c.stars_of(1) == 2 and c.best_of(1) == 950, "con estrella se abre el día 2")
	c.settle({"dia": 1, "total": 400, "estrellas": 1, "mejor_combo": 1, "ultimas": 0})
	ok(c.day == 2 and c.stars_of(1) == 2 and c.best_of(1) == 950 and c.money == 1600.0, "repetir nunca quita estrellas")
	ok(c.buy_upgrade("machete_carbono") and c.money == 1100.0 and not c.buy_upgrade("machete_carbono"), "la mejora cuesta lo que dice, una vez")
	var copy := Career.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	ok(copy.to_dict() == c.to_dict(), "la partida guardada regresa igual")
	# Partida de la 0.5: con deuda, mandado y reputación.
	var old := Career.new()
	old.from_dict({"money": -120.0, "reputation": 240.0, "day": 5.0, "upgrades": ["machete_carbono", "focos_led"], "carry": {"suadero": 4.0}, "debt": 800.0, "loans": 1.0, "best_streak": 14.0, "best_encore": 2.0, "over": true, "learned": ["tutorial"], "help": false})
	ok(old.day == 5 and old.money == 0.0 and old.total_stars() == 4 and old.upgrades.size() == 2 and not old.help, "las partidas viejas siguen, sin deudas")
	# Metas que suben y mejoras que se pueden pagar.
	for day in range(1, 13):
		var g: Array = Db.level(day)["estrellas"]
		ok(g[0] < g[1] and g[1] < g[2] and (day == 1 or g[0] >= Db.level(day - 1)["estrellas"][0]), "estrellas en orden el día %d" % day)
	ok(float(Db.upgrades["machete_carbono"]["precio"]) <= float(Db.level(1)["estrellas"][0]), "con la primera estrella alcanza la primera mejora")

## Qué gráficos se le ofrecen a cada teléfono según su chip y su memoria.
func _phones() -> void:
	for t: Array in [["Adreno (TM) 750", 11.2, 2], ["Adreno (TM) 740", 7.4, 2], ["Adreno (TM) 660", 7.3, 2], ["Adreno (TM) 830", 11.0, 2], ["Mali-G715-Immortalis MC11", 11.0, 2], ["Immortalis-G720", 11.0, 2], ["Mali-G78 MP14", 7.4, 2],
		["Adreno (TM) 650", 7.3, 1], ["Adreno (TM) 720", 7.3, 1], ["Adreno (TM) 810", 7.3, 1], ["Mali-G610 MC6", 7.3, 1], ["Mali-G68 MC4", 5.5, 1], ["Xclipse 540", 7.4, 1],
		["Adreno (TM) 610", 5.6, 0], ["Adreno (TM) 619", 5.5, 0], ["Mali-G57 MC2", 7.5, 0], ["Mali-G52 MC2", 3.6, 0], ["PowerVR Rogue GE8320", 2.8, 0], ["Algo nuevo", 11.0, 1], ["Algo nuevo", 2.7, 0], ["", 0.0, 1]]:
		ok(Calidad.rate(t[0], t[1]) == t[2], "%s con %.0f GB es nivel %d (salió %d)" % [t[0], t[1], t[2], Calidad.rate(t[0], t[1])])
	ok(Calidad.recommended() in Calidad.available() and 60 in Calidad.rates() and 30 in Calidad.rates(), "lo recomendado siempre está entre lo que se ofrece")
	var c := Career.new()
	ok(c.is_new() and "tutorial" not in c.learned, "quien empieza no se sabe el tutorial")
	c.settle({"dia": 1, "total": 950, "estrellas": 1, "mejor_combo": 1, "ultimas": 0})
	ok(not c.is_new(), "ya con una estrella no es nuevo")
	var p := Practice.new(Career.new())
	for _i in 40:
		p.tick(0.05)
	ok(p.tasks.size() == 7 and p.tasks.all(func(t: Array) -> bool: return not t[2]), "la primera lección trae sus siete pasos sin palomear")
	p.kitchen.drop_meat("suadero")
	p.tick(0.05)
	ok(p.tasks[0][2] and not p.tasks[1][2], "al echar la carne se palomea ese paso y nada más")
