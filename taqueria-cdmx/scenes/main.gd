extends Node
## Flujo: cortina (precompila shaders) -> inicio -> tutorial la primera vez -> mercado -> turno -> la última -> corte.

const SAVE := "user://partida.json"
const WARMUP_MIN := 4.0   # el contador de pipelines sube al pedirlos, no al terminarlos
const WARMUP_MAX := 25.0

@onready var view: PuestoView = $Puesto
@onready var touch: TouchInput = $Tacto
@onready var hud: Hud = $Capa/Hud
@onready var market: MarketScreen = $Capa/Mercado
@onready var result: ResultScreen = $Capa/Resultado
@onready var title: TitleScreen = $Capa/Inicio
@onready var curtain: ColorRect = $Capa/Cortina

var career := Career.new()
var shift: Shift
var running := false
var _pause: PanelContainer
var _card: PanelContainer
var _help_button: Button
var _music_button: Button
var cinema: Cinema
var _backdrop: Shift             ## el puesto lleno que se ve detrás del inicio
var _warm := 0.0
var _frame := 0
var _calm := 0.0
var _last_pipes := -1

func _ready() -> void:
	get_tree().auto_accept_quit = false
	touch.view = view
	hud.visible = false
	market.visible = false
	result.visible = false
	title.visible = false
	title.play.connect(_play)
	title.practice.connect(_start_practice)
	title.leave.connect(func() -> void: get_tree().quit())
	cinema = Cinema.new()
	view.add_child(cinema)
	view.camera.make_current()
	cinema.cut.connect(title.veil)
	title.restart.connect(func() -> void: _reset_career(); title.open(career))
	market.back.connect(_open_title)
	hud.pause_pressed.connect(_set_paused.bind(true))
	market.opened.connect(_start_shift)
	market.tutorial.connect(_start_practice)
	hud.skip_practice.connect(_end_practice)
	result.encore_chosen.connect(_on_encore)
	result.next_day.connect(_open_market)
	result.restart.connect(_restart)
	_build_pause()
	_load_game()
	view.show_crew(true)
	# Un puesto lleno detrás de la cortina obliga a compilar cada pipeline una vez.
	_show_backdrop()

func _process(dt: float) -> void:
	if curtain.visible:
		_warm_up(dt)
	if title.visible:
		_backdrop.kitchen.trompo.tick(dt, 0.0, false)      # el trompo gira, nada se quema
		Sfx.update_kitchen(_backdrop.kitchen, null)
	if not running:
		return
	shift.tick(minf(dt, 0.1))
	Sfx.update_kitchen(shift.kitchen, view.held)
	if shift.is_finished():
		_shift_over()

func _warm_up(dt: float) -> void:
	_warm += dt
	# Cada toma del inicio y la vista del taquero pasan por la cortina: así nada se compila a la vista.
	var lap := _frame % (Cinema.SHOTS.size() + 1)
	_frame += 1
	if lap < Cinema.SHOTS.size():
		cinema.start(lap, 0.5)
	else:
		view.camera.make_current()
	var pipes := 0
	for info: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		pipes += RenderingServer.get_rendering_info(info)
	_calm = _calm + dt if pipes == _last_pipes else 0.0
	_last_pipes = pipes
	if (_warm > WARMUP_MIN and _calm > 0.7) or _warm > WARMUP_MAX:
		curtain.visible = false
		add_child(Ritmo.new())   # hasta aquí: compilar shaders no cuenta como lentitud
		_open_title()

func _show_backdrop() -> void:
	_backdrop = Showcase.make_shift()
	view.bind(_backdrop)
	Showcase.fill(_backdrop)
	for i in _backdrop.kitchen.trompo.faces.size():      # dorado parejo: aquí no se quema nada
		_backdrop.kitchen.trompo.faces[i] = 0.58 + 0.10 * sin(i * 2.3)
	for i in _backdrop.customers.size():        # unos ya comen, los demás esperan
		_backdrop.customers[i].phase = Customer.Phase.EATING if i % 2 == 0 else Customer.Phase.WAITING
	view.seat_all()

func _open_title() -> void:
	market.visible = false
	hud.visible = false
	Sfx.music(-9.0)
	view.show_crew(true)
	cinema.start()
	title.open(career)

## Se acaba la función: regresa la cámara del taquero.
func _close_title() -> void:
	if not title.visible:
		return
	title.visible = false
	cinema.stop()
	view.show_crew(false)
	view.camera.make_current()
	Sfx.stop_ambience()

func _play() -> void:
	_close_title()
	if career.day == 1 and "tutorial" not in career.learned:
		_show_card("Bienvenido al puesto", ["Tu compadre te enseña con dos clientes tranquilos.", "Sin reloj y sin dinero de por medio: aquí nada se quema."],
			[["Enséñame", _start_practice], ["Ya sé, al mercado", _skip_tutorial]])
	else:
		_open_market()

func _open_market() -> void:
	_close_title()
	Sfx.music(-15.0)
	market.open(career)

