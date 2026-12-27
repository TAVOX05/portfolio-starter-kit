extends SceneTree
## Mide la carga de verdad: cuánto se detiene la imagen y cuánto se queda quieta la barra. No falla
## nunca, solo informa; con XDG_DATA_HOME en una carpeta vacía es como recién instalado.
##   [UMBRAL=60] godot [--headless] --path . -s tests/tirones.gd
var _last := 0
var _t0 := 0
var _rows := []
var _scr: Script
func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")
	_t0 = Time.get_ticks_usec(); _last = _t0
func _process(_dt: float) -> bool:
	if _scr == null:
		_scr = load("res://ui/loading_screen.gd")
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var m := root.get_node_or_null("Main")
	var bar: float = _scr.get("shown")
	_rows.append([ms, (now - _t0) / 1000.0, bar, m != null, m != null and m.curtain.leaving()])
	if m != null and not m.curtain.visible or now - _t0 > 90e6:
		var lim := float(OS.get_environment("UMBRAL")) if OS.has_environment("UMBRAL") else 60.0
		var still := 0.0
		var since := 0.0
		var worst := [0.0, 0.0]
		for i in _rows.size():
			var r: Array = _rows[i]
			if r[0] > lim:
				print("TIRON %6.0f ms en t=%6.0f barra=%.2f main=%s sale=%s" % r)
			if i > 0 and int(r[2] * 100.0) != int(_rows[i - 1][2] * 100.0) or r[4]:
				still = 0.0
				since = r[1]
			else:
				still = r[1] - since
				if still > worst[0]: worst = [still, r[2]]
		print("TOTAL %.0f ms, %d cuadros, el peor %.0f ms; la barra quieta hasta %.0f ms en %.2f" % [(now - _t0) / 1000.0, _rows.size(), _rows.map(func(r: Array) -> float: return r[0]).max(), worst[0], worst[1]])
		OS.kill(OS.get_process_id())
	return false
