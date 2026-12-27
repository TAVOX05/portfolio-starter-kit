class_name Surtido
extends RefCounted
## La vuelta a la Central: lee del teléfono, en otros hilos, todo lo que el puesto va a usar.
## Cuando se arma ya está en memoria, y la pantalla de carga nunca se queda esperando al disco.

const MODELS := "res://assets/models/"
const TEXTURES := "res://assets/textures/"
const PEOPLE := "res://assets/textures/gente/"
const SHADERS := "res://shaders/"
const GAME_WEIGHT := 8.0        ## `main.tscn` trae todos los scripts: pesa como varios archivos

static var _shelf := {}         ## lo ya leído; se suelta cuando el puesto ya lo tomó

var _todo: Array[String] = []
var _busy: Array[String] = []
var _all := 0.0
var _have := 0.0
var _at_once := clampi(OS.get_processor_count() - 2, 2, 4)      # siempre queda libre el que dibuja

func add(paths: Array) -> void:
	for p: String in paths:
		if not _shelf.has(p) and p not in _todo and p not in _busy and ResourceLoader.exists(p):
			_todo.append(p)
			_all += _weight(p)

## Lo que se ocupa siempre: modelos, texturas del puesto, piel de todos y shaders. La ropa del
## taquero va aparte (Person.files): hay mucha y solo se lee la que trae puesta.
static func basics() -> Array[String]:
	var out: Array[String] = []
	for dir: String in [MODELS, TEXTURES, PEOPLE, SHADERS]:
		out.append_array(_in(dir))
	return out.filter(func(p: String) -> bool: return not p.begins_with(PEOPLE + "ropa_") and not p.begins_with(TEXTURES + "tela_"))

static func _in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in ResourceLoader.list_directory(dir):
		if f.get_extension() in ["glb", "png", "gdshader"]:
			out.append(dir + f)
	return out

## Un paso por cuadro: recoge lo que ya llegó y pide lo que sigue.
func tick() -> void:
	for p: String in _busy.duplicate():
		var state := ResourceLoader.load_threaded_get_status(p)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_busy.erase(p)
		_have += _weight(p)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			_shelf[p] = ResourceLoader.load_threaded_get(p)
	while _busy.size() < _at_once and not _todo.is_empty():
		var p: String = _todo.pop_front()
		if ResourceLoader.load_threaded_request(p) == OK:
			_busy.append(p)
		else:
			_have += _weight(p)          # no se pudo en otro hilo: lo leerá quien lo use

func share() -> float:
	return _have / maxf(_all, 1.0)

func is_done() -> bool:
	return _todo.is_empty() and _busy.is_empty()

static func has(path: String) -> bool:
	return _shelf.has(path)

static func take(path: String) -> Resource:
	return _shelf.get(path)

static func let_go() -> void:
	_shelf.clear()

static func _weight(p: String) -> float:
	return GAME_WEIGHT if p.ends_with(".tscn") else 1.0
