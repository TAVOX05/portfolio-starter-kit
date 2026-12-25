class_name Swarm
extends MultiMeshInstance3D
## Muchos trozos iguales en un solo draw call. begin() / put() / commit() reescribe
## el buffer completo de una vez: nada de una llamada al motor por trozo.

const STRIDE := 16   ## 12 de transform + 4 de INSTANCE_CUSTOM

var _buf := PackedFloat32Array()
var _n := 0
var _cap := 0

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
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._cap = capacity
	s._buf.resize(capacity * STRIDE)
	return s

func begin() -> void:
	_n = 0

func put(b: Basis, o: Vector3, c := Color(0, 0, 0, 0)) -> void:
	if _n >= _cap:
		return
	var i := _n * STRIDE
	_buf[i] = b.x.x; _buf[i + 1] = b.y.x; _buf[i + 2] = b.z.x; _buf[i + 3] = o.x
	_buf[i + 4] = b.x.y; _buf[i + 5] = b.y.y; _buf[i + 6] = b.z.y; _buf[i + 7] = o.y
	_buf[i + 8] = b.x.z; _buf[i + 9] = b.y.z; _buf[i + 10] = b.z.z; _buf[i + 11] = o.z
	_buf[i + 12] = c.r; _buf[i + 13] = c.g; _buf[i + 14] = c.b; _buf[i + 15] = c.a
	_n += 1

func commit() -> void:
	if _n > 0:
		multimesh.buffer = _buf
	multimesh.visible_instance_count = _n
