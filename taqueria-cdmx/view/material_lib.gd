class_name MaterialLib
extends RefCounted
## Traduce los nombres M_* de Blender a materiales PBR de Godot. Un material por
## superficie física, compartido: menos cambios de estado, menos draw calls.

const TEX := "res://assets/textures/%s_%s.png"
const MEAT_INDEX := {"tripa": 0, "suadero": 1, "longaniza": 2, "cabeza": 3, "lengua": 4, "pastor": 5}

## Los que salen al abrir. Crearlos cuesta: la pantalla de carga hace unos cuantos por cuadro (mix()).
const OPENING := ["M_acero", "M_acero_grasa", "M_acero_filo", "M_comal", "M_fierro", "M_lamina_roja", "M_manteca", "M_trompo", "M_radiante",
	"M_pina", "M_hoja_pina", "M_plastico_vapor", "M_corteza", "M_madera", "M_madera_mango", "M_plastico", "M_bolsa", "M_salsa", "M_tortilla",
	"M_papel", "M_refresco", "M_tanque", "M_foco", "M_baquelita", "M_carne", "M_cebolla", "M_cilantro", "M_limon", "M_asfalto", "M_banqueta",
	"M_guarnicion", "M_pared", "M_cortina", "M_ventana_fria", "M_ventana", "M_concreto", "M_cable", "M_coche", "M_neon",
	"M_lona", "M_equipo", "M_vitrina", "M_atuendo", "M_mandil", "M_bigote", "M_machete", "M_billete", "M_taco",
	"M_taco_carne", "M_piso", "M_azulejo", "M_gente_taquero_piel", "M_gente_taquero_pelo"]
const MIX_USEC := 5000          ## lo que se puede tardar en cada cuadro

static var _mixed := 0
static var _cache := {}
static var _noise: NoiseTexture2D

static func noise() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.seamless = true
		_noise.width = 256
		_noise.height = 256
		var n := FastNoiseLite.new()
		n.frequency = 0.012
		n.fractal_octaves = 4
		_noise.noise = n
	return _noise

## Prepara los que quepan en este cuadro. Devuelve qué parte lleva.
static func mix() -> float:
	var t := Time.get_ticks_usec()
	while _mixed < OPENING.size():
		get_mat(OPENING[_mixed])
		_mixed += 1
		if Time.get_ticks_usec() - t > MIX_USEC or _mixed % 3 == 0:      # el motor compila lo suyo al cerrar el cuadro
			break
	return float(_mixed) / OPENING.size()

static func get_mat(id: String) -> Material:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]

