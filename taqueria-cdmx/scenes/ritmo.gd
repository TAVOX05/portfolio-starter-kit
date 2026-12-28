class_name Ritmo
extends Node
## Cuida que no se trabe: si el teléfono se calienta y los cuadros no llegan, baja la resolución
## interna un escalón. Solo en «Automático»; quien escoge un nivel a mano lo recibe tal cual.
## La interfaz queda nítida siempre.

const STEPS := [1.0, 0.85, 0.72, 0.6]
const LATE := 1.07         ## qué tan tarde puede llegar el cuadro promedio
const WINDOW := 2.0

var _step := 0
var _time := 0.0
var _frames := 0

## Con la tienda abierta no se dibuja el puesto: ahí no hay nada que medir.
func rest(on: bool) -> void:
	set_process(not on)
	_time = 0.0
	_frames = 0

func start_over() -> void:
	_step = 0
	_time = 0.0
	_frames = 0

func _process(dt: float) -> void:
	_time += dt
	_frames += 1
	if _time < WINDOW:
		return
	if Ajustes.calidad == "auto" and _time / _frames > LATE / Ajustes.fps and _step < STEPS.size() - 1:
		_step += 1
		get_viewport().scaling_3d_scale = Calidad.base * STEPS[_step]
	_time = 0.0
	_frames = 0
