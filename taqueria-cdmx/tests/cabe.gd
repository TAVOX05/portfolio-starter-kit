extends "res://tests/screens.gd"
## Que todo quepa en los cinco idiomas: pasa por las pantallas y avisa si un letrero se sale, se corta o
## no alcanza en su papel.
##   IDIOMA=ja godot --headless --fixed-fps 60 --path . -s tests/cabe.gd     (sin IDIOMA, los cinco)
const STAGES := ["idioma", "inicio", "opciones", "tutorial", "tutorial2", "pausa", "turno", "banda", "evento", "evento2", "gas", "lluvia", "corte", "corte2", "corte0", "cuentas", "mejoras", "equipo", "ropa", "rolas", "rolas2", "insumos", "camino", "camino2", "candado", "candado2", "candado3", "corte_candado", "corte_final", "etapa", "final", "final2", "compra", "estreno_cartulina_2"]
var _langs: Array = Idioma.ALL.duplicate()
var _wrong := {}
var _seen_labels := 0

func _initialize() -> void:
	if OS.has_environment("IDIOMA"):
		_langs = [OS.get_environment("IDIOMA")]
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	super()
	_todo = STAGES.duplicate()
	Idioma.use(_langs[0])
	_flat = true

func _process(_dt: float) -> bool:
	if main.curtain.visible:
		return false
	if _now != "":
		_settle += 1
		main.running = false
		if _settle < 5:
			return false
		_look()
		_shop_margin()
		_now = ""
		main._set_paused(false)
	if _todo.is_empty():
		_coach_lines()
		_langs.pop_front()
		if _langs.is_empty():
			for w: String in _wrong:
				printerr("FALLA: ", w)
			print("cabe: %d letreros revisados, %d fallas" % [_seen_labels, _wrong.size()])
			OS.delay_msec(20)
			quit(0 if _wrong.is_empty() else 1)
			return true
		Idioma.use(_langs[0])
		_todo = STAGES.duplicate()
	_now = _todo.pop_front()
	_settle = 0
	_stage(_now)
	return false

func _look() -> void:
	var screen := Rect2(Vector2.ZERO, main.hud.size).grow(3.0)
	for c: Control in root.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or c.modulate.a < 0.1:
			continue
		var text := c.tr(c.text) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else String(c.text)
		if text.strip_edges() == "":
			continue
		_seen_labels += 1
		var f := c.get_theme_font("font")
		var px := c.get_theme_font_size("font_size")
		var wide := 0.0
		for line in text.split("\n"):
			wide = maxf(wide, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var wraps := c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
		if not wraps and wide > c.size.x + 2.0:
			_say_wrong(c, text, "mide %d y tiene %d" % [wide, c.size.x])
		if c is Button and c.get_theme_stylebox("normal") is StyleBoxTexture and wide > c.size.x * 0.84:
			_say_wrong(c, text, "no cabe en su papel")
		if c is Button and c.get_theme_stylebox("normal") is StyleBoxFlat and c.get_theme_stylebox("normal") != ThemeDB.get_default_theme().get_stylebox("normal", "Button") and not (c as Button).flat and wide > c.size.x - 10.0:
			_say_wrong(c, text, "roza la orilla de su botón")
		var word := 0.0                  # un renglón que se dobla no debe partir palabras
		for w in text.replace("\n", " ").split(" "):
			word = maxf(word, f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if wraps and Idioma.now in ["es", "en", "nah"] and word > c.size.x + 1.0:
			_say_wrong(c, text, "parte una palabra")
		var r := c.get_global_rect()
		if c is Button and c.get_theme_stylebox("normal") is StyleBoxTexture:
			r = r.grow(-18.0)            # los picos de la estrella y el vaivén
		var slides := false              # lo que está en el carrusel sí puede salirse: se recorre
		var up := c.get_parent()
		while up != null:
			slides = slides or up is Carousel or up is ScrollContainer
			up = up.get_parent()
		if not slides and (r.position.y < screen.position.y or r.end.y > screen.end.y or r.position.x < screen.position.x or r.end.x > screen.end.x):
			_say_wrong(c, text, "se sale de la pantalla: %s" % r)

func _say_wrong(c: Control, text: String, why: String) -> void:
	_wrong["%s · %s · «%s» %s" % [Idioma.now, _now, text.replace("\n", " / ").left(60), why]] = true

## La tienda respeta su margen de los dos lados: en unos teléfonos ahí está la cámara.
func _shop_margin() -> void:
	if main.shop.visible and main.shop._body.get_global_rect().end.x > main.hud.size.x - 90.0:
		_wrong["%s · %s · la tienda se ensancha hasta %d" % [Idioma.now, _now, main.shop._body.get_global_rect().end.x]] = true

## Todas las frases del compadre, en su recuadro: a la derecha de la cuenta y antes del bote.
func _coach_lines() -> void:
	var from := FileAccess.get_file_as_string("res://ui/coach.gd")
	var table: Dictionary = Db._load("idiomas")
	for m in RegEx.create_from_string("\"([^\"\\n]+)\"").search_all(from):
		if not table.has(m.get_string(1)):
			continue
		var text := Idioma.t(m.get_string(1)).replace("%d", "3").replace("%s", Idioma.t("longaniza"))
		_seen_labels += 1
		var room: float = 1600.0 - 120.0 - main.hud.score.get_global_rect().end.x - 16.0 - 32.0
		var wide := Ui.text_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		if wide > room:
			_wrong["%s · compadre · «%s» mide %d y tiene %d" % [Idioma.now, text, wide, room]] = true
