extends Node
## Flujo: cortina (precompila shaders) -> inicio -> directo a jugar la primera vez -> turno -> corte con sus estrellas -> mejoras.

const SAVE := "user://partida.json"
const WARMUP_MIN := 1.6   # ya con todo a la vista: el contador de pipelines sube al pedirlos, no al terminarlos
const WARMUP_MAX := 25.0
const WARMUP_SCALE := 0.35     # detrás de la cortina nadie ve la nitidez, y así la animación va fluida
enum Warm { CREW, PEOPLE, GEAR, HIDE, REVEAL, LAPS, SHARP, TITLE, DONE }
const FIRST_LOOK := 0.06  # punto de la toma 0 del que salió assets/ui/carga.png

@onready var view: PuestoView = $Puesto
@onready var touch: TouchInput = $Tacto
@onready var hud: Hud = $Capa/Hud
@onready var shop: ShopScreen = $Capa/Mejoras
@onready var result: ResultScreen = $Capa/Resultado
@onready var title: TitleScreen = $Capa/Inicio
@onready var curtain: LoadingScreen = $Capa/Cortina

var career := Career.new()
var shift: Shift
var running := false
var _pause: PanelContainer
var options := OptionsScreen.new()
var pace := Ritmo.new()
var saver: Ahorro
var cinema: Cinema
var estreno := Estreno.new()
var languages := LanguageScreen.new()
var ending := Ending.new()
var _visit: Control              ## «Ver mi puesto»: un toque regresa a la tienda
var _backdrop: Shift             ## el puesto lleno que se ve detrás del inicio
var _stage := Warm.CREW          ## en qué va lo que pasa detrás de la cortina
var _heat: Precalienta
var _line := Fila.new()
var _warm := 0.0
var _frame := 0
var _full := 0.0                 ## desde que ya salió todo
var _left := 0
var _calm := 0.0
var _last_pipes := -1

func _ready() -> void:
	get_tree().auto_accept_quit = false
	touch.view = view
	hud.visible = false
	shop.visible = false
	result.visible = false
	title.visible = false
	title.play.connect(_play)
	title.practice.connect(_start_practice)
	title.leave.connect(func() -> void: get_tree().quit())
	cinema = Cinema.new()
	view.add_child(cinema)
	view.camera.make_current()
	cinema.cut.connect(title.veil)
	cinema.shot_changed.connect(view.film)
	title.options.connect(func() -> void: options.open(career.help, false, career.is_new()))
	shop.back.connect(_open_title)
	shop.songs_changed.connect(_share_songs)
	shop.bought.connect(_unveil)
	shop.dressed.connect(func() -> void: view.furnish(career))
	shop.tour.connect(_tour)
	$Capa.add_child(estreno)
	estreno.done.connect(func() -> void: _save_game(); shop.resume())
	_build_visit()
	hud.pause_pressed.connect(_set_paused.bind(true))
	shop.opened.connect(func(day: int) -> void: _save_game(); _start_shift(day))      # un día con candado no llega hasta aquí
	hud.skip_practice.connect(_end_practice.bind(true))
	result.shop.connect(_open_shop)
	result.again.connect(func() -> void: _start_shift(int(shift.level["dia"])))
	result.finale.connect(_show_ending)
	$Capa.add_child(ending)
	ending.done.connect(func() -> void: _open_shop())
	$Capa.add_child(languages)
	$Capa.move_child(languages, curtain.get_index())
	languages.chosen.connect(func() -> void: _open_title(languages.logo_rect()))
	_build_pause()
	_build_options()
	_load_game()
	_share_songs()
	Calidad.apply(Ajustes.calidad, Ajustes.fps, view)      # antes de la cortina: se compila lo que de verdad se va a ver
	view.visible = false                 # nada sale de golpe: lo va enseñando _warm_up()

