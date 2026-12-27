extends SceneTree
## Junta en assets/materiales.tscn un ejemplo de cada material y cada shader que el juego usa. Nadie abre esa
## escena: existe para que el exportador (Shader Baker) vea esos materiales y meta sus shaders ya
## compilados al APK. Sin ella, cada teléfono los compila la primera vez que se abre el juego.
## Correr después de agregar o cambiar materiales:
##   godot --headless --path . -s tools/hornear.gd
const OUT := "res://assets/materiales.tscn"
var _main: Node

func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)

func _process(_dt: float) -> bool:
	if _main.curtain.visible:
		return false
	var view: Node = _main.view
	var career := Career.new()
	career.upgrades = Showcase.everything()
	view.furnish(career)
	var found := {}
	for g: GeometryInstance3D in view.find_children("*", "GeometryInstance3D", true, false):
		_note(g.material_override, found)
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			for i in (g as MeshInstance3D).mesh.get_surface_count():
				_note((g as MeshInstance3D).get_active_material(i), found)
	for id: String in MaterialLib.OPENING:
		_note(MaterialLib.get_mat(id), found)
	for who: String in Person.WHO:
		for part: String in ["piel", "pelo"] + ([] if who == "taquero" else ["ropa"]):
			if ResourceLoader.exists("res://assets/textures/gente/%s_%s.png" % [who, part]):
				_note(MaterialLib.get_mat("M_gente_%s_%s" % [who, part]), found)
	for id: String in Db.outfits:
		if ResourceLoader.exists(MaterialLib.cloth_files(id, Db.outfits[id])[0]):
			_note(MaterialLib.cloth(id, Db.outfits[id]), found)
	var tray := Node3D.new()
	tray.name = "Materiales"
	for key: String in found:
		var m := MeshInstance3D.new()
		m.name = "m%d" % tray.get_child_count()
		m.material_override = found[key]
		tray.add_child(m)
		m.owner = tray
	var shaders := 0
	for file in ResourceLoader.list_directory("res://shaders/"):
		if file.get_extension() != "gdshader":
			continue
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/" + file)
		var n: Node = MeshInstance3D.new() if sm.shader.get_mode() == Shader.MODE_SPATIAL else ColorRect.new()
		n.name = file.get_basename()
		n.set("material_override" if n is MeshInstance3D else "material", sm)
		tray.add_child(n)
		n.owner = tray
		shaders += 1
	var scene := PackedScene.new()
	scene.pack(tray)
	var err := ResourceSaver.save(scene, OUT)
	print("horneado: %d materiales distintos y %d shaders, %s" % [found.size(), shaders, error_string(err)])
	quit(err)
	return true

## Un solo ejemplo por combinación de opciones, que es lo que decide el shader; sin sus texturas.
func _note(m: Material, found: Dictionary) -> void:
	if not m is StandardMaterial3D:
		return                                   # los .gdshader van aparte, uno por archivo
	var key := ""
	for p in m.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE == 0 or String(p["name"]).begins_with("resource_"):
			continue
		var v: Variant = m.get(p["name"])
		if v is bool or (v is int and String(p["name"]) != "render_priority"):
			key += "%s=%s " % [p["name"], v]
		elif v is Texture2D:
			key += "%s=tex " % p["name"]
	if not found.has(key):
		found[key] = m.duplicate()
