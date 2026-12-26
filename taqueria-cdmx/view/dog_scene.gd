class_name DogScene
extends Node3D
## Lo que se ve en el mini juego del perro: su cámara, el perro y el agua en el aire.

const EYE := Vector3(0.0, 1.85, -1.05)
const LOOK := Vector3(0.0, 0.10, -3.00)
const AIM_Y := 0.20                    ## se apunta a la altura del cuerpo, no al piso
const DROPS := 48
const CURB_Z := -2.86

var chase: DogChase
var camera := Camera3D.new()
var _dog: MeshInstance3D
var _fur: ShaderMaterial
var _water := MultiMeshInstance3D.new()       ## el jicarazo: un chorro de gotas en un solo dibujo
var _light := SpotLight3D.new()
var _gait := 0.0
var _wet := 0.0
var _sniff := 0.0

func setup(mesh: Mesh) -> void:
	_dog = MeshInstance3D.new()
	_dog.mesh = mesh
	_fur = (MaterialLib.get_mat("M_pelaje") as ShaderMaterial).duplicate() as ShaderMaterial
	_fur.set_shader_parameter("pelo", Color(0.66, 0.44, 0.24))
	_fur.set_shader_parameter("claro", Color(0.92, 0.86, 0.76))
	_dog.material_override = _fur
	add_child(_dog)
	var ball := SphereMesh.new()
	ball.radius = 0.008
	ball.height = 0.016
	ball.radial_segments = 8
	ball.rings = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = DROPS
	_water.multimesh = mm
	_water.material_override = MaterialLib.get_mat("M_agua")
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.custom_aabb = AABB(Vector3(-4, -1, -7), Vector3(8, 4, 7))
	add_child(_water)
	_light.position = Vector3(0.0, 2.6, -1.3)
	_light.light_color = Color(1.0, 0.82, 0.60)
	_light.light_energy = 6.5
	_light.shadow_enabled = true
	_light.spot_range = 9.0
	_light.spot_angle = 58.0
	add_child(_light)
	_light.look_at_from_position(_light.position, Vector3(0, 0, -3.5))
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 74.0
	camera.near = 0.05
	camera.far = 40.0
	add_child(camera)
	camera.look_at_from_position(EYE, LOOK)
	stop()

func start(c: DogChase) -> void:
	chase = c
	_wet = 0.0
	c.landed.connect(func(_at: Vector2, hit: bool) -> void: _wet = 1.0 if hit else _wet)
	visible = true
	set_process(true)
	camera.make_current()
	_process(0.0)

## Tras la cortina de carga: se dibuja una vez para que no se trabe cuando llegue el perro.
func preview() -> void:
	visible = true
	_dog.position = at(Vector2(0, -3.0))
	_water.visible = true
	for i in DROPS:
		_water.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0.1 * i - 1.2, 0.6, -2.6)))
	camera.make_current()

func stop() -> void:
	chase = null
	visible = false
	set_process(false)

static func ground(z: float) -> float:
	return lerpf(-0.14, 0.0, smoothstep(CURB_Z - 0.10, CURB_Z + 0.10, z))

static func at(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, ground(p.y) + y, p.y)

func screen(p: Vector2, y := 0.0) -> Vector2:
	return camera.unproject_position(at(p, y))

## Del dedo a la banqueta.
func aim(pos: Vector2) -> Vector2:
	var from := camera.project_ray_origin(pos)
	var dir := camera.project_ray_normal(pos)
	var k := (AIM_Y - from.y) / minf(dir.y, -0.02)
	var p := from + dir * k
	return Vector2(clampf(p.x, -3.0, 3.0), clampf(p.z, -6.0, -1.7))

func _process(dt: float) -> void:
	if chase == null:
		return
	var going := chase.state in [DogChase.State.RUN, DogChase.State.FLEE, DogChase.State.DONE]
	var fast := 8.0 * (chase.speed if chase.state == DogChase.State.RUN else 3.0)
	_gait += dt * fast
	_wet = move_toward(_wet, 0.0, dt * 0.7)
	_sniff = move_toward(_sniff, 1.0 if chase.state == DogChase.State.SNIFF else 0.0, dt * 6.0)
	_fur.set_shader_parameter("paso", _gait)
	_fur.set_shader_parameter("galope", 1.0 if going else 0.0)
	_fur.set_shader_parameter("olfatea", _sniff)
	_fur.set_shader_parameter("mojado", _wet)
	var hop := 0.022 * absf(sin(_gait)) if going else 0.0
	_dog.position = at(chase.pos, hop)
	var yaw := atan2(-chase.heading.y, chase.heading.x)
	_dog.rotation = Vector3(0, yaw if dt == 0.0 else lerp_angle(_dog.rotation.y, yaw, minf(1.0, dt * 10.0)), 0.03 * sin(_gait) if going else 0.0)
	_water.visible = not chase.drops.is_empty()
	if chase.drops.is_empty():
		return
	var d: Dictionary = chase.drops[-1]
	var a := Vector3(DogChase.FROM.x, 1.15, DogChase.FROM.y)
	var b := at(d["to"], 0.05)
	for i in DROPS:                                # cada gota va un poco atrás y a un lado de la otra
		var h := Vector3(sin(i * 12.9), sin(i * 78.2), sin(i * 37.7))
		var k := clampf(float(d["t"]) / float(d["dur"]) - 0.006 * i, 0.0, 1.0)
		var p := _arc(a, b, k) + h * (0.02 + 0.09 * k)
		var go := (_arc(a, b, k + 0.03) - _arc(a, b, k)).normalized()
		var side := go.cross(Vector3.UP).normalized()
		var fat := 0.6 + 0.6 * absf(h.x)
		_water.multimesh.set_instance_transform(i, Transform3D(Basis(side * fat, go * fat * 3.2, side.cross(go) * fat), p))

static func _arc(a: Vector3, b: Vector3, k: float) -> Vector3:
	return a.lerp(b, k) + Vector3(0, 0.55 * sin(PI * k), 0)
