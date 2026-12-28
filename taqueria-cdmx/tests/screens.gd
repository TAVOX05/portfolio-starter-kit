extends SceneTree
## Captura las pantallas del juego con estado preparado.
##   godot --path . --rendering-method mobile -s tests/screens.gd -- carpeta [inicio,opciones,nivel_minimo..nivel_ultra,toma0..toma5,pausa,tutorial,tutorial2,dia,turno,cobro,combo,fiesta,evento,gas,corte,corte2,corte0,mejoras,equipo,equipo2,rolas,rolas2,ropa,ropa2,banda,estreno_cartulina_1,visita,visita1,regreso,letrero,camino,camino2,candado,candado2,candado3,perfecto,etapa,final,final2,corte_candado,corte_final]
## IDIOMA=en (nah, ja, zh) las saca en ese idioma. Con SOLO_UI=1 no dibuja el puesto: sale en segundos y alcanza para la tienda y los menús.
var main: Node
var _flat := OS.has_environment("SOLO_UI")
var _dir := "."
var _todo: Array = ["turno", "cobro", "fiesta", "evento", "corte2", "mejoras"]
var _settle := 0
var _now := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_todo = Array(a[1].split(","))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partida.json"))
	var lang := OS.get_environment("IDIOMA") if OS.has_environment("IDIOMA") else "es"
	root.get_node("Ajustes").idioma = lang
	Idioma.use(lang)
	(load("res://ui/loading_screen.gd") as GDScript).set("plain", true)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	root.disable_3d = _flat

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		if not _flat and Time.get_ticks_msec() < 55000 and not main.curtain.leaving():      # sin GPU los pipelines tardan: sin esperarlos, la comida sale negra
			main._calm = 0.0
			main._warm = minf(main._warm, 5.0)
		return false
	if OS.has_environment("CRECE") and _now == "" and _settle == 0:      # cargar en chico y tomar en grande: CRECE=1600x732
		var px := OS.get_environment("CRECE").split("x")
		root.size = Vector2i(int(px[0]), int(px[1]))
		_settle = 1
		return false
	if _now != "":
		_settle += 1
		main.running = false
		if not _now.begins_with("nivel"):
			root.scaling_3d_scale = 1.0      # Ritmo la baja porque aquí no hay GPU
		if _settle < (8 if _now.begins_with("toma") else (10 if _now.begins_with("ropa") else 4)):
			return false
		root.get_texture().get_image().save_png("%s/%s.png" % [_dir, _now])
		print("captura %s · %d dibujos · %d triángulos · %d MB de texturas" % [_now, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576])
		_now = ""
	if _todo.is_empty():
		OS.kill(OS.get_process_id())
		return true
	_now = _todo.pop_front()
	_settle = 0
	_stage(_now)
	return false

func _clear() -> void:
	main.estreno.visible = false
	main.ending.visible = false
	main._visit.visible = false
	main.options.visible = false
	main.languages.visible = false
	main._close_title()

