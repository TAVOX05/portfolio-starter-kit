extends SceneTree
## Fotografía el trompo del propio juego para el icono de la app.
##   godot --path . --rendering-method mobile --resolution 864x864 -s tests/icon.gd -- salida.png
var _view: PuestoView
func _init() -> void:
	(func() -> void:
		_view = (load("res://scenes/puesto.tscn") as PackedScene).instantiate()
		root.add_child(_view)
		var s := Showcase.make_shift()
		_view.bind(s)
		Showcase.fill(s)
		_view.camera.keep_aspect = Camera3D.KEEP_WIDTH
		_view.camera.fov = 46.0
		_view.camera.look_at_from_position(Vector3(-0.62, 1.62, 0.42), Layout.TROMPO + Vector3(0.03, 0.40, 0))).call_deferred()

func _process(_dt: float) -> bool:
	if Time.get_ticks_msec() < 32000:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
