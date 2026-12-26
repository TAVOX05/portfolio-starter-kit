extends Node
## Lo que el jugador escoge en Opciones, guardado aparte de la partida: empezar de cero no lo toca.

const FILE := "user://ajustes.cfg"
const VOLUME := {"no": -80.0, "bajo": -9.0, "normal": 0.0}

signal changed

var calidad := "auto"           ## auto o un nivel de Calidad.LEVELS
var fps := 60
var musica := "normal"
var efectos := "normal"
var vibra := true

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	var old: Variant = cfg.get_value("audio", "musica", "normal")      # antes era sí o no
	musica = old if old is String and VOLUME.has(old) else ("no" if old is bool and not old else "normal")
	efectos = _one_of(cfg.get_value("audio", "efectos", "normal"), VOLUME.keys(), "normal")
	vibra = bool(cfg.get_value("control", "vibra", true))
	calidad = _one_of(cfg.get_value("video", "calidad", "auto"), ["auto"] + Calidad.available(), "auto")
	fps = _one_of(int(cfg.get_value("video", "fps", 60)), Calidad.rates(), 60)

static func _one_of(v: Variant, allowed: Array, fallback: Variant) -> Variant:
	return v if v in allowed else fallback

func put(key: String, value: Variant) -> void:
	set(key, value)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "musica", musica)
	cfg.set_value("audio", "efectos", efectos)
	cfg.set_value("control", "vibra", vibra)
	cfg.set_value("video", "calidad", calidad)
	cfg.set_value("video", "fps", fps)
	cfg.save(FILE)
	changed.emit()

func buzz(ms: int) -> void:
	if vibra:
		Input.vibrate_handheld(ms)
