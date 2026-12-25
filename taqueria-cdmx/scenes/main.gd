extends Node
## Flujo: cortina (precompila shaders) -> mercado -> turno -> la última -> corte.

const SAVE := "user://partida.json"
const WARMUP_MIN := 4.0   # el contador de pipelines sube al pedirlos, no al terminarlos
const WARMUP_MAX := 25.0

@onready var view: PuestoView = $Puesto
@onready var touch: TouchInput = $Tacto
@onready var hud: Hud = $Capa/Hud
@onready var market: MarketScreen = $Capa/Mercado
@onready var result: ResultScreen = $Capa/Resultado
@onready var curtain: ColorRect = $Capa/Cortina

var career := Career.new()
var shift: Shift
var running := false
var _pause: PanelContainer
var _warm := 0.0
var _calm := 0.0
var _last_pipes := -1

func _ready() -> void:
	get_tree().auto_accept_quit = false
	touch.view = view
	hud.visible = false
	market.visible = false
	result.visible = false
	market.opened.connect(_start_shift)
	result.encore_chosen.connect(_on_encore)
	result.next_day.connect(_open_market)
	result.restart.connect(_restart)
	_build_pause()
	_load_game()
	# Un puesto lleno detrás de la cortina obliga a compilar cada pipeline una vez.
	var demo := Showcase.make_shift()
	view.bind(demo)
	Showcase.fill(demo)

func _process(dt: float) -> void:
	if curtain.visible:
		_warm_up(dt)
	if not running:
		return
	shift.tick(minf(dt, 0.1))
	Sfx.update_kitchen(shift.kitchen, view.held)
	if shift.is_finished():
		_shift_over()

func _warm_up(dt: float) -> void:
	_warm += dt
	var pipes := 0
	for info: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		pipes += RenderingServer.get_rendering_info(info)
	_calm = _calm + dt if pipes == _last_pipes else 0.0
	_last_pipes = pipes
	if (_warm > WARMUP_MIN and _calm > 0.7) or _warm > WARMUP_MAX:
		curtain.visible = false
		add_child(Ritmo.new())   # hasta aquí: compilar shaders no cuenta como lentitud
		_open_market()

func _open_market() -> void:
	market.open(career)

func _start_shift(basket: Dictionary) -> void:
	var stock := career.purchase(basket)
	# Si el sistema mata la app a medio turno, mañana se abre con este mismo mandado:
	# ni se pierde lo comprado ni sirve cerrar la app para deshacer un mal día.
	career.carry = stock.duplicate()
	_save_game()
	career.carry = {}
	market.visible = false
	shift = Shift.new(career, Db.level(career.day), stock, randi())
	view.bind(shift)
	touch.cancel_all()
	touch.shift = shift
	touch.enabled = true
	hud.bind(shift, view, touch)
	hud.visible = true
	running = true

func _shift_over() -> void:
	running = false
	touch.enabled = false
	touch.cancel_all()
	shift.check_encore()
	if shift.can_encore():
		result.ask_encore(shift)
	else:
		_close_shift()

func _on_encore(go: bool) -> void:
	if go:
		shift.start_encore()
		touch.enabled = true
		running = true
	else:
		_close_shift()

func _close_shift() -> void:
	var report := career.settle(shift.close())
	hud.visible = false
	touch.shift = null
	Sfx.stop_ambience()
	_save_game()
	result.show_report(report, career.over)

func _restart() -> void:
	career = Career.new()
	_save_game()
	_open_market()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if running and not get_tree().paused:
				_set_paused(true)
			else:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED:
			if running:
				_set_paused(true)

func _build_pause() -> void:
	_pause = Ui.panel()
	_pause.theme = Ui.theme()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := Ui.vbox(12)
	v.add_child(Ui.label("Puesto en pausa", 48, Ui.FOSFO, true))
	v.add_child(Ui.button("Seguir vendiendo", _set_paused.bind(false), 32, Ui.FOSFO, Vector2(320, 70)))
	v.add_child(Ui.button("Salir (pierdes el turno, no el mandado)", func() -> void: get_tree().quit(), 24, Ui.PAPEL, Vector2(320, 60)))
	_pause.add_child(v)
	_pause.visible = false
	$Capa.add_child(_pause)

func _set_paused(on: bool) -> void:
	get_tree().paused = on
	touch.cancel_all()
	_pause.visible = on
	_pause.reset_size()
	_pause.position = (_pause.get_viewport_rect().size - _pause.size) * 0.5

func _save_game() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(career.to_dict()))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary and not d.get("over", false):
		career.from_dict(d)
