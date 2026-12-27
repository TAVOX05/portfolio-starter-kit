class_name Equipo
extends Node3D
## Lo que se compra y se queda en el puesto: cartulinas, huacal, bote, bocina, tanques, permiso, focos…
## Las piezas vienen ya acomodadas en equipo.glb (tools/blender/build_models.py) y aquí se juntan en
## una sola malla, así el puesto completo cuesta uno o dos dibujos más, no veinte.

## Dónde se para el chalán y hacia dónde ve: al otro lado de la esquina, a la vista del taquero.
const CHALAN := Vector3(-1.98, 0.0, -1.22)
const CHALAN_YAW := 0.62

static var _parts := {}                 ## «bocina_3» -> malla

var _one := MeshInstance3D.new()        ## todo lo que comparte material
var _glass := MeshInstance3D.new()
var _shade := MeshInstance3D.new()      ## solo da sombra: la envolvente de cada pieza, sin su detalle
var _now := {}                          ## mejora -> nivel que ya está dibujado
var _boxes := {}                        ## mejora -> caja de lo que se ve de ella

func _ready() -> void:
	add_child(_one)
	add_child(_glass)
	add_child(_shade)
	_one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_one.material_override = MaterialLib.get_mat("M_equipo")
	_glass.material_override = MaterialLib.get_mat("M_vitrina")
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func parts() -> Dictionary:
	if _parts.is_empty():
		var root: Node3D = (load("res://assets/models/equipo.glb") as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			_parts[String(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	return _parts

## Las piezas de `id` que tocan en ese nivel. El nombre trae desde y hasta qué nivel sale cada una.
static func pieces(id: String, level: int) -> Array[String]:
	var out: Array[String] = []
	for key: String in parts():
		if not key.begins_with(id + "_") or key.ends_with("sombra"):
			continue
		var tail := key.trim_prefix(id + "_").split("_")
		if not tail[0].substr(0, 1).is_valid_int():
			continue
		var from := int(tail[0].substr(0, 1))
		var to := int(tail[1]) if tail.size() > 1 and tail[1].is_valid_int() else 99
		if level >= from and level <= to:
			out.append(key)
	return out

## Qué se ve de una mejora en ese nivel: la caja que la encierra. `fresh`: solo lo que trajo ese nivel
## al mostrador (la torre de la bocina queda en la banqueta).
static func box(id: String, level: int, fresh := false) -> AABB:
	var out := AABB()
	for key in pieces(id, level):
		if fresh and (key in pieces(id, level - 1) or key == "bocina_3"):
			continue
		var b: AABB = (parts()[key] as Mesh).get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out

func show_levels(levels: Dictionary) -> void:
	if levels == _now:
		return
	_now = levels.duplicate()
	var st := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	var used := [false, false, false]
	for id: String in levels:
		var keys := pieces(id, levels[id])
		if id == "chalan" and int(levels[id]) > 0:
			keys.append("chiquihuite")
			if int(levels[id]) > 1:
				keys.append("chiquihuite_refrescos")
		for key: String in keys:
			var k := 1 if key.ends_with("vidrio") else 0
			var at := Transform3D.IDENTITY
			if key.begins_with("chiquihuite"):
				at = Transform3D(Basis(Vector3.UP, CHALAN_YAW), CHALAN) * Transform3D(Basis.IDENTITY, Vector3(0, 1.012, 0.285))
			(st[k] as SurfaceTool).append_from(parts()[key], 0, at)
			used[k] = true
			var dark: String = key + "_sombra" if parts().has(key + "_sombra") else (key if id == "doble_bola" else "")
			if dark != "":                   # la bola va completa: su envolvente taparía la manteca
				(st[2] as SurfaceTool).append_from(parts()[dark], 0, at)
				used[2] = true
	_one.mesh = (st[0] as SurfaceTool).commit() if used[0] else null
	_glass.mesh = (st[1] as SurfaceTool).commit() if used[1] else null
	_shade.mesh = (st[2] as SurfaceTool).commit() if used[2] else null
