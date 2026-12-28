extends "res://tests/touch.gd"
## Alguien que solo toca el punto 1, turnos completos, con todo y clientela al azar.
## Sirve para saber si «seguir los puntos» alcanza para jugar cualquier día.
##   DIA=4 TURNO=2 godot --headless --fixed-fps 60 --path . -s tests/follow.gd
## Lo que tarda una persona en ver el punto y tocarlo; CALMA=1.0 es alguien que apenas aprende.
var PAUSE := float(OS.get_environment("CALMA")) if OS.has_environment("CALMA") else 0.30
var _still := 0.0
var _worst := 0.0
var _worst_text := ""
var _frame := 0
var _day := int(OS.get_environment("DIA")) if OS.has_environment("DIA") else 1

func _process(dt: float) -> bool:
	if main.shift == null or main.shift is Practice:
		if not main.curtain.visible:
			main.title.visible = false
			main.career.day = _day
			main.career.upgrades.assign(Career.usual(_day))
			main.career.learned.assign(["tutorial", "suadero", "longaniza", "campechano", "pastor", "tripa", "cabeza", "lengua"])
			main._start_shift(_day)
			main.shift.spoke.connect(func(_c: Customer, text: String) -> void:
				print("RECLAMO %5.1f %s" % [main.shift.time, text]))
			main.shift.kitchen.wasted.connect(func(what: String, why: String, cost: float) -> void: print("MERMA %5.1f %s: %s (%.2f)" % [main.shift.time, what, why, cost]))
		return false
	var s: Shift = main.shift
	if not main.running:
		var stuck := _worst > 25.0 or s.stars == 0 or s.lost > 2   # seguir los puntos tiene que alcanzar para pasar el día
		print("día %d turno %s: tacos=%d refrescos=%d sin fallar=%d perdidos=%d combo=%d fiestas=%d estrellas=%d total=%d regado=%d, mayor espera %.0f s (%s)" % [_day, OS.get_environment("TURNO"), s.served, s.drinks_sold, s.perfects, s.lost, s.best_combo, s.parties, s.stars, s.total(), s.spoiled, _worst, _worst_text])
		quit(1 if stuck else 0)
		return true
	_t += dt
	_frame += 1
	var bad := sign_trouble()
	if _frame % 53 == 0 and bad == "":
		bad = stale()
	if bad != "":
		print("FALLA: ", bad)
		quit(1)
		return true
	if not _q.is_empty():
		_wait += dt
		if _wait >= float(_q[0][0]):
			_wait = 0.0
			var g: Array = _q.pop_front()
			_send(g[1], g[2])
		return false
	_wait += dt
	if _wait < PAUSE:
		return false
	_wait = 0.0
	if s.busy > 0.0:
		return false
	if s.event != "" or not s.kitchen.gas_on:
		if s.event != "":
			_event(s)
		else:
			tap(main.hud._event.button().get_center())
		return false
	var o: CookOverlay = main.hud._overlay
	if o.guide.is_empty() or o.guide["kind"] == "wait":
		_still += PAUSE if not TacoQueue.waiting(s).is_empty() else 0.0
		if _still > _worst:
			_worst = _still
			_worst_text = o.guide.get("text", "sin instrucciones") + " " + _state(s)
		return false
	_still = 0.0
	if OS.get_cmdline_user_args().has("traza"):
		print("%5.1f %s | %s | %s" % [s.time, o.guide["text"], o.next.map(func(n: Dictionary) -> String: return n["text"].left(30)), _state(s)])
	var at := o._at(o.guide["at"])
	match o.guide["kind"]:
		"tap":
			tap(at)
		"chop":
			for _i in 4:
				_q.append_array([[0.2, "down", at], [0.06, "up", at]])
		"drag":
			drag([at, o._at(o.guide["to"])], 0.05)
	return false

## La mesa se arma por pedazos que solo se rehacen si cambian: lo que se ve tiene que ser igual que armándola
## toda de nuevo.
func stale() -> String:
	var v: Node3D = main.view
	var was := {}
	for pass_n in 2:
		if pass_n == 1:
			v._memo.clear()
		v._refresh(main.shift.kitchen)
		for id: String in v._s:
			var all := PackedFloat32Array()
			for part: PackedFloat32Array in v._s[id]._parts:
				all.append_array(part)
			if pass_n == 0:
				was[id] = all
			elif was[id] != all:
				return "en la mesa quedó algo viejo: %s" % id
	return ""

func _state(s: Shift) -> String:
	var k := s.kitchen
	return "cl=%s olla=%s tronco=%s platos=%s" % [s.customers.map(func(c: Customer) -> String: return "%d:%s(%d)" % [c.phase, c.order.pending.map(func(u: Order.Item) -> String: return u.meat.left(3) + ("s" if u.state == "suave" else "") + ("²" if u.tortilla == "con_copia" else "")), int(c.patience)]),
		k.pieces.map(func(p: MeatPiece) -> String: return "%s%d@%.0f" % [p.meat.left(3), p.portions, p.cook]), k.piles.map(func(p: ChopPile) -> String: return "%s%d" % [p.kind().left(3), p.left]),
		k.plates.map(func(p: Plate) -> String: return str(p.tacos.map(func(t: Taco) -> String: return t.meat.left(3) if t.is_filled() else "·")))]
