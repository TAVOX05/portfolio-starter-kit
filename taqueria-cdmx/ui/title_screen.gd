class_name TitleScreen
extends Control
## Pantalla de inicio: el puesto prendido al fondo y lo indispensable para empezar.

signal play
signal practice
signal restart
signal leave

var career: Career
var _box: VBoxContainer
var _sure := false        ## ya tocó una vez «Empezar de cero»

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.02, 0.025, 0.96), Color(0.02, 0.02, 0.025, 0.86), Color(0.02, 0.02, 0.025, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.42, 0.78])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

func open(p_career: Career) -> void:
	career = p_career
	_sure = false
	visible = true
	rebuild()

func rebuild() -> void:
	if _box != null:
		_box.queue_free()
	_box = Ui.vbox(12)
	add_child(_box)
	var t := Ui.label("La Última y\nNos Vamos", 104, Ui.FOSFO, true)
	t.add_theme_constant_override("line_spacing", -30)
	_box.add_child(t)
	var fresh := career.day == 1 and career.reputation == 0
	_box.add_child(Ui.label("Tu puesto de tacos en la banqueta." if fresh else "Día %d. Traes %s y tu fama va en %d." % [career.day, Ui.money(career.money), career.reputation], 28))
	var air := Control.new()
	air.custom_minimum_size = Vector2(0, 8)
	_box.add_child(air)
	_box.add_child(Ui.button("Abrir el changarro" if fresh else "Seguir con el día %d" % career.day, func() -> void: play.emit(), 40, Ui.FOSFO, Vector2(482, 88)))
	var row := Ui.hbox(12)
	row.add_child(Ui.button("Tutorial", func() -> void: practice.emit(), 28, Ui.PAPEL, Vector2(235, 64)))
	row.add_child(Ui.button(music_text(), func() -> void: Sfx.set_music(not Sfx.music_on); rebuild(), 28, Ui.PAPEL, Vector2(235, 64)))
	_box.add_child(row)
	var foot := Ui.hbox(12)
	foot.add_child(Ui.button("Salir", func() -> void: leave.emit(), 24, Ui.PAPEL, Vector2(235, 56)))
	if not fresh:
		foot.add_child(Ui.button("¿Seguro? Toca otra vez" if _sure else "Empezar de cero", _restart, 24, Ui.ROJO if _sure else Ui.PAPEL, Vector2(235, 56)))
	_box.add_child(foot)
	_box.reset_size()
	_place.call_deferred()

func _place() -> void:
	_box.position = Vector2(110, (size.y - _box.size.y) * 0.5)

static func music_text() -> String:
	return "Música: sí" if Sfx.music_on else "Música: no"

func _restart() -> void:
	if _sure:
		restart.emit()
	else:
		_sure = true
		rebuild()
