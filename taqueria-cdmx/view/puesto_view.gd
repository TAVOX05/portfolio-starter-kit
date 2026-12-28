class_name PuestoView
extends Node3D
## Pinta el estado de Shift/Kitchen. Solo lee: ninguna regla del juego vive aquí.

const FOV_H := 90.0
const CREW := Vector3(0.66, 0, 0.71)      ## dónde se para el taquero, junto a su tronco
const CAR := Vector3(0.45, -0.14, -4.95)     ## el coche de enfrente
const TOP_EDGE := deg_to_rad(-13.0)
const DRINK_TINT := {"refresco_cola": Color(0.10, 0.025, 0.012), "refresco_toronja": Color(0.90, 0.26, 0.18), "refresco_manzana": Color(0.80, 0.40, 0.03)}
const BITS := 44            ## pedacitos por ración ya picada
## Cómo queda cada carne bajo el machete: [cuánta es hebra y no trozo, tamaño, qué tan plana].
## Visto en fotos de taquería: trozos y migajas revueltos, nunca cubitos iguales.
const CUT := {"suadero": [0.40, 1.0, 0.9], "longaniza": [0.12, 0.82, 1.0], "tripa": [0.45, 0.95, 0.9], "cabeza": [0.24, 1.0, 1.0], "lengua": [0.0, 1.05, 0.95], "pastor": [0.78, 1.15, 0.7]}
const STEAMED := ["cabeza", "lengua"]   ## al vapor: menos pedazos, pero gruesos y macizos
const PARTY_BULBS := [Color(1.0, 0.30, 0.62), Color(1.0, 0.72, 0.20), Color(1.0, 0.42, 0.40), Color(1.0, 0.86, 0.42)]
const LINE := [Vector3(-1.62, 0, -1.70), Vector3(1.42, 0, -1.78)]     ## dónde se forman los que no caben
const REFRESH := 0.08       ## el shader anima cada cuadro; la geometría se rehace a ~12 Hz

@onready var camera: Camera3D = $Camera
@onready var bulb: OmniLight3D = $Luces/Foco
@onready var WARM_BULB: Color = bulb.light_color
@onready var env: WorldEnvironment = $Ambiente

static var detail := 1.0                 ## cuántos pedacitos se dibujan; lo baja la calidad mínima

var shift: Shift
var held: MeatPiece                     ## tanda que trae la pinza
var held_pos := Vector3.ZERO
var drag_plate := -1
var drag_plate_pos := Vector3.ZERO
var humidity := 0.45
var _nodes := {}
var _cine := false                     ## la ve la cámara del inicio, no la del taquero
var _line: Array[Person] = []          ## los de la banda que esperan de pie atrás
var _s := {}
var _seats := {}
var _t := 0.0
var _clock := 0.0
var _peel := 0.0                       ## 0 tapada con el plástico, 1 destapada
var _chop_anim := 0.0
var _chop_at := 0
var _noise_flicker := FastNoiseLite.new()
var _crew: Person                       ## el taquero: solo sale en las tomas del inicio, en el turno eres tú
var _helper: Person                     ## el chalán, cuando ya lo contrataste
var _old_machete: Mesh
var _gear := Equipo.new()               ## lo que has comprado para el puesto
var _clothes := {}                      ## la ropa que trae el taquero
var _floor: MeshInstance3D              ## el piso de mosaico del local propio
var _crew_light: SpotLight3D
var _string_light: OmniLight3D        ## lo que alumbran los foquitos a la gente
var _glass := {}
var _pina_mesh: Mesh
var _shine := true                     ## vapor y resplandor, según la calidad
var _memo := {}                        ## pedazo de la mesa -> [firma, número, {enjambre: lo que puso}]
var _made := 0