static func _make(id: String) -> Material:
	if id.begins_with("M_gente_"):
		return _person(id.trim_prefix("M_gente_"))
	match id:
		"M_carne": return meat()
		"M_manteca": return _shader("manteca", "")
		"M_trompo": return _shader("trompo", "trompo")
		"M_tortilla": return _shader("tortilla", "tortilla")
		"M_asfalto":
			var m := _shader("asfalto_mojado", "asfalto")
			m.set_shader_parameter("ruido", noise())
			return m
		"M_acero": return _pbr("acero", Color(0.74, 0.75, 0.75), 1.0)
		"M_acero_filo": return _pbr("acero", Color(0.80, 0.82, 0.84), 0.75)
		"M_acero_grasa": return _pbr("acero", Color(0.62, 0.53, 0.42), 0.85)
		"M_comal": return _pbr("acero", Color(0.17, 0.155, 0.145), 1.55, 0.55)
		"M_fierro": return _pbr("acero", Color(0.12, 0.10, 0.09), 1.9, 0.6)
		"M_madera": return _pbr("madera", Color(0.98, 0.95, 0.92))
		"M_madera_mango": return _pbr("madera", Color(0.55, 0.42, 0.34), 0.7)
		"M_corteza": return _pbr("madera", Color(0.52, 0.42, 0.34), 1.1)
		"M_lamina_roja": return _pbr("lamina", Color(0.62, 0.045, 0.03))
		"M_banqueta": return _pbr("banqueta", Color(0.62, 0.62, 0.63), 0.62)
		"M_guarnicion": return _pbr("lamina", Color(0.72, 0.50, 0.06), 1.4)
		"M_pared": return _pbr("pared", Color(0.62, 0.45, 0.36))
		"M_cortina": return _pbr("lamina", Color(0.33, 0.37, 0.40), 1.2, 0.35)
		"M_concreto": return _pbr("banqueta", Color(0.72, 0.71, 0.68))
		"M_lona":
			var m := _pbr("lona", Color(0.72, 0.05, 0.035))
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			return m
		"M_tela": return _pbr("tela", Color(0.16, 0.19, 0.26))
		"M_machete": return _flat(Color(0.62, 0.64, 0.66), 0.30, 0.55)
		"M_billete": return _flat(Color(0.50, 0.30, 0.56), 0.8, 0.0, true)
		"M_mandil", "M_atuendo": return _flat(Color(0.8, 0.8, 0.8), 0.9)      # lo pone Person.dress()
		"M_gorra": return _pbr("tela", Color(0.42, 0.03, 0.03), 1.5)
		"M_bigote": return _flat(Color(0.022, 0.016, 0.013), 0.85)
		"M_taco":
			var m := _pbr("tortilla", Color(0.95, 0.86, 0.66), 1.6)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			return m
		"M_taco_carne": return _pbr("carne", Color(0.62, 0.33, 0.20), 0.9)
		"M_piel": return _flat(Color(0.50, 0.30, 0.20), 0.50)
		"M_pelo": return _flat(Color(0.018, 0.013, 0.010), 0.55)
		"M_agua": return _glow(Color(0.60, 0.82, 1.0), 0.55)
		"M_plastico": return _flat(Color(0.055, 0.30, 0.42), 0.32)
		"M_plastico_vapor":
			var m := _shader("plastico", "")
			m.set_shader_parameter("ruido", noise())
			return m
		"M_bolsa":
			var m := _flat(Color(0.95, 0.97, 1.0, 0.13), 0.10)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.85
			return m
		"M_equipo":
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/equipo.gdshader")
			m.set_shader_parameter("tex", load("res://assets/textures/equipo.png"))
			return m
		"M_vitrina":                       # el vidrio del bote de propinas
			var m := _flat(Color(0.86, 0.96, 1.0, 0.16), 0.05)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.metallic_specular = 0.9
			return m
		"M_piso": return _tiles("piso", 0.8, 0.30)
		"M_azulejo": return _tiles("azulejo", 1.0 / 0.215, 0.22)
		"M_salsa": return _pbr("salsa", Color(0.40, 0.05, 0.02))
		"M_pina": return _flat(Color(0.86, 0.56, 0.08), 0.30)
		"M_hoja_pina": return _flat(Color(0.09, 0.20, 0.055), 0.55)
		"M_cebolla": return _flat(Color(0.90, 0.90, 0.82), 0.28)
		"M_cilantro": return _flat(Color(0.075, 0.25, 0.035), 0.50, 0.0, true)
		"M_limon": return _flat(Color(0.24, 0.42, 0.055), 0.35)
		"M_papel": return _flat(Color(0.86, 0.85, 0.81), 0.92)
		"M_liston": return _flat(Color(0.05, 0.12, 0.42), 0.6)
		"M_baquelita": return _flat(Color(0.025, 0.022, 0.02), 0.38)
		"M_cable": return _flat(Color(0.012, 0.012, 0.014), 0.6)
		"M_llanta": return _flat(Color(0.02, 0.02, 0.021), 0.8)
		"M_vidrio": return _flat(Color(0.02, 0.025, 0.03), 0.06)
		"M_refresco": return _flat(Color(0.09, 0.022, 0.012), 0.07)
		"M_tanque": return _pbr("lamina", Color(0.70, 0.69, 0.66), 1.3)
		"M_coche": return _car()
		"M_neon": return _neon()
		"M_foco": return _glow(Color(1.0, 0.70, 0.36), 9.0)
		"M_radiante": return _glow(Color(1.0, 0.25, 0.045), 3.2)
		"M_ventana": return _glow(Color(1.0, 0.66, 0.32), 0.75)
		"M_ventana_fria": return _glow(Color(0.55, 0.72, 1.0), 0.6)
	push_warning("Material sin definir: " + id)
	return _flat(Color.MAGENTA, 0.5)

