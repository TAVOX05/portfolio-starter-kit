class_name Estreno
extends Control
## Lo que acabas de comprar, ya puesto en tu puesto: la cámara se acerca, luego se hace para atrás
## hasta la vista del taquero para que sepas dónde quedó. Un toque se lo salta.

signal done

const NEAR := 0.7               ## s para acercarse
const HOLD := 2.1               ## hasta cuándo se queda de cerca
const BACK := 2.9               ## ya de regreso en la vista del taquero
const LONG := 3.8
const FOV := 50.0
## Lo que no viene en equipo.glb: a dónde se ve. Las estaciones salen de Layout.
const FAR := {"taqueria_nocturna": [Vector3(-2.6, 1.75, -5.6), Vector3(0.0, 1.55, 0.0)], "chalan": [Vector3(-0.95, 1.62, 0.10), Vector3(-1.98, 1.16, -1.22)]}

var _cam := Camera3D.new()
var _view: PuestoView
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _t := 0.0
var _card := PanelContainer.new()
var _name := Ui.label("", 46, Ui.TINTA, true)
var _desc := Ui.label("", 26, Ui.TINTA)
var _juice := Juice.new()

func _init() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_card.add_theme_stylebox_override("panel", Ui.box(Ui.FOSFO, 12, 30, 12))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Ui.vbox(0)
	for l: Label in [_name, _desc]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_card.add_child(v)
	add_child(_card)
	add_child(_juice)
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.fov = FOV
	_cam.near = 0.05

func _ready() -> void:
	set_process(false)

## Desde dónde y a qué se ve una mejora en ese nivel: [ojo, objetivo]. `from` es la cámara del taquero.
static func aim(id: String, level: int, from: Vector3) -> Array[Vector3]:
	if FAR.has(id):
		return [FAR[id][0], FAR[id][1]]
	var at := {"hielera": Vector3(0.76, 1.18, -0.80), "trompo": Layout.TROMPO + Vector3(0, 0.38, 0), "tercer_plato": Layout.PLATES[2], "tripa": Layout.TRAYS["tripa"],
		"vaporera": Layout.STEAMER, "lengua": Layout.STEAMER, "machete_carbono": Layout.BLOCK + Vector3(0.08, 0.14, 0.12)}
	var box := AABB(at[id] - Vector3.ONE * 0.18, Vector3.ONE * 0.36) if at.has(id) else Equipo.box(id, level, true)
	var target := box.get_center()
	if id == "tanque_respaldo":            # del tanque se ve la parte de arriba
		target.y = box.end.y - 0.16
	var room := clampf(maxf(box.size.x * 0.62, box.size.y * 1.35) + 0.34, 0.55, 1.75)
	return [target + (from - target).normalized() * room, target]

func show_item(view: PuestoView, id: String, level: int) -> void:
	_view = view
	if _cam.get_parent() == null:
		view.add_child(_cam)
	var spot := aim(id, level, view.camera.position)
	_eye = spot[0]
	_look = spot[1]
	_name.text = Db.upgrades[id]["nombre"]
	_desc.text = "Ya está en tu puesto" if Career.max_level(id) == 1 else Idioma.t("Nivel %d · ya está en tu puesto") % level
	_t = 0.0
	visible = true
	_place()
	_cam.make_current()
	_juice.clear()
	_juice.confetti(80)
	set_process(true)

func _place() -> void:
	var home := _view.camera
	var k := smoothstep(0.0, NEAR, _t) * (1.0 - smoothstep(HOLD, BACK, _t))
	# Las dos cámaras miden el ángulo distinto: una a lo ancho y otra a lo alto.
	var tall := rad_to_deg(2.0 * atan(tan(deg_to_rad(home.fov * 0.5)) * size.y / maxf(size.x, 1.0)))
	_cam.fov = lerpf(tall, FOV, k)
	var near := Transform3D(Basis.IDENTITY, _eye).looking_at(_look)
	_cam.transform = home.transform.interpolate_with(near, k)
	_card.reset_size()
	_card.position = Vector2((size.x - _card.size.x) * 0.5, size.y - _card.size.y - 34.0 + 160.0 * (1.0 - smoothstep(0.25, 0.6, _t)))

func _process(dt: float) -> void:
	_t += dt
	_place()
	if _t >= LONG:
		finish()

func finish() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	_view.camera.make_current()
	done.emit()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 0.35:
		finish()
