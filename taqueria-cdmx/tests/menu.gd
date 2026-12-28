extends "res://tests/touch.gd"
## Inicio, música, mejoras, pausa y regreso al inicio, todo con toques.
##   godot --headless --fixed-fps 60 --path . -s tests/menu.gd
var _step := 0
var _had := 0.0
var _clock_at := 0.0
var _turns := 0
var _was := 0
var _song := ""
var _shouted := 0.0

func _process(dt: float) -> bool:
	_t += dt
	if _t > 130.0:
		return _bad("se atoró en el paso %d" % _step)
	if not _q.is_empty():
		_wait += dt
		if _wait >= float(_q[0][0]):
			_wait = 0.0
			var g: Array = _q.pop_front()
			_send(g[1], g[2])
		return false
	_wait += dt
	if _wait < 0.5:
		return false
	_wait = 0.0
	var sfx: Node = root.get_node("Sfx")
	match _step:
		0:
			if main.title.visible and not main.curtain.visible and sfx._music.playing:
				if main.view.get_viewport().get_camera_3d() != main.cinema or not main.view._crew.visible:
					return _bad("el inicio no trae sus tomas ni su taquero")
				var heard := {}
				for i in Db.songs.size():      # las rolas que son tuyas van en rueda
					heard[sfx.song_title()] = true
					sfx._music.finished.emit()
				if heard.size() != 2 or not sfx._music.playing:
					return _bad("las canciones no rotan: %s" % str(heard.keys()))
				var had: Array = sfx.playlist.duplicate()
				sfx.playlist.assign(Db.songs.keys())
				var order := []
				for i in Db.songs.size() * 8:      # con todas compradas: en desorden y sin repetir dos seguidas
					sfx._music.finished.emit()
					order.append(sfx.song())
					if i > 0 and order[i] == order[i - 1]:
						return _bad("se repite la misma rola dos veces seguidas")
				var n := Db.songs.size()
				if range(1, 8).all(func(r: int) -> bool: return order.slice(r * n, r * n + n) == order.slice(0, n)):
					return _bad("las rolas siempre van en el mismo orden")
				if Db.songs.keys().any(func(x: String) -> bool: return order.count(x) < 4):
					return _bad("hay rolas que casi no suenan: %s" % str(order))
				sfx.playlist.assign(had)
				if press("Suena: "):
					_step = 1
		1:
			if sfx._music.playing or sfx.music_on:
				return _bad("la música no se apaga")
			press("Música apagada")
			_step = 2
		2:
			if not sfx._music.playing:
				return _bad("la música no regresa")
			press("¡Pásele!")
			_step = 3
		3:                       # la primera vez: un toque y ya está jugando con quien le enseña
			if not main.running or not main.shift is Practice:
				return _bad("el primer toque no abre el puesto")
			if main.shift.customers.is_empty():
				return false
			main.shift.taco_sales = 40
			if not main.hud._lesson.visible or main.shift.tasks.size() < 6:
				return _bad("el tutorial no dice qué se va a aprender")
			press("Saltar tutorial")
			_step = 5
		5:
			if main.running and main.shift.time > 3.0:
				if not sfx._music.playing or sfx._song not in sfx.playlist:
					return _bad("no suena la rola del turno")
				if main.view.get_viewport().get_camera_3d() != main.view.camera or main.view._crew.visible:
					return _bad("la cámara del inicio se quedó en el turno")
				_had = main.career.money
				main.hud._on_party(true)
				if not sfx._shout.playing or sfx._music.volume_db > sfx.MUSIC_DB + 1.0:
					return _bad("la Fiesta no empieza con el grito, o la música lo tapa")
				tap((main.hud.get_node("Pausa") as Control).get_global_rect().get_center())
				_step = 6
		6:
			if not paused or not main._pause.visible:
				return _bad("el botón no pausa")
			if not OS.low_processor_usage_mode or main.saver.awake or not RenderingServer.render_loop_enabled:
				return _bad("en la pausa no se cuida la pila, o se congeló antes de salir el letrero")
			_clock_at = main.shift.time
			_shouted = sfx._after.get_total_elapsed_time()
			_step = 7
		7:
			if main.shift.time != _clock_at or not sfx._music.playing:
				return _bad("en pausa corre el reloj o se calla la música")
			press("Opciones")
			_step = 80
		80:
			if not main.options.visible or main._pause.visible or main.options._restart.visible:
				return _bad("en la pausa no salen las opciones como deben")
			pick("ayuda_false")
			_step = 81
		81:
			if main.career.help:
				return _bad("la ayuda no se apaga")
			press("Listo")
			_step = 8
		8:
			if main.options.visible or not main._pause.visible or not paused:
				return _bad("al cerrar las opciones no regresa a la pausa")
			press("Seguir vendiendo")
			_step = 9
		9:
			if paused or main.shift.time <= _clock_at:
				return _bad("no se reanuda")
			if OS.low_processor_usage_mode or not RenderingServer.render_loop_enabled or not main.saver.awake or root.disable_3d:
				return _bad("se quedó ahorrando pila en pleno turno")
			if _shouted > 1.5 or sfx._after.get_total_elapsed_time() > _shouted + 1.5:
				return _bad("el grito de la Fiesta siguió corriendo en la pausa")
			_step = 90
		90:                      # se acaba el grito, sube la música, y al terminar la Fiesta baja
			if main.shift.time - _clock_at < 6.0:
				return false
			if absf(sfx._music.volume_db - sfx._trim() - sfx.MUSIC_DB - 8.0) > 0.5:
				return _bad("después del grito no sube la música")
			main.hud._on_party(false)
			sfx.party(true)
			sfx.stop_ambience()
			if sfx._shout.playing or sfx._after.is_valid():
				return _bad("el grito se sigue oyendo al salir del puesto")
			sfx.party(false)
			_step = 91
		91:
			if absf(sfx._music.volume_db - sfx._trim() - sfx.MUSIC_DB) > 0.5:
				return _bad("la música no regresa a su volumen al acabar la Fiesta")
			main.shift.start_event("gas")
			_clock_at = main.shift.time
			_step = 20
		20:                      # el tanque se cambia con tres toques en el letrero
			if main.shift.event == "gas":
				if main.shift.time - _clock_at > 4.0:
					return _bad("el tanque no se deja cambiar")
				tap(main.hud._event.button().get_center())
				return false
			if not main.shift.kitchen.gas_on or main.hud._event.visible or main.shift.gas_steps != 3:
				return _bad("el tanque quedó a medias")
			main.shift.start_event("inspector")
			_clock_at = main.shift.time
			_turns = 0
			_step = 21
		21:                      # la primera camioneta: el turno espera, y cualquier parte de la pantalla sirve
			if main.shift.event == "inspector":
				if _turns == 0 and (main.shift.time != _clock_at or not main.hud.is_waiting()):
					return _bad("la primera camioneta no espera a que entiendas")
				_turns += 1
				if _turns > 6:
					return _bad("la camioneta no se quita tocando: van %d" % main.shift.event_progress)
				for at: Vector2 in [Vector2(260, 420), Vector2(1380, 560)]:
					tap(at)
				return false
			if main.shift.busy > 0.0 or main.hud.is_waiting() or main.shift.prizes <= 0 or not main.shift.kitchen.pieces.is_empty():
				return _bad("la camioneta no se libró, o los toques también movieron la cocina")
			main.shift.start_event("inspector")
			_clock_at = main.shift.time
			_step = 22
		22:                      # la segunda ya no espera, y la pausa se alcanza debajo del letrero
			if main.hud.is_waiting() or main.shift.time <= _clock_at:
				return _bad("la segunda camioneta también detiene el turno")
			if main.hud._coach.visible:
				return _bad("con la camioneta encima el compadre pide otra cosa")
			main.shift.kitchen.drop_meat("suadero")
			tap((main.hud.get_node("Pausa") as Control).get_global_rect().get_center())
			_step = 10
		10:
			press("Salir al inicio")
			_step = 11
		11:
			if paused or main.running or not main.title.visible or main.hud.visible:
				return _bad("no regresa al inicio")
			if _had != 40.0 or main.career.money != _had or main.career.help:
				return _bad("se perdió el dinero o el ajuste: %d" % main.career.money)
			press("Opciones")
			_step = 110
		110:                     # cada nivel de gráficos cambia algo de verdad y queda guardado
			if not main.options.visible:
				return _bad("no abre Opciones en el inicio")
			var seen := {}
			for id: String in Calidad.available():
				main.options._choose("calidad", id)
				seen["%s %s %s" % [main.get_viewport().msaa_3d, main.view.bulb.shadow_enabled, PuestoView.detail]] = true
			if seen.size() < 3:
				return _bad("los niveles de gráficos no cambian nada: %s" % str(seen.keys()))
			pick("calidad_minimo")
			_step = 111
		111:
			var cfg := ConfigFile.new()
			cfg.load("user://ajustes.cfg")
			if cfg.get_value("video", "calidad", "") != "minimo" or main.view.bulb.shadow_enabled:
				return _bad("el nivel de gráficos no se guarda")
			pick("fps_30")
			_step = 112
		112:
			if Engine.max_fps != 30:
				return _bad("no cambian los cuadros por segundo")
			main.options._choose("fps", 60)
			pick("efectos_no")
			_step = 113
		113:
			if root.get_node("Ajustes").efectos != "no":
				return _bad("los sonidos no se apagan")
			main.options._choose("efectos", "normal")
			main.options._choose("calidad", "auto")
			main.career.day = 4
			main.options.open(true, false, false)
			_step = 114
		114:
			press("Empezar de cero")
			_step = 115
		115:
			if main.career.day != 4 or not press("¿Seguro?"):
				return _bad("empezar de cero no pregunta antes")
			_step = 116
		116:
			if main.career.day == 1 and main.languages.visible:      # primero pregunta el idioma
				if main.languages._t > 1.5 and main.languages._out < 0.0:
					tap(main.languages._star.get_global_rect().get_center())
				return false
			if main.career.day != 1 or not main.title.visible or main.options.visible:
				return _bad("no empieza de cero")
			press("¡Pásele!")
			_step = 117
		117:                     # de cero es de cero: otra vez el tutorial
			if not main.shift is Practice:
				return _bad("al empezar de cero no sale el tutorial")
			if main.shift.customers.is_empty():
				return false
			main._quit_to_title()
			main.career.learn("tutorial")
			main.career.day = 3
			main.career.stars.assign([3, 1])
			main.career.best.assign([2000, 600])
			_step = 118
		118:
			press("¡Pásele!")
			_step = 12
		12:                      # quien ya jugó llega a las mejoras y puede repetir un día
			if not main.shop.visible:
				return _bad("no salen las mejoras")
			if not OS.low_processor_usage_mode or not root.disable_3d or main.view.can_process() or main.saver.awake:
				return _bad("detrás de la tienda se sigue dibujando el puesto")
			main.career.money = 350.0
			press("Equipo")
			_step = 120
		120:                     # se nota que hay más tarjetas y la flecha lleva hasta la última
			var c: Carousel = main.shop._cards
			if not (c._arrows[1] as Button).visible or (c._arrows[-1] as Button).visible or c.hidden(1) + 5 != c.row.get_child_count():
				return _bad("no se nota que hay más mejoras a la derecha")
			var from := (c.row.get_child(3) as Control).get_global_rect()
			drag([Vector2(from.get_center().x, from.end.y - 40.0), Vector2(from.get_center().x - 700.0, from.end.y - 40.0)])
			_step = 123
		123:                     # también con el dedo, aunque caiga encima de un precio
			var c: Carousel = main.shop._cards
			if c.at < 400 or main.career.money != 350.0:
				return _bad("las tarjetas no se arrastran: %d" % c.at)
			c.at = 0
			_turns = 0
			_step = 121
		121:
			var c: Carousel = main.shop._cards
			if c.hidden(1) > 0:
				_turns += 1
				if _turns > 4:
					return _bad("la flecha no llega a la última mejora")
				tap((c._arrows[1] as Button).get_global_rect().get_center())
				return false
			var last := (c.row.get_child(-1) as Control).get_global_rect()
			if last.end.x > main.shop.size.x - 90.0 or not (c._arrows[-1] as Button).visible:
				return _bad("la última mejora queda en la orilla")
			_was = c.at
			press("2\n")                 # escoger un día rehace la pantalla, igual que comprar
			_step = 122
		122:
			var c: Carousel = main.shop._cards
			if c.at != _was:
				return _bad("la pantalla rehecha regresa el carrusel: %d y no %d" % [c.at, _was])
			c.at = 0
			press("Rolas")
			_step = 129
		129:
			var c: Carousel = main.shop._cards
			if c.row.get_child_count() == 7:      # las siete canciones no caben: se avisa; con tres, ya no
				if not (c._arrows[1] as Button).visible:
					return _bad("no avisa que hay más canciones")
				for i in range(6, 2, -1):
					c.row.get_child(i).free()
				return false
			if c.row.get_child_count() != 3:
				return _bad("en la tienda hay %d canciones y no siete" % c.row.get_child_count())
			if (c._arrows[1] as Button).visible:
				return _bad("sale la flecha cuando ya se ven todas")
			_step = 130
		130:                     # de la que no es tuya se oye un pedacito, y la tuya espera callada
			_song = sfx.song()
			tap((main.shop.find_child("oye_sabor_del_comal", true, false) as Control).get_global_rect().get_center())
			_clock_at = _t
			_step = 131
		131:
			if sfx.tasting() == "sabor_del_comal":
				if not sfx._taste.playing or not sfx._music.stream_paused or sfx.song() != _song or main.career.money != 350.0 or "sabor_del_comal" in sfx.playlist:
					return _bad("la muestra no suena sola, o se volvió tuya")
				if _t - _clock_at > sfx.TASTE + 1.5:
					return _bad("la muestra no se acaba: pone toda la canción")
				return false
			if _t - _clock_at < sfx.TASTE - 1.0:
				return _bad("la muestra se cortó antes de tiempo")
			if sfx._taste.playing or not sfx._music.playing or sfx.song() != _song:
				return _bad("después de la muestra no regresa tu canción")
			if (main.shop.find_child("frase_sabor_del_comal", true, false) as Label).text != "¿Te gustó? Te faltan $550 para que sea tuya.":
				return _bad("al acabar la muestra no se antoja comprarla")
			tap((main.shop.find_child("oye_fiesta_en_la_esquina", true, false) as Control).get_global_rect().get_center())
			_step = 132
		132:                     # comprarla a media muestra: ahora sí, completa
			if sfx.tasting() != "fiesta_en_la_esquina" or not press("$300"):
				return _bad("no se vende la canción")
			_step = 133
		133:
			if main.career.money != 50.0 or sfx.playlist.size() != 3 or sfx.song() != "fiesta_en_la_esquina" or sfx.tasting() != "" or not sfx._music.playing:
				return _bad("la canción no se compró bien")
			tap((main.shop.find_child("oye_sabor_del_comal", true, false) as Control).get_global_rect().get_center())
			_step = 135
		135:
			if sfx.tasting() != "sabor_del_comal" or not press("Insumos"):
				return _bad("no abre la tabla de insumos")
			_step = 136
		136:
			if sfx.tasting() != "" or not sfx._music.playing or sfx.song() != "fiesta_en_la_esquina":
				return _bad("la muestra se quedó sonando fuera de las canciones")
			_step = 134
		134:
			if main.shop.find_children("*", "GridContainer", true, false).size() != 2:
				return _bad("no salen las tablas de insumos")
			if not press("2\n"):
				return _bad("no deja escoger el día")
			main.career.money = 1100.0
			press("Equipo")
			_step = 140
		140:                     # el letrero se compra y se enseña ya puesto, antes de volver a la tienda
			tap((main.shop.find_child("compra_cartulina", true, false) as Control).get_global_rect().get_center())
			_step = 141
		141:
			var cam: Camera3D = main.view.get_viewport().get_camera_3d()
			if root.disable_3d or OS.low_processor_usage_mode or not main.view.can_process():
				return _bad("lo comprado se enseña sin puesto")
			if main.shop.visible or not main.estreno.visible or cam != main.estreno._cam or main.view._gear._now.get("cartulina", 0) != 1:
				return _bad("no se ve en el puesto lo que se acaba de comprar")
			if main.estreno._t < 1.0:
				return false
			var spot := Equipo.box("cartulina", 1).get_center()
			var at := cam.unproject_position(spot)
			if cam.is_position_behind(spot) or not Rect2(400, 60, 800, 480).has_point(at):
				return _bad("la cámara no apunta a lo comprado: %s" % at)
			tap(Vector2(800, 300))
			_step = 142
		142:
			if not main.shop.visible or main.estreno.visible or main.shop.tab != "equipo":
				return _bad("después de verlo no regresa a la tienda")
			press("Taquero")
			_step = 143
		143:                     # la ropa se prueba sin pagar
			main.shop._cards.at = 600
			_step = 144
		144:
			tap((main.shop.find_child("prueba_mandil_cuadros", true, false) as Control).get_global_rect().get_center())
			_step = 145
		145:
			var on: MeshInstance3D = main.shop._mirror._who._wear["Mandil"]
			if main.career.money != 500.0 or (on.get_surface_override_material(0) as StandardMaterial3D).albedo_texture != load("res://assets/textures/gente/ropa_mandil_cuadros.png") or main.career.wearing("mandil") != "mandil_mugroso":
				return _bad("no se puede probar la ropa")
			tap((main.shop.find_child("compra_mandil_cuadros", true, false) as Control).get_global_rect().get_center())
			_step = 146
		146:
			if main.career.money != 150.0 or main.career.wearing("mandil") != "mandil_cuadros":
				return _bad("el mandil no se compró")
			tap((main.shop.find_child("pieza_cabeza", true, false) as Control).get_global_rect().get_center())
			_step = 147
		147:
			tap((main.shop.find_child("compra_cabeza_gorra", true, false) as Control).get_global_rect().get_center())
			_step = 148
		148:
			if main.career.money != 0.0 or main.career.wearing("cabeza") != "cabeza_gorra":
				return _bad("la gorra no se compró")
			press("Ver mi\npuesto")
			_step = 149
		149:                     # la vuelta por el puesto: con su taquero ya vestido
			if main.shop.visible or not main.view._crew.visible or not (main.view._crew._wear["Cabeza_gorra"] as Node3D).visible:
				return _bad("en la vuelta no sale el taquero con su ropa")
			if main.view.shift.kitchen.piles[0].is_empty() or main.view.shift.kitchen.pieces.any(func(p: MeatPiece) -> bool: return p.meat not in main.view.shift.level["carnes"]):
				return _bad("en la vuelta pica sin carne, o con una que no vendes")
			press("Volver a la tienda")
			_step = 150
		150:
			if not main.shop.visible or main.view._crew.visible or not press("Inicio"):
				return _bad("de la vuelta no se regresa a la tienda")
			_step = 151
		151:                     # de la tienda al inicio: el puesto sigue con gente y con carne
			var there: Shift = main.view.shift
			if not main.title.visible or there.customers.size() < 4 or main.view._seats.size() < 4 or there.kitchen.piles[0].is_empty() or there.kitchen.pieces.is_empty():
				return _bad("al volver al inicio el puesto está vacío")
			press("¡Pásele!")
			_step = 152
		152:
			if not main.shop.visible or not press("2\n"):
				return _bad("del inicio no se regresa a la tienda")
			_step = 13
		13:
			if not press("Abrir día 2"):
				return _bad("no se puede repetir el día 2")
			_step = 14
		14:
			if main.running and int(main.shift.level["dia"]) == 2:
				if sfx.song() not in sfx.playlist:
					return _bad("se quedó sonando una canción que no es tuya")
				main.career.settle({"dia": 2, "total": 900, "estrellas": 2, "mejor_combo": 3})
				if main.career.day != 3 or main.career.stars_of(2) != 2 or main.career.best_of(2) != 900:
					return _bad("repetir un día movió algo más que sus estrellas")
				main._quit_to_title()
				main.career.upgrades.erase("trompo")
				main.career.free_until = 1
				main.career.day = 7
				main.career.stars.assign([3, 2, 1, 1, 1, 1])
				main.career.best.assign([1, 1, 1, 1, 1, 1])
				main.career.money = 0.0
				_step = 160
		160:                     # el día con candado: dice qué falta y ofrece repetir
			press("¡Pásele!")
			_step = 161
		161:
			if not main.shop.visible or main.shop.tab != "camino" or press("Abrir día 7") or not press("Repetir día 6"):
				return _bad("con candado se puede abrir el día 7, o no dice cómo seguir")
			_step = 162
		162:
			if not main.running or int(main.shift.level["dia"]) != 6:
				return _bad("no se repite el día 6")
			main._quit_to_title()
			main.career.money = 1000.0
			_step = 163
		163:
			press("¡Pásele!")
			_step = 164
		164:                     # ya le alcanza: el mismo botón lo compra y se abre
			if main.shop.tab != "puesto" or not press("Comprar $900"):
				return _bad("ya alcanza para el trompo y no lo ofrece")
			_step = 165
		165:
			if "trompo" not in main.career.upgrades or not main.estreno.visible:
				return _bad("el botón no compró el trompo")
			main.estreno.finish()
			_step = 166
		166:
			if not press("Abrir día 7"):
				return _bad("con trompo y estrellas no se abre el día 7")
			_step = 167
		167:
			if not main.running or int(main.shift.level["dia"]) != 7 or "etapa_1" not in main.career.learned:
				return _bad("la etapa nueva no se anuncia")
			main._quit_to_title()
			_step = 168
		168:                     # y el final: se ve y se puede seguir
			main.title.visible = false
			main.career.upgrades = Showcase.everything()
			main.career.day = 61
			main._show_ending()
			_step = 169
		169:
			if not main.ending.visible or main.ending._t < 9.0:
				return false
			if not press("Seguir vendiendo"):
				return _bad("del final no se puede salir")
			_step = 170
		170:
			if main.ending.visible or not main.shop.visible:
				return _bad("después del final no se sigue jugando")
			print("menú: todo bien")
			quit(0)
			return true
	return false

func pick(id: String) -> void:
	tap((main.options.find_child(id, true, false) as Control).get_global_rect().get_center())

func _bad(why: String) -> bool:
	printerr("FALLA: ", why)
	quit(1)
	return true