func _process(dt: float) -> void:
	if curtain.visible and not curtain.leaving():
		_warm_up(dt)
	if title.visible or languages.visible:
		_backdrop.kitchen.trompo.tick(dt, 0.0, false)      # el trompo gira, nada se quema
		Sfx.update_kitchen(_backdrop.kitchen, null)
	if not running:
		return
	if not hud.is_waiting():
		shift.tick(minf(dt, 0.1))
	Sfx.update_kitchen(shift.kitchen, view.held)
	if shift.is_finished():
		_shift_over()

## Un puesto lleno detrás de la cortina obliga a compilar cada pipeline una vez. Va por pasos, uno por
## cuadro, para que la pantalla de carga siempre se mueva.
func _warm_up(dt: float) -> void:
	if _stage < Warm.REVEAL and not _line.is_clear(dt):
		return                           # sigue compilando lo anterior: dibujar ahora congelaría la imagen
	match _stage:
		Warm.CREW:
			view.show_crew(true)
			Person.meet_all()
			curtain.goal = 0.63
			_stage = Warm.PEOPLE
		Warm.PEOPLE:
			_show_backdrop()
			curtain.goal = 0.66
			_stage = Warm.GEAR
		Warm.GEAR:                       # con todo lo que se puede comprar, para que nada se compile después
			var full := Career.new()
			full.upgrades = Showcase.everything()
			view.furnish(full)
			curtain.goal = 0.70
			_stage = Warm.HIDE
		Warm.HIDE:
			_heat = Precalienta.new(view)
			view.visible = true
			get_viewport().scaling_3d_scale = minf(Calidad.base, WARMUP_SCALE)
			_stage = Warm.REVEAL
		Warm.REVEAL:
			if _heat.is_ready():
				_lap()
			if _heat.step(dt):
				view.retake_reflection()
				_frame = 0
				_stage = Warm.LAPS
			curtain.goal = 0.70 + 0.18 * _heat.share()
		Warm.LAPS:
			_warm += dt
			_full += dt
			_lap()
			var laps := float(_frame) / (2.0 * (Cinema.SHOTS.size() + 1))
			curtain.goal = 0.88 + 0.06 * minf(laps, _full / WARMUP_MIN)
			if (laps >= 1.0 and _full > WARMUP_MIN and _calm > 0.7) or _warm > WARMUP_MAX:
				get_viewport().scaling_3d_scale = Calidad.base
				_left = Cinema.SHOTS.size() + 1
				_stage = Warm.SHARP
		Warm.SHARP:                      # una vuelta más, ya con la nitidez de verdad
			_lap()
			_left -= 1
			curtain.goal = 0.985 - 0.045 * _left / (Cinema.SHOTS.size() + 1)
			if _left <= 0:
				if Ajustes.idioma == "":
					_open_languages()
				else:
					_open_title()
					cinema.start(0, FIRST_LOOK)      # la misma imagen que el fondo de la carga: al abrirse cobra vida
				_front().lend_logo(true)
				curtain.goal = 0.99
				_left = 4
				_stage = Warm.TITLE
		Warm.TITLE:                      # el inicio ya está listo atrás: el rótulo vuela sin tropezarse
			_left -= 1
			if _left <= 0:
				_heat = null
				Surtido.let_go()
				add_child(pace)          # hasta aquí: compilar shaders no cuenta como lentitud
				saver = Ahorro.new(self)
				add_child(saver)
				curtain.gone.connect(_front().lend_logo.bind(false))
				curtain.leave(_front().logo_rect())
				_stage = Warm.DONE

## Cada toma del inicio y la vista del taquero pasan por la cortina: así nada se compila a la vista.
func _lap() -> void:
	var lap := _frame % (Cinema.SHOTS.size() + 1)
	_frame += 1
	view.show_crew(lap < Cinema.SHOTS.size())          # cada toma con las luces que de verdad va a tener
	if lap < Cinema.SHOTS.size():
		cinema.start(lap, 0.5)
	else:
		view.camera.make_current()
	var pipes := 0
	for info: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		pipes += RenderingServer.get_rendering_info(info)
	_calm = _calm + get_process_delta_time() if pipes == _last_pipes else 0.0
	_last_pipes = pipes

