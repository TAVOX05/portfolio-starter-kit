extends SceneTree
## Presupuesto gráfico de cada toma del inicio y del turno lleno. Falla si alguna se pasa.
## El límite es para la escena 3D con sus sombras; la interfaz 2D se cuenta aparte.
## Se mide con todo comprado, el traje más caro y, al final, la banda encima.
##   godot --path . --rendering-method mobile --resolution 1600x720 -s tests/budget.gd [-- tomas|turno]
const MAX_DRAWS := 120
const MAX_TRIS := 300000
const MAX_TEX := 120
var main: Node
var _i := -1
var _wait := 0
var _bad := false
var _only := ""

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_only = OS.get_cmdline_user_args()[0]
	(load("res://ui/loading_screen.gd") as GDScript).set("plain", true)
	root.get_node("Ajustes").idioma = "es"      # si no, sale la pantalla de escoger idioma
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		root.scaling_3d_scale = 0.25                  # detrás de la cortina no se mide nada: que pase rápido
		if main._frame < 14:
			main._calm = 0.0
		return false
	for r in root.find_children("*", "Ritmo", true, false):
		r.set_process(false)
	if _i < 0:
		main.career.upgrades = Showcase.everything()
		for id: String in Db.outfits:
			main.career.closet.append(id)
			main.career.wear(id)
		main.view.furnish(main.career)
		if _only == "turno":
			_i = Cinema.SHOTS.size() - 1
		Calidad.apply("maximo", 60, main.view)        # se mide el nivel más pesado que sale por omisión
	root.scaling_3d_scale = 1.0
	_wait += 1
	if _i >= 0 and _wait < 5 and not (_only == "turno" and _i < Cinema.SHOTS.size()):
		return false
	if _i >= (Cinema.SHOTS.size() if _only == "turno" else 0):
		var rs := RenderingServer
		var vp := root.get_viewport_rid()
		var count := func(kind: int, what: int) -> int: return rs.viewport_get_render_info(vp, kind, what)
		var calls := rs.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
		var prims := rs.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
		var scene: int = count.call(rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, calls)
		var shadow: int = count.call(rs.VIEWPORT_RENDER_INFO_TYPE_SHADOW, calls)
		var canvas: int = count.call(rs.VIEWPORT_RENDER_INFO_TYPE_CANVAS, calls)
		var draws := scene + shadow
		var tris: int = count.call(rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, prims) + count.call(rs.VIEWPORT_RENDER_INFO_TYPE_SHADOW, prims)
		var tex := rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576
		var over := draws > MAX_DRAWS or tris > MAX_TRIS or tex > MAX_TEX
		_bad = _bad or over
		print("PRESUPUESTO %s: %d dibujos (%d de sombra) + %d de interfaz, %d triángulos, %d MB%s" % ["toma %d" % _i if _i < Cinema.SHOTS.size() else ["turno", "cambio de gente", "la banda", "fin del día"][_i - Cinema.SHOTS.size()], draws, shadow, canvas, tris, tex, "  << SE PASA" if over else ""])
	_i += 1
	_wait = 0
	if _only == "tomas" and _i == Cinema.SHOTS.size():
		_i = 99
	if _i < Cinema.SHOTS.size():
		main.cinema.start(_i, 0.5)
		main.cinema.set_process(false)
		return false
	if _i == Cinema.SHOTS.size():
		main._close_title()
		main._start_shift(6)
		Showcase.fill(main.shift)
		main.view.seat_all()
		main.running = false
		return false
	if _i == Cinema.SHOTS.size() + 1:        # dos se van mientras llegan otros dos
		var who: Array = main.shift.customers.duplicate()
		for k in 2:
			main.view._on_left(who[k], k == 0)
			main.view._on_arrived(who[k])
		for n in main.view.get_children():
			if n is Person and n.mode == Person.Mode.WALK:
				n._s = 1.6
		return false
	if _i == Cinema.SHOTS.size() + 2:
		main.shift.start_rush()
		for _k in 60:
			main.view._process(0.1)
			for n in main.view.get_children():
				if n is Person and n.is_processing():
					n._process(0.1)
		return false
	if _i == Cinema.SHOTS.size() + 3:
		main._close_shift()
		return false
	print("presupuesto: ", "SE PASA" if _bad else "todo bien")
	OS.kill(OS.get_process_id())
	return true
