class_name Punto
extends RefCounted
## El semáforo de la carne y de la tortilla: amarillo, medio crudo; verde, en su punto; rojo, ya se
## está pasando. Con los tres se puede servir, pero solo el verde deja buena propina y buena fama.

enum { CRUDO, AMARILLO, VERDE, ROJO, PASADO }

const GREEN := Vector2(0.22, 0.76)      ## qué tramo de la ventana servible es verde

## Tramo verde dentro de una ventana servible [inicio, fin).
static func green(w: Vector2) -> Vector2:
	return Vector2(lerpf(w.x, w.y, GREEN.x), lerpf(w.x, w.y, GREEN.y))

static func of(t: float, w: Vector2) -> int:
	if t < w.x:
		return CRUDO
	if t >= w.y:
		return PASADO
	var g := green(w)
	return AMARILLO if t < g.x else (VERDE if t < g.y else ROJO)

## Lo que vale para la propina y la fama.
static func worth(level: int) -> float:
	return 1.0 if level == VERDE else 0.0

## De qué lado falló: -1 le faltó, +1 se pasó.
static func lean(level: int) -> float:
	return -1.0 if level <= AMARILLO else (1.0 if level >= ROJO else 0.0)

## Donde se detiene lo que alguien está cuidando: el final del verde.
static func hold(w: Vector2) -> float:
	return green(w).y - 0.3