func _show_backdrop() -> void:
	_backdrop = Showcase.make_shift()
	view.bind(_backdrop)
	Showcase.fill(_backdrop)
	for i in _backdrop.kitchen.trompo.faces.size():      # dorado parejo: aquí no se quema nada
		_backdrop.kitchen.trompo.faces[i] = 0.58 + 0.10 * sin(i * 2.3)
	for i in _backdrop.customers.size():        # unos ya comen, los demás esperan
		_backdrop.customers[i].phase = Customer.Phase.EATING if i % 2 == 0 else Customer.Phase.WAITING
	view.seat_all()

## `from`: de dónde viene volando el rótulo.
func _open_title(from := Rect2()) -> void:
	_set_stage()
	_save_game()
	view.show_crew(true)
	cinema.start()
	title.open(career, from)

## El puesto lleno atrás y nada más enfrente.
func _set_stage() -> void:
	if view.shift != _backdrop or _backdrop == null:      # vienes de un turno o de la tienda: regresan la gente y la carne
		_show_backdrop()
	view.visible = true
	shop.visible = false
	hud.visible = false
	Sfx.music(-9.0)
	view.furnish(career)

## Al empezar de cero: el taquero pregunta en qué idioma te sirve.
func _open_languages() -> void:
	_set_stage()
	view.show_crew(true, true)
	cinema.beside(PuestoView.CREW)
	languages.open(Idioma.now)

## La que sigue a la cortina de carga.
func _front() -> Control:
	return languages if languages.visible else title

## Se acaba la función: regresa la cámara del taquero.
func _close_title() -> void:
	if not title.visible:
		return
	title.visible = false
	_back_to_counter()
	Sfx.stop_ambience()

## Quien abre el puesto por primera vez, o empezó de cero, pasa por el tutorial, que acaba con su
## primera compra. Después, a las mejoras.
func _play() -> void:
	_close_title()
	if "tutorial" not in career.learned and career.is_new():
		_start_practice()
	elif career.is_new() and career.first_buy() == "":
		_start_shift(1)
	else:
		_open_shop()

func _open_shop(gift := 0) -> void:
	if career.has_won() and "final_visto" not in career.learned:      # aunque haya cerrado el juego antes de verlo
		_show_ending()
		return
	_close_title()
	_back_to_counter()
	Sfx.music(-13.0)
	shop.open(career, gift)

## La cámara vuelve a los ojos del taquero.
func _back_to_counter() -> void:
	cinema.stop()
	view.show_crew(false)
	view.camera.make_current()

## Se cierra tantito la tienda para ver lo comprado ya puesto.
func _unveil(id: String) -> void:
	Sfx.play("cash", -2.0, 1.0)
	Sfx.play("star", -5.0, 1.0)
	Ajustes.buzz(50)
	shop.visible = false
	view.show_crew(false)
	view.bind(Shift.new(career, Db.level(career.day), 7))
	estreno.show_item(view, id, career.level_of(id))

## Una vuelta por tu puesto, con tu taquero y tu gente.
func _tour() -> void:
	shop.visible = false
	_full_house()
	view.seat_all()
	view.show_crew(true)
	cinema.start(6)
	_visit.visible = true

func _build_visit() -> void:
	_visit = Control.new()
	_visit.theme = Ui.theme()
	_visit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var b := Ui.button("Volver a la tienda", _end_visit, 34, Ui.FOSFO, Vector2(300, 76))
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	b.position = Vector2(-150, -104)
	_visit.add_child(b)
	_visit.visible = false
	$Capa.add_child(_visit)

func _end_visit() -> void:
	_visit.visible = false
	_back_to_counter()
	shop.resume()