static func meat() -> ShaderMaterial:
	var m := _shader("carne_grasa", "carne")
	m.set_shader_parameter("color_crudo", PackedColorArray([Color("c9a79a"), Color("9c4a44"), Color("a02a1c"), Color("8d6552"), Color("a98276"), Color("a3341a")]))
	m.set_shader_parameter("color_suave", PackedColorArray([Color("d8bd93"), Color("9a6446"), Color("a8321a"), Color("8f8276"), Color("a88f88"), Color("b54a1e")]))
	m.set_shader_parameter("color_dorado", PackedColorArray([Color("b8782c"), Color("854c2a"), Color("7c2110"), Color("655a50"), Color("866f69"), Color("9a3d13")]))
	m.set_shader_parameter("color_gordo", PackedColorArray([Color("e2b878"), Color("c99a72"), Color("c4552a"), Color("cdc3b2"), Color("c4b0a8"), Color("d9803c")]))
	return m

static func _shader(file: String, tex: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	if tex != "":
		m.set_shader_parameter("tex_albedo", load(TEX % [tex, "albedo"]))
		m.set_shader_parameter("tex_normal", load(TEX % [tex, "normal"]))
		m.set_shader_parameter("tex_orm", load(TEX % [tex, "orm"]))
	return m

static func _pbr(tex: String, tint: Color, rough := 1.0, metal := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX % [tex, "albedo"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX % [tex, "normal"])
	var orm: Texture2D = load(TEX % [tex, "orm"])
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if rough <= 1.0:
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = rough
	else:                       # superficies mates: valor fijo, sin textura
		m.roughness = minf(rough * 0.45, 1.0)
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = metal
	return m

## Mosaico que se repite: `scale` es cuántas veces por unidad de UV.
static func _tiles(tex: String, scale: float, rough: float) -> StandardMaterial3D:
	var m := _flat(Color(0.92, 0.92, 0.92), rough)
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.uv1_scale = Vector3(scale, scale, scale)
	return m

static func _flat(c: Color, rough: float, metal := 0.0, two_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := _flat(c * 0.3, 0.5)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

## El coche de enfrente, entero en un lienzo (tools/blender/build_coche.py): pintura, vidrios, hule, cromo y luces.
static func _car() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/coche_albedo.png")
	var orm: Texture2D = load("res://assets/textures/coche_orm.png")
	m.roughness = 1.0
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.emission_enabled = true
	m.emission_texture = load("res://assets/textures/coche_emision.png")
	m.emission_energy_multiplier = 1.7
	return m

## La luz morada que el coche echa al piso.
static func _neon() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = load("res://assets/textures/neon.png")
	m.disable_receive_shadows = true
	return m

## La tela de una prenda del taquero. No se guarda: al cambiarse de ropa se suelta la memoria de la anterior.
static func cloth(id: String, data: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var files := cloth_files(id, data)
	m.albedo_texture = load(files[0])
	m.roughness = float(data.get("mate", 0.9))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if files.size() > 1:
		m.normal_enabled = true
		m.normal_texture = load(files[1])
		m.normal_scale = 1.2
	return m

## La tela y, si tiene, sus pliegues.
static func cloth_files(id: String, data: Dictionary) -> Array[String]:
	var path := "res://assets/textures/gente/ropa_%s.png"
	var folds := String(data.get("corte", "")) if data["pieza"] == "camisa" else String(data["pieza"])
	var out: Array[String] = [path % id]
	if ResourceLoader.exists(path % (folds + "_n")):
		out.append(path % (folds + "_n"))
	return out

static func _person(id: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var path := "res://assets/textures/gente/%s.png"
	m.albedo_texture = load(path % id)
	m.roughness = 0.9
	if id.ends_with("_piel"):
		m.roughness = 0.56
		m.metallic_specular = 0.40
		m.rim_enabled = true          # la piel deja pasar un poco de luz en el contorno
		m.rim = 0.22
		m.rim_tint = 0.8
	elif id.ends_with("_ropa"):
		m.normal_enabled = true
		m.normal_texture = load(path % (id + "_n"))
		m.normal_scale = 1.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.78           # pelo, no casco
		m.metallic_specular = 0.32
	return m
