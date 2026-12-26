extends SceneTree
## Arranque de verdad: la pantalla de carga sale primero, la barra nunca retrocede y el rótulo
## aterriza justo donde lo espera el inicio.
##   godot --headless --fixed-fps 60 --path . -s tests/boot.gd
var _t := 0.0
var _shown := -1.0
var _first := false
var _beats := {}
var _main: Node

func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))

func _process(dt: float) -> bool:
	_t += dt
	if _t > 60.0:
		return _bad("no llegó al inicio")
	var screens := root.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.has_method("leaving") and c.is_visible_in_tree())
	if _main == null:
		_main = root.get_node_or_null("Main")
		if _main == null:
			if screens.size() == 1 and not _first:
				_first = true                # hay algo en pantalla antes de cargar el juego
				screens[0]._sign.beat.connect(func(w: String) -> void: _beats[w] = int(_beats.get(w, 0)) + 1)
			return false
		if not _first:
			return _bad("el juego cargó antes de mostrar la pantalla")
		if _beats.get("letra", 0) != 5 or _beats.size() != 4:
			return _bad("la entrada del rótulo se cortó: %s" % _beats)
	var bar: float = _main.curtain.shown
	if bar < _shown:
		return _bad("la barra retrocede de %.2f a %.2f" % [_shown, bar])
	_shown = bar
	if _main.curtain.visible:
		return false
	if root.get_node_or_null("Arranque") != null:
		return _bad("se quedó la escena de arranque")
	var logo: Control = _main.title._logo
	if not _main.title.visible or not logo.is_visible_in_tree():
		return _bad("el inicio no trae su rótulo")
	var fly: Control = _main.curtain._sign
	if fly.position.distance_to(logo.position) > 0.5 or fly.size.distance_to(logo.size) > 0.5:
		return _bad("el rótulo brinca al llegar: %s y %s" % [fly.get_rect(), logo.get_rect()])
	print("arranque: todo bien, %.1f s" % _t)
	quit(0)
	return true

func _bad(why: String) -> bool:
	printerr("FALLA: ", why)
	quit(1)
	return true
