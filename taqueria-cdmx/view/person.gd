class_name Person
extends Node3D
## Una persona del puesto: malla con esqueleto, ropa y animaciones. El cliente llega caminando
## por la banqueta, saluda, espera (cada quien a su modo), come, paga y se va caminando.
## El taquero solo "pica".

const WHO := ["godin", "taxista", "antrero", "vecina", "antrera", "poli", "oficial", "taquero"]
const FOR_ARCH := {"godin": ["godin"], "taxista": ["taxista"], "conocedor": ["taxista", "godin"], "vecina": ["vecina"], "antrero": ["antrero", "antrera"], "crudo": ["antrero"], "policia": ["poli", "oficial"]}

const LOD := 0.35
const LOD_FACE := 0.55                                ## a la cara se le nota más el recorte
const CLIP_PACE := 2.0 * 0.29 / (0.6 * 28.0 / 30.0)   ## m/s a los que el pie no patina (build_people.py)
const PACE := 1.32                                    ## paso normal en la calle
const OFFSTAGE := 2.9                                 ## fuera del cuadro
const LANE_IN := -2.35                                ## por dónde llegan
const LANE_OUT := -2.87                               ## por la orilla, casi en la guarnición
const ROOM := 1.15                                    ## m que se guardan al cruzarse
const CLOSE := 0.8                                    ## tan cerca ya no se para: mejor que acabe de pasar
const MOODS := {"espera": ["espera", "mira"], "apura": ["apura", "espera"], "come": ["come"], "paga": ["paga"], "fiesta": ["mira", "espera"]}
const BLINK := 0.17                                   ## lo que dura un parpadeo
const ONCE := ["saluda", "adios", "reniega"]

enum Mode { STAND, WALK, FAREWELL, TURN }

var who := ""
var mode := Mode.STAND
var _anim: AnimationPlayer
var _props := {}                 ## clip -> lo que trae en la mano en ese clip
var _path := Curve3D.new()
var _s := 0.0
var _v := 0.0
var _pace := PACE * randf_range(0.93, 1.08)
var _face := (randf() - 0.5) * 0.35
var _mood := "espera"
var _beat := 0.0
var _left := 0.0                 ## lo que le queda al gesto de ahorita
var _leaving := false
var _dir := 0.0                  ## por qué lado entra o sale

var _cloth: Array[MeshInstance3D] = []
var _wear := {}                  ## malla de ropa del taquero -> MeshInstance3D

var _features := []              ## [malla, {gesto: número}] de lo que se mueve en la cara
var _now := {"feliz": 0.0, "molesto": 0.0, "abre": 0.0, "parpadea": 0.0}
var _blink := randf_range(0.5, 4.0)     ## segundos para el siguiente parpadeo
var _talk := randf() * 6.0

static var _bodies := {}         ## quién -> su modelo; se quedan a la mano: si no, cada cliente que llega se lee otra vez

static func _body(p_who: String) -> PackedScene:
	if not _bodies.has(p_who):
		_bodies[p_who] = load("res://assets/models/gente_%s.glb" % p_who)
	return _bodies[p_who]

static func meet_all() -> void:
	for id: String in WHO:
		_body(id)

