extends "res://tests/screens.gd"
## Lo que gasta batería en cada pantalla. Sin pantalla mide el procesador, en milisegundos por cuadro; con
## pantalla cuenta cuántos cuadros se dibujan de veras y en cuántos se rehacen las sombras.
##   godot --headless --fixed-fps 60 --path . -s tests/gasto.gd [-- partes]     (partes: también cada pedazo del turno)
##   godot --path . --rendering-method mobile --fixed-fps 60 --resolution 640x288 -s tests/gasto.gd
var PLACES := ["inicio", "mejoras", "turno", "pausa", "corte2"]
var FRAMES := 240
var _drawing := DisplayServer.get_name() != "headless"
var _drawn := 0
var _shades := 0
var _scene := 0
var _at := -1
var _n := 0
var _from := 0
var _out := {}

func _initialize() -> void:
	super()
	seed(3)
	if _drawing:
		PLACES = ["turno", "pausa", "mejoras", "insumos"]
		FRAMES = 60

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		if _drawing:                     # aquí solo se cuentan cuadros: que cargue rápido
			root.scaling_3d_scale = 0.25
			main._calm = 9.0 if main._frame > 14 else 0.0
		return false
	Engine.max_fps = 0
	if _drawing:
		if root.scaling_3d_scale != 0.25:      # ponerla otra vez ya cuenta como cambio y obliga a dibujar
			root.scaling_3d_scale = 0.25
		if _at >= 0 and PLACES[_at] == "turno" or _n == 0:      # preguntar también obliga a dibujar
			_count()
	if _n == 0:
		if _at >= 0:
			_out[PLACES[_at]] = (Time.get_ticks_usec() - _from) / 1000.0 / FRAMES
			if _drawing:
				print("DIBUJA %-8s %2d de %d cuadros, sombras en %2d, %d dibujos del puesto" % [PLACES[_at], _drawn, FRAMES, _shades, _scene])
			if PLACES[_at] == "turno" and "partes" in OS.get_cmdline_user_args():
				_parts()
			main._set_paused(false)
		_at += 1
		if _at == PLACES.size():
			for k: String in _out if not _drawing else {}:
				print("GASTO %-8s %.2f ms por cuadro" % [k, _out[k]])
			quit()
			return true
		if PLACES[_at] == "pausa":
			main._set_paused(true)
		else:
			_stage(PLACES[_at])
			main.running = main.hud.visible
		_n = FRAMES + 90
	elif _n == FRAMES:
		_from = Time.get_ticks_usec()
		_drawn = Engine.get_frames_drawn()
		_shades = 0
	_n -= 1
	if _n == 0:
		_drawn = Engine.get_frames_drawn() - _drawn
	return false

func _count() -> void:
	var rs := RenderingServer
	var info := func(kind: int) -> int: return rs.viewport_get_render_info(root.get_viewport_rid(), kind, rs.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	_shades += int(info.call(rs.VIEWPORT_RENDER_INFO_TYPE_SHADOW) > 0)
	_scene = info.call(rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE)

func _time(what: String, go: Callable, times := 60) -> void:
	var a := Time.get_ticks_usec()
	for i in times:
		go.call()
	print("  parte %-22s %.3f ms" % [what, (Time.get_ticks_usec() - a) / 1000.0 / times])

func _parts() -> void:
	var v: Node3D = main.view
	var k: RefCounted = v.shift.kitchen
	_time("refresh completo", func() -> void: v._refresh(k))
	for f: String in ["_piles", "_tortillas", "_plates", "_bottles"]:
		_time(f, func() -> void:
			for id: String in v._s:
				v._s[id].begin()
			v.call(f, k))
	for f: String in ["_trays", "_bowls"]:
		_time(f, func() -> void:
			for id: String in v._s:
				v._s[id].begin()
			v.call(f))
	_time("commit", func() -> void:
		for id: String in v._s:
			v._s[id]._n = 5
			v._s[id].commit())
	_time("vista sin refresh", func() -> void: v._t = 1.0; v._process(0.0))
	for p in v.get_children():
		if "who" in p and p.visible:
			_time("persona " + p.who, func() -> void: p._process(0.001))
	_time("shift.tick", func() -> void: main.shift.tick(0.0001))
	_time("audio", func() -> void: root.get_node("Sfx").update_kitchen(k, null))
	for n: Node in [main.hud, main.hud._overlay, main.hud.score, main.hud.juice, main.hud._list, main.touch]:
		_time(String(n.get_script().get_global_name()), func() -> void: n._process(0.001))
	_time("pistas", func() -> void: load("res://ui/coach.gd").steps(main.shift))
