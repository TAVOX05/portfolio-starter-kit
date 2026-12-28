class_name Cinema
extends Camera3D
## Tomas del puesto para la pantalla de inicio. Cada una es un recorrido lento con su
## foco; al cambiar de toma la pantalla se va a negro un instante.

signal cut(k: float)                  ## 0 imagen limpia, 1 negro

const DIP := 0.45
## [segundos, desde, hasta, mira desde, mira hasta, ángulo, enfoque en metros]
const SHOTS := [
	[9.0, Vector3(-2.35, 1.62, -4.30), Vector3(-1.35, 1.52, -4.05), Vector3(0.10, 1.42, 0.0), Vector3(0.18, 1.40, 0.0), 44.0, 3.6],
	[8.5, Vector3(-3.55, 0.78, -7.75), Vector3(-2.75, 0.92, -7.95), Vector3(0.10, 1.02, -4.2), Vector3(0.25, 1.05, -4.2), 47.0, 3.9],
	[7.5, Vector3(1.72, 1.50, -0.62), Vector3(1.50, 1.42, -0.86), Vector3(0.50, 1.28, 0.40), Vector3(0.52, 1.30, 0.42), 46.0, 1.25],
	[8.0, Vector3(-0.10, 1.50, 0.62), Vector3(0.32, 1.50, 0.60), Vector3(-0.30, 1.40, -1.2), Vector3(-0.05, 1.40, -1.2), 50.0, 1.8],
	[7.0, Vector3(-0.12, 1.22, 0.42), Vector3(-0.30, 1.38, 0.52), Vector3(-0.98, 1.24, -0.40), Vector3(-1.00, 1.24, -0.40), 46.0, 1.0],
	[7.0, Vector3(0.38, 1.30, 0.36), Vector3(0.02, 1.26, 0.40), Vector3(-0.05, 0.98, -0.28), Vector3(-0.22, 0.98, -0.28), 50.0, 0.72],
	[8.0, Vector3(1.90, 1.55, -3.10), Vector3(2.30, 1.60, -2.75), Vector3(0.10, 1.38, -0.5), Vector3(0.20, 1.38, -0.4), 42.0, 2.7],
]

## Las tomas en las que sale el taquero. En las demás está pegado a la cámara, fuera de cuadro:
## la tarjeta gráfica lo dibujaría entero para nada.
const WITH_CREW := [0, 1, 2, 6]

signal shot_changed(crew: bool)

var shot := 0
var _t := 0.0

func _ready() -> void:
	near = 0.05
	far = 40.0
	keep_aspect = Camera3D.KEEP_HEIGHT
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true
	a.dof_blur_near_enabled = true
	a.dof_blur_amount = 0.04
	attributes = a
	set_process(false)

## `at`: en qué punto de la toma arranca, de 0 a 1.
func start(k := 0, at := 0.0) -> void:
	shot = k
	keep_aspect = Camera3D.KEEP_HEIGHT
	_blur(true)
	shot_changed.emit(shot in WITH_CREW)
	_t = at * float(SHOTS[k][0])
	make_current()
	set_process(true)
	_process(0.0)

func stop() -> void:
	set_process(false)

## Quieta, con el taquero a la izquierda del cuadro: en medio va la hoja del fin del día.
func beside(who: Vector3) -> void:
	set_process(false)
	shot_changed.emit(true)
	position = Vector3(1.86, 1.52, -0.70)
	look_at(position + (who + Vector3(0, 1.26, 0) - position).rotated(Vector3.UP, deg_to_rad(-28.0)))
	keep_aspect = Camera3D.KEEP_WIDTH      # la hoja mide lo mismo en cualquier pantalla: él también
	fov = 72.0
	_blur(false)
	make_current()

## El desenfoque cuesta memoria y tiempo: solo en las tomas del inicio.
func _blur(on: bool) -> void:
	(attributes as CameraAttributesPractical).dof_blur_far_enabled = on
	(attributes as CameraAttributesPractical).dof_blur_near_enabled = on

func _process(dt: float) -> void:
	_t += dt
	var s: Array = SHOTS[shot]
	if _t >= s[0]:
		_t = 0.0
		shot = (shot + 1) % SHOTS.size()
		s = SHOTS[shot]
		shot_changed.emit(shot in WITH_CREW)
	var k: float = _t / s[0]
	# Pulso de mano: nadie filma una taquería en tripié.
	var hand := Vector3(sin(_t * 0.9), sin(_t * 1.3 + 1.0), 0) * 0.004
	position = (s[1] as Vector3).lerp(s[2], k) + hand
	look_at((s[3] as Vector3).lerp(s[4], k) + hand * 0.5)
	fov = s[5]
	var a := attributes as CameraAttributesPractical
	var f: float = s[6]
	a.dof_blur_far_distance = f * 1.7
	a.dof_blur_far_transition = f * 2.2
	a.dof_blur_near_distance = f * 0.42
	a.dof_blur_near_transition = f * 0.25
	cut.emit(clampf(maxf(1.0 - _t / DIP, 1.0 - (float(s[0]) - _t) / DIP), 0.0, 1.0))
