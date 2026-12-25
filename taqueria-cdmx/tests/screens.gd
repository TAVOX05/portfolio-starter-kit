extends SceneTree
## Captura las pantallas del juego con estado preparado.
##   godot --path . --rendering-method mobile -s tests/screens.gd -- carpeta [inicio,bienvenida,pausa,tutorial,tutorial2,mercado,turno,cobro,evento,ultima,corte]
var main: Node
var _dir := "."
var _todo: Array = ["mercado", "turno", "cobro", "evento", "ultima", "corte"]
var _settle := 0
var _now := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_todo = Array(a[1].split(","))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partida.json"))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		if Time.get_ticks_msec() < 25000:
			main._calm = 0.0
		return false
	if _now != "":
		_settle += 1
		main.running = false
		if _settle < 4:
			return false
		root.get_texture().get_image().save_png("%s/%s.png" % [_dir, _now])
		print("captura ", _now, " ", Time.get_ticks_msec())
		_now = ""
	if _todo.is_empty():
		OS.kill(OS.get_process_id())
		return true
	_now = _todo.pop_front()
	_settle = 0
	_stage(_now)
	return false

func _clear() -> void:
	main.title.visible = false
	if main._card != null:
		main._card.visible = false

func _stage(id: String) -> void:
	if id == "mercado":
		_clear()
		main.market.open(main.career)
		return
	if id == "inicio":
		return
	if id == "bienvenida":
		main._play()
		return
	if id == "pausa":
		_clear()
		main._start_practice() if main.shift == null else null
		main._set_paused(true)
		return
	if id.begins_with("tutorial"):
		_clear()
		if main.shift == null:
			main._start_practice()
		var p: Shift = main.shift
		if p.customers.is_empty():
			p.tick(1.5)
			(main.view._seats[p.customers[0]] as Node3D).position = Vector3(Layout.SEATS[1], 0, Layout.SEAT_Z)
		elif id == "tutorial2":
			p.kitchen.drop_meat("suadero")
			for i in 120:
				p.tick(0.05)
		return
	if main.shift == null or main.shift is Practice:
		main.career.day = 2 if "turno" in OS.get_cmdline_user_args()[0] else 6
		main._start_shift({"tortilla": 0})
		main.shift.kitchen.stock = {"suadero": 14, "longaniza": 12, "tripa": 10, "pastor": 20, "cabeza": 8, "lengua": 4, "tortilla": 60, "refresco": 12}
		Showcase.fill(main.shift)
		main.shift.streak = 7
		main.shift.tips = 186.0
		for c in main.shift.customers:
			(main.view._seats[c] as Node3D).position = Vector3(Layout.SEATS[c.seat], 0, Layout.SEAT_Z)
			c.heard_ago = c.seat * 1.4
	_clear()
	var s: Shift = main.shift
	match id:
		"arrastre":
			var p: MeatPiece = s.kitchen.pieces[1]
			var g := {"kind": "piece", "piece": p, "start": main.view.screen(Layout.pot_slot(p.slot)), "last": Vector2(1010, 400), "t0": 0.0, "out": true, "phase_cook": p.cook}
			main.touch._fingers[0] = g
			main.view.held = p
			main.view.held_pos = main.view.touch_to_counter(g["last"]) + Vector3(0, 0.10, -0.03)
		"cobro":
			main.touch.cancel_all()
			var c: Customer = s.customers[1]
			c.phase = Customer.Phase.PAYING
			c.due = 150
			c.eaten = 6
			c.data = c.data.duplicate()
			c.data["billetes"] = [500.0]
			s.cash = CashBox.new()
			main.hud._collect(c)
		"evento":
			main.hud._cobro.close()
			s.start_event("lluvia")
		"ultima":
			main.hud._event.visible = false
			main.result.ask_encore(s)
		"corte":
			s.served = 41
			s.perfects = 9
			s.lost = 2
			s.best_streak = 14
			main._close_shift()