func _start_shift(day: int) -> void:
	_run(Shift.new(career, Db.level(day), randi()))
	var kind := Db.kind_name(shift.level)
	var n := Db.stage_of(day)
	if n > 0 and "etapa_%d" % n not in career.learned:      # etapa nueva: cómo se llama y qué reto trae
		career.learn("etapa_%d" % n)
		hud.juice.shout(Idioma.t(Db.stages[n]["nombre"]), Idioma.t(Db.stages[n]["reto"]), Ui.ROSA, 104, 4.2)
		return
	if career.is_new():
		hud.juice.shout("¡Ahora sí, de verdad!", Idioma.t("Día 1  ·  gana %s y te llevas tu primera estrella") % Ui.money(shift.goal(1)), Ui.FOSFO, 110, 2.2)
		career.learn("punto")
	elif "punto" in career.learned:
		hud.juice.shout(Idioma.t("Día %d") % day if kind == "" else Idioma.t("Día %d  ·  ¡%s!") % [day, Idioma.t(kind)], Idioma.t("%s  ·  gana %s") % [Idioma.t(shift.level["titulo"]), Ui.money(shift.goal(1))] if kind == "" else Idioma.t("Hoy cae la banda más seguido  ·  gana %s") % Ui.money(shift.goal(1)), Ui.FOSFO if kind == "" else Ui.ROSA, 130 if kind == "" else 96, 1.7 if kind == "" else 2.3)
	else:                                # quien ya jugaba no pasa por el tutorial: se le dice una vez
		hud.juice.shout("Sácalo en verde", "Carne y tortilla en su punto: más propina y más fama", Ui.PUNTO[Punto.VERDE], 110, 3.2)
		career.learn("punto")

func _run(p_shift: Shift) -> void:
	shop.visible = false
	_close_title()
	_back_to_counter()
	Sfx.music(Sfx.MUSIC_DB, Sfx.shuffled())      # cada vez que se abre suena otra rola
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
	(shift as Practice).lesson.connect(_on_lesson)

func _on_lesson(n: int) -> void:
	hud.juice.shout(Idioma.t("Lección %d") % n if n > 1 else "¡Te enseño!", Idioma.t("%s. Toca donde te señala el dedo.") % Idioma.t(Practice.LESSONS[n - 1][1]) if n > 1 else "Toca donde te señala el dedo. Aquí nada se quema.", Ui.FOSFO, 100, 1.6)

## La primera vez se queda con lo que ganó, y con eso hace su primera compra antes de abrir el día 1.
## Quien lo salta va directo al día 1; la compra se le enseña al terminar, cuando ya le alcance.
func _end_practice(skipped := false) -> void:
	var first := "tutorial" not in career.learned
	running = false
	touch.enabled = false
	touch.cancel_all()
	touch.shift = null
	hud.visible = false
	Sfx.stop_ambience()
	if first:
		career.money += maxf(0.0, shift.total())
		career.learn("tutorial")
	career.learn("punto")
	var gift := 0
	if first and not skipped and career.upgrades.is_empty():      # si no le alcanza, el compadre pone lo que falta
		gift = ceili(maxf(0.0, career.price(career.next_upgrade()) - career.money))
		career.money += gift
	_save_game()
	if gift > 0:
		_open_shop(gift)
	else:
		_play()

func _shift_over() -> void:
	if shift is Practice:
		_end_practice()
		return
	running = false
	touch.enabled = false
	touch.cancel_all()
	_close_shift()

func _close_shift() -> void:
	var report := career.settle(shift.close())
	hud.visible = false
	touch.shift = null
	Sfx.stop_ambience()
	_save_game()
	Sfx.music(-15.0)
	view.show_crew(true, true)            # tu taquero, con lo que trae puesto, junto a la cuenta
	cinema.beside(PuestoView.CREW)
	result.show_report(report, career)

