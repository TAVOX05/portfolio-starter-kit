class_name Vaporera
extends RefCounted
## Cabeza y lengua viven al vapor. Destapar para sacar cuesta humedad; antes de resecar
## la carne el plástico se tapa solo y hay que esperar a que vuelva a agarrar vapor.

const DRY_LIMIT := 0.45
const READY := 0.65          ## con menos vapor que esto no se destapa

var humidity := 1.0
var open := false

func tick(dt: float, heat: float) -> void:
	if open:
		humidity = maxf(0.0, humidity - 0.075 * dt)
		if humidity <= DRY_LIMIT:
			open = false
	else:
		humidity = minf(1.0, humidity + 0.10 * dt * maxf(heat, 0.3))

func can_open() -> bool:
	return humidity >= READY
