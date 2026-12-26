extends Node
## Arranque: pone la pantalla de carga de inmediato y lee el juego en otro hilo.
## Cuando está listo, `main.tscn` sigue con la misma pantalla mientras compila los shaders.

const GAME := "res://scenes/main.tscn"
const SHARE := 0.55            ## qué parte de la barra es leer; el resto, compilar

var _screen := LoadingScreen.new()
var _asked := false
var _steps: Array = []

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_screen)
	await get_tree().process_frame
	await get_tree().process_frame       # primero que se vea, luego a cargar
	_asked = ResourceLoader.load_threaded_request(GAME) == OK

func _process(_dt: float) -> void:
	if not _asked:
		return
	var state := ResourceLoader.load_threaded_get_status(GAME, _steps)
	_screen.goal = SHARE * (float(_steps[0]) if not _steps.is_empty() else 0.0)
	# Armar el puesto detiene un momento la imagen: que no sea a media entrada del rótulo.
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS or Rotulo.clock < Rotulo.READY:
		return
	_asked = false
	set_process(false)
	var game := (ResourceLoader.load_threaded_get(GAME) as PackedScene).instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	queue_free()
