extends SceneTree
## Lo que se compra se tiene que VER: compra cada nivel de cada mejora, uno por uno, y cuenta cuántos
## pixeles cambian en la pantalla de juego con todo y letreros. Necesita dibujar (GPU o lavapipe).
##   godot --path . --rendering-method mobile --resolution 1600x720 -s tests/seen.gd [-- carpeta [bocina,tanque_respaldo]]
const MIN_PIXELS := 1500          ## como un cuadro de 39 x 39 en 1600 x 720: 4 mm de lado en un teléfono
## Se ven en su propia estación o en otra toma, no hay pieza nueva que buscar en el mostrador.
const ELSEWHERE := ["tercer_plato", "lengua"]
var main: Node
var _todo := []
var _before: Image
var _wait := 0
var _bad := 0
var _dir := ""

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_dir = OS.get_cmdline_user_args()[0]
	(load("res://ui/loading_screen.gd") as GDScript).set("plain", true)
	root.get_node("Ajustes").idioma = "es"      # si no, sale la pantalla de escoger idioma
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for id: String in Db.upgrades:
		if id not in ELSEWHERE and (OS.get_cmdline_user_args().size() < 2 or id in OS.get_cmdline_user_args()[1].split(",")):
			for n in Career.max_level(id):
				_todo.append([id, n + 1])

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		if Time.get_ticks_msec() < 50000 and not main.curtain.leaving():
			main._calm = 0.0
			main._warm = minf(main._warm, 5.0)
		return false
	if main.shift == null:
		main._close_title()
		main._start_shift(6)
		for _i in 3:
			main.shift.spawn_customer()
		main.view.seat_all()
		main.running = false
		main.hud.juice.clear()
		_dress([])
		Engine.time_scale = 0.0          # todo quieto: lo único que cambia es lo comprado
		return false
	_wait += 1
	root.scaling_3d_scale = 1.0
	if _wait < 6:
		return false
	_wait = 0
	var now := root.get_texture().get_image()
	if _before == null:
		_before = now
		_dress(_todo[0])
		return false
	var got: Array = _todo.pop_front()
	var n := _changed(_before, now)
	var ok := n >= MIN_PIXELS
	_bad += int(not ok)
	print("%s nivel %d: %d pixeles%s" % [got[0], got[1], n, "" if ok else "  << NO SE VE"])
	if _dir != "":
		now.save_png("%s/%s_%d.png" % [_dir, got[0], got[1]])
	if _todo.is_empty():
		print("se ve lo comprado: ", "todo bien" if _bad == 0 else "%d FALLAS" % _bad)
		OS.kill(OS.get_process_id())
		return true
	if _todo[0][0] == got[0]:            # el siguiente nivel se compara con el anterior
		_before = now
		_dress(_todo[0])
	else:
		_before = null
		_dress([])
	return false

func _dress(what: Array) -> void:
	var c: Career = main.shift.career
	c.upgrades.clear()
	if not what.is_empty():
		for _i in int(what[1]):
			c.upgrades.append(what[0])
	var lv := c.outfit(Db.level(6))
	main.shift.level["carnes"] = lv["carnes"]
	main.shift.level["refrescos"] = lv["refrescos"]
	main.view.furnish(c)
	main.view._stations()

static func _changed(a: Image, b: Image) -> int:
	var x := a.get_data()
	var y := b.get_data()
	var step := x.size() / (a.get_width() * a.get_height())
	var n := 0
	for i in range(0, x.size(), step):
		if absi(x[i] - y[i]) + absi(x[i + 1] - y[i + 1]) + absi(x[i + 2] - y[i + 2]) > 45:
			n += 1
	return n
