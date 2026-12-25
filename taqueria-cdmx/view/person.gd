class_name Person
extends Node3D
## Una persona del puesto: malla con esqueleto, ropa y dos animaciones ("espera" y "come";
## el taquero solo "pica"). El taco de la mano aparece únicamente cuando come.

const WHO := ["godin", "taxista", "antrero", "vecina", "antrera", "taquero"]
const FOR_ARCH := {"godin": ["godin"], "taxista": ["taxista"], "conocedor": ["taxista", "godin"], "vecina": ["vecina"], "antrero": ["antrero", "antrera"], "crudo": ["antrero"]}

const LOD := 0.35

var who := ""
var _anim: AnimationPlayer
var _taco: MeshInstance3D

static func create(p_who: String) -> Person:
	var p := Person.new()
	p.who = p_who
	var body: Node3D = (load("res://assets/models/gente_%s.glb" % p_who) as PackedScene).instantiate()
	p.add_child(body)
	p._anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, MaterialLib.get_mat(mi.mesh.surface_get_material(i).resource_name))
		# La sombra de la ropa basta: piel, pelo y taco no la echan. Y el detalle baja antes que en la comida.
		if not String(mi.name).begins_with("Ropa"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = LOD
		if String(mi.name) == "Taco":
			p._taco = mi
	for a in p._anim.get_animation_list():
		p._anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	p.act("pica" if p_who == "taquero" else "espera", true)
	return p

func act(clip: String, at_random := false) -> void:
	if _taco != null:
		_taco.visible = clip == "come"
	if _anim.current_animation == clip:
		return
	_anim.play(clip, 0.0 if at_random else 0.35, randf_range(0.92, 1.08) if at_random else 1.0)
	if at_random:
		_anim.seek(randf() * _anim.current_animation_length, true)
