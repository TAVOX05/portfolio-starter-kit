class_name Vaporera
extends RefCounted
## Cabeza y lengua viven al vapor. Destapar para sacar cuesta humedad;
## olvidar la tapa abierta reseca toda la olla.

const DRY_LIMIT := 0.45

var humidity := 1.0
var open := false

func tick(dt: float, heat: float) -> void:
	if open:
		humidity = maxf(0.0, humidity - 0.075 * dt)
	else:
		humidity = minf(1.0, humidity + 0.05 * dt * heat)

func meat_state() -> String:
	return "al_vapor" if humidity >= DRY_LIMIT else "seca"
