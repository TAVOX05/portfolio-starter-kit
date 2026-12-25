extends "res://tests/touch.gd"
## Inicio, música, mercado, pausa y regreso al inicio, todo con toques.
##   godot --headless --fixed-fps 60 --path . -s tests/menu.gd
var _step := 0
var _basket_money := 0.0
var _clock_at := 0.0

func _process(dt: float) -> bool:
	_t += dt
	if _t > 90.0:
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
			if main.title.visible and sfx._music.playing:
				if main.view.get_viewport().get_camera_3d() != main.cinema or not main.view._crew.visible:
					return _bad("el inicio no trae sus tomas ni su taquero")
				var heard := {}
				for i in sfx.SONGS.size():      # las tres rolas van en rueda
					heard[sfx.song_title()] = true
					sfx._music.finished.emit()
				if heard.size() != 3 or not sfx._music.playing:
					return _bad("las canciones no rotan: %s" % str(heard.keys()))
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
		3:
			press("Ya sé, al mercado")
			_step = 4
		4:
			if press("Abrir el puesto"):
				_step = 5
		5:
			if main.running and main.shift.time > 3.0:
				if not sfx._music.playing or sfx._song != "noche_en_san_felipe":
					return _bad("no suena la rola del turno")
				if main.view.get_viewport().get_camera_3d() != main.view.camera or main.view._crew.visible:
					return _bad("la cámara del inicio se quedó en el turno")
				_basket_money = main.career.money
				tap((main.hud.get_node("Pausa") as Control).get_global_rect().get_center())
				_step = 6
		6:
			if not paused or not main._pause.visible:
				return _bad("el botón no pausa")
			_clock_at = main.shift.time
			_step = 7
		7:
			if main.shift.time != _clock_at or not sfx._music.playing:
				return _bad("en pausa corre el reloj o se calla la música")
			press("Puntos de ayuda: sí")
			_step = 8
		8:
			if main.career.help:
				return _bad("la ayuda no se apaga")
			press("Seguir vendiendo")
			_step = 9
		9:
			if paused or main.shift.time <= _clock_at:
				return _bad("no se reanuda")
			main.shift.start_event("gas")
			_clock_at = main.shift.time
			_step = 20
		20:                      # el tanque se cambia con tres toques en el letrero
			if main.shift.event == "gas":
				if main.shift.time - _clock_at > 4.0:
					return _bad("el tanque no se deja cambiar")
				tap(main.hud._event.get_global_rect().get_center())
				return false
			if not main.shift.kitchen.gas_on or main.hud._event.visible or main.shift.gas_steps != 3:
				return _bad("el tanque quedó a medias")
			main.shift.kitchen.drop_meat("suadero")
			tap((main.hud.get_node("Pausa") as Control).get_global_rect().get_center())
			_step = 10
		10:
			press("Salir al inicio")
			_step = 11
		11:
			if paused or main.running or not main.title.visible or main.hud.visible:
				return _bad("no regresa al inicio")
			if main.career.money != _basket_money or int(main.career.carry.get("suadero", 0)) < 10 or main.career.help:
				return _bad("se perdió el mandado o el ajuste: %s" % main.career.carry)
			press("¡Pásele!")
			_step = 12
		12:
			if main.market.visible or main._card.visible:
				print("menú: todo bien")
				quit(0)
				return true
	return false

func _bad(why: String) -> bool:
	printerr("FALLA: ", why)
	quit(1)
	return true
