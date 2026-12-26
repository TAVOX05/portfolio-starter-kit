"""Modela al perro callejero y exporta perro.glb.
   blender -b -P tools/blender/build_dog.py -- assets/models
Mira hacia +X, Z arriba, metros. No lleva huesos: shaders/perro.gdshader mueve patas, cabeza y cola
con los pesos que van en el color de vértice: R oscuro (nariz, ojos), G pelo claro, B pata."""
import bpy, bmesh, math, sys, os
from mathutils import Vector, noise
OUT = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)

def P(*p): return [(Vector(q[:3]), q[3]) for q in p]
LEGS = []
for s in (-1, 1):
    LEGS.append(P((.165, .058 * s, .36, .056), (.135, .064 * s, .255, .037), (.160, .060 * s, .105, .0185), (.166, .060 * s, .034, .021), (.200, .060 * s, .020, .019)))
    LEGS.append(P((-.185, .050 * s, .37, .078), (-.140, .066 * s, .240, .047), (-.262, .062 * s, .135, .0195), (-.246, .062 * s, .034, .019), (-.205, .062 * s, .019, .0185)))
BODY = [P((.165, 0, .375, .100), (.03, 0, .375, .094), (-.10, 0, .392, .076), (-.215, 0, .385, .080)), P((.150, 0, .325, .082), (.03, 0, .325, .066)),
    P((.170, 0, .405, .082), (.235, 0, .470, .064), (.292, 0, .540, .054)),                                       # cuello
    P((.302, 0, .562, .058), (.345, 0, .552, .051)), P((.355, 0, .535, .040), (.405, 0, .520, .031), (.452, 0, .513, .0235)), P((.350, 0, .515, .032), (.432, 0, .497, .0165)),
    P((-.275, 0, .415, .026), (-.335, 0, .455, .021), (-.378, 0, .525, .018), (-.372, 0, .600, .013), (-.340, 0, .640, .007))]
for s in (-1, 1): BODY.append(P((.290, .040 * s, .598, .024), (.272, .066 * s, .640, .017), (.288, .086 * s, .650, .011), (.312, .096 * s, .622, .006)))   # orejas dobladas

bm = bmesh.new()
for chain in LEGS + BODY:
    for (a, ra), (b, rb) in zip(chain, chain[1:]):
        n = max(2, int((b - a).length / (min(ra, rb) * .30)))
        for i in range(n + 1):
            t = i / n; c = a.lerp(b, t); r = ra + (rb - ra) * t
            for v in bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)["verts"]: v.co += c
me = bpy.data.meshes.new("Perro"); bm.to_mesh(me); bm.free()
o = bpy.data.objects.new("Perro", me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
for kind, props in (("REMESH", dict(mode="VOXEL", voxel_size=.0055)), ("SMOOTH", dict(factor=.5, iterations=9)), ("DECIMATE", dict(ratio=1.0))):
    m = o.modifiers.new(kind, kind)
    for k, v in props.items(): setattr(m, k, v)
    if kind == "DECIMATE": m.ratio = min(1.0, 9000 / max(1, len(o.data.polygons) * 2))
    bpy.ops.object.modifier_apply(modifier=kind)
me = o.data

bm = bmesh.new(); bm.from_mesh(me); body = len(bm.verts)
for v in bm.verts:                                   # músculo y mechones: que no parezca globo
    v.co += v.normal * (.0035 * noise.noise(v.co * 22) + .0016 * noise.noise(Vector((v.co.x * 45, v.co.y * 110, v.co.z * 110))))
def ball(c, r, sc=(1, 1, 1)):
    for v in bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)["verts"]: v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) + Vector(c)
ball((.472, 0, .521), .0125, (1, 1.15, .85))
for s in (-1, 1): ball((.372, .0345 * s, .5615), .0088)
bm.to_mesh(me); bm.free()          # las bolitas quedan al final de la lista

def seg(p, a, b): t = max(0, min(1, (p - a).dot(b - a) / (b - a).length_squared)); return (p - a.lerp(b, t)).length
def sm(a, b, x): t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)
col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
for v in me.vertices:
    p = v.co; d = min(seg(p, c[i][0], c[i + 1][0]) - c[i][1] for c in LEGS for i in range(1, 4))
    leg = sm(.36, .27, p.z) * sm(.045, .0, d) if p.x < .27 else 0.0
    light = max(sm(.30, .255, p.z) * (1 - leg) * sm(-.25, -.1, p.x), sm(.13, .06, p.z), sm(.39, .43, p.x) * sm(.545, .52, p.z), sm(.20, .24, p.x) * sm(.44, .37, p.z), sm(.60, .625, p.z) * sm(-.30, -.33, p.x))
    light = max(0, min(1, light + .35 * noise.noise(p * 14) * sm(.05, .4, light)))
    col.data[v.index].color = (1.0 if v.index >= body else 0.0, light, leg, 1.0)
me.color_attributes.active_color = col
me.uv_layers.new(name="UVMap"); l = me.uv_layers[0]
for f in me.polygons:
    f.use_smooth = True
    for li in f.loop_indices: c = me.vertices[me.loops[li].vertex_index].co; l.data[li].uv = (c.x * 2, c.z * 2)
me.materials.clear(); me.materials.append(bpy.data.materials.new("M_pelaje"))
print("PERRO", len(me.vertices), "vértices")
kw = dict(filepath=os.path.join(OUT, "perro.glb"), export_format="GLB", export_yup=True, export_animations=False)
props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
if "export_vertex_color" in props: kw["export_vertex_color"] = "ACTIVE"
elif "export_colors" in props: kw["export_colors"] = True
bpy.ops.export_scene.gltf(**kw)
