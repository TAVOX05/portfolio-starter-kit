extends "res://tests/touch.gd"
## Qué tan fácil es atinarle a cada cosa con el dedo. Mide la zona real de tacto de todo lo que se
## toca, en milímetros de un teléfono de 6.1", y prueba toques chuecos, resbalados y cancelados.
##   godot --headless --fixed-fps 60 --path . -s tests/zones.gd      (args: tabla)
const PX_MM := 1600.0 / 148.0         ## ancho útil de la pantalla en un teléfono común
const MIN_MM := 7.0                   ## de lado a lado, en la dirección más angosta
var _bad_ones := 0
var _said := []

func _process(dt: float) -> bool:
	_t += dt
	if main.curtain.visible or not main.title.visible:
		return false
	main.career.upgrades.assign(Career.STATIONS + (["tercer_plato"] as Array[String]))
	main.career.learned.assign(["tutorial", "suadero", "longaniza", "campechano", "pastor", "tripa", "cabeza", "lengua"])
	main._start_shift(6)
	main.running = false
	Showcase.fill(main.shift)
	main.touch.hint.connect(func(t: String) -> void: _said.append(t))
	for ratio: float in [1600.0 / 720.0, 4.0 / 3.0]:
		root.content_scale_size = Vector2i(1600, int(1600 / ratio))
		main.view._fit_camera()
		for open: bool in [false, true]:
			main.shift.kitchen.vaporera.open = open
			_measure("%.2f %s" % [ratio, "abierta" if open else "tapada"])
	root.content_scale_size = Vector2i(1600, 720)
	main.view._fit_camera()
	_crooked()
	print("zonas: ", "todo bien" if _bad_ones == 0 else "%d FALLAS" % _bad_ones)
	quit(1 if _bad_ones > 0 else 0)
	return true

func _fail(why: String) -> void:
	_bad_ones += 1
	printerr("FALLA: ", why)

static func _id(t: Dictionary) -> String:
	return "%s %s" % [t["kind"], t["what"] if not t["what"] is Object else (t["what"] as Object).get_instance_id()] if not t.is_empty() else ""

## Desde el centro de cada cosa se camina en 16 direcciones hasta que el dedo agarra otra.
func _measure(where: String) -> void:
	var touch: Node = main.touch
	for t in touch.targets(Vector2.ZERO):
		if t["kind"] == "lumbre":                        # a propósito es chica: no se toca sin querer
			continue
		if t["kind"] == "comal" and main.shift.kitchen.comal[t["what"]].t < Kitchen.TORTILLA_WARM:
			continue                                     # la fría le cede el toque a la que ya está
		var c: Vector2 = main.view.screen(t["at"])
		if _id(touch.pick(c)) != _id(t):
			_fail("%s: en el centro de «%s» se agarra «%s»" % [where, _id(t), _id(touch.pick(c))])
			continue
		var reach: Array[float] = []
		for a in 16:
			var r := 0.0
			while r < 90.0 and _id(touch.pick(c + Vector2.from_angle(a * TAU / 16.0) * (r + 2.0))) == _id(t):
				r += 2.0
			reach.append(r)
		var narrow := INF
		for a in 8:
			narrow = minf(narrow, (reach[a] + reach[a + 8]) / PX_MM)
		if OS.get_cmdline_user_args().has("tabla"):
			print("%-14s %-26s %.1f mm" % [where, _id(t), narrow])
		if narrow < MIN_MM:
			_fail("%s: «%s» mide %.1f mm de tacto" % [where, _id(t), narrow])

func _press(id: int, pos: Vector2, slide := Vector2.ZERO, hold := 0.1, canceled := false) -> void:
	for kind: String in ["down", "move", "up"]:
		var e: InputEvent = InputEventScreenDrag.new() if kind == "move" else InputEventScreenTouch.new()
		e.index = id
		e.position = pos if kind == "down" else pos + slide
		if kind != "move":
			e.pressed = kind == "down"
			e.canceled = canceled and kind == "up"
		if kind == "up":
			main.touch._clock += hold
		main.touch._unhandled_input(e)

## El dedo real: cae a 4 mm, resbala, o el sistema se lo lleva.
func _crooked() -> void:
	var s: Shift = main.shift
	var k := s.kitchen
	var v: PuestoView = main.view
	var mm := PX_MM
	k.pieces.clear()
	_press(0, v.screen(Layout.TRAYS["suadero"]) + Vector2(0, -4.5 * mm))
	if k.pieces.is_empty() or k.pieces[0].meat != "suadero":
		_fail("tocar cerca de la charola de suadero no echa la carne")
	k.pieces[0].cook = CookModel.window("suadero", "jugoso_sellado").x + 1.0
	for p in k.piles:
		p.clear()
	_press(0, v.screen(Layout.pot_slot(k.pieces[0].slot)) + Vector2(5.0 * mm, 0), Vector2(5.0 * mm, 4.0 * mm))
	if not k.pieces.is_empty() or k.piles.all(func(p: ChopPile) -> bool: return p.is_empty()):
		_fail("un toque resbalado no saca la carne lista")
	k.comal.clear()
	k.put_tortilla(false)
	k.put_tortilla(false)
	k.comal[0].t = 0.5
	k.comal[1].t = Kitchen.TORTILLA_WARM + 1.0
	var lost := s.spoiled
	_press(0, v.screen(Layout.comal_slot(0)))
	if k.comal.size() != 1 or k.comal[0].t > 1.0 or s.spoiled != lost:
		_fail("tocar la fría no manda la que ya estaba caliente")
	_press(0, v.screen(Layout.comal_slot(0)))
	if k.comal.size() != 1 or s.spoiled != lost:
		_fail("tocar una tortilla fría la echa a perder")
	k.comal.clear()
	_said.clear()
	_press(0, v.screen(Layout.STACK) + Vector2(-4.0 * mm, 0))
	if k.comal.is_empty() and _said.is_empty():
		_fail("el montón de tortillas no responde")
	var c: Customer = s.customers[0]
	for x: String in ["limon", "refresco_toronja"]:
		c.order.extras.assign([x])
		for pl in k.plates:
			pl.extras.clear()
		_press(0, v.screen(Layout.extra_at(x)) + Vector2(3.0 * mm, 4.0 * mm), Vector2(0, 5.0 * mm))
		if not k.plates.any(func(pl: Plate) -> bool: return x in pl.extras):
			_fail("un toque chueco no pone %s" % x)
	# Un arrastre que se lleva el sistema no tira ni mueve nada.
	k.drop_meat("tripa")
	var n := k.pieces.size()
	var piece := k.pieces[-1]
	piece.cook = CookModel.window("tripa", "bien_dorada").x + 1.0
	_press(0, v.screen(Layout.pot_slot(piece.slot)), Vector2(400, 100), 0.6, true)
	if k.pieces.size() != n or v.held != null or not main.touch._fingers.is_empty():
		_fail("un dedo cancelado movió la carne")
	_press(0, v.screen(Layout.pot_slot(piece.slot)), v.screen(Layout.BLOCK + Layout.PILES[2]) - v.screen(Layout.pot_slot(piece.slot)), 0.4)
	if k.pieces.size() != n - 1:
		_fail("arrastrar la carne al tronco dejó de servir")
