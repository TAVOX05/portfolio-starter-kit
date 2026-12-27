class_name Calidad
extends RefCounted
## Niveles de gráficos y cuáles se le ofrecen a cada teléfono. «Máximo» es el juego como se diseñó;
## «Ultra» solo sale en teléfonos con gráficos de sobra y agrega nitidez y sombras más finas.

const ORDER := ["minimo", "medio", "maximo", "ultra"]
const LEVELS := {
	"minimo": {"nombre": "Mínimo", "lineas": 540, "msaa": Viewport.MSAA_DISABLED, "sombra": 0, "suave": RenderingServer.SHADOW_QUALITY_HARD, "brillo": false, "detalle": 0.55, "lod": 4.0},
	"medio": {"nombre": "Medio", "lineas": 810, "msaa": Viewport.MSAA_2X, "sombra": 1024, "suave": RenderingServer.SHADOW_QUALITY_HARD, "brillo": true, "detalle": 0.8, "lod": 2.0},
	"maximo": {"nombre": "Máximo", "lineas": 1080, "msaa": Viewport.MSAA_2X, "sombra": 2048, "suave": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "brillo": true, "detalle": 1.0, "lod": 1.0},
	"ultra": {"nombre": "Ultra", "lineas": 1440, "msaa": Viewport.MSAA_4X, "sombra": 4096, "suave": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "brillo": true, "detalle": 1.0, "lod": 0.5},
}

static var base := 1.0                 ## escala del 3D que pide el nivel en esta pantalla
static var _power := -1

## 0 sencillo, 1 medio, 2 fuerte. Se lee del chip de gráficos y de la memoria; no sale nada del teléfono.
static func power() -> int:
	if _power < 0:
		_power = rate(RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", 0)) / 1073741824.0)
	return _power

static func rate(gpu: String, ram_gb: float) -> int:
	var name := gpu.to_lower()
	var re := RegEx.create_from_string("(\\d{2,4})")
	var hit := re.search(name)
	var n := int(hit.get_string(1)) if hit != null else 0
	var by_ram := 0 if ram_gb < 3.4 else (1 if ram_gb < 7.0 else 2)
	if ram_gb <= 0.0:
		by_ram = 1
	if name.contains("adreno"):
		return mini(by_ram + 1, 2 if n >= 825 or n >= 730 and n < 800 or n >= 660 and n < 700 else (1 if n >= 640 else 0))
	if name.contains("immortalis"):
		return 2
	if name.contains("mali-g"):                  # G5x/G3x de entrada, G6x-G7x según generación
		return mini(by_ram + 1, 2 if n >= 710 or n in [77, 78] else (1 if n in [68, 72, 76, 610, 615] else 0))
	if name.contains("mali-t") or name.contains("powervr"):
		return 0
	if name.contains("xclipse"):
		return 2 if n >= 900 else 1
	return mini(by_ram, 1)                        # desconocido: ni ultra ni castigado

static func available() -> Array:
	return ORDER.slice(0, 4 if power() == 2 else 3)

static func recommended() -> String:
	return ["medio", "maximo", "maximo"][power()] if power() > 0 or OS.get_memory_info().get("physical", 0) > 3 * 1073741824 else "minimo"

## 90 y 120 solo si la pantalla los da y el teléfono puede.
static func rates() -> Array:
	var hz := DisplayServer.screen_get_refresh_rate()
	var out := [30, 60]
	for r: int in [90, 120]:
		if power() == 2 and hz >= r - 2.0:
			out.append(r)
	return out

static func level(choice: String) -> String:
	return recommended() if choice == "auto" else choice

static func gpu_name() -> String:
	return RenderingServer.get_video_adapter_name()

## Lo que es de la pantalla y no del puesto. Al arrancar va antes que él: si cambia después, todos los
## shaders se vuelven a compilar.
static func tune(choice: String, fps: int, vp: Window) -> void:
	var q: Dictionary = LEVELS[level(choice)]
	Engine.max_fps = fps
	base = minf(1.0, float(q["lineas"]) / maxf(1.0, vp.size.y))
	vp.scaling_3d_scale = base
	vp.msaa_3d = q["msaa"]
	vp.mesh_lod_threshold = q["lod"]
	if int(q["sombra"]) > 0:
		vp.positional_shadow_atlas_size = q["sombra"]
	RenderingServer.positional_soft_shadow_filter_set_quality(q["suave"])

## Deja el puesto en ese nivel. Se puede llamar en cualquier momento.
static func apply(choice: String, fps: int, view: PuestoView) -> void:
	var q: Dictionary = LEVELS[level(choice)]
	tune(choice, fps, view.get_window())
	PuestoView.detail = q["detalle"]
	view.set_quality(int(q["sombra"]) > 0, q["brillo"])