func _stage(id: String) -> void:
	if id.begins_with("idioma"):         # la primera pantalla de todas, y ya escogido otro
		main._close_title()
		main.hud.visible = false
		main._open_languages()
		main.languages._t = 3.0
		main.languages._asked_at = 3.0
		for w in main.languages._cards.values():
			w.scale = Vector2.ONE
		if id != "idioma":
			main.languages._choose(id.trim_prefix("idioma_"))
			main.languages._picked_at = 1.0
			main.languages._asked_at = 1.0
		return
	if id.begins_with("mejoras") or id in ["equipo", "equipo2", "rolas", "rolas2", "insumos"]:
		_clear()
		main.hud.visible = false
		main.career.day = 5
		main.career.money = 480.0
		main.career.stars.assign([3, 3, 2, 1])
		main.career.fame = 58.0
		main.career.best.assign([310, 605, 760, 420])
		main.career.upgrades.assign(["hielera", "machete_carbono", "trompo", "cartulina"])
		main.result.visible = false
		main.shop.tab = id.trim_suffix("2") if not id.begins_with("mejoras") else "puesto"
		main.shop.open(main.career)
		if id == "rolas2":               # una sonando y dos ya oídas: para una alcanza, para la otra no
			root.get_node("Sfx").taste("fuego_en_el_asfalto")
			root.get_node("Sfx")._taste_left = 5.0
			for song: String in ["sabor_del_comal", "fiesta_en_la_esquina"]:
				main.shop._liked = song
				main.shop._say_song(song)
			main.shop._say_song("fuego_en_el_asfalto")
		if id == "equipo2":              # a medio camino: flechas de los dos lados
			main.shop._at = 700
		return
	if id.begins_with("camino") or id.begins_with("candado"):      # el camino, y el día cerrado: falta dinero, faltan estrellas o ya le alcanza
		_clear()
		main.hud.visible = false
		main.result.visible = false
		main.career = Career.new()
		main.career.day = 13 if id.begins_with("camino") else 7
		main.career.free_until = 1
		main.career.stars.assign([3, 3, 2, 2, 1, 1, 2, 1, 1, 2, 1, 1] if id.begins_with("camino") else ([1, 1, 1, 2, 1, 1] if id == "candado2" else [2, 2, 1, 2, 1, 1]))
		main.career.best.assign(main.career.stars.map(func(n: int) -> int: return n * 300))
		main.career.upgrades.assign(["hielera", "machete_carbono", "cartulina"] + (["trompo", "tercer_plato"] if id.begins_with("camino") else (["trompo"] if id == "candado2" else [])))
		main.career.money = 980.0 if id == "candado3" else 420.0
		main.shop.tab = "camino"
		main.shop.open(main.career)
		if id == "camino2":
			main.shop._focus = "etapa_10"
			main.shop._show_places.call_deferred()
		return
	if id.begins_with("final"):
		_clear()
		main.hud.visible = false
		main.result.visible = false
		main.career = Career.new()
		main.career.day = 61
		main.career.upgrades = Showcase.everything()
		main.career.stars.assign(range(60).map(func(i: int) -> int: return 1 + i * 7 % 3))
		main.career.best_combo = 5
		main.career.fame = 88.0
		main._show_ending()
		main.ending._t = 4.0 if id == "final" else 10.0
		main.cinema.set_process(false)
		return
	if id.begins_with("ropa"):           # ropa: probándose un mandil · ropa2: sombreros, ya bien vestido
		_clear()
		main.estreno.visible = false
		main.hud.visible = false
		main.career = Career.new()
		main.career.day = 9
		main.career.money = 1840.0
		main.career.upgrades.assign(["hielera", "cartulina"])
		main.career.stars.assign([3, 3, 2, 3, 2, 1, 2, 1])
		main.career.best.assign([0, 0, 0, 0, 0, 0, 0, 0])
		main.career.closet.assign(["mandil_limpio", "camisa_verde", "pantalon_mezclilla", "cabeza_gorra", "mandil_paisa", "camisa_cuadros"])
		if id == "ropa2":
			for g: String in ["mandil_paisa", "camisa_cuadros", "pantalon_mezclilla", "cabeza_gorra"]:
				main.career.wear(g)
		main.shop.tab = "taquero"
		main.shop.piece = "cabeza" if id == "ropa2" else "mandil"
		main.shop.open(main.career)
		if id == "ropa":
			main.shop._show_piece("mandil")
			main.shop._try_on("mandil_cuadros")
		return
	if id.begins_with("estreno"):        # estreno_cartulina_2: recién comprado, de cerca
		_clear()
		main.hud.visible = false
		main.shift = null
		var id_n := id.trim_prefix("estreno_").rsplit("_", true, 1)
		main.career = Career.new()
		for _i in int(id_n[1]):
			main.career.upgrades.append(id_n[0])
		main._unveil(id_n[0])
		main.estreno.set_process(false)
		main.estreno._t = 1.4
		main.estreno._place()
		return
	if id in ["visita", "visita1"]:      # con todo, y con el puesto recién abierto
		_clear()
		main.hud.visible = false
		main.career.upgrades.assign(Showcase.everything(4) if id == "visita" else ([] as Array[String]))
		main._tour()
		main.cinema.set_process(false)
		return
	if id.begins_with("compra"):         # la lección de compra: antes y después
		_clear()
		if id == "compra" or main.shop._teach == null:
			main.hud.visible = false
			main.career = Career.new()
			main.career.money = 100.0
			main.shop.open(main.career, 22)
		if id == "compra2":
			main.shop._buy("hielera")
			for n in main.shop.get_parent().get_children():
				if n is Juice:
					n.clear()
		main.shop._teach._t = 0.3
		return
	if main.result.visible:              # de la cuenta se regresa a los ojos del taquero
		main.result.visible = false
		main._back_to_counter()
	if id.begins_with("toma"):          # toma0, toma1… : la pantalla de inicio en cada escena
		if not main.title.visible:
			main._open_title()
		main.title._t = 3.0
		main.cinema.start(int(id.trim_prefix("toma")), 0.5)
		main.cinema.set_process(false)
		return
	if id == "regreso":                  # de comprar algo, a la tienda y de ahí al inicio: el puesto sigue lleno
		_clear()
		main.career.day = 7
		main.career.money = 1272.0
		main._open_shop()
		main._unveil("hielera")
		main.estreno.visible = false
		main.shop.back.emit()
		main.title._t = 3.0
		main.cinema.start(0, 0.5)
		main.cinema.set_process(false)
		return
	if id == "inicio":                   # con partida empezada salen todas las cartulinas
		main.career.day = 4
		main.career.money = 1250.0
		main._open_title()
		main.title._t = 3.0
		main.cinema.start(1, 0.8)
		main.cinema.set_process(false)
		return
	if id == "opciones":
		main.career.day = 4
		main._open_title()
		main.title._t = 3.0
		main.options.open(true, false, false)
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
			main.view.seat_all()
		elif id == "tutorial2":
			main.hud.juice.clear()
			p.kitchen.drop_meat("suadero")
			for i in 120:
				p.tick(0.05)
		return
	if id.begins_with("puesto"):              # puesto1…puesto5: todo comprado hasta ese nivel
		main.shift = null
	if main.shift == null or main.shift is Practice:
		if id == "chico":                      # el puesto como empieza
			main._start_shift(1)
			for _i in 2:
				main.shift.spawn_customer()
			main.view.seat_all()
			_clear()
			main.hud.juice.clear()
			return
		main.career.upgrades.assign(Career.STATIONS + (["tercer_plato"] as Array[String]))
		if id.begins_with("puesto"):
			main.career.upgrades.assign(Showcase.everything(int(id.trim_prefix("puesto"))))
		main._start_shift(6)
		Showcase.fill(main.shift)
		main.hud.juice.clear()
		main.shift.streak = 5
		main.shift.fame = 41.0
		main.shift.judged = 47
		main.shift.green = 38.5
		main.shift.taco_sales = 611
		main.shift.drink_sales = 360
		main.shift.costs.merge({"carne": 214.0, "tortillas": 24.0, "verdura": 41.0, "refrescos": 200.0, "gas": 30.0, "platos": 24.0}, true)
		main.shift.stars = 1
		main.shift.party = 0.6
		main.shift.tips = 186
		main.hud.score.shown = 624.0
		for c in main.shift.customers:
			c.heard_ago = c.seat * 1.4
		main.view.seat_all()
	_clear()
	if id.begins_with("nivel_"):              # el mismo turno en cada nivel de gráficos
		Calidad.apply(id.trim_prefix("nivel_"), 60, main.view)
		return
	var s: Shift = main.shift
	var j: Juice = main.hud.juice
	match id:
		"dia":
			j.shout("Día 6", "Salida del antro  ·  gana $400")
			_advance(j, 0.5)
		"arrastre":
			var p: MeatPiece = s.kitchen.pieces[1]
			var g := {"kind": "piece", "piece": p, "start": main.view.screen(Layout.pot_slot(p.slot)), "last": Vector2(1010, 400), "t0": 0.0, "out": true, "phase_cook": p.cook}
			main.touch._fingers[0] = g
			main.view.held = p
			main.view.held_pos = main.view.touch_to_counter(g["last"]) + Vector3(0, 0.10, -0.03)
		"cobro":
			j.clear()
			main.touch.cancel_all()
			s.paid.emit(s.customers[1], 97, 48.0)
			s.tipped.emit(s.customers[1], 58, ["volada", "punto"])
			_advance(j, 0.42)
		"punto":                               # recién sacadas: una en verde y otra en amarillo
			j.clear()
			for t: Array in [[true, Punto.VERDE, 1], [false, Punto.AMARILLO, 1], [true, Punto.ROJO, 0]]:
				s.kitchen.judged.emit(t[0], t[1], t[2])
			_advance(j, 0.35)
		"perfecto":                            # la franja, con una tortilla justo ahí y un letrero de perfecto
			j.clear()
			s.kitchen.perfect = 0.38
			var w := s.kitchen.tortilla_window()
			for i in s.kitchen.comal.size():
				s.kitchen.comal[i].t = lerpf(w.x, w.y, [0.49, 0.3, 0.6, 0.1, 0.85, 0.49][i])
			for i in s.kitchen.pieces.size():
				var m := s.kitchen.pieces[i].window()
				s.kitchen.pieces[i].cook = lerpf(m.x, m.y, [0.49, 0.25, 0.65, 0.9, 0.49][i % 5])
			s.kitchen.judged.emit(true, Punto.PERFECTO, 1)
			_advance(j, 0.35)
		"etapa":
			j.clear()
			j.shout(Db.stages[2]["nombre"], Db.stages[2]["reto"], Ui.ROSA, 104, 4.2)
			_advance(j, 0.6)
		"fama":
			j.clear()
			s.fame_changed.emit(1.4, 1)
			_advance(j, 0.4)
		"combo":
			j.clear()
			s.combo_changed.emit(3, true)
			_advance(j, 0.3)
		"fiesta":
			j.clear()
			s.start_party()
			main.view.bulb.light_color = Color(1.0, 0.45, 0.6)
			_advance(j, 1.0)
		"letrero":                       # la frase larga del compadre en plena Fiesta, con la cuenta en miles
			j.clear()
			s.start_party()
			s.taco_sales = 12480
			_advance(j, 1.0)
			main.hud._think = 99.0
			main.hud._hint_left = 0.0
			main.hud._steps.assign([{"kind": "tap", "at": Layout.comal_slot(0), "to": null, "text": "Campechano: suadero y longaniza por igual. Echa suadero."}])
		"banda", "banda2", "gentio":
			j.clear()
			s.kitchen.gas_on = true
			s.event = ""
			s.start_rush()
			for i in 30:
				main.view._process(0.1)
			_advance(j, 0.35 if id == "banda" else 3.0)
			main.hud._process(0.02)
			main.hud.visible = id != "gentio"
		"evento", "evento2", "lluvia", "tecayeron":      # la primera camioneta, a medio guardar, la lona y si te cayeron
			j.clear()
			s.party_left = 0.0
			j.party = false
			s.event = ""
			s.kitchen.gas_on = true
			s.start_event("lluvia" if id == "lluvia" else "inspector")
			if id in ["evento2", "lluvia"]:
				main.hud._event.waiting = false
				s.event_left *= 0.45
				for i in 5 if id == "evento2" else 1:
					s.event_action()
			if id == "tecayeron":
				s._resolve_event(false)
				s.busy = 3.0
			for i in 12:
				main.hud._event._process(0.04)
		"gas":
			j.clear()
			s.event = ""
			s.start_event("gas")
			s.event_action()
			for i in 12:
				main.hud._event._process(0.04)
		"regada":
			j.clear()
			s.charged.emit(0.67, "Tortilla quemada")
			_advance(j, 0.3)
		"quemada":
			s.kitchen.comal[0].t = 30.0
			s.kitchen.comal[2].t = s.kitchen.tortilla_burn - 1.5
			s.kitchen.comal[3].t = s.kitchen.tortilla_burn - 2.5
		"destapada":
			s.kitchen.vaporera.open = true
			main.view._lid(s.kitchen, 1.0)
		"corte", "corte2", "corte0", "cuentas", "corte_candado", "corte_final":
			s.served = 47
			s.parties = 2
			s.best_combo = 4
			s.spoiled = 38.0
			s.drinks_sold = 8
			main.career.money = 300.0
			main.career.fame = 33.0
			if id == "corte0":
				s.taco_sales = 390
				s.served = 30
				s.tips = 0
				s.stars = 0
			if id == "corte2":
				main.career.closet.assign(Db.outfits.keys())
				main.career.worn = {"mandil": "mandil_paisa", "camisa": "camisa_cuadros", "pantalon": "pantalon_vestir", "cabeza": "cabeza_palma"}
				main.view.furnish(main.career)
			if id == "corte_candado":
				main.career.day = 6
				main.career.free_until = 1
				main.career.stars.assign([1, 1, 1, 1, 1])
				main.career.best.assign([300, 300, 300, 300, 300])
				main.career.upgrades.assign(["trompo"])
				s.level["dia"] = 6
			if id == "corte_final":
				main.career.day = 60
				main.career.upgrades = Showcase.everything()
				main.career.stars.assign(range(59).map(func(_i: int) -> int: return 2))
				main.career.best.assign(range(59).map(func(_i: int) -> int: return 900))
				s.level["dia"] = 60
			main._close_shift()
			main.result._t = {"corte": 1.0, "corte_candado": 3.6, "corte_final": 3.6, "corte2": 3.6, "corte0": 3.6, "cuentas": 3.6}[id]
			if id == "cuentas":
				main.result._toggle_books()
			for i in 20:
				main.result._process(0.02)

func _advance(j: Juice, sec: float) -> void:
	for i in int(sec / 0.02):
		j._process(0.02)