func _start_shift(basket: Dictionary) -> void:
	var stock := career.purchase(basket)
	# Si el sistema mata la app a medio turno, mañana se abre con este mismo mandado:
	# ni se pierde lo comprado ni sirve cerrar la app para deshacer un mal día.
	career.carry = stock.duplicate()
	_save_game()
	career.carry = {}
	_run(Shift.new(career, Db.level(career.day), stock, randi()))

func _run(p_shift: Shift) -> void:
	market.visible = false
	_close_title()
	Sfx.music(Sfx.MUSIC_DB, Sfx.SONGS.keys()[int(p_shift.level["dia"]) % Sfx.SONGS.size()])      # cada día abre con otra rola
	shift = p_shift
	view.bind(shift)
	touch.cancel_all()
	touch.shift = shift
	touch.enabled = true
	hud.bind(shift, view, touch)
	hud.visible = true
	running = true

func _start_practice() -> void:
	_run(Practice.new(career))

func _skip_tutorial() -> void:
	career.learn("tutorial")
	_save_game()
	_open_market()

## Terminó o lo saltó: nada de lo que pasó en la práctica cuenta.
func _end_practice() -> void:
	var done := shift.is_finished()
	running = false
	touch.enabled = false
	touch.cancel_all()
	touch.shift = null
	hud.visible = false
	Sfx.stop_ambience()
	if not done:
		_skip_tutorial()
		return
	career.learn("tutorial")
	_save_game()
	_show_card("¡Ya la hiciste, joven!", ["Ahora sí va en serio: los clientes se cansan y la carne se quema.",
		"Sigue los puntos: el 1 es lo que toca ahorita; el 2 y el 3, lo que viene.", "Si quieres jugar sin ayuda, apágalos en el mercado o en la pausa."],
		[["Al mercado", _open_market], ["Otra vez", _start_practice]])

func _shift_over() -> void:
	if shift is Practice:
		_end_practice()
		return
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
	_reset_career()
	_open_market()

func _reset_career() -> void:
	var known := career.learned
	var helped := career.help
	career = Career.new()
	career.learned = known
	career.help = helped
	_save_game()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if running and not get_tree().paused:
				_set_paused(true)
			elif get_tree().paused:
				_set_paused(false)
			elif market.visible:
				_open_title()
			else:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED:
			if running:
				_set_paused(true)

func _show_card(title: String, lines: Array, buttons: Array) -> void:
	if _card != null:
		_card.queue_free()
	_card = Ui.panel(Ui.NOCHE)
	_card.theme = Ui.theme()
	var v := Ui.vbox(12)
	v.add_child(Ui.label(title, 56, Ui.FOSFO, true))
	for l: String in lines:
		v.add_child(Ui.label(l, 28))
	var row := Ui.hbox(14)
	for i in buttons.size():
		var go: Callable = buttons[i][1]
		row.add_child(Ui.button(buttons[i][0], func() -> void: _card.visible = false; go.call(), 32, Ui.FOSFO if i == 0 else Ui.PAPEL, Vector2(240, 72)))
	v.add_child(row)
	_card.add_child(v)
	$Capa.add_child(_card)
	_card.reset_size()
	_card.position = (_card.get_viewport_rect().size - _card.size) * 0.5

func _build_pause() -> void:
	_pause = Ui.panel()
	_pause.theme = Ui.theme()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := Ui.vbox(12)
	v.add_child(Ui.label("Puesto en pausa", 48, Ui.FOSFO, true))
	v.add_child(Ui.button("Seguir vendiendo", _set_paused.bind(false), 32, Ui.FOSFO, Vector2(320, 70)))
	_help_button = Ui.button("", _toggle_help, 28, Ui.PAPEL, Vector2(320, 64))
	v.add_child(_help_button)
	_music_button = Ui.button("", func() -> void: Sfx.set_music(not Sfx.music_on); _music_button.text = TitleScreen.music_text(), 28, Ui.PAPEL, Vector2(320, 64))
	v.add_child(_music_button)
	v.add_child(Ui.button("Salir al inicio", _quit_to_title, 28, Ui.PAPEL, Vector2(320, 64)))
	v.add_child(Ui.label("Si sales pierdes el turno, pero no el mandado.", 22, Color(Ui.PAPEL, 0.75)))
	_pause.add_child(v)
	_pause.visible = false
	$Capa.add_child(_pause)

func _toggle_help() -> void:
	career.help = not career.help
	_help_button.text = "Puntos de ayuda: %s" % ("sí" if career.help else "no")

## Deja el turno a medias: se vuelve a lo guardado al abrir, con el mandado completo.
func _quit_to_title() -> void:
	var practice := shift is Practice
	_set_paused(false)
	running = false
	touch.enabled = false
	touch.cancel_all()
	touch.shift = null
	Sfx.stop_ambience()
	if not practice:
		var known := career.learned
		var helped := career.help
		_load_game()
		career.learned = known
		career.help = helped
	_show_backdrop()
	_open_title()

func _set_paused(on: bool) -> void:
	_music_button.text = TitleScreen.music_text()
	_help_button.text = "Puntos de ayuda: %s" % ("sí" if career.help else "no")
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