## Se acabó el camino: tu puesto completo, con tu gente, y a seguir vendiendo si quieres.
func _show_ending() -> void:
	_close_title()
	career.learn("final_visto")
	_save_game()
	_full_house()
	view.seat_all()
	view.show_crew(true)
	cinema.start(0)
	ending.open(career)
	Sfx.music(-6.0)
	Sfx.party(true)

func _full_house() -> Shift:
	var s := Shift.new(career, Db.level(career.day), randi())
	view.bind(s)
	Showcase.fill(s)
	return s

func _reset_career() -> void:
	career = Career.new()             # de cero es de cero: también vuelve el tutorial
	_share_songs()
	_save_game()

## La bocina solo toca lo que ya es tuyo.
func _share_songs() -> void:
	Sfx.playlist = career.playlist()
	if Sfx.song() not in Sfx.playlist:
		Sfx.next_song()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if options.visible:
				options.close()
			elif running and not get_tree().paused:
				_set_paused(true)
			elif get_tree().paused:
				_set_paused(false)
			elif estreno.visible:
				estreno.finish()
			elif ending.visible:
				ending.finish()
			elif _visit.visible:
				_end_visit()
			elif shop.visible:
				_open_title()
			else:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED:
			Sfx.stop_taste()
			if running:
				_set_paused(true)

func _build_pause() -> void:
	_pause = Ui.panel()
	_pause.theme = Ui.theme()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := Ui.vbox(12)
	v.add_child(Ui.label("Puesto en pausa", 48, Ui.FOSFO, true))
	v.add_child(Ui.button("Seguir vendiendo", _set_paused.bind(false), 32, Ui.FOSFO, Vector2(320, 70)))
	v.add_child(Ui.button("Opciones", func() -> void: _pause.visible = false; options.open(career.help, true, false), 28, Ui.PAPEL, Vector2(320, 64)))
	v.add_child(Ui.button("Salir al inicio", _quit_to_title, 28, Ui.PAPEL, Vector2(320, 64)))
	v.add_child(Ui.label("Si sales, este turno no cuenta.", 22, Color(Ui.PAPEL, 0.75)))
	_pause.add_child(v)
	_pause.visible = false
	$Capa.add_child(_pause)

func _build_options() -> void:
	$Capa.add_child(options)
	options.closed.connect(func() -> void: _pause.visible = get_tree().paused; _save_game())
	options.help_changed.connect(func(on: bool) -> void: career.help = on)
	options.tutorial.connect(_start_practice)
	options.restart.connect(func() -> void: _reset_career(); _close_title(); _open_languages())
	Ajustes.changed.connect(_on_settings)

func _on_settings() -> void:
	pace.start_over()
	Calidad.apply(Ajustes.calidad, Ajustes.fps, view)
	if title.visible:
		title.write()
	if shift != null:                    # en pausa: lo que ya pidieron también cambia de idioma
		for c in shift.customers:
			c.order.dialogue = Habla.order(c.order)
		hud.write()

## Deja el turno a medias: no suma ni resta nada.
func _quit_to_title() -> void:
	_set_paused(false)
	running = false
	touch.enabled = false
	touch.cancel_all()
	touch.shift = null
	Sfx.stop_ambience()
	_open_title()

func _set_paused(on: bool) -> void:
	options.visible = false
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
	_read_save(career)

## Antes de armar el puesto: la calidad de la pantalla decide qué se compila.
static func prepare(screen: Window) -> void:
	Calidad.tune(Ajustes.calidad, Ajustes.fps, screen)

static func _read_save(into: Career) -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary:
		into.from_dict(d)

## Las telas que se van a ver al abrir: las del taquero de esta partida, las de siempre y las del chalán.
static func wardrobe() -> Array[String]:
	var mine := Career.new()
	_read_save(mine)
	var out: Array[String] = []
	for look: Dictionary in [mine.look(), Career.new().look(), PuestoView.helper_look(1), PuestoView.helper_look(2)]:
		out.append_array(Person.files(look))
	return out
