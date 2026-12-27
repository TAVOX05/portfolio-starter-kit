class_name Fila
extends RefCounted
## El motor compila en otros hilos, en fila. Si se dibuja algo que sigue formado, la imagen se congela
## hasta que le toca. Aquí se forma un encargo vacío: cuando sale, ya salió todo lo de antes.

const PATIENCE := 12.0          ## por si algún teléfono no suelta la fila: se sigue de todos modos

var _mark := -1
var _t := 0.0

## Preguntar una vez por cuadro, desde el siguiente a lo que se pidió. Al dar que sí, queda lista para otra.
func is_clear(dt: float) -> bool:
	_t += dt
	if _mark < 0:
		_mark = WorkerThreadPool.add_task(func() -> void: pass)
		return false
	if WorkerThreadPool.is_task_completed(_mark):
		WorkerThreadPool.wait_for_task_completion(_mark)      # ya acabó: solo se recoge
	elif _t < PATIENCE:
		return false                     # y si se acabó la paciencia, el encargo se deja: recogerlo congelaría
	_mark = -1
	_t = 0.0
	return true
