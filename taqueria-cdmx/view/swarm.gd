class_name Swarm
extends MultiMeshInstance3D
## Muchos trozos iguales en un solo draw call. Se arma por pedazos (un taco, una charola): lo que va
## saliendo de put() se corta con take(), y begin() / add() / commit() junta los pedazos. Si son los
## mismos de la vez pasada no se le manda nada a la tarjeta gráfica.

const STRIDE := 16   ## 12 de transform + 4 de INSTANCE_CUSTOM

var _buf := PackedFloat32Array()
var _n := 0
var _cap := 0
var _shade: MultiMeshInstance3D       ## quien echa la sombra
var _parts: Array[PackedFloat32Array] = []
var _sig := PackedInt64Array()        ## qué pedazos lleva esta vez
var _shown := PackedInt64Array([-1])  ## los que ya están en pantalla

static func create(mesh: Mesh, capacity: int, material: Material, shadows := true) -> Swarm:
	var s := Swarm.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	# Caja fija del mostrador: evita recalcular el AABB en cada cambio.
	mm.custom_aabb = AABB(Vector3(-1.6, 0.8, -1.2), Vector3(3.2, 0.9, 2.0))
	s.multimesh = mm
	s.material_override = material
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shadows:                       # la echa un gemelo que no se ve y que no se anima solo (carne_sombra.gdshader)
		s._shade = MultiMeshInstance3D.new()
		s._shade.multimesh = mm
		s._shade.material_override = _dark()
		s._shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		s.add_child(s._shade)
	s._cap = capacity
	s._buf.resize(capacity * STRIDE)
	return s

static var _mat: ShaderMaterial

static func _dark() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/carne_sombra.gdshader")
	return _mat

func shade(on: bool) -> void:
	if _shade != null:
		_shade.visible = on

func begin() -> void:
	_parts.clear()
	_sig.clear()

func put(b: Basis, o: Vector3, c := Color(0, 0, 0, 0)) -> void:
	if _n >= _cap:
		return
	var i := _n * STRIDE
	_buf[i] = b.x.x; _buf[i + 1] = b.y.x; _buf[i + 2] = b.z.x; _buf[i + 3] = o.x
	_buf[i + 4] = b.x.y; _buf[i + 5] = b.y.y; _buf[i + 6] = b.z.y; _buf[i + 7] = o.y
	_buf[i + 8] = b.x.z; _buf[i + 9] = b.y.z; _buf[i + 10] = b.z.z; _buf[i + 11] = o.z
	_buf[i + 12] = c.r; _buf[i + 13] = c.g; _buf[i + 14] = c.b; _buf[i + 15] = c.a
	_n += 1

## Lo puesto desde la última vez, como pedazo aparte.
func take() -> PackedFloat32Array:
	var out := _buf.slice(0, _n * STRIDE)
	_n = 0
	return out

## `id` cambia cada vez que el pedazo se vuelve a armar.
func add(part: PackedFloat32Array, id: int) -> void:
	_parts.append(part)
	_sig.append(id)

func commit() -> void:
	if _sig == _shown:
		return
	_shown = _sig.duplicate()
	var all := PackedFloat32Array()
	for p in _parts:
		all.append_array(p)
	var n := mini(all.size() / STRIDE, _cap)
	if n > 0:
		all.resize(_cap * STRIDE)
		multimesh.buffer = all
	multimesh.visible_instance_count = n
