extends SceneTree
## Captura de pantalla de una escena de cocina preparada y mide el presupuesto gráfico.
##   godot --path . --rendering-method mobile --resolution 1600x720 -s tests/capture.gd -- salida.png [dia]
var _frames := 0
var _calm := 0
var _last_spec := -1
var _view: PuestoView
var _shift: Shift
var _out := "captura.png"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_shift = Showcase.make_shift()
	_setup.call_deferred()

func _setup() -> void:
	_view = (load("res://scenes/puesto.tscn") as PackedScene).instantiate()
	root.add_child(_view)
	_view.bind(_shift)
	Showcase.fill(_shift)
	for c in _shift.customers:
		(_view._seats[c] as Node3D).position = Vector3(Layout.SEATS[c.seat], 0, Layout.SEAT_Z)

func _process(_dt: float) -> bool:
	_frames += 1
	# Hay que esperar a los pipelines especializados: mientras compilan, el ubershader
	# de respaldo pinta casi todo negro en Vulkan por software. El contador sube al pedir
	# la compilación, no al terminarla: por eso además hay una espera fija.
	var spec := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
	_calm = _calm + 1 if spec == _last_spec and spec > 0 else 0
	_last_spec = spec
	if _calm < 14 or Time.get_ticks_msec() < 80000:
		return false
	var img := root.get_texture().get_image()
	img.save_png(_out)
	var rs := RenderingServer
	print("PRESUPUESTO draw_calls=%d objetos=%d primitivas=%d vram_tex=%.1fMB vram_total=%.1fMB" % [
		rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	OS.kill(OS.get_process_id())   # llvmpipe se atora al cerrar con hilos de compilación vivos
	return true
