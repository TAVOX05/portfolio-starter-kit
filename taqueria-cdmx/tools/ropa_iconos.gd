extends SceneTree
## Retrata cada prenda puesta en el taquero para las tarjetas de la tienda (assets/ui/ropa).
##   godot --path . --rendering-method mobile --resolution 680x532 -s tools/ropa_iconos.gd
const CADA := {"cabeza": [1.60, 0.60], "camisa": [1.17, 0.86], "pantalon": [0.50, 1.12], "mandil": [0.99, 0.98]}     ## [altura al centro, metros de alto]

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var out := "res://assets/ui/ropa"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.transparent_bg = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.80, 0.84, 0.95)
	env.environment.ambient_light_energy = 0.62
	root.add_child(env)
	var key := OmniLight3D.new()     # foco y no luz direccional: con ella a unas prendas no les llegaba
	key.position = Vector3(1.9, 3.4, 3.6)
	key.omni_range = 12.0
	key.omni_attenuation = 0.2
	key.light_energy = 1.7
	root.add_child(key)
	var who := Person.create("taquero")
	root.add_child(who)
	who.pose()
	who._anim.seek(0.0, true)
	who._anim.pause()
	who.rotation.y = 0.30
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	cam.make_current()
	for id: String in Db.outfits:
		var piece: String = Db.outfits[id]["pieza"]
		var look := {"mandil": "mandil_nada", "camisa": "camisa_blanca" if piece != "mandil" else "camisa_percudida", "pantalon": "pantalon_vestir", "cabeza": "cabeza_nada"}
		look[piece] = id
		who.dress(look)
		cam.position = Vector3(0, CADA[piece][0], 4)
		cam.size = CADA[piece][1]
		for _i in 6:
			await process_frame
		var im := root.get_texture().get_image()
		im.resize(340, 266, Image.INTERPOLATE_LANCZOS)
		im.save_png("%s/%s.png" % [out, id])
	quit()