func _ready() -> void:
	for file: String in ["puesto", "comida", "calle", "coche"]:
		var root: Node3D = (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			_nodes[String(mi.name)] = mi
			_dress(mi)
		if file == "comida":
			_pina_mesh = _mesh("PinaRebanada")
			_build_swarms()
			root.free()
		else:
			add_child(root)
	_place_props()
	_dress_street()
	add_child(_gear)
	_hide_small_from_street()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	_warm_up_steam()

static func _dress(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		if src != null and src.resource_name.begins_with("M_"):
			mi.set_surface_override_material(i, MaterialLib.get_mat(src.resource_name))

func _mesh(id: String) -> Mesh:
	return (_nodes[id] as MeshInstance3D).mesh

func _build_swarms() -> void:
	var meat := MaterialLib.get_mat("M_carne")
	var spec := {
		"Suadero": [230, meat, true], "Longaniza": [70, meat, true], "Tripa": [130, meat, true], "Trozo": [1300, meat, false],
		"Hebra": [1300, meat, false], "Cabeza": [96, meat, true], "Lengua": [60, meat, true], "Maciza": [420, meat, false],
		"Cebolla": [900, MaterialLib.get_mat("M_cebolla"), false], "Cilantro": [900, MaterialLib.get_mat("M_cilantro"), false],
		"PinaRebanada": [50, MaterialLib.get_mat("M_pina"), false], "Limon": [24, MaterialLib.get_mat("M_limon"), false],
	}
	for id: String in spec:
		_s[id] = Swarm.create(_mesh(id), spec[id][0], spec[id][1], spec[id][2])
		add_child(_s[id])

func _clone(id: String, at: Vector3, mat := "", yaw := 0.0) -> MeshInstance3D:
	var c := (_nodes[id] as MeshInstance3D).duplicate() as MeshInstance3D
	c.position = at
	c.rotation.y = yaw
	c.visible = true
	add_child(c)
	if mat != "":
		c.material_override = MaterialLib.get_mat(mat)
	return c

## Varios iguales que nunca se mueven: un dibujo en lugar de uno por cada uno.
func _bunch(id: String, at: Array[Transform3D]) -> MultiMeshInstance3D:
	var src := _nodes[id] as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = src.get_active_material(0)
	add_child(out)
	return out

func _tinted(id: String, tint: Color) -> StandardMaterial3D:
	var m := MaterialLib.get_mat(id).duplicate() as StandardMaterial3D
	m.albedo_color = tint
	return m

func _place_props() -> void:
	var at := {"Trompo": Layout.TROMPO, "TrompoBase": Layout.TROMPO, "Pina": Layout.TROMPO + Vector3(0, 0.545, 0), "QuemadorTrompo": Layout.TROMPO + Vector3(0, 0, -0.27),
		"Vaporera": Layout.STEAMER, "Plastico": Layout.STEAMER, "Tronco": Layout.BLOCK, "Comal": Layout.COMAL,
		"Servilletero": Vector3(-0.80, 1.074, -0.80), "Tanque": Vector3(1.72, 0, 0.18),
		"Foco": Vector3(0.10, 1.98, -0.36), "Coche": CAR, "CocheNeon": CAR}
	for id: String in at:
		(_nodes[id] as Node3D).position = at[id]
	(_nodes["Comal"] as Node3D).scale.x = Layout.COMAL_SCALE
	($Luces/LumbreTrompo as Node3D).position.x = Layout.TROMPO.x
	for id: String in ["Charola", "Plato", "Bolsa", "Bote", "SalseraContenido", "Tortilla", "Refresco"]:
		(_nodes[id] as Node3D).visible = false
	for m: String in Layout.TRAYS:
		_nodes["tray_" + m] = _clone("Charola", Layout.TRAYS[m])
	for i in 3:
		_nodes["plate%d" % i] = _clone("Plato", Layout.PLATES[i])
		_nodes["bag%d" % i] = _clone("Bolsa", Layout.PLATES[i], "", PI * (i % 2))
		(_nodes["plate%d" % i] as Node3D).scale = Vector3(1.22, 1, 0.92)
		(_nodes["bag%d" % i] as Node3D).scale = Vector3(1.22, 1, 0.92)
	_nodes["bowl_pina"] = _clone("Bote", Layout.BOWLS["pina"])      # suelto: sale con el trompo
	(_nodes["bowl_pina"] as Node3D).scale = Vector3.ONE * Layout.BOWL_SCALE
	var bowls: Array[Transform3D] = []
	for b: String in Layout.BOWLS:
		if b != "pina":
			bowls.append(Transform3D(Basis.from_scale(Vector3.ONE * Layout.BOWL_SCALE), Layout.BOWLS[b]))
	for e: String in Layout.EXTRAS:
		bowls.append(Transform3D(Basis.IDENTITY, Layout.EXTRAS[e]))
	_bunch("Bote", bowls)
	for pair: Array in [["salsa_verde", Color(0.21, 0.30, 0.035)], ["salsa_roja", Color(0.42, 0.055, 0.018)], ["salsa_arbol", Color(0.50, 0.12, 0.012)]]:
		var s := _clone("SalseraContenido", Layout.EXTRAS[pair[0]] + Vector3(0, 0.05, 0))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.material_override = _tinted("M_salsa", pair[1])
	for x: String in Layout.DRINKS:
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://shaders/refresco.gdshader")
		glass.set_shader_parameter("tinte", DRINK_TINT[x])
		var pair := _bunch("Refresco", [Transform3D(Basis.IDENTITY, Layout.DRINKS[x]), Transform3D(Basis.IDENTITY, Layout.DRINKS[x] + Vector3(0.035, 0, -0.075))])
		pair.material_override = glass
		_nodes[x] = pair
		_glass[x] = glass
	for i in 3:
		_nodes["bottle%d" % i] = _clone("Refresco", Layout.PLATES[i])
		(_nodes["bottle%d" % i] as Node3D).visible = false
	_s["Tortilla"] = Swarm.create(_mesh("Tortilla"), 84, MaterialLib.get_mat("M_tortilla"), false)
	add_child(_s["Tortilla"])
	_old_machete = _mesh("Machete")
	(_nodes["Machete"] as Node3D).position = Layout.BLOCK + Vector3(-0.02, 0.128, 0.19)
	(_nodes["Lona"] as Node3D).visible = true
	for id: String in ["QuemadorTrompo", "Lona", "Plastico", "Fachada", "Asfalto", "Banqueta", "Cortinas", "PosteCables", "Ventanas", "Manteca", "Coche", "CocheNeon"]:
		(_nodes[id] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# El farol solo alumbra el coche y su pedazo de calle: el puesto conserva su luz.
	for id: String in ["Coche", "Asfalto"]:
		(_nodes[id] as MeshInstance3D).layers = 3
	for id: String in ["Trompo", "Pina", "Machete"]:
		_nodes["sombra_" + id] = _shadow_twin(_nodes[id], id != "Machete")

## Mientras nada se mueva, el motor deja las sombras como estaban; pero si algo gira o se anima solo las repite
## todas en cada cuadro. Por eso la sombra de lo que gira la echa un gemelo que no se ve: `loose`, el gemelo se
## queda donde está y _refresh() lo va alcanzando, que en la sombra no se nota.
func _shadow_twin(of: MeshInstance3D, loose: bool) -> MeshInstance3D:
	var t := MeshInstance3D.new()
	t.mesh = of.mesh
	for i in of.mesh.get_surface_count():
		t.set_surface_override_material(i, of.get_active_material(i))
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	t.top_level = loose
	of.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	of.add_child(t)
	if loose:
		t.global_transform = of.global_transform
	return t

## Los trastes chicos de la mesa quedan detrás de la gente en las tomas de la calle: ahí ni se dibujan.
func _hide_small_from_street() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var side := (g.global_transform.basis * g.get_aabb().size).abs()
		if (g is MeshInstance3D and maxf(side.x, maxf(side.y, side.z)) < 0.30 and g.global_position.y > 0.8 and g.global_position.y < 1.5) or (g is MultiMeshInstance3D and g.name != "Foquitos"):
			g.visibility_range_end = 2.9

## Lo que solo se ve desde la calle: barda rotulada, cenefa y foquitos.
func _dress_street() -> void:
	var wall := _sign("barda", Vector2(12.0, 4.1), Vector3(0.2, 2.05, 1.95))
	var wm := wall.material_override as StandardMaterial3D
	wm.normal_enabled = true
	wm.normal_texture = load("res://assets/textures/pared_normal.png")
	wm.normal_scale = 0.7
	var strip := _sign("cenefa", Vector2(3.3, 0.32), Vector3(0, 2.0, -1.41))
	(strip.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	# La tela deja pasar la luz del foco de adentro.
	(strip.material_override as StandardMaterial3D).emission_enabled = true
	(strip.material_override as StandardMaterial3D).emission_texture = load("res://assets/textures/cenefa.png")
	(strip.material_override as StandardMaterial3D).emission_energy_multiplier = 0.32
	(strip.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var bulbs := MultiMesh.new()
	bulbs.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.017
	ball.height = 0.040
	ball.radial_segments = 10
	ball.rings = 5
	bulbs.mesh = ball
	bulbs.instance_count = 27
	for i in 27:
		var t := i / 26.0
		var sag := 0.05 * absf(sin(t * PI * 4.0))
		bulbs.set_instance_transform(i, Transform3D(Basis(), Vector3(lerpf(-1.62, 1.62, t), 2.17 - sag, -1.45)))
	var string := MultiMeshInstance3D.new()
	string.name = "Foquitos"
	string.multimesh = bulbs
	string.material_override = MaterialLib._glow(Color(1.0, 0.72, 0.38), 5.0)
	string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(string)

func _sign(tex: String, size: Vector2, at: Vector3) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = at
	mi.rotation.y = PI
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.roughness = 0.88
	mi.material_override = m
	add_child(mi)
	return mi

## Pone en el puesto todo lo que ya compró, con su nivel, y viste al taquero.
func furnish(career: Career) -> void:
	var levels := {}
	for id: String in Db.upgrades:
		levels[id] = career.level_of(id)
	_gear.show_levels(levels)
	_place_machete(levels["machete_carbono"])
	_hire(levels["chalan"])
	_own_place(levels["taqueria_nocturna"] > 0)
	_clothes = career.look()
	if _crew != null:
		_crew.dress(_clothes)

func _place_machete(level: int) -> void:
	var m := _nodes["Machete"] as MeshInstance3D
	var mesh: Mesh = Equipo.parts()["Machete%d" % level] if level > 0 else _old_machete
	if m.mesh != mesh:
		m.mesh = mesh
		m.material_override = MaterialLib.get_mat("M_equipo") if level > 0 else null
		(_nodes["sombra_Machete"] as MeshInstance3D).mesh = mesh

## El motor toma el reflejo de la calle una sola vez. Se repite cuando ya salió todo: si no, el acero y el
## plástico de la vaporera reflejan una calle vacía. Moverlo un pelito es la forma de pedírselo.
func retake_reflection() -> void:
	($ReflejoCalle as ReflectionProbe).position.y += 0.001

## El chalán se para en la esquina con su chiquihuite; ya que le sabe, trae mandil limpio y los refrescos.
func _hire(level: int) -> void:
	if level > 0 and _helper == null:
		_helper = Person.create("taquero")
		_helper.position = Equipo.CHALAN
		_helper.rotation.y = Equipo.CHALAN_YAW
		_helper.shave()
		_helper._play("ayuda", 0.0, true)
		add_child(_helper)
		_helper.half(not _cine)
	if _helper != null:
		_helper.visible = level > 0
		_helper.process_mode = Node.PROCESS_MODE_INHERIT if level > 0 else Node.PROCESS_MODE_DISABLED
		_helper.dress(helper_look(level))

static func helper_look(level: int) -> Dictionary:
	return {"mandil": "mandil_cuadros" if level > 1 else "mandil_limpio", "camisa": "camisa_verde" if level > 1 else "camisa_blanca", "pantalon": "pantalon_mezclilla", "cabeza": "cabeza_paliacate" if level > 1 else "cabeza_gorra"}

## Local propio: piso de mosaico y el mostrador forrado de azulejo.
func _own_place(on: bool) -> void:
	if on and _floor == null:
		var q := PlaneMesh.new()
		q.size = Vector2(7.2, 4.55)
		_floor = MeshInstance3D.new()
		_floor.mesh = q
		_floor.position = Vector3(0, 0.004, -0.50)
		_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := MaterialLib.get_mat("M_piso") as StandardMaterial3D
		m.uv1_scale = Vector3(9.0, 5.7, 1.0)
		_floor.material_override = m
		add_child(_floor)
	if _floor != null:
		_floor.visible = on
	(_nodes["Cuerpo"] as MeshInstance3D).material_override = MaterialLib.get_mat("M_azulejo") if on else null

## Entra o sale el taquero. Con él en escena, el machete de la mesa lo trae en la mano.
## `posing`: derecho, luciendo lo que trae puesto; si no, picando.
func show_crew(on: bool, posing := false) -> void:
	_cine = on
	(_s["Tripa"] as Swarm).shade(not on)
	for p in get_children():             # la sombra de la clientela solo se nota desde la calle
		if p is Person and p != _helper:
			p.shade(on and not posing)
	if _helper != null:
		_helper.half(not on)
		_helper.visible = not posing     # queda detrás de la hoja de la cuenta
	if on and _crew == null:
		_crew = Person.create("taquero")
		_crew.position = CREW
		_crew.rotation.y = PI
		add_child(_crew)
		_crew.dress(_clothes if not _clothes.is_empty() else Career.new().look())
		_crew_light = SpotLight3D.new()
		_crew_light.position = Vector3(0.1, 2.25, -0.75)
		_crew_light.light_color = Color(1.0, 0.86, 0.68)
		_crew_light.light_energy = 3.2
		_crew_light.light_specular = 0.2
		_crew_light.spot_range = 4.5
		_crew_light.spot_angle = 64.0
		add_child(_crew_light)
		_crew_light.look_at(Vector3(0.4, 1.35, 1.6))
		_string_light = OmniLight3D.new()
		_string_light.position = Vector3(0.0, 2.25, -2.3)
		_string_light.light_color = Color(1.0, 0.74, 0.44)
		_string_light.light_energy = 1.5
		_string_light.light_specular = 0.25
		_string_light.omni_range = 3.6
		add_child(_string_light)
	if _crew != null:
		_crew.visible = on
		_crew.pose(posing)
		_crew.shade(not posing)
		_crew.half(posing)
		_crew.rotation.y = PI - (0.42 if posing else 0.0)      # posando voltea tantito a la cámara
		_crew.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		_crew_light.visible = on
		_string_light.visible = on
	(_nodes["Machete"] as Node3D).visible = not on or posing

## La toma que sigue: ¿sale el taquero?
func film(with_crew: bool) -> void:
	if _crew != null and _cine:
		_crew.visible = with_crew

func _warm_up_steam() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.center_offset = Vector3(0, 0.5, 0)
	for spec: Array in [["pot", Layout.POT + Vector3(0, 0.06, 0), Vector2(0.75, 0.62), 0.22], ["steam", Layout.STEAMER + Vector3(0, 0.08, 0), Vector2(0.50, 0.80), 0.0], ["block", Layout.BLOCK + Vector3(0, 0.12, 0), Vector2(0.42, 0.42), 0.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.position = spec[1]
		mi.scale = Vector3(spec[2].x, spec[2].y, 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/vapor.gdshader")
		m.set_shader_parameter("ruido", MaterialLib.noise())
		m.set_shader_parameter("densidad", spec[3])
		mi.material_override = m
		add_child(mi)
		_nodes["fx_" + String(spec[0])] = mi
	var rain := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(9, 4)
	rain.mesh = rq
	rain.position = Vector3(0, 1.6, -2.1)
	var rm := ShaderMaterial.new()
	rm.shader = preload("res://shaders/lluvia.gdshader")
	rain.material_override = rm
	rain.visible = false
	add_child(rain)
	_nodes["rain"] = rain

## Lo que se apaga en los niveles bajos: la sombra del foco, el resplandor y el vapor.
func set_quality(shadows: bool, shine: bool) -> void:
	bulb.shadow_enabled = shadows
	env.environment.glow_enabled = shine
	_shine = shine
	for id: String in ["fx_pot", "fx_block"]:
		(_nodes[id] as Node3D).visible = shine
	_stations()

func _sells(meat: String) -> bool:
	return shift == null or meat in shift.level["carnes"]

## El puesto empieza chico: el trompo, la tripa, la vaporera y los refrescos aparecen cuando se compran.
func _stations() -> void:
	for id: String in ["Trompo", "TrompoBase", "Pina", "QuemadorTrompo", "bowl_pina"]:
		(_nodes[id] as Node3D).visible = _sells("pastor")
	($Luces/LumbreTrompo as Node3D).visible = _sells("pastor")
	for m: String in Layout.TRAYS:
		(_nodes["tray_" + m] as Node3D).visible = _sells(m)
	var steam := _sells("cabeza") or _sells("lengua")
	for id: String in ["Vaporera", "Plastico"]:
		(_nodes[id] as Node3D).visible = steam
	(_nodes["fx_steam"] as Node3D).visible = steam and _shine
	for x: String in Layout.DRINKS:
		(_nodes[x] as Node3D).visible = shift == null or shift.level["refrescos"]

# --- Sincronía ---------------------------------------------------------------

func bind(p_shift: Shift) -> void:
	shift = p_shift
	furnish(shift.career)
	for n in get_children():         # también los que ya se iban
		if n is Person and n != _crew and n != _helper:
			n.queue_free()
	_seats.clear()
	_line.clear()
	shift.customer_arrived.connect(_on_arrived)
	shift.customer_left.connect(_on_left)
	for i in 3:
		(_nodes["plate%d" % i] as Node3D).visible = i < shift.kitchen.plates.size()
		(_nodes["bag%d" % i] as Node3D).visible = i < shift.kitchen.plates.size()
	_stations()

func chop_fx(pile: int) -> void:
	_chop_anim = 1.0
	_chop_at = pile

func _process(dt: float) -> void:
	_clock += dt
	# Tungsteno en un «diablito»: el voltaje de la calle nunca es parejo.
	var dark := shift != null and shift.blackout > 0.0
	var flick := 1.0 + 0.05 * _noise_flicker.get_noise_1d(_clock * 900.0)
	bulb.light_energy = lerpf(bulb.light_energy, 0.04 if dark else 2.6 * flick, minf(1.0, dt * 14.0))
	_party_lights(dt)
	if shift == null:
		return
	var k := shift.kitchen
	var tr := _nodes["Trompo"] as MeshInstance3D
	tr.rotation.y = k.trompo.angle - PI * 0.5
	(_nodes["Pina"] as Node3D).rotation.y = k.trompo.angle
	_pina_flight(k)
	_machete(dt)
	_lid(k, dt)
	for c: Customer in _seats:
		(_seats[c] as Person).feel(_mood_of(c))
	_t -= dt
	if _t <= 0.0:
		_t = REFRESH
		_queue_people()
		_refresh(k)
	if held != null or drag_plate >= 0:
		_t = 0.0        # lo que trae el dedo se dibuja a cuadro completo

## Foco de sonidero: en la Fiesta la luz va de rosa a ámbar al ritmo. Nada de verde: apaga la carne.
func _party_lights(dt: float) -> void:
	var goal := WARM_BULB
	if shift != null and shift.is_party():
		goal = WARM_BULB.lerp(PARTY_BULBS[int(_clock * 2.2) % PARTY_BULBS.size()], 0.55)
	bulb.light_color = bulb.light_color.lerp(goal, minf(1.0, dt * 9.0))

func _refresh(k: Kitchen) -> void:
	var tm := MaterialLib.get_mat("M_trompo") as ShaderMaterial
	tm.set_shader_parameter("caras", k.trompo.faces)
	var fat := MaterialLib.get_mat("M_manteca") as ShaderMaterial
	fat.set_shader_parameter("calor", k.heat)
	(MaterialLib.get_mat("M_carne") as ShaderMaterial).set_shader_parameter("burbujeo", k.heat)
	(MaterialLib.get_mat("M_radiante") as StandardMaterial3D).emission_energy_multiplier = (0.9 if k.trompo.low_flame else 3.2) if k.gas_on else 0.02
	for id: String in ["Trompo", "Pina"]:
		(_nodes["sombra_" + id] as Node3D).global_transform = (_nodes[id] as Node3D).global_transform
	for id: String in _s:
		(_s[id] as Swarm).begin()
	_trays()
	_pot(k, fat)
	_piles(k)
	_tortillas(k)
	_plates(k)
	_bottles(k)
	_bowls()
	for id: String in _s:
		(_s[id] as Swarm).commit()
	((_nodes["fx_pot"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("densidad", 0.10 + 0.05 * k.pieces.size())
	((_nodes["fx_steam"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("densidad", 0.75 * k.vaporera.humidity if k.vaporera.open else 0.10)
	var fresh := 0.0
	for p in k.piles:
		if not p.is_empty() and p.age < 9.0:
			fresh = 0.45
	((_nodes["fx_block"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("densidad", fresh)
	var wet := shift.event == "lluvia" or k.wet
	(_nodes["rain"] as Node3D).visible = wet
	((_nodes["rain"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fuerza", 1.0 if wet else 0.0)
	humidity = move_toward(humidity, 0.85 if wet else 0.55, 0.01)
	var road := MaterialLib.get_mat("M_asfalto") as ShaderMaterial
	road.set_shader_parameter("humedad", humidity)
	road.set_shader_parameter("lluvia", 1.0 if wet else 0.0)

## Un pedazo de la mesa: se arma solo cuando cambia su firma; si no, se repite el que ya estaba. Antes se
## armaban todos doce veces por segundo, y era lo que más gastaba el procesador.
func _block(id: String, sig: Array, build: Callable) -> void:
	var now := hash(sig)
	var m: Array = _memo.get(id, [])
	if m.is_empty() or m[0] != now:
		build.call()
		var parts := {}
		for s: String in _s:
			var part := (_s[s] as Swarm).take()
			if not part.is_empty():
				parts[s] = part
		_made += 1
		m = [now, _made, parts]
		_memo[id] = m
	for s: String in m[2]:
		(_s[s] as Swarm).add(m[2][s], m[1])

static func _h(n: int) -> float:
	return fposmod(sin(float(n) * 127.1) * 43758.5453, 1.0)

static func _rot(n: int, tilt := 0.5) -> Basis:
	return Basis(Vector3.UP, _h(n) * TAU) * Basis(Vector3(_h(n + 9) - 0.5, 0, _h(n + 5) - 0.5).normalized(), (_h(n + 3) - 0.5) * tilt)

static func _state(meat: String, done: float, grease: float, seed_n: int) -> Color:
	return Color(done, grease, MaterialLib.MEAT_INDEX[meat] / 8.0, _h(seed_n))

func _chunks(meat: String, at: Vector3, portions: int, done: float, grease: float, seed_n: int, spread: float) -> void:
	var id := meat.capitalize()
	var per: int = {"suadero": 7, "longaniza": 2, "tripa": 4}[meat]
	for i in portions * per:
		var s := seed_n * 53 + i
		var r := spread * sqrt(_h(s + 1))
		var a := TAU * _h(s + 2)
		(_s[id] as Swarm).put(_rot(s, 0.8), at + Vector3(cos(a) * r, 0.006 + 0.007 * (i / 5), sin(a) * r), _state(meat, done, grease, s))

func _trays() -> void:
	for m: String in Layout.TRAYS:
		if not _sells(m):
			continue
		_block("charola_" + m, [], _tray.bind(m))

func _tray(m: String) -> void:
	var per: int = {"suadero": 4, "longaniza": 1, "tripa": 3}[m]
	for i in 11 * per:
		var s := i + hash(m) % 900
		var o: Vector3 = Layout.TRAYS[m] + Vector3((_h(s) - 0.5) * 0.125, 0.012 + 0.006 * (i / 7), (_h(s + 1) - 0.5) * 0.19)
		(_s[m.capitalize()] as Swarm).put(_rot(s, 0.7), o, _state(m, 0.06, 0.25, s))

func _pot(k: Kitchen, fat: ShaderMaterial) -> void:
	var rings: Array[Vector4] = []
	for i in k.pieces.size():
		var p := k.pieces[i]
		var at := Layout.pot_slot(p.slot)
		if p == held:
			at = held_pos
		else:
			var l := at - Layout.POT
			rings.append(Vector4(l.x, l.z, 0.05 + 0.012 * p.portions, 1.0))
		var done := snappedf(CookModel.shader_doneness(p.meat, p.cook), 0.01)      # de a uno por ciento: no se nota y ahorra
		var one := [p.meat, at, p.portions, done, 1.0, p.get_instance_id() % 9973, 0.038 + 0.008 * p.portions]
		_block("tanda%d" % i, one, _chunks.bindv(one))
	while rings.size() < 9:
		rings.append(Vector4.ZERO)
	fat.set_shader_parameter("tandas", rings)

static func _look(meat: String, state: String) -> float:
	match state:
		"cruda", "crudo": return 0.10
		"chiclosa", "deshecha": return 0.24
		"suave": return 0.36
		"jugoso_sellado", "dorado", "al_vapor": return 0.60
		"a_medias": return 0.52
		"bien_dorada": return 0.70
		"seca", "pasada": return 0.80
	return 1.0

## Un pedacito picado: trozo o hebra según la carne. Muchas migajas y pocos pedazos grandes;
## la carne al vapor sale en cubos gruesos y parejos.
func _bit(meat: String, at: Vector3, yaw: Basis, size: float, done: float, n: int) -> void:
	var cut: Array = CUT[meat]
	var solid := meat in STEAMED
	var strand := _h(n + 13) < float(cut[0])
	var big := size * float(cut[1]) * (lerpf(0.78, 1.18, _h(n + 4)) if solid and not strand else lerpf(0.50, 1.55, pow(_h(n + 4), 1.7)))
	var shape := Vector3(0.75 + 0.6 * _h(n + 8), float(cut[2]) * (0.8 + 0.5 * _h(n + 11)), 0.75 + 0.6 * _h(n + 15)) * big
	var mesh := "Hebra" if strand else ("Maciza" if solid else "Trozo")
	if solid and size > 1.5 and not strand:                    # todavía sin picar: el pedazo como salió de la charola
		mesh = meat.capitalize()
		shape *= 0.36
	(_s[mesh] as Swarm).put(yaw * _rot(n, 1.5 if strand else (0.9 if solid else 2.4)) * Basis.from_scale(shape), at, _state(meat, clampf(done + 0.10 * (_h(n + 17) - 0.5), 0.0, 1.0), 0.45 if solid else 0.85, n))

## Cuántos pedacitos se dibujan de `n`: los gruesos llenan lo mismo con menos.
static func _count(meat: String, n: float) -> int:
	return maxi(1, int(n * detail * (0.46 if meat in STEAMED else 1.0)))

func _bits(kind: String, state: String, at: Vector3, n: int, size: float, r: float, seed_n: int, ratio := 0.5) -> void:
	var done := _look(kind, state)
	n = _count(kind, n)
	for i in n:
		var s := seed_n * 31 + i * 3
		# En girasol: revuelto pero sin dejar hoyos.
		var rr := r * minf(1.0, sqrt((i + 0.5) / n) * (0.88 + 0.24 * _h(s + 1)))
		var a := i * 2.39996 + seed_n + 0.5 * _h(s + 2)
		var meat := kind
		if kind == "campechano":
			meat = "suadero" if _h(s + 7) < ratio else "longaniza"
		var top := (1.0 - rr / maxf(r, 0.001)) * 0.024 * minf(1.5, n / 40.0)
		_bit(meat, at + Vector3(cos(a) * rr, 0.003 + top * sqrt(_h(s + 6)), sin(a) * rr), Basis.IDENTITY, size, done, s)

func _piles(k: Kitchen) -> void:
	for i in k.piles.size():
		var p := k.piles[i]
		if p.is_empty():
			continue
		var prog := 1.0 if p.is_chopped(k.chop_bonus()) else float(p.hits) / maxf(1.0, p.required_hits(k.chop_bonus()))
		var one := [p.kind(), p.state, Layout.BLOCK + Layout.PILES[i], int(minf(p.left, 6.0) * lerpf(11.0, BITS * 0.8, prog)), lerpf(2.4, 1.0, prog), 0.036 + 0.0062 * mini(p.left, 6), 100 + i * 700, p.suadero_ratio()]
		_block("monton%d" % i, one + [detail], _bits.bindv(one))

func _tortillas(k: Kitchen) -> void:
	_block("tortillas", [], _stack)
	for i in k.comal.size():
		var t := k.comal[i]
		# Pálida hasta que calienta, se infla y se pinta en lo verde, y en lo rojo ya se va tostando.
		var g := Punto.green(k.tortilla_window())
		var hot := 0.16 * clampf(t.t / Kitchen.TORTILLA_WARM, 0.0, 1.0) + 0.30 * smoothstep(Kitchen.TORTILLA_WARM, g.x, t.t) + 0.28 * smoothstep(g.y - 0.5, k.tortilla_burn, t.t) + (0.35 if k.is_burnt(t) else 0.0)
		var one := [i, 2 if t.copia else 1, snappedf(hot, 0.01)]
		_block("comal%d" % i, one, _on_comal.bindv(one))

func _stack() -> void:
	for i in 18:
		(_s["Tortilla"] as Swarm).put(Basis(Vector3.UP, i * 1.7), Layout.STACK + Vector3((_h(i) - 0.5) * 0.008, 0.004 + i * 0.0036, (_h(i + 40) - 0.5) * 0.008), Color(0.05, 0.0, 0, _h(i)))

func _on_comal(i: int, layers: int, hot: float) -> void:
	for j in layers:
		(_s["Tortilla"] as Swarm).put(Basis(Vector3.UP, i + j * 0.6), Layout.comal_slot(i) + Vector3(0.006 * j, 0.003 * j, 0), Color(hot, 0.0, 0, _h(i * 7 + j)))

func plate_pos(i: int) -> Vector3:
	return drag_plate_pos if i == drag_plate else Layout.PLATES[i]

func _plates(k: Kitchen) -> void:
	for pi in k.plates.size():
		var off := plate_pos(pi) - (Layout.PLATES[pi] as Vector3)
		(_nodes["plate%d" % pi] as Node3D).position = plate_pos(pi)
		(_nodes["bag%d" % pi] as Node3D).position = plate_pos(pi) + Vector3(0, 0.003, 0)
		for i in k.plates[pi].tacos.size():
			var t := k.plates[pi].tacos[i]
			var at := Layout.taco_slot(pi, i) + off
			_block("taco%d_%d" % [pi, i], [at, t.tortilla, t.meat, t.state, t.suadero_ratio, t.toppings, detail], _taco.bind(t, at, pi, i))
		if "limon" in k.plates[pi].extras:
			_block("limon%d" % pi, [plate_pos(pi)], _lemon.bind(pi))

func _taco(t: Taco, at: Vector3, pi: int, i: int) -> void:
	var yaw := Basis(Vector3.UP, (_h(pi * 9 + i) - 0.5) * 0.35)
	for j in 2 if t.tortilla == "con_copia" else 1:
		(_s["Tortilla"] as Swarm).put(yaw * Basis(Vector3.UP, 0.12 * j), at + Vector3(0.005 * j, 0.0025 * (1 - j), 0.004 * j), Color(0.5, 1.0, 0, _h(pi * 31 + i)))
	if not t.is_filled():
		return
	var s := pi * 5000 + i * 211 + 17
	_line_bits(t, at + Vector3(0, 0.006, 0), yaw, s)
	_sprinkle(t, at + Vector3(0, 0.017, 0), yaw, s)

func _lemon(pi: int) -> void:
	for q in 2:
		(_s["Limon"] as Swarm).put(_rot(q + pi, 0.6), plate_pos(pi) + Vector3(0.135, 0.030, -0.02 + 0.04 * q))

## Alto del montoncito de carne en ese punto de la tortilla.
static func _mound(x: float, z: float) -> float:
	return 0.019 * maxf(0.0, 1.0 - pow(x / 0.031, 2.0) - pow(z / 0.052, 2.0))

## La carne va en montón a lo largo de la tortilla y casi la tapa.
func _line_bits(t: Taco, at: Vector3, yaw: Basis, s: int) -> void:
	var done := _look(t.meat, t.state)
	var count := _count(t.meat, BITS)
	for i in count:
		var n := s + i * 3
		var meat := t.meat
		if meat == "campechano":
			meat = "suadero" if _h(n + 7) < t.suadero_ratio else "longaniza"
		var a := i * 2.39996 + s + 0.5 * _h(n + 1)
		var r := sqrt((i + 0.5) / count) * (0.88 + 0.24 * _h(n))
		var x := cos(a) * r * 0.026
		var z := sin(a) * r * 0.047
		_bit(meat, at + yaw * Vector3(x, 0.002 + _mound(x, z) * sqrt(_h(n + 2)), z), yaw, 1.15, done, n)

func _sprinkle(t: Taco, at: Vector3, yaw: Basis, s: int) -> void:
	for top in t.toppings:
		if top == "pina":
			for q in 2:
				(_s["PinaRebanada"] as Swarm).put(yaw * _rot(s + q, 0.9).scaled(Vector3.ONE * 0.62), at + yaw * Vector3(0.002, 0.006, -0.018 + 0.036 * q))
			continue
		var sw := _s["Cebolla" if top == "cebolla" else "Cilantro"] as Swarm
		for i in int(16 * detail):
			var n := s + i * 5 + (400 if top == "cebolla" else 900)
			var x := (_h(n) - 0.5) * 0.042
			var z := (_h(n + 1) - 0.5) * 0.080
			sw.put(yaw * _rot(n, 2.6), at + yaw * Vector3(x, _mound(x, z) - 0.006 + 0.005 * _h(n + 2), z))

## La botella que ya va en cada plato.
func _bottles(k: Kitchen) -> void:
	for pi in 3:
		var b := _nodes["bottle%d" % pi] as MeshInstance3D
		var full := false                # se decide antes de tocarla: prenderla y apagarla repite todas las sombras
		for x: String in k.plates[pi].extras if pi < k.plates.size() else []:
			if x in Db.DRINKS:
				full = true
				b.material_override = _glass[x]
				b.position = plate_pos(pi) + Vector3(0.150, 0.004, 0.085)
		b.visible = full

func _bowls() -> void:
	_block("trastes", [detail, _sells("pastor")], _fill_bowls)
	_steam_tray()

func _fill_bowls() -> void:
	for top: String in ["cebolla", "cilantro"]:
		var sw := _s[top.capitalize()] as Swarm
		for i in int(230 * detail):
			var r := 0.066 * sqrt(_h(i + 1))
			var a := TAU * _h(i + 2)
			sw.put(_rot(i, 2.8).scaled(Vector3.ONE * 1.35), (Layout.BOWLS[top] as Vector3) + Vector3(cos(a) * r, 0.050 + 0.022 * (1.0 - r / 0.066) + 0.007 * _h(i + 6), sin(a) * r))
	for i in 12:
		if _sells("pastor"):
			(_s["PinaRebanada"] as Swarm).put(_rot(i, 1.2), (Layout.BOWLS["pina"] as Vector3) + Vector3((_h(i) - 0.5) * 0.07, 0.045 + 0.003 * i, (_h(i + 4) - 0.5) * 0.07))
		(_s["Limon"] as Swarm).put(_rot(i + 30, 2.6), (Layout.EXTRAS["limon"] as Vector3) + Vector3((_h(i + 8) - 0.5) * 0.085, 0.040 + 0.004 * i, (_h(i + 3) - 0.5) * 0.085))

## Cabeza a la izquierda y lengua a la derecha, en pedazos grandes: siempre se ven, tapados o no.
func _steam_tray() -> void:
	var both: bool = "lengua" in shift.level["carnes"]
	if not (both or "cabeza" in shift.level["carnes"]):
		return
	_block("vaporera", [both], _steamed.bind(both))
	_block("sobre_plastico", [_peel], _on_lid)

func _steamed(both: bool) -> void:
	var at := Layout.STEAMER + Vector3(0, 0.052, 0)
	# Cama, relleno y copete: pedazos macizos encimados hasta tapar el fondo de la charola.
	for i in 46:
		var layer := 0 if i < 15 else (1 if i < 35 else 2)
		var j: int = i - [0, 15, 35][layer]
		var cols: int = [5, 5, 4][layer]
		var step: Vector2 = [Vector2(0.070, 0.092), Vector2(0.071, 0.064), Vector2(0.080, 0.070)][layer]
		var x := -0.5 * step.x * (cols - 1) + step.x * (j % cols) + 0.026 * (_h(i + 2) - 0.5)
		var z: float = [-0.092, -0.100, -0.075][layer] + step.y * (j / cols) + 0.024 * (_h(i + 4) - 0.5)
		if both and x > 0.004:
			continue
		var big := Vector3(1.35, 0.8, 1.45) if layer == 0 else Vector3(1.0 + 0.45 * _h(i + 6), 0.95 + 0.30 * _h(i + 9), 0.90 + 0.35 * _h(i + 12))
		var turn := Basis(Vector3.UP, TAU * _h(i + 8)) * _rot(i, 0.25 if layer == 0 else 0.75)
		(_s["Cabeza"] as Swarm).put(turn * Basis.from_scale(big), at + Vector3(x, [0.006, 0.026, 0.044][layer] + 0.007 * _h(i + 7), z), _state("cabeza", 0.42 + 0.14 * _h(i + 5), 0.4, i + 3))
	for i in 34:                     # y las hebras que se le sueltan
		var x := (_h(i + 200) - 0.5) * 0.32
		if not both or x < 0.0:
			(_s["Hebra"] as Swarm).put(_rot(i + 90, 1.0).scaled(Vector3.ONE * (1.3 + 0.9 * _h(i + 210))), at + Vector3(x, 0.050 + 0.014 * _h(i + 220), (_h(i + 230) - 0.5) * 0.24), _state("cabeza", 0.44, 0.4, i + 240))
	if both:                         # la lengua, en trozos gruesos atrás y rebanada al frente
		for i in 7:
			var thick := Basis(Vector3.UP, 0.9 * (_h(i + 80) - 0.5)) * Basis(Vector3.RIGHT, 1.25 + 0.3 * (_h(i + 81) - 0.5)) * Basis.from_scale(Vector3(1.12, 2.5 + 0.8 * _h(i + 82), 1.12))
			(_s["Lengua"] as Swarm).put(thick, at + Vector3([0.052, 0.128, 0.056, 0.130, 0.128, 0.054, 0.128][i], [0.026, 0.028, 0.028, 0.030, 0.028, 0.012, 0.028][i], [-0.095, -0.090, -0.040, -0.030, 0.032, 0.020, 0.095][i]), _state("lengua", 0.46 + 0.10 * _h(i + 84), 0.4, i + 11))
		for i in 6:
			var lean := Basis(Vector3.UP, 0.5 * (_h(i + 60) - 0.5) - 0.15) * Basis(Vector3.RIGHT, 0.85 + 0.35 * (_h(i + 61) - 0.5))
			(_s["Lengua"] as Swarm).put(lean.scaled(Vector3.ONE * (1.02 + 0.18 * _h(i + 62))), at + Vector3(0.056 + 0.012 * (_h(i + 67) - 0.5), 0.034 + 0.006 * _h(i + 63), 0.004 + 0.023 * i), _state("lengua", 0.46 + 0.10 * _h(i + 64), 0.4, i + 41))

## Sobre el plástico se calientan unas tortillas; al destapar se van con él.
func _on_lid() -> void:
	for i in 3:
		var flat := Layout.STEAMER + Vector3([-0.055, 0.075, 0.035][i], 0.127 + 0.002 * i, [-0.055, -0.085, 0.010][i])
		var away := Layout.LID_OPEN + Vector3(-0.02 + 0.02 * i, 0.030 + 0.005 * i, 0.0)
		(_s["Tortilla"] as Swarm).put(Basis(Vector3.UP, i * 2.1).scaled(Vector3.ONE * 0.85), flat.lerp(away, _peel), Color(0.18, 0.0, 0, _h(i + 70)))

func _pina_flight(k: Kitchen) -> void:
	var fly := _nodes.get("fly") as MeshInstance3D
	if fly == null:
		fly = MeshInstance3D.new()
		fly.mesh = _pina_mesh
		fly.material_override = MaterialLib.get_mat("M_pina")
		add_child(fly)
		_nodes["fly"] = fly
	fly.visible = k.pina_flight >= 0.0
	if fly.visible:
		var t := k.pina_flight / 0.75
		var from := Layout.TROMPO + Vector3(0, 0.62, 0.05)
		var to: Vector3 = Layout.PLATES[k.active_plate] + Vector3(0, 0.05, 0)
		fly.position = from.lerp(to, t) + Vector3.UP * 0.42 * 4.0 * t * (1.0 - t)
		fly.rotation = Vector3(t * 14.0, t * 5.0, 0)

func _machete(dt: float) -> void:
	_chop_anim = maxf(0.0, _chop_anim - dt * 6.5)
	var m := _nodes["Machete"] as Node3D
	var rest := Layout.BLOCK + Vector3(-0.02, 0.128, 0.19)
	if _chop_anim <= 0.0:
		m.position = m.position.lerp(rest, minf(1.0, dt * 5.0))
		m.rotation = m.rotation.lerp(Vector3(1.35, -0.25, 0), minf(1.0, dt * 5.0))
		return
	var hitp: Vector3 = Layout.BLOCK + Layout.PILES[_chop_at]
	m.position = hitp + Vector3(-0.115, 0.012 + 0.10 * absf(sin(_chop_anim * PI)), 0.0)
	m.rotation = Vector3(0, 0.35, 0.30 * _chop_anim)

## El plástico se pela hacia atrás y se queda hecho bola; al tapar, vuelve a tenderse.
func _lid(k: Kitchen, dt: float) -> void:
	var goal := 1.0 if k.vaporera.open else 0.0
	if _peel != goal:
		_t = 0.0                    # las tortillas de encima se mueven a cuadro completo
	_peel = move_toward(_peel, goal, dt * 3.4)
	var m := MaterialLib.get_mat("M_plastico_vapor") as ShaderMaterial
	m.set_shader_parameter("abierto", smoothstep(0.0, 1.0, _peel))
	m.set_shader_parameter("vaho", k.vaporera.humidity)

# --- Clientes ------------------------------------------------------------------

## La banda se junta: hasta dos se ven formados detrás; conforme hay lugar, pasan a la barra.
func _queue_people() -> void:
	var want := mini(LINE.size(), shift.rush_queue)
	while _line.size() < want:
		var p := Person.create(_someone(["godin", "taxista", "antrero", "vecina", "antrera"]))
		add_child(p)
		p.shade(_cine)
		p.queue_up(LINE[_line.size()])
		p.feel("apura")
		_line.append(p)
	while _line.size() > want:           # cerraste o se acabó la prisa: los que no pasaron se van
		(_line.pop_back() as Person).walk_out(false)

## Alguien de la lista que no esté ya en el puesto; si todos están, cualquiera.
func _someone(pick: Array) -> String:
	var used: Array = get_children().filter(func(q: Node) -> bool: return q is Person).map(func(q: Person) -> String: return q.who)
	var free := pick.filter(func(w: String) -> bool: return w not in used)
	return (free if not free.is_empty() else pick).pick_random()

func _on_arrived(c: Customer) -> void:
	if shift.is_rush() and not _line.is_empty() and c.archetype != "policia":
		var next: Person = _line.pop_front()
		next.step_up(_spot(c))
		_seats[c] = next
		for i in _line.size():
			_line[i].step_up(LINE[i])
		return
	var used: Array = get_children().filter(func(q: Node) -> bool: return q is Person).map(func(q: Person) -> String: return q.who)
	var pick: Array = Person.FOR_ARCH[c.archetype]
	var free := pick.filter(func(w: String) -> bool: return w not in used)
	if free.is_empty() and c.archetype != "policia":      # antes que repetir ropa, que venga cualquiera de los demás
		free = ["godin", "taxista", "antrero", "vecina", "antrera"].filter(func(w: String) -> bool: return w not in used)
	var who := Person.create((free if not free.is_empty() else pick).pick_random())
	add_child(who)
	who.shade(_cine)
	who.walk_in(_spot(c))
	_seats[c] = who

func _spot(c: Customer) -> Vector3:
	return Vector3(Layout.SEATS[c.seat], 0, Layout.SEAT_Z)

## Todos ya en su lugar, sin ver la llegada.
func seat_all() -> void:
	for c: Customer in _seats:
		(_seats[c] as Person).settle(_spot(c))

func _mood_of(c: Customer) -> String:
	match c.phase:
		Customer.Phase.EATING:
			return "come"
		Customer.Phase.PAYING:
			return "paga"
	if shift.is_party():
		return "fiesta"
	return "apura" if c.patience < c.patience_max * 0.42 else "espera"

func _on_left(c: Customer, happy: bool) -> void:
	var n: Person = _seats.get(c)
	_seats.erase(c)
	if n != null:
		n.walk_out(happy)

func customer_screen(c: Customer) -> Vector2:
	return camera.unproject_position(Vector3(Layout.SEATS[c.seat], 1.40, Layout.SEAT_Z))

## El ancho del puesto siempre cabe completo. En pantallas más altas (16:9, plegables)
## el cuadro extra se gana hacia el mostrador, nunca hacia la cara de los clientes.
func _fit_camera() -> void:
	var px := get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(FOV_H * 0.5)) * px.y / px.x)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = FOV_H
	camera.rotation = Vector3(TOP_EDGE - half, 0, 0)

func screen(p: Vector3) -> Vector2:
	return camera.unproject_position(p)

## Del dedo al mostrador: intersección con el plano de la cubierta.
func touch_to_counter(pos: Vector2, y := 1.0) -> Vector3:
	var from := camera.project_ray_origin(pos)
	var dir := camera.project_ray_normal(pos)
	return from + dir * ((y - from.y) / dir.y) if absf(dir.y) > 0.001 else from
