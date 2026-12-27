class_name DressingRoom
extends Control
## El taquero de cuerpo entero, dando vueltas, con lo que trae puesto o lo que se está probando.
## Vive aparte de la tienda para no volver a cargarlo cada vez que la pantalla se rehace.

const WIDE := 312.0
## Hacia dónde mira la cámara según la pieza: [altura, metros que caben a lo alto]
const FRAME := {"": [0.93, 2.12], "mandil": [1.06, 1.36], "camisa": [1.16, 1.18], "pantalon": [0.56, 1.36], "cabeza": [1.58, 0.74]}

var _box := SubViewportContainer.new()     ## aparte: lo que pinta un contenedor de estos tapa su propia vista
var _port := SubViewport.new()
var _cam := Camera3D.new()
var _who: Person
var _at := Vector2(0.93, 2.12)
var _spin := -0.3
var _drag := 0.0                     ## si lo giran con el dedo, un rato deja de dar vueltas solo

func _init() -> void:
	_box.stretch = true
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	custom_minimum_size = Vector2(WIDE, Carousel.CARD.y)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_port.own_world_3d = true
	_port.transparent_bg = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.positional_shadow_atlas_size = 0
	_box.add_child(_port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.76, 0.90)
	env.environment.ambient_light_energy = 0.55
	_port.add_child(env)
	var key := OmniLight3D.new()     # focos y no luz direccional: en un visor aparte, a unas prendas no les llegaba
	key.position = Vector3(1.9, 3.4, 3.6)
	key.omni_range = 12.0
	key.omni_attenuation = 0.2
	key.light_energy = 1.7
	key.light_color = Color(1.0, 0.95, 0.87)
	_port.add_child(key)
	var back := OmniLight3D.new()
	back.position = Vector3(-1.1, 2.0, -1.2)
	back.omni_range = 3.0
	back.light_energy = 2.2
	back.light_color = Color(0.62, 0.74, 1.0)
	_port.add_child(back)
	_cam.fov = 24.0
	_port.add_child(_cam)

func _ready() -> void:
	_who = Person.create("taquero")
	_port.add_child(_who)
	_who.pose()

## `piece`: a qué parte se le acerca la cámara ("" es de cuerpo entero).
func show_look(look: Dictionary, piece := "") -> void:
	if not is_node_ready():
		await ready
	_who.dress(look)
	var goal := Vector2(FRAME[piece][0], FRAME[piece][1])
	if is_inside_tree() and goal != _at:
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(self, "_at", goal, 0.45)
	_drag = 0.8                      # de frente un momento, para que se vea lo nuevo
	create_tween().tween_property(self, "_spin", 0.0, 0.3)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_spin += e.relative.x * 0.012
		_drag = 2.5
		accept_event()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_drag -= dt
	if _drag <= 0.0:
		_spin += dt * 0.55
	_who.rotation.y = _spin
	_cam.position = Vector3(0, _at.x + 0.10, _at.y * 0.5 / tan(deg_to_rad(_cam.fov * 0.5)))
	_cam.look_at(Vector3(0, _at.x, 0))

func _draw() -> void:
	draw_style_box(Ui.box(Color(0.16, 0.14, 0.17), 12, 0, 0), Rect2(Vector2.ZERO, size))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.44), size.x * 0.44, Color(0.30, 0.20, 0.26), true, -1.0, true)