## Las texturas que ocupa un atuendo (Career.look()).
static func files(look: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in look.values():
		out.append_array(MaterialLib.cloth_files(id, Db.outfits[id]))
	return out

static func create(p_who: String) -> Person:
	var p := Person.new()
	p.who = p_who
	var body: Node3D = _body(p_who).instantiate()
	p.add_child(body)
	p._anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if p_who == "taquero":
			p._wear[String(mi.name)] = mi
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, MaterialLib.get_mat(mi.mesh.surface_get_material(i).resource_name))
		# La sombra de la ropa basta: piel, pelo y taco no la echan. Y el detalle baja antes que en la comida.
		if not String(mi.name).get_slice("_", 0) in ["Ropa", "Camisa", "Pantalon", "Cabeza"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			p._cloth.append(mi)
		mi.lod_bias = LOD_FACE if String(mi.name) in ["Piel", "Pelo"] else LOD
		if mi.mesh.get_blend_shape_count() > 0:
			var at := {}
			for g: String in p._now:
				at[g] = mi.find_blend_shape_by_name(g)
			p._features.append([mi, at])
		if String(mi.name) == "Taco":
			p._props["come"] = mi
		elif String(mi.name) == "Billete":
			p._props["paga"] = mi
	for a in p._anim.get_animation_list():
		p._anim.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ONCE else Animation.LOOP_LINEAR
	p._play("pica" if p_who == "taquero" else "espera", 0.0, true)
	return p

## Viste al taquero: `look` es pieza -> prenda de data/atuendos.json (Career.look()). Solo se carga lo que trae puesto.
func dress(look: Dictionary) -> void:
	var shirt: String = Db.outfits[look["camisa"]]["corte"]
	var shoes: String = Db.outfits[look["pantalon"]]["corte"]
	var on := {"Mandil": look["mandil"], "Camisa_" + shirt: look["camisa"], "Pantalon": look["pantalon"], "Cabeza_" + String(look["cabeza"]).trim_prefix("cabeza_"): look["cabeza"]}
	for id: String in _wear:
		var mi: MeshInstance3D = _wear[id]
		if on.has(id) and on[id] != "mandil_nada":
			mi.visible = true
			mi.set_surface_override_material(0, MaterialLib.cloth(on[id], Db.outfits[on[id]]))
		elif id.get_slice("_", 0) in ["Mandil", "Camisa", "Cabeza", "Zapatos"] or id.begins_with("Piel_"):
			mi.visible = id in ["Zapatos_" + shoes, "Piel_" + shirt]

## El chalán es más chavo: sin bigote ni machete. Y no echa sombra: es un extra.
func shave() -> void:
	for id: String in _wear:
		_wear[id].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id.to_lower().contains("bigote") or id == "Machete":
			_wear[id].visible = false

## Para lucir la ropa: derecho y sin machete. Si no, pica en su tronco.
func pose(on := true) -> void:
	_wear["Machete"].visible = not on
	_play("posa" if on else "pica", 0.0)

## Si su ropa echa sombra o no.
func shade(on: bool) -> void:
	for mi: MeshInstance3D in _cloth:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Detrás del mostrador no se le ven las piernas: ni se dibujan.
func half(on: bool) -> void:
	for id: String in _wear:
		if (id == "Pantalon" or id.begins_with("Zapatos_")) and _wear[id].layers != (0 if on else 1):
			_wear[id].layers = 0 if on else 1

## Parpadea, sonríe, se enoja y mastica. Solo se toca la malla cuando algo de veras cambió.
func _gesture(dt: float) -> void:
	var clip := _anim.current_animation
	_talk += dt
	_blink -= dt
	if _blink < -BLINK:
		_blink = randf_range(1.8, 5.5)
	var goal := {"feliz": 0.0, "molesto": 0.0, "abre": 0.0}
	if clip == "reniega" or _mood == "apura":
		goal["molesto"] = 1.0 if clip == "reniega" else 0.75
	elif clip in ["saluda", "adios", "posa"] or _mood == "fiesta":
		goal["feliz"] = 1.0
	elif clip == "paga":
		goal["feliz"] = 0.5
	if clip == "come":
		goal["abre"] = maxf(0.0, sin(_talk * 7.5)) * 0.42
	elif clip in ["saluda", "reniega"]:
		goal["abre"] = maxf(0.0, sin(_talk * 11.0) * sin(_talk * 3.1)) * 0.5
	for g: String in _now:
		var v := sin(PI * clampf(-_blink / BLINK, 0.0, 1.0)) if g == "parpadea" else lerpf(_now[g], goal[g], 1.0 - exp(-(16.0 if g == "abre" else 6.0) * dt))
		if absf(v - float(_now[g])) < 0.004 and not (v == 0.0 and _now[g] != 0.0):
			continue
		_now[g] = v
		for f: Array in _features:
			(f[0] as MeshInstance3D).set_blend_shape_value(f[1][g], v)


func _play(clip: String, blend := 0.35, at_random := false) -> void:
	for k: String in _props:
		(_props[k] as Node3D).visible = k == clip
	if _anim.current_animation != clip:
		_anim.play(clip, blend)
	_anim.speed_scale = randf_range(0.93, 1.07) if clip not in ["camina", "pasitos"] else 1.0
	_left = _anim.current_animation_length / _anim.speed_scale
	if at_random:
		_anim.seek(randf() * _anim.current_animation_length, true)

# --- Lo que le pide la vista --------------------------------------------------

## Entra a cuadro por un lado, camina por la banqueta y se acomoda en su lugar.
func walk_in(spot: Vector3) -> void:
	var side := _side(spot.x)
	_path.clear_points()
	_path.add_point(Vector3(side * OFFSTAGE, 0, LANE_IN), Vector3.ZERO, Vector3(-side * 0.5, 0, 0))
	_path.add_point(Vector3(spot.x + side * 0.42, 0, LANE_IN), Vector3(side * 0.3, 0, 0), Vector3(-side * 0.34, 0, 0))
	_path.add_point(spot, Vector3(0, 0, -0.55), Vector3.ZERO)
	_start_walk(_pace)

## Se forma atrás, viendo a la barra, hasta que haya lugar.
func queue_up(spot: Vector3) -> void:
	var side := _side(spot.x)
	_path.clear_points()
	_path.add_point(Vector3(side * OFFSTAGE, 0, LANE_IN), Vector3.ZERO, Vector3(-side * 0.6, 0, 0))
	_path.add_point(spot, Vector3(side * 0.5, 0, -0.18), Vector3.ZERO)
	_start_walk(_pace * 1.15)

## Ya le tocó: da el paso a su lugar en la barra.
func step_up(spot: Vector3) -> void:
	_path.clear_points()
	_path.add_point(position, Vector3.ZERO, Vector3(0, 0, 0.18))
	_path.add_point(spot, Vector3(0, 0, -0.35), Vector3.ZERO)
	_start_walk(0.3)

## Se despide según cómo le fue, se da la vuelta y se va; al salir de cuadro desaparece.
func walk_out(happy: bool) -> void:
	_leaving = true
	var side := _side(position.x)
	_path.clear_points()
	_path.add_point(position, Vector3.ZERO, Vector3(side * 0.10, 0, -0.45))
	_path.add_point(Vector3(position.x + side * 0.75, 0, LANE_OUT), Vector3(-side * 0.40, 0, 0.12), Vector3(side * 0.3, 0, 0))
	_path.add_point(Vector3(side * OFFSTAGE, 0, LANE_OUT))
	if mode == Mode.WALK:            # ni alcanzó a llegar
		_start_walk(_v)
		return
	mode = Mode.FAREWELL
	_play("adios" if happy else "reniega", 0.25)

## Ya está en su lugar, sin caminata (para el inicio y las capturas).
func settle(spot: Vector3) -> void:
	mode = Mode.STAND
	position = spot
	rotation.y = _face
	_play(_mood, 0.0, true)

## Qué anda haciendo en la barra: "espera", "apura", "come" o "paga".
## En la Fiesta se mecen con la rola; al acabar se quedan derechos.
func _dance(dt: float) -> void:
	var on := _mood == "fiesta"
	if not on and rotation.z == 0.0 and position.y == 0.0:
		return
	_beat += dt
	rotation.z = 0.055 * sin(_beat * 6.0 + _face * 9.0) if on else move_toward(rotation.z, 0.0, dt * 0.3)
	position.y = 0.022 * absf(sin(_beat * 6.0 + _face * 9.0)) if on else move_toward(position.y, 0.0, dt * 0.2)

func feel(mood: String) -> void:
	if mood == _mood:
		return
	_mood = mood
	if mode == Mode.STAND and (_anim.current_animation not in ONCE or mood == "come"):
		_pick()

# --- Movimiento ---------------------------------------------------------------

## El lado más cercano, o el otro si por ahí ya viene o se va alguien en sentido contrario.
func _side(x: float) -> float:
	_dir = signf(x) if absf(x) > 0.5 else (1.0 if randf() < 0.5 else -1.0)
	if _busy(_dir) and not _busy(-_dir):
		_dir = -_dir
	return _dir

func _busy(side: float) -> bool:
	for n in get_parent().get_children():
		var o := n as Person
		if o != null and o != self and o.mode != Mode.STAND and o._leaving != _leaving and o._dir == side:
			return true
	return false

func _start_walk(v: float) -> void:
	mode = Mode.WALK
	_s = 0.0
	_v = v
	if not _leaving:
		position = _path.sample_baked(0.0)
		rotation.y = _heading(0.0)
	_play("camina", 0.0 if not _leaving else 0.25, not _leaving)

func _heading(s: float) -> float:
	var d := _path.sample_baked(s + 0.06) - _path.sample_baked(maxf(s - 0.02, 0.0))
	return atan2(d.x, d.z) if d.length_squared() > 0.000001 else rotation.y

func _process(dt: float) -> void:
	if is_visible_in_tree():
		_gesture(dt)
	if who == "taquero":             # él no se mueve de su tronco
		return
	_left -= dt
	match mode:
		Mode.WALK:
			_walk(dt)
		Mode.STAND:
			if _left <= 0.0:
				_pick()
			_dance(dt)
		Mode.FAREWELL:
			if _left <= 0.35 and not _blocked():
				mode = Mode.TURN
				_play("pasitos", 0.3)
		Mode.TURN:
			var goal := _heading(0.0)
			rotation.y = rotate_toward(rotation.y, goal, dt * 4.4)
			if absf(angle_difference(rotation.y, goal)) < 0.55 and not _blocked():
				_start_walk(0.55)

func _walk(dt: float) -> void:
	var length := _path.get_baked_length()
	var rest := length - _s
	var top := _pace
	if not _leaving:                 # frena al llegar, con pasos más cortos
		top = minf(_pace, sqrt(2.0 * 1.5 * rest) + 0.12)
	var wait := _blocked()
	_v = move_toward(_v, 0.0 if wait else top, dt * (6.0 if wait else 4.0))
	_s = minf(_s + _v * dt, length)
	var clip := "pasitos" if wait and _v < 0.2 else "camina"
	if _anim.current_animation != clip:
		_play(clip, 0.25)
	_anim.speed_scale = clampf(_v / CLIP_PACE, 0.4, 1.6)
	position = _path.sample_baked(_s, true)
	var goal := _heading(_s) if rest > 0.10 else _face
	rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-9.0 * dt))
	if length - _s > 0.015:
		return
	if _leaving:
		queue_free()
		return
	mode = Mode.STAND
	_play("saluda" if _mood != "come" else "come", 0.3)

