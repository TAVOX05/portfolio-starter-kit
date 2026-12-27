extends "res://tests/touch.gd"
## Un jugador que no sabe nada: solo repite el gesto que le señala el dedo del tutorial.
## Tiene que terminar la práctica, armar la Fiesta, comprar su hielera, llegar solo al día 1 y despachar sin error cada carne nueva.
##   godot --headless --fixed-fps 60 --path . -s tests/guide.gd
## LOCO=n hace que antes alguien toque a lo loco 40 s con la semilla n; no debe atorarse.
const LESSONS := [[2, "campechano", ""], [3, "pastor", ""], [4, "tripa", "bien_dorada"], [4, "tripa", "suave"], [5, "cabeza", ""], [6, "lengua", ""]]
var _i := -1
var _since := 0.0
var _last_text := ""
var _guest: Customer
var _steps := 0
var _parties := 0
var _crazy: Bot
var _shown := false

func _process(dt: float) -> bool:
	_t += dt
	_since += dt
	if _since > 60.0:
		return _done("atorado en lección %d con «%s»" % [_i, _last_text])
	if main.running and sign_trouble() != "":
		return _done(sign_trouble())
	if not _q.is_empty():
		_wait += dt
		if _wait >= float(_q[0][0]):
			_wait = 0.0
			var g: Array = _q.pop_front()
			_send(g[1], g[2])
		return false
	_wait += dt
	if _wait < 0.12:
		return false
	_wait = 0.0
	if _i < 0:
		if main.running and OS.has_environment("LOCO") and _crazy == null and not main.shift.customers.is_empty():
			_crazy = Bot.new("machacador", main.shift, int(OS.get_environment("LOCO")))
			for _j in 800:
				if main.shift.is_finished():
					break
				_crazy.tick(0.05)
				main.shift.tick(0.05)
			main.shift.kitchen.vaporera.open = false   # con el dedo no se puede abrir el día 1
		if main.running and not main.shift is Practice:
			print("tutorial completo en %d s, %d pasos, %d pesos, %d fiestas" % [int(_since), _steps, main.career.money, _parties])
			if "hielera" not in main.career.upgrades or _parties != 1 or not _shown:
				return _done("el tutorial debe enseñar la Fiesta y a comprar")
			_q.clear()
			_next_lesson()
		elif main.running:
			_parties = main.shift.parties
			_follow()
		elif main.estreno.visible:                                # ve la hielera ya puesta en su barra
			_shown = true
		elif main.shop.visible and main.shop._teach != null:      # la última lección: comprar y abrir
			tap((main.shop._teach.target as Control).get_global_rect().get_center())
			_wait = -0.8
		elif "tutorial" in main.career.learned:
			return _done("al acabar el tutorial no abrió el día 1")
		else:
			press("¡Pásele!")
		return false
	if _guest.phase == Customer.Phase.WAITING:
		_follow()
		return false
	print("%s %s: %d s, %d pasos, %s" % [LESSONS[_i][1], LESSONS[_i][2], int(_since), _steps, "sin error" if _guest.flawless else "CON ERROR"])
	if not _guest.flawless or LESSONS[_i][1] not in main.career.learned:
		return _done("la guía llevó a un taco equivocado: " + str(_guest.order.dialogue))
	if _i == LESSONS.size() - 1:
		return _done("")
	_next_lesson()
	return false

func _done(err: String) -> bool:
	print("guía: ", "todo bien" if err == "" else "")
	if err != "":
		printerr("FALLA: ", err)
	quit(1 if err != "" else 0)
	return true

## Un solo cliente con dos tacos de la carne nueva y todo lo demás en silencio.
func _next_lesson() -> void:
	_i += 1
	_since = 0.0
	_steps = 0
	var l: Array = LESSONS[_i]
	main.career.learned.clear()
	main.career.upgrades.assign(Career.usual(l[0]))
	var s := Shift.new(main.career, Db.level(l[0]), 5)
	s._schedule.clear()
	s.arrivals_open = false
	main._run(s)
	_guest = s.spawn_customer()
	var it := Order.Item.new()
	it.meat = l[1]
	it.qty = 2
	it.state = l[2] if l[2] != "" else CookModel.default_state(l[1])
	it.tortilla = "sencilla"
	it.toppings.assign(["cebolla", "cilantro", "pina"] if l[1] == "pastor" else ["cebolla", "cilantro"])
	_guest.order.items = [it] as Array[Order.Item]
	_guest.order.build_pending()

func _follow() -> void:
	var o: CookOverlay = main.hud._overlay
	if o.guide.is_empty() or o.guide["kind"] == "wait":
		return
	_last_text = o.guide["text"]
	_steps += 1
	var at := o._at(o.guide["at"])
	match o.guide["kind"]:
		"tap":
			tap(at)
		"chop":
			for _j in 3:
				_q.append_array([[0.16, "down", at], [0.06, "up", at]])
		"drag":
			drag([at, o._at(o.guide["to"])], 0.2)
	if OS.get_cmdline_user_args().has("traza"):
		print("%5.1f %s %s" % [_since, o.guide["kind"], _last_text])
