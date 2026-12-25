class_name Ritmo
extends Node
## Cuida los 60 cuadros: tope de 1080 líneas para el 3D y, si el teléfono se calienta y
## el cuadro no llega, baja la resolución interna un escalón. La interfaz queda nítida.

const STEPS := [1.0, 0.85, 0.72]
const LATE := 1.0 / 56.0
const WINDOW := 2.0

var _base := 1.0
var _step := 0
var _time := 0.0
var _frames := 0

func _ready() -> void:
	Engine.max_fps = 60
	_base = minf(1.0, 1080.0 / maxf(1.0, get_window().size.y))
	get_viewport().scaling_3d_scale = _base

func reset_window() -> void:
	_time = 0.0
	_frames = 0

func _process(dt: float) -> void:
	_time += dt
	_frames += 1
	if _time < WINDOW:
		return
	if _time / _frames > LATE and _step < STEPS.size() - 1:
		_step += 1
		get_viewport().scaling_3d_scale = _base * STEPS[_step]
	reset_window()