## ¿Le toca esperarse? Quien llega se para antes de dar la vuelta a su lugar mientras alguien va
## saliendo por ahí; si ya la dio, es quien se va el que lo deja acomodarse. En fila, espera el de atrás.
func _blocked() -> bool:
	var ahead := Vector3(sin(rotation.y), 0, cos(rotation.y))
	for n in get_parent().get_children():
		var o := n as Person
		if o == null or o == self or o.mode == Mode.STAND:
			continue
		var gap := o.position - position
		if o._leaving != _leaving:
			if _leaving:
				if mode != Mode.WALK and absf(gap.x) < (ROOM if o._committed() else CLOSE):
					return true
			elif not _committed() and o.position.z > LANE_OUT + 0.12 and absf(gap.x) < ROOM and gap.x * _dir < 0.35 \
					and (o.mode == Mode.WALK or absf(gap.x) > CLOSE):
				return true
		elif mode == Mode.WALK and o.mode == Mode.WALK and gap.length() < 0.95 and gap.normalized().dot(ahead) > 0.35 \
				and ahead.dot(Vector3(sin(o.rotation.y), 0, cos(o.rotation.y))) > 0.5:
			return true
	return false

## Ya va dando la vuelta hacia la barra: no se detiene.
func _committed() -> bool:
	return mode == Mode.WALK and not _leaving and position.z > LANE_IN + 0.04

## Al terminar cada gesto escoge el que sigue; termina de voltearse mientras tanto.
func _pick() -> void:
	var clips: Array = MOODS[_mood]
	_play(clips[0] if randf() < 0.6 else clips.back(), 0.45)
	if absf(angle_difference(rotation.y, _face)) > 0.02:
		create_tween().tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, _face), 0.4)
