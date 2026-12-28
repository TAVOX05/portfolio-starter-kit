class_name OptionsScreen
extends Control
## Opciones: gráficos según lo que aguante el teléfono, cuadros por segundo, música, sonidos,
## vibración y puntos de ayuda. Se abre desde el inicio y desde la pausa.

signal closed
signal help_changed(on: bool)
signal tutorial
signal restart

const ROW_H := 60.0

var _help := true
var _sure := false
var _in_shift := false
var _panel := PanelContainer.new()
var _rows := {}                 ## nombre -> {valor: botón}
var _phone := Ui.label("", 21, Color(Ui.PAPEL, 0.75))
var _what := Ui.label("", 21, Color(Ui.PAPEL, 0.75))
var _tutorial: Button
var _restart: Button

func _ready() -> void:
	theme = Ui.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS          # también con el puesto en pausa
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel.add_theme_stylebox_override("panel", Ui.box(Color(0.045, 0.042, 0.047, 0.97), 14, 34, 20))
	add_child(_panel)
	var v := Ui.vbox(7)
	_panel.add_child(v)
	var head := Ui.hbox(20)
	var title := Ui.label("Opciones", 50, Ui.FOSFO, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var done := Ui.button("Listo", close, 30, Ui.FOSFO, Vector2(170, 62))
	done.name = "Listo"
	head.add_child(done)
	v.add_child(head)
	var levels := [["auto", "Automático"]]
	for id: String in Calidad.available():
		levels.append([id, Calidad.LEVELS[id]["nombre"]])
	_row(v, "idioma", "Idioma", Idioma.ALL.map(func(id: String) -> Array: return [id, Idioma.NAME[id]]))
	_row(v, "calidad", "Gráficos", levels)
	v.add_child(_what)
	_row(v, "fps", "Cuadros por segundo", Calidad.rates().map(func(r: int) -> Array: return [r, str(r)]))
	_row(v, "musica", "Música", [["no", "No"], ["bajo", "Bajita"], ["normal", "Normal"]])
	_row(v, "efectos", "Sonidos", [["no", "No"], ["bajo", "Bajitos"], ["normal", "Normales"]])
	_row(v, "vibra", "Vibración", [[false, "No"], [true, "Sí"]])
	_row(v, "ayuda", "Puntos de ayuda", [[false, "No"], [true, "Sí"]])
	var foot := Ui.hbox(14)
	_tutorial = Ui.button("Repetir el tutorial", func() -> void: visible = false; tutorial.emit(), 26, Ui.PAPEL, Vector2(270, ROW_H))
	_restart = Ui.button("", _on_restart, 26, Ui.PAPEL, Vector2(270, ROW_H))
	foot.add_child(_tutorial)
	foot.add_child(_restart)
	_phone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(_phone)
	v.add_child(foot)
	visible = false

func _row(v: VBoxContainer, key: String, text: String, choices: Array) -> void:
	var h := Ui.hbox(8)
	var l := Ui.label(text, 29)
	l.custom_minimum_size = Vector2(290, ROW_H)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	_rows[key] = {}
	for c: Array in choices:
		var b := Ui.button(c[1], _choose.bind(key, c[0]), 27, Ui.PAPEL, Vector2(700.0 / choices.size() - 8.0, ROW_H))
		b.name = "%s_%s" % [key, c[0]]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows[key][c[0]] = b
		h.add_child(b)
	v.add_child(h)

func open(help: bool, in_shift: bool, fresh: bool) -> void:
	_help = help
	_in_shift = in_shift
	_sure = false
	_tutorial.visible = not in_shift
	_restart.visible = not in_shift and not fresh
	visible = true
	_paint()

func close() -> void:
	visible = false
	closed.emit()

func _choose(key: String, value: Variant) -> void:
	if key == "ayuda":
		_help = value
		help_changed.emit(value)
	else:
		Ajustes.put(key, value)
	Sfx.play("tick", -8.0)
	Ajustes.buzz(20)
	_paint()

func _on_restart() -> void:
	if _sure:
		visible = false
		restart.emit()
	else:
		_sure = true
		_paint()

func _paint() -> void:
	for key: String in _rows:
		var now: Variant = _help if key == "ayuda" else Ajustes.get(key)
		for value: Variant in _rows[key]:
			var b: Button = _rows[key][value]
			var on: bool = value == now
			for state: String in ["normal", "hover"]:
				b.add_theme_stylebox_override(state, Ui.box(Ui.FOSFO if on else Color(1, 1, 1, 0.11), 6, 10, 8))
			for c: String in ["font_color", "font_hover_color"]:
				b.add_theme_color_override(c, Ui.TINTA if on else Ui.PAPEL)
	var level: String = Calidad.level(Ajustes.calidad)
	_what.text = {"auto": Idioma.t("Automático: ahora en %s; baja solo si el teléfono se calienta.") % Idioma.t(Calidad.LEVELS[level]["nombre"]), "minimo": "Mínimo: menos detalle y sin sombras. Para teléfonos sencillos o para cuidar la pila.",
		"medio": "Medio: con sombras, imagen un poco menos nítida.", "maximo": "Máximo: todo el detalle del puesto.", "ultra": "Ultra: más nítido y sombras más finas. Calienta y gasta más pila."}[Ajustes.calidad]
	_phone.text = Idioma.t("Tu teléfono: %s\nRecomendado: %s") % [Calidad.gpu_name().get_slice("(", 0).strip_edges().left(26), Idioma.t(Calidad.LEVELS[Calidad.recommended()]["nombre"])]
	_restart.text = "¿Seguro? Toca otra vez" if _sure else "Empezar de cero"
	_restart.add_theme_stylebox_override("normal", Ui.box(Ui.ROJO if _sure else Ui.PAPEL, 6, 16, 8))
	_panel.reset_size()

func _process(_dt: float) -> void:
	if visible:
		_panel.position = ((size - _panel.size) * 0.5).max(Vector2(0, 4))
