class_name ChaseView
extends Control
## Letreros del mini juego del perro: a qué le tiras, cuántos le faltan y qué tan cerca está.

const DROPS := 16

var chase: DogChase
var scene: DogScene
var teach := false             ## la primera vez se marca a dónde hay que tirar
var _splash: Array[Dictionary] = []
var _t := 0.0
var _said := ""

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func start(c: DogChase, s: DogScene, p_teach: bool) -> void:
	chase = c
	scene = s
	teach = p_teach
	_splash.clear()
	_said = ""
	_t = 0.0
	visible = true
	c.thrown.connect(func() -> void: Sfx.play("whoosh", -5.0))
	c.landed.connect(_on_landed)
	Sfx.play("bark", -2.0)

func stop() -> void:
	visible = false
	chase = null

func _on_landed(at: Vector2, hit: bool) -> void:
	_splash.append({"at": at, "t": 0.0, "hit": hit})
	Sfx.play("splash", -2.0 if hit else -7.0)
	if hit:
		_said = "¡Le diste!" if chase.hits < chase.need else ("¡Puro tino!" if chase.is_perfect() else "¡Córrele, perro!")
		Input.vibrate_handheld(60)
		_t = 0.0
	elif chase.hits == 0 and chase.throws >= 2:
		_said = "Tírale más adelante"
		_t = 0.0

func _process(dt: float) -> void:
	if chase == null:
		return
	_t += dt
	for s in _splash:
		s["t"] += dt
	_splash = _splash.filter(func(s: Dictionary) -> bool: return s["t"] < 0.7)
	if chase.state == DogChase.State.DONE and not chase.won and _said != "¡Se lo llevó!":
		_said = "¡Se lo llevó!"
		_t = 0.0
	queue_redraw()

func _draw() -> void:
	if chase == null:
		return
	for s in _splash:
		_draw_splash(s)
	for d in chase.drops:                          # sombra de dónde va a caer
		var c := scene.screen(d["to"])
		draw_set_transform(c, 0.0, Vector2(1.0, 0.42))
		draw_arc(Vector2.ZERO, 46.0 - 22.0 * float(d["t"]) / float(d["dur"]), 0, TAU, 32, Color(0.75, 0.92, 1.0, 0.9), 6.0, true)
		draw_set_transform(Vector2.ZERO)
	if teach and chase.can_throw() and chase.state != DogChase.State.FLEE:
		var c := scene.screen(chase.lead(), 0.1)
		draw_arc(c, 40.0 + 6.0 * sin(_t * 9.0), 0, TAU, 36, Ui.FOSFO, 6.0, true)
		draw_line(c - Vector2(16, 0), c + Vector2(16, 0), Ui.FOSFO, 5.0)
		draw_line(c - Vector2(0, 16), c + Vector2(0, 16), Ui.FOSFO, 5.0)
	_draw_top()
	if _said != "":
		var a := clampf((1.1 - _t) / 0.3, 0.0, 1.0) if chase.state != DogChase.State.DONE else 1.0
		_word(_said, Vector2(size.x * 0.74, size.y * 0.88), 78, Color(Ui.ROSA if _said == "¡Se lo llevó!" else Ui.FOSFO, a), 1.0 + 0.8 * exp(-_t * 10.0))

func _draw_top() -> void:
	var mid := size.x * 0.5
	if chase.state == DogChase.State.READY:        # luego se quita: el perro necesita la pantalla
		_word("¡Un perro!", Vector2(mid, size.y * 0.36), 92, Ui.FOSFO, 1.0 + 0.8 * exp(-_t * 10.0))
		_word("Aviéntale agua: toca hacia dónde va a pasar", Vector2(mid, size.y * 0.36 + 72.0), 34, Ui.PAPEL)
	var w := 420.0                                 # qué tan cerca está de la carne
	var r := Rect2(mid - w * 0.5, 22, w, 18)
	draw_style_box(Ui.box(Color(0, 0, 0, 0.7), 8, 0, 0), r.grow(5))
	if chase.danger() > 0.03:
		draw_style_box(Ui.box(Ui.ROSA if chase.danger() > 0.66 else Ui.NARANJA, 6, 0, 0), Rect2(r.position, Vector2(w * chase.danger(), r.size.y)))
	for i in chase.need:                           # una gota por jicarazo que aguanta
		var c := Vector2(r.end.x + 40.0 + i * 46.0, 34)
		var col := Color("4fc3f7") if i < chase.hits else Color(0.25, 0.25, 0.28, 0.9)
		draw_circle(c, 20, Color(0, 0, 0, 0.7))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -20), c + Vector2(9, -5), c + Vector2(-9, -5)]), col)
		draw_circle(c + Vector2(0, 2), 11, col)

func _draw_splash(s: Dictionary) -> void:
	var k: float = s["t"] / 0.7
	var c := scene.screen(s["at"], 0.12 if s["hit"] else 0.0)
	var big := 1.5 if s["hit"] else 1.0
	for i in DROPS:
		var a := TAU * i / DROPS
		var v := Vector2(cos(a) * 130.0, sin(a) * 45.0 - 150.0 - 60.0 * (i % 3)) * big
		var p := c + v * k * 0.8 + Vector2(0, 330.0 * big) * k * k
		draw_circle(p, (9.0 - 7.0 * k) * big, Color(0.72, 0.90, 1.0, 0.9 * (1.0 - k)))
	draw_set_transform(c, 0.0, Vector2(1.0, 0.42))
	draw_arc(Vector2.ZERO, 30.0 + 80.0 * k * big, 0, TAU, 36, Color(0.72, 0.90, 1.0, 0.7 * (1.0 - k)), 7.0, true)
	draw_set_transform(Vector2.ZERO)

func _word(text: String, at: Vector2, size_px: int, color: Color, pop := 1.0) -> void:
	var base := 96 if size_px > 70 else 48            # los mismos dos tamaños que usa Juice
	var w := Ui.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x
	draw_set_transform(at, 0.0, Vector2.ONE * pop * size_px / base)
	draw_string_outline(Ui.title_font, Vector2(-w * 0.5, base * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, base / 6, Color(0.05, 0.03, 0.05, color.a))
	draw_string(Ui.title_font, Vector2(-w * 0.5, base * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, color)
	draw_set_transform(Vector2.ZERO)
