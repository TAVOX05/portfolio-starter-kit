"""Modela el puesto completo y exporta GLB.
   blender -b -P tools/blender/build_models.py -- assets/models
Unidades en metros, Z arriba en Blender (el exportador lo pasa a Y arriba).
Los nombres de material (M_*) se resuelven en view/material_lib.gd."""
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, noise, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]; os.makedirs(OUT, exist_ok=True)
random.seed(7)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)

def obj(name, bm, material, smooth=True, uv=None, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.normal_update(); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.location = loc
    me.materials.append(mat(material))
    for p in me.polygons: p.use_smooth = smooth
    if uv: cube_uv(o, uv)
    return o

def cube_uv(o, size):
    """UV por proyección cúbica en metros: densidad de texel pareja en todo el puesto."""
    me = o.data; l = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        n = p.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            u, v = ((c.y, c.z), (c.x, c.z), (c.x, c.y))[ax]
            l.data[li].uv = (u / size, v / size)

def lathe(name, prof, material, seg=64, uvscale=None, loc=(0, 0, 0), warp=None, cap=True, flip=False):
    """Sólido de revolución con UV cilíndrica (u = vuelta, v = largo del perfil)."""
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); rows = []
    lens = [0.0]
    for a, b in zip(prof, prof[1:]): lens.append(lens[-1] + math.dist(a, b))
    for r, z in prof:
        row = []
        for s in range(seg):
            a = 2 * math.pi * s / seg; v = Vector((r * math.cos(a), r * math.sin(a), z))
            if warp: v = warp(v, a, r, z)
            row.append(bm.verts.new(v))
        rows.append(row)
    for i in range(len(rows) - 1):
        for s in range(seg):
            t = (s + 1) % seg
            f = bm.faces.new((rows[i][s], rows[i][t], rows[i + 1][t], rows[i + 1][s]))
            for lp, (uu, vv) in zip(f.loops, ((s, i), (s + 1, i), (s + 1, i + 1), (s, i + 1))):
                lp[uvl].uv = (uu / seg, lens[vv] / (uvscale or lens[-1]))
    if cap:
        for row, flip in ((rows[0], True), (rows[-1], False)):
            if prof[0 if flip else -1][0] > 1e-4:
                f = bm.faces.new(list(reversed(row)) if flip else row)
                for lp in f.loops: lp[uvl].uv = (lp.vert.co.x / .5 + .5, lp.vert.co.y / .5 + .5)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if flip: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return obj(name, bm, material, loc=loc)

def box(name, size, material, loc=(0, 0, 0), bevel=0.004, uv=0.5, seg=2, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=seg, affect='EDGES', profile=.5)
    if rot: bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot[0], 3, rot[1]), verts=bm.verts)
    return obj(name, bm, material, smooth=False, uv=uv, loc=loc)

def tube(name, pts, radius, material, seg=10, loc=(0, 0, 0), rfun=None, uvs=(1, 1), closed=False):
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); rows = []; up = Vector((0, 0, 1)); n = len(pts)
    for i, p in enumerate(pts):
        a, b = (pts[(i - 1) % n], pts[(i + 1) % n]) if closed else (pts[max(i - 1, 0)], pts[min(i + 1, n - 1)])
        t = (Vector(b) - Vector(a)).normalized(); s = t.cross(up)
        s = s.normalized() if s.length > 1e-3 else Vector((1, 0, 0)); q = s.cross(t).normalized()
        r = radius * (rfun(i / (n - 1)) if rfun else 1)
        rows.append([bm.verts.new(Vector(p) + (s * math.cos(2 * math.pi * k / seg) + q * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)])
    for i in range(n if closed else n - 1):
        for k in range(seg):
            j = (i + 1) % n
            f = bm.faces.new((rows[i][k], rows[i][(k + 1) % seg], rows[j][(k + 1) % seg], rows[j][k]))
            for lp, (a, b) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))): lp[uvl].uv = (a / seg * uvs[0], b / n * uvs[1])
    if not closed:
        for row in (list(reversed(rows[0])), rows[-1]):
            f = bm.faces.new(row)
            for lp in f.loops: lp[uvl].uv = (.5, .5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(name, bm, material, loc=loc)

def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = name; objs[0].data.name = name
    return objs[0]

def lump(name, size, material, sub=3, amp=.35, freq=30.0, seed=0, uv=.05, cut=False):
    """Trozo irregular de carne: esfera subdividida con ruido, aristas de cuchillo."""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for v in bm.verts:
        d = v.co.normalized(); m = max(abs(d.x), abs(d.y), abs(d.z)); p = d / (m ** .55)    # tira a cubo, como corte de cuchillo
        k = 1 + amp * noise.noise(d * 1.6 + off) + amp * .45 * noise.noise(d * 4.5 + off)
        v.co = Vector((p.x * size[0], p.y * size[1], p.z * size[2])) * k
    if cut:                                             # caras planas: por aquí pasó el machete
        rnd = random.Random(seed)
        for _ in range(5):
            n = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.7, .7))).normalized(); d = rnd.uniform(.52, .74) * (abs(n.x) * size[0] + abs(n.y) * size[1] + abs(n.z) * size[2])
            for v in bm.verts:
                over = v.co.dot(n) - d
                if over > 0: v.co -= n * over * .93
    return obj(name, bm, material, uv=uv)

def paint(o, fn):
    """Color de vértice (sale como COLOR en el shader): 1 = corazón jugoso, 0 = orilla tostada."""
    col = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices: k = max(0, min(1, fn(v.co))); col.data[v.index].color = (k, k, k, 1)
    o.data.color_attributes.active_color = col

def knife_cut(name, size, seed, cuts=5):
    """Trozo picado: bloque tajado por planos, con una cara desgarrada. Nada de cubitos parejos."""
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
    for v in bm.verts: v.co = Vector(tuple(v.co[i] * size[i] * rnd.uniform(.60, 1.15) for i in range(3)))
    for _ in range(cuts):
        n = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized(); d = rnd.uniform(.44, .70) * sum(abs(n[i]) * size[i] for i in range(3))
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * d, plane_no=n, clear_outer=True)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0011); bmesh.ops.triangulate(bm, faces=bm.faces[:])
    for v in bm.verts: v.co *= 1 + .16 * noise.noise(v.co * 260 + Vector((seed, 0, 0)))
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > .5], offset=.0010, segments=1, affect='EDGES'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0005)
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(name, bm, "M_carne", uv=.022); o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(65)
    paint(o, lambda c: 1.25 - 1.0 * max(abs(c[i]) / size[i] for i in range(3)) ** 2); return o

def shred(name, L, W, T, seed, n=6):
    """Hebra: lámina delgada desgarrada a lo largo de la fibra, torcida y con las puntas deshilachadas."""
    rnd = random.Random(seed); bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); rows = []
    for i in range(n):
        t = i / (n - 1); x = (t - .5) * L; k = (.42 + .58 * math.sin(math.pi * (.12 + .76 * t))); z = .22 * L * (t - .5) ** 2 * 2 + rnd.uniform(-.25, .25) * T; tw = .9 * (t - .5)
        a, b = W * k * rnd.uniform(.55, 1.2), W * k * rnd.uniform(.55, 1.2); m = rnd.uniform(-.3, .3) * W
        row = []
        for y, h in ((-a, 0), (m, T * k * rnd.uniform(.7, 1.3)), (b, 0), (m, -T * k * .8)): row.append(bm.verts.new((x + rnd.uniform(-.04, .04) * L, y * math.cos(tw) - h * math.sin(tw), z + y * math.sin(tw) + h * math.cos(tw))))
        rows.append(row)
    for i in range(n - 1):
        for j in range(4):
            q = (j + 1) % 4; f = bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][q], rows[i][q]))
            for lp in f.loops: lp[uvl].uv = (lp.vert.co.x / .050, lp.vert.co.y / .014 + .3 * (j > 1))      # textura estirada: se ve la fibra
    bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(name, bm, "M_carne"); o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(75)
    paint(o, lambda c: 1.15 - .75 * (abs(c.y) / W) ** 1.5 - .9 * max(0, abs(c.x) / (L * .5) - .55)); return o

def steamed(name, size, seed, cuts=3, grain=.11, tilt=.35, sub=4):
    """Pedazo macizo de carne al vapor: maciza que se abre por la fibra, con uno que otro corte de cuchillo y puntas desgarradas."""
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); off = Vector((seed * 3.7, seed * 1.9, seed * 5.3))
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=sub, use_grid_fill=True); uvl = bm.loops.layers.uv.new("UVMap")
    planes = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.4, .4))).normalized(), rnd.uniform(.62, .84)) for _ in range(cuts)]
    for v in bm.verts:
        c = v.co.copy(); c = c / (abs(c.x) ** 3.2 + abs(c.y) ** 3.2 + abs(c.z) ** 3.2) ** (1 / 3.2)
        c *= 1 + .34 * noise.noise(c * .9 + off) + .22 * noise.noise(c * 2.2 + off)
        k = 1 - .30 * max(0, c.x) ** 2 - .12 * max(0, -c.x) ** 2; c.y *= k; c.z *= k                      # se adelgaza hacia una punta
        for n, d in planes:
            over = c.dot(n) - d * (abs(n.x) + abs(n.y) + abs(n.z)) * .80
            if over > 0: c -= n * over * .85
        q = Vector((c.x * .7, (c.y + tilt * c.x) * 3.8, (c.z - .2 * c.x) * 3.8)) + off; f = noise.noise(q)
        c.y *= 1 + grain * f; c.z *= 1 + grain * 1.5 * f; c.x *= 1 + grain * 1.6 * noise.noise(q * 1.3)       # hebras: surcos a lo largo, puntas disparejas
        v.co = Vector((c.x * size[0], c.y * size[1], c.z * size[2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:                                  # la textura corre con la fibra: larga en x, apretada a lo ancho
        flat = abs(f.normal.z) > abs(f.normal.y)
        for lp in f.loops: p = lp.vert.co; lp[uvl].uv = ((p.x + .3 * p.y) / .110, (p.y if flat else p.z) / .026 + .37 * (not flat))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    o = obj(name, bm, "M_carne"); o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(60)
    paint(o, lambda c: 1.0 - .45 * max(0, c.x / size[0]) ** 2 + .9 * noise.noise(Vector((c.x * 22, c.y * 70, c.z * 70)) + off)); return o

def tongue_slice(name, seed=3):
    """Rebanada gruesa de lengua: óvalo macizo, cara de corte plana y la orilla apenas más áspera."""
    N = 20; rings = [(.0001, .0085), (.45, .0088), (.80, .0082), (.97, .0060), (1.0, .0), (.97, -.0060), (.80, -.0080), (.0001, -.0080)]
    bm = bmesh.new(); vs = []
    for r, z in rings:
        row = []
        for i in range(N):
            a = 2 * math.pi * i / N; k = 1 + .13 * noise.noise(Vector((math.cos(a) * 1.2, math.sin(a) * 1.2, seed))) + (.022 * noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, z * 200))) if r > .9 else 0)
            x, y = .036 * math.cos(a) * r * k, (.0250 + .0065 * math.cos(a)) * math.sin(a) * r * k
            row.append(bm.verts.new((x, y, z + .0011 * noise.noise(Vector((x * 90, y * 90, seed + (z > 0)))))))
        vs.append(row)
    for A, B in zip(vs, vs[1:]):
        for i in range(N): bm.faces.new((A[i], B[i], B[(i + 1) % N], A[(i + 1) % N]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0002); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(name, bm, "M_carne", uv=.022); o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(50)
    paint(o, lambda c: 1.1 - .75 * (Vector((c.x / .036, c.y / .0265, 0)).length) ** 6); return o

def export(name):
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format='GLB', export_apply=True, export_tangents=True, export_animations=False, export_materials='EXPORT', export_yup=True)
    tri = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    print(f"## {name}: {len(bpy.data.objects)} mallas, {tri} triángulos")

# ---------------------------------------------------------------- puesto
def build_puesto():
    reset(); T = .95                                   # altura de la cubierta
    # Cubierta de acero con ceja y frente de lámina pintada
    top = box("Cubierta", (2.9, 1.02, .035), "M_acero", (0, .1, T - .0175), .006, .6)
    lip = box("Ceja", (2.9, .025, .06), "M_acero", (0, .61, T + .012), .005, .6)
    join([top, lip], "Cubierta")
    parts = [box("f", (2.86, .02, .86), "M_lamina_roja", (0, .59, .48), .004, .9), box("l1", (.02, .98, .86), "M_lamina_roja", (-1.43, .1, .48), .004, .9), box("l2", (.02, .98, .86), "M_lamina_roja", (1.43, .1, .48), .004, .9)]
    join(parts, "Cuerpo")
    # Barra del cliente
    box("Barra", (2.9, .24, .028), "M_acero", (0, .80, 1.06), .008, .6)
    # Choricera: charola honda + bola al centro
    R = .37
    prof = [(R + .035, .0), (R + .045, .055), (R + .05, .075), (R + .03, .080), (R + .012, .072), (R - .02, .035), (R - .07, .018), (.21, .016), (.185, .024), (.17, .045), (.15, .072), (.118, .098), (.08, .115), (.04, .124), (.0001, .127)]
    lathe("Choricera", prof, "M_acero_grasa", 96, .5, (-.12, .30, T), cap=False)
    lathe("Manteca", [(.0001, .0), (.10, .0), (.2, .0), (.29, .0), (R + .004, .0)], "M_manteca", 72, .5, (-.12, .30, T + .052), cap=False, flip=True)
    # Quemador bajo la choricera (se asoma)
    lathe("AroQuemador", [(.40, -.05), (.41, -.05), (.41, .012), (.40, .012)], "M_fierro", 48, .3, (-.12, .30, T), cap=False)
    # Trompo -------------------------------------------------------------
    def tw(v, a, r, z):
        k = 1 + .035 * math.sin(z * 205 + 2.2 * noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, z * 9)))) + .075 * noise.noise(Vector((math.cos(a) * 2.1, math.sin(a) * 2.1, z * 13)))
        return Vector((v.x * k, v.y * k, v.z))
    pr = []; H = .44
    for i in range(85):
        t = i / 84; r = .055 + .088 * math.sin(math.pi * min(1, (t * .80 + .10))) ** .85 + .030 * t
        if i in (0, 84): r *= .55
        pr.append((r, .10 + H * t))
    lathe("Trompo", pr, "M_trompo", 72, None, (0, 0, 0), tw)
    base = [lathe("b1", [(.16, 0), (.165, .012), (.15, .02), (.03, .024), (.022, .06), (.02, .095)], "M_acero_grasa", 48, .4), lathe("b2", [(.0085, .02), (.0085, .82), (.001, .84)], "M_acero", 12, .2)]
    join(base, "TrompoBase")
    # Piña pelada arriba, con penacho
    def pw(v, a, r, z): return v * 1 + Vector((v.x, v.y, 0)) * (.045 * math.sin(a * 9 + z * 120) * math.sin(z * 165))
    pina = lathe("p0", [(.02, 0), (.047, .006), (.058, .03), (.060, .06), (.054, .088), (.038, .106), (.012, .112)], "M_pina", 36, .1, (0, 0, .545), pw)
    leaves = []
    for i in range(17):
        a = i * 2.4; tilt = .25 + .75 * (i / 17); L = .075 - .02 * (i / 17)
        pts = [(math.cos(a) * tilt * L * t * (1 + .6 * t) + .004 * math.cos(a), math.sin(a) * tilt * L * t * (1 + .6 * t) + .004 * math.sin(a), L * t * (1 - .35 * tilt * t)) for t in [j / 6 for j in range(7)]]
        leaves.append(tube(f"h{i}", pts, .007, "M_hoja_pina", 6, (0, 0, .652), lambda t: (1 - t) ** .7 + .05))
    join([pina] + leaves, "Pina")
    # Quemador vertical del trompo
    q = [box("q0", (.23, .05, .50), "M_acero_grasa", (0, 0, .30), .006, .4), box("q1", (.20, .012, .44), "M_radiante", (0, -.030, .31), .003, .08)]
    for i in range(5): q.append(box(f"qb{i}", (.215, .008, .006), "M_fierro", (0, -.04, .12 + i * .095), 0, .2))
    join(q, "QuemadorTrompo")
    # Vaporera: charola honda con cama perforada; encima solo lleva un plástico -----
    def pan(hx, hy, z, rad=.045, seg=7):
        out = []
        for cx, cy, a0 in ((hx - rad, hy - rad, 0), (rad - hx, hy - rad, 90), (rad - hx, rad - hy, 180), (hx - rad, rad - hy, 270)):
            for k in range(seg): a = math.radians(a0 + 90 * k / (seg - 1)); out.append((cx + rad * math.cos(a), cy + rad * math.sin(a), z))
        return out
    HX, HY = .188, .150; bm = bmesh.new(); rings = [[bm.verts.new(p) for p in pan(HX + d, HY + d, z, .045 + d)] for d, z in ((-.006, 0), (0, .004), (0, .076), (.012, .078), (.012, .081), (-.002, .081), (-.003, .046))]
    n = len(rings[0]); bm.faces.new(list(reversed(rings[0])))
    for A, B in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((A[i], A[(i + 1) % n], B[(i + 1) % n], B[i]))
    bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pn = [obj("Vaporera", bm, "M_acero", uv=.4)]; pn[0].data.use_auto_smooth = True; pn[0].data.auto_smooth_angle = math.radians(35)
    bm = bmesh.new()                                    # hoyitos por donde sube el vapor
    for ix in range(-8, 9):
        for iy in range(-6, 7):
            if (ix + iy) % 2 == 0: c = Vector((ix * .0205, iy * .0205, .0464)); bm.faces.new([bm.verts.new(c + Vector((.0042 * math.cos(a), .0042 * math.sin(a), 0))) for a in [math.pi / 3 * k for k in range(6)]])
    pn.append(obj("hoyos", bm, "M_fierro", uv=.2)); join(pn, "Vaporera")
    # El plástico: tendido sobre la carne y colgando de las orillas, arrugado
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); NX, NY = 34, 28; grid = []
    for iy in range(NY + 1):
        row = []
        for ix in range(NX + 1):
            x, y = (ix / NX - .5) * .46, (iy / NY - .5) * .385; q = Vector((x * 9, y * 9, 4)); wave = noise.noise(q) + .5 * noise.noise(q * 2.7)
            x += .010 * noise.noise(Vector((y * 14, 3, 0))); y += .010 * noise.noise(Vector((x * 14, 7, 0)))
            out = max(abs(x) - HX - .008, abs(y) - HY - .008); inn = max(0, min(1, -out / .05))
            z = .088 + .034 * inn * inn * (3 - 2 * inn) + .007 * wave * inn + .0035 * abs(noise.noise(q * 3.3 + Vector((9, 0, 0))))
            if out > 0: z -= out * 1.5 + .25 * out * noise.noise(Vector((x * 40, y * 40, 1)))
            row.append(bm.verts.new((x, y, max(.004, z))))
        grid.append(row)
    for iy in range(NY):
        for ix in range(NX):
            f = bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
            for lp, (u, w) in zip(f.loops, ((ix, iy), (ix + 1, iy), (ix + 1, iy + 1), (ix, iy + 1))): lp[uvl].uv = (u / NX, w / NY)
    obj("Plastico", bm, "M_plastico_vapor")
    # Tronco para picar ----------------------------------------------------
    def bark(v, a, r, z):
        k = 1 + (.030 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, z * 5))) + .012 * noise.noise(Vector((math.cos(a) * 11, math.sin(a) * 11, z * 8)))) * (1 if r > .1 else 0)
        dip = -.007 * math.exp(-(r / .12) ** 2) if z > .11 else 0
        return Vector((v.x * k, v.y * k, v.z + dip))
    side = lathe("Tronco", [(.238, 0), (.246, .01), (.246, .055), (.244, .104), (.236, .115)], "M_corteza", 72, .3, (0, 0, 0), bark, cap=False)
    topo = lathe("tp", [(.236, .115), (.20, .118), (.13, .118), (.06, .118), (.0001, .118)], "M_madera", 72, None, (0, 0, 0), bark, cap=False)
    l = topo.data.uv_layers.active
    for p in topo.data.polygons:
        for li in p.loop_indices:
            c = topo.data.vertices[topo.data.loops[li].vertex_index].co; l.data[li].uv = (c.x / .5 + .5, c.y / .5 + .5)
    join([side, topo], "Tronco")
    # Machete / hacha taquera ------------------------------------------------
    bm = bmesh.new(); outline = [(0, 0), (.005, .075), (.05, .088), (.20, .092), (.235, .080), (.245, .045), (.238, .004)]
    f = [bm.verts.new((x, -.0018, z)) for x, z in outline]; b = [bm.verts.new((x, .0018, z)) for x, z in outline]
    edge = {0, 6}; bm.faces.new(f); bm.faces.new(list(reversed(b)))
    for i in range(7): bm.faces.new((f[i], b[i], b[(i + 1) % 7], f[(i + 1) % 7]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    blade = obj("hoja", bm, "M_acero_filo", False, .25)
    handle = tube("mango", [(-.0, 0, .055), (-.03, 0, .055), (-.07, 0, .052), (-.115, 0, .050), (-.13, 0, .049)], .014, "M_madera_mango", 14, rfun=lambda t: .8 + .35 * math.sin(t * math.pi))
    join([blade, handle], "Machete")
    # Comal para tortillas, charolas, platos y recipientes ----------------------
    box("Comal", (.44, .30, .012), "M_comal", (0, 0, .03), .004, .3)
    def tray(name, w, d, h, m, lip=.012):
        bm = bmesh.new(); th = .002
        def ring(x, y, z): return [bm.verts.new((sx * x, sy * y, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rs = [ring(w / 2 - .012, d / 2 - .012, 0), ring(w / 2, d / 2, h), ring(w / 2 + lip, d / 2 + lip, h), ring(w / 2 + lip, d / 2 + lip, h - th), ring(w / 2 - .001, d / 2 - .001, h - .006), ring(w / 2 - .013, d / 2 - .013, th)]
        bm.faces.new(list(reversed(rs[0]))); bm.faces.new(rs[-1])
        for A, B in zip([rs[0], rs[3], rs[2], rs[4]], [rs[3], rs[2], rs[4], rs[5]]):
            for i in range(4): bm.faces.new((A[i], A[(i + 1) % 4], B[(i + 1) % 4], B[i]))
        bmesh.ops.delete(bm, geom=[v for v in rs[1]], context='VERTS')
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.0015, segments=2, affect='EDGES'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return obj(name, bm, m, uv=.3)
    tray("Charola", .17, .24, .045, "M_acero")
    # Plato ovalado de plástico y su bolsa
    pl = lathe("Plato", [(.0001, .004), (.085, .004), (.105, .008), (.128, .020), (.134, .021), (.134, .018), (.108, .002), (.09, 0), (.0001, 0)], "M_plastico", 64, .2, cap=False, flip=True); pl.scale = (1.22, .92, 1)
    def bag(v, a, r, z):
        n = noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, r * 30))) + .5 * noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, r * 60)))
        return Vector((v.x, v.y, z + .0022 * n + .001))
    bo = lathe("Bolsa", [(.0001, .005), (.03, .005), (.06, .005), (.085, .005), (.105, .0092), (.118, .0148), (.129, .0215), (.137, .0225), (.140, .014), (.137, .004)], "M_bolsa", 96, .2, (0, 0, 0), bag, cap=False, flip=True); bo.scale = (1.22, .92, 1)
    lathe("Bote", [(.050, 0), (.056, .003), (.072, .062), (.076, .064), (.075, .066), (.069, .063), (.054, .008), (.0001, .006)], "M_acero", 48, .2, cap=False)
    lathe("SalseraContenido", [(.0001, .0), (.03, .001), (.055, .0), (.066, .0)], "M_salsa", 40, .1, cap=False, flip=True)
    # Tortilla
    def tor(v, a, r, z): return Vector((v.x, v.y, z + .0028 * noise.noise(Vector((v.x * 38, v.y * 38, 1))) * (r / .06)))
    t = lathe("Tortilla", [(.0001, .0018), (.032, .0018), (.055, .0016), (.0605, .0006), (.0605, -.0002), (.0001, -.0006)], "M_tortilla", 36, None, (0, 0, 0), tor, cap=False, flip=True)
    l = t.data.uv_layers.active
    for p in t.data.polygons:
        for li in p.loop_indices:
            c = t.data.vertices[t.data.loops[li].vertex_index].co; l.data[li].uv = (c.x / .125 + .5, c.y / .125 + .5)
    # Servilletero, refrescos y tanque: lo que siempre hay en la barra
    sv = [box("s0", (.10, .07, .11), "M_acero", (0, 0, .055), .006, .2), box("s1", (.082, .076, .07), "M_papel", (0, 0, .055), .002, .1)]
    join(sv, "Servilletero")
    lathe("Refresco", [(.026, 0), (.030, .004), (.030, .05), (.027, .085), (.030, .115), (.026, .145), (.014, .185), (.0125, .215), (.0145, .217), (.0145, .224), (.0001, .225)], "M_refresco", 32, .2, cap=False)
    lathe("Tanque", [(.14, 0), (.15, .02), (.15, .05), (.145, .06), (.152, .09), (.152, .62), (.13, .68), (.07, .71), (.05, .72), (.05, .74), (.10, .75), (.10, .83), (.095, .83), (.0001, .74)], "M_tanque", 48, .6, cap=False)
    # Foco colgante: socket, cable y bulbo
    fo = [lathe("f0", [(.0001, -.058), (.018, -.054), (.029, -.036), (.030, -.022), (.021, -.004), (.0135, .010), (.013, .016)], "M_foco", 32, .1, cap=False), lathe("f1", [(.0145, .012), (.017, .016), (.017, .05), (.006, .058), (.003, .06), (.003, .62)], "M_baquelita", 20, .1, cap=False)]
    join(fo, "Foco")
    export("puesto")

# ---------------------------------------------------------------- comida
def build_comida():
    reset()
    lump("Suadero", (.031, .021, .0105), "M_carne", 3, .72, seed=1, uv=.07, cut=True)
    knife_cut("Trozo", (.0082, .0062, .0047), 11)
    shred("Hebra", .0230, .0046, .0014, 5)
    steamed("Cabeza", (.040, .025, .018), 9)
    knife_cut("Maciza", (.0150, .0112, .0088), 23, cuts=4)          # el mismo pedazo ya picado: cubos gruesos de caras planas
    # Longaniza: tramo curvo con amarre y piel arrugada
    pts = [(math.sin(t * 1.5 - .75) * .042, math.cos(t * 1.5 - .75) * .042 - .037, 0) for t in [i / 16 for i in range(17)]]
    o = tube("Longaniza", pts, .0155, "M_carne", 18, rfun=lambda t: max(.12, min(1, math.sin(math.pi * t) * 3.2)) * (1 + .05 * math.sin(t * 40)), uvs=(2, 3))
    for v in o.data.vertices: v.co += v.normal * .0009 * noise.noise(v.co * 260)
    # Tripa: tubo rizado, hueco en las puntas
    pts = [(math.cos(t * 7.2) * (.017 + .008 * t), math.sin(t * 7.2) * (.017 + .008 * t), .006 * math.sin(t * 17)) for t in [i / 38 for i in range(39)]]
    o = tube("Tripa", pts, .0078, "M_carne", 10, rfun=lambda t: 1 + .22 * math.sin(t * 90) + .15 * math.sin(t * 37), uvs=(1, 8))
    for v in o.data.vertices: v.co += v.normal * .0016 * noise.noise(v.co * 330)
    # Lengua en rebanadas gruesas
    tongue_slice("Lengua")
    # Cebolla: cuadritos con cara curva
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=2, y_segments=1, size=.0034)
    for v in bm.verts: v.co.z = -60 * (v.co.x ** 2)
    r = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:]); bmesh.ops.translate(bm, vec=(0, 0, .0018), verts=[e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); obj("Cebolla", bm, "M_cebolla", False, .02)
    # Cilantro picado: hojita trilobulada con doblez
    bm = bmesh.new(); c = bm.verts.new((0, 0, 0)); ring = []
    for i in range(15):
        a = 2 * math.pi * i / 15; rr = .0052 * (.62 + .38 * abs(math.cos(a * 1.5))); ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), .0012 * math.sin(a * 3) + .0008 * math.cos(a))))
    for i in range(15): bm.faces.new((c, ring[i], ring[(i + 1) % 15]))
    obj("Cilantro", bm, "M_cilantro", True, .02)
    # Rebanada de piña y limón partido
    bm = bmesh.new(); vs = []
    for z in (-.002, .002):
        vs.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, a in ((.006, -.5), (.030, -.42), (.033, 0), (.030, .42), (.006, .5))])
    bm.faces.new(list(reversed(vs[0]))); bm.faces.new(vs[1])
    for i in range(5): bm.faces.new((vs[0][i], vs[0][(i + 1) % 5], vs[1][(i + 1) % 5], vs[1][i]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.0007, segments=2, affect='EDGES'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj("PinaRebanada", bm, "M_pina", True, .03)
    lathe("Limon", [(.0001, -.016), (.010, -.013), (.0165, -.005), (.018, 0), (.0168, .0006), (.0001, .0002)], "M_limon", 24, .04, cap=False)
    # Taco abierto: tortilla ahuecada donde se sienta la carne
    export("comida")

# ---------------------------------------------------------------- clientes
def build_clientes():
    """Torso y manos. La cámara del taquero corta a la altura del cuello: ves manos, no caras."""
    reset()
    variants = {"A": (1.0, 0), "B": (1.12, .3), "C": (.92, -.25)}
    for key, (w, lean) in variants.items():
        mb = bpy.data.metaballs.new("mb" + key); mb.resolution = .022; mb.threshold = .28
        mo = bpy.data.objects.new("mb" + key, mb); bpy.context.collection.objects.link(mo)
        def ball(p, r, s=(1, 1, 1)):
            e = mb.elements.new(); e.type = 'ELLIPSOID'; e.co = p; e.radius = r * 1.55; e.size_x, e.size_y, e.size_z = s
        def limb(a, b, ra, rb, n=8):
            a, b = Vector(a), Vector(b)
            for i in range(n + 1): t = i / n; ball(a.lerp(b, t), ra + (rb - ra) * t)
        ball((0, 0, .98), .17, (w, .72, .8)); ball((0, .005, 1.12), .175, (w, .72, .9)); ball((0, .01, 1.27), .185, (1.08 * w, .70, .8)); ball((0, .015, 1.36), .13, (1.45 * w, .75, .6)); ball((0, -.03, .84), .17, (w, .8, .8))
        shl, shr = (-.205 * w, .01, 1.37), (.205 * w, .01, 1.37); el, er = (-.265 * w, -.05, 1.12), (.27 * w, -.04 + lean * .1, 1.12); hl, hr = (-.115, -.245, 1.100), (.125 + lean * .12, -.265, 1.104)
        limb(shl, el, .068, .054); limb(shr, er, .068, .054); limb(el, hl, .052, .040); limb(er, hr, .052, .040)
        limb((0, .02, 1.40), (0, .012, 1.47), .062, .058, 3)
        bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(mo.evaluated_get(dg))
        body = bpy.data.objects.new("Ropa" + key, me); bpy.context.collection.objects.link(body); bpy.data.objects.remove(mo)
        me.materials.clear(); me.materials.append(mat("M_tela")); 
        for p in me.polygons: p.use_smooth = True
        # pliegues: tensión hacia codos, axilas y cintura
        for v in me.vertices:
            c = v.co; arm = sm(.17 * w, .24 * w, abs(c.x)); f = 9 if arm > .5 else 6
            # Pliegue = cresta filosa y valle ancho; el ruido parejo se ve como barro.
            q = Vector((c.x * f * .5, c.y * f * .5, c.z * 13 + abs(c.x) * 17)); k = (1 - 2.4 * abs(noise.noise(q))) + .35 * (1 - 2.4 * abs(noise.noise(q * 2.3 + Vector((7, 3, 1)))))
            v.co += v.normal * k * (.0022 + .0040 * arm + .0020 * sm(1.10, .92, c.z))
        cube_uv(body, .35)
        # cierre, cuello y puños: sin costuras la ropa parece barro
        skin = [tube("ci", [(0, -.137 * (1 if z < 1.3 else .93) - .012 * math.sin((z - .9) * 6.5), z) for z in [.86 + i * .052 for i in range(11)]], .0042, "M_baquelita", 6)]
        skin.append(tube("cl", [(.082 * math.sin(a), .012 - .078 * math.cos(a), 1.425 - .020 * math.cos(a)) for a in [i * math.pi / 9 for i in range(18)]], .015, "M_tela", 10, closed=True))
        for hx, el_ in ((hl, el), (hr, er)):
            h = Vector(hx); d = (h - Vector(el_)).normalized(); skin.append(tube("pu", [h - d * .032, h - d * .022, h - d * .008, h + d * .004], .047, "M_tela", 18, rfun=lambda t: 1.0 - .10 * abs(t - .5)))
        # manos y cuello
        for hx, el_ in ((hl, el), (hr, er)):
            h = Vector(hx); d = (h - Vector(el_)).normalized(); side = d.cross(Vector((0, 0, 1))).normalized(); inward = -1 if h.x > 0 else 1
            skin.append(tube("m", [h - d * .01 + d * t * .085 for t in [i / 7 for i in range(8)]], .031, "M_piel", 16, rfun=lambda t: .82 + .32 * math.sin(min(1, t * 1.25) * math.pi * .72)))
            for k in range(4):
                base = h + d * .068 + side * (k - 1.5) * .0165; L = (.062, .072, .068, .052)[k]
                pts = [base + d * L * t - Vector((0, 0, 1)) * (.010 * t * t) for t in [i / 8 for i in range(9)]]
                skin.append(tube("d", pts, .0088, "M_piel", 10, rfun=lambda t: (1.08 - .22 * t + .07 * math.sin(t * 9)) * (1 if t < .95 else .62)))
            b0 = h + d * .022 + side * .026 * inward; skin.append(tube("p", [b0 + (d * .75 + side * .65 * inward) * .055 * t - Vector((0, 0, .016 * t)) for t in [i / 6 for i in range(7)]], .0108, "M_piel", 10, rfun=lambda t: 1.05 - .28 * t))
        skin.append(lathe("cu", [(.066, 1.40), (.058, 1.45), (.056, 1.50), (.060, 1.56)], "M_piel", 28, .3, (0, .012, 0), cap=False))
        # cabeza en penumbra, solo volumen: casi nunca entra a cuadro
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=.098); bmesh.ops.scale(bm, vec=(.80, .98, 1.2), verts=bm.verts); skin.append(obj("ca", bm, "M_piel", uv=.3, loc=(0, -.005, 1.635)))
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=.108); bmesh.ops.scale(bm, vec=(.82, .98, 1.08), verts=bm.verts)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -.035 and v.co.z < .055], context='VERTS')
        for v in bm.verts: v.co += v.co.normalized() * .007 * noise.noise(v.co * 60)
        skin.append(obj("pe", bm, "M_pelo", uv=.1, loc=(0, .01, 1.665)))
        for o in skin:
            if not o.data.uv_layers: cube_uv(o, .3)
        m = join([body] + skin, "Cliente" + key)
        # LOD: el importador de Godot genera los niveles; aquí solo limitamos la base
        dec = m.modifiers.new("d", 'DECIMATE'); dec.ratio = min(1.0, 9000 / max(1, sum(len(p.vertices) - 2 for p in m.data.polygons)))
    # Accesorio: gafete de godín
    g = [box("g0", (.055, .003, .08), "M_plastico", (0, -.142, 1.13), .002, .1), tube("g1", [(-.07, -.03, 1.42), (-.045, -.115, 1.32), (0, -.142, 1.172), (.045, -.115, 1.32), (.07, -.03, 1.42)], .004, "M_liston", 6)]
    join(g, "Gafete")
    export("clientes")

def sm(a, b, x):
    t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- calle
def build_calle():
    reset()
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=8, y_segments=8, size=1); bmesh.ops.scale(bm, vec=(16, 6.2, 1), verts=bm.verts)
    obj("Asfalto", bm, "M_asfalto", uv=2.4, loc=(0, 9.0, -.14))
    # Banqueta, guarnición amarilla despintada
    box("Banqueta", (32, 4.6, .14), "M_banqueta", (0, .5, -.07), 0, 1.9)
    box("Guarnicion", (32, .16, .15), "M_guarnicion", (0, 2.86, -.068), .012, 1.2)
    # Fachadas de enfrente con cortinas metálicas
    parts = [box("w", (32, .3, 7), "M_pared", (0, 15.4, 3.3), 0, 2.6)]
    join(parts, "Fachada")
    slats = []
    for cx in (-7.5, -2.2, 3.4, 8.8):
        for i in range(26): slats.append(box("s", (3.4, .03, .092), "M_cortina", (cx, 15.2, .05 + i * .098), .012, .7, 1))
    join(slats, "Cortinas")
    win = []
    for i, cx in enumerate((-8.4, -5.9, -1.2, 1.4, 4.6, 7.9)): win.append(box("v", (1.1, .06, 1.35), "M_ventana" if i % 3 else "M_ventana_fria", (cx, 15.23, 4.3), .01, 1))
    join(win, "Ventanas")
    # Poste de concreto con su maraña de cables
    po = [lathe("p", [(.15, -.1), (.145, 1), (.11, 7)], "M_concreto", 20, 1.2, (-3.0, 3.35, 0))]
    for i in range(9):
        y = 3.3 + .05 * (i % 3); z = 5.2 + .13 * i; sag = .5 + .14 * (i % 4)
        po.append(tube("c", [(-16 + 32 * t, y, z - sag * 4 * ((t * 2.0) % 1) * (1 - (t * 2.0) % 1)) for t in [k / 48 for k in range(49)]], .011, "M_cable", 5))
    join(po, "PosteCables")
    # Vochito no: taxi actual, sedán genérico blanco y rosa visto de costado
    bm = bmesh.new(); prof = [(-2.05, .32), (-2.1, .55), (-2.0, .78), (-1.25, .90), (-.72, 1.33), (-.2, 1.44), (.55, 1.42), (1.22, 1.0), (1.95, .88), (2.12, .70), (2.1, .34)]
    rows = []
    for k, (yy, s) in enumerate(((-.84, .93), (-.80, 1.0), (.80, 1.0), (.84, .93))): rows.append([bm.verts.new((x * (1 if s == 1 else .985), yy * (1 if z < .95 else .82), .32 + (z - .32) * (1 if s == 1 else .985))) for x, z in prof])
    for A, B in zip(rows, rows[1:]):
        for i in range(len(prof)): j = (i + 1) % len(prof); bm.faces.new((A[i], A[j], B[j], B[i]))
    bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.05, segments=3, affect='EDGES'); car = obj("ch", bm, "M_taxi", uv=1.0)
    ps = [car]
    for x in (-1.3, 1.32):
        for y in (-.80, .80):
            w = lathe("r", [(.10, -.10), (.24, -.11), (.315, -.09), (.325, 0), (.315, .09), (.24, .11), (.10, .10)], "M_llanta", 32, .5); w.rotation_euler = (math.pi / 2, 0, 0); w.location = (x, y, .325); ps.append(w)
    for x0, x1 in ((-.70, .02), (.10, .82)): ps.append(box("vd", (x1 - x0, 1.40, .30), "M_vidrio", ((x0 + x1) / 2, 0, 1.16), .03, 1))
    ps += [box("fl", (.05, 1.25, .11), "M_faro_rojo", (2.10, 0, .74), .02, 1), box("fd", (.05, 1.30, .11), "M_faro", (-2.07, 0, .70), .02, 1), box("co", (.22, .55, .12), "M_faro", (-.05, 0, 1.50), .03, 1)]
    bpy.context.view_layer.update(); join(ps, "Taxi")
    # Lona del puesto y estructura
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=60, y_segments=30, size=1)
    for v in bm.verts:
        x, y = v.co.x * 1.75, v.co.y * 1.15; sag = .10 * (1 - v.co.x ** 2) * (1 - v.co.y ** 2) + .018 * noise.noise(Vector((x * 2.4, y * 2.4, 0))); drop = .16 * max(0, abs(v.co.y) - .92) / .08
        v.co = Vector((x, y, -sag - drop - .10 * (v.co.y + 1)))
    obj("Lona", bm, "M_lona", uv=1.1, loc=(0, .25, 2.42))
    fr = [tube("t", p, .014, "M_acero", 10) for p in ([(-1.55, 1.12, 0), (-1.55, 1.12, 2.28)], [(1.55, 1.12, 0), (1.55, 1.12, 2.28)], [(-1.55, -.8, 0), (-1.55, -.8, 2.4)], [(1.55, -.8, 0), (1.55, -.8, 2.4)], [(-1.6, 1.12, 2.28), (1.6, 1.12, 2.28)])]
    join(fr, "Estructura")
    export("calle")

# ---------------------------------------------------------------- equipo: lo que se compra y se queda en el puesto
def build_equipo():
    """Cada pieza va ya en su lugar del puesto. El nombre dice desde qué nivel sale: «bocina_3» del 3 en adelante,
    «bocina_1_2» solo del 1 al 2. Todas comparten textura (equipo.png); el color de vértice trae rugosidad, metal,
    luz propia y si parpadea. view/equipo.gd las junta en una sola malla."""
    reset(); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from equipo_atlas import REG, W, H
    V = Vector; done = {}
    def look(o, reg, rough=.7, metal=0.0, glow=0.0, blink=1.0, uv=False):
        """`uv`: respeta la UV que ya trae (0 a 1); si no, proyecta por la cara y cabe completa en su muestra."""
        me = o.data; c = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); l = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap"); c = me.color_attributes["Color"]; x0, y0, x1, y1 = REG[reg]; m = 3
        co = [v.co for v in me.vertices]; lo = [min(q[i] for q in co) for i in range(3)]; big = max(max(q[i] for q in co) - lo[i] for i in range(3)) or 1
        for p in me.polygons:
            ax = max(range(3), key=lambda i: abs(p.normal[i]))
            for li in p.loop_indices:
                if uv: a, b = l.data[li].uv
                else: q = me.vertices[me.loops[li].vertex_index].co; a, b = [((q[i] - lo[i]) / big) for i in ((1, 2), (0, 2), (0, 1))[ax]]
                a, b = min(1, max(0, a)), min(1, max(0, b)); l.data[li].uv = ((x0 + m + a * (x1 - x0 - 2 * m)) / W, 1 - (y1 - m - b * (y1 - y0 - 2 * m)) / H); c.data[li].color = (rough, metal, glow, blink)
        return o
    def place(o, at, yaw=0.0, tilt=0.0, s=1.0):   # tilt: se recuesta hacia atrás
        o.data.transform(Matrix.Translation(V(at)) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(-tilt, 4, 'X') @ Matrix.Scale(s, 4)); return o
    def group(name, objs): o = join(objs, name); o.data.materials.clear(); o.data.materials.append(mat("M_equipo")); done[name] = o
    def card(w, h, reg, glow=.3, both=True, thick=.004, bend=0.0, rough=.85, n=6):
        """Letrero parado sobre z = 0 que mira a -y; por atrás dice lo mismo."""
        out = []
        for side in ((1, -1) if both else (1,)):
            bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); col = []
            for i in range(n + 1): t = i / n; x = (t - .5) * w * side; y = bend * (1 - (2 * t - 1) ** 2) - side * thick / 2; col.append([bm.verts.new((x, y, z)) for z in (0, h)])
            for i in range(n):
                f = bm.faces.new((col[i][0], col[i + 1][0], col[i + 1][1], col[i][1]))
                for lp, q in zip(f.loops, ((i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 1), (i / n, 1))): lp[uvl].uv = q
            out.append(look(obj("card", bm, "M_equipo"), reg, rough, 0, glow, uv=True))
        return out
    def ball(r, at, reg, rough=.4, seg=12, rings=8, squash=1.0, glow=0.0, blink=1.0, metal=0.0):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r); bmesh.ops.scale(bm, vec=(1, 1, squash), verts=bm.verts)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(random.uniform(0, 6), 3, V((random.uniform(-1, 1), random.uniform(-1, 1), .4)).normalized()), verts=bm.verts); return look(obj("b", bm, "M_equipo", loc=(0, 0, 0)), reg, rough, metal, glow, blink) if at is None else place(look(obj("b", bm, "M_equipo"), reg, rough, metal, glow, blink), at)
    def bx(size, at, reg, rough=.7, metal=0.0, glow=0.0, blink=1.0, bevel=.003, uv=False): return place(look(box("x", size, "M_equipo", bevel=bevel, seg=1), reg, rough, metal, glow, blink, uv), at)
    def turned(prof, reg, rough, metal=0.0, seg=28, glow=0.0, blink=1.0, uv=False): return look(lathe("t", prof, "M_equipo", seg, None, cap=False), reg, rough, metal, glow, blink, uv)
    def rod(pts, r, reg, rough=.6, metal=0.0, seg=8, glow=0.0, blink=1.0, rfun=None, closed=False): return look(tube("r", pts, r, "M_equipo", seg, rfun=rfun, closed=closed), reg, rough, metal, glow, blink)
    face = lambda x, y: math.atan2(x, 1.0 + y) * -1     # para que mire al taquero, que está en (0, -1)

    # --- cartulina: cada nivel agrega un letrero
    at = V((-1.80, .82, .70)); yw = face(at.x, at.y); parts = [place(o, at, yw, .06) for o in card(.40, .374, "cartulina", .42, bend=.012)]
    parts += [place(rod([(x, .034, -.69), (x * .8, .034, .34)], .012, "palo"), at, yw) for x in (-.13, .13)]; group("cartulina_1", parts)
    parts = [place(o, (.06, .90, 1.075), 0, .22) for o in card(.36, .18, "pasele", .42)]; group("cartulina_2_4", parts)
    n = 25; parts = [rod([(-1.43 + 2.86 * i / 48, .668, 1.044 - .012 * abs(math.sin(i / 48 * math.pi * 5))) for i in range(49)], .003, "blanco", seg=5)]
    for i in range(n):
        x = -1.36 + 2.72 * i / (n - 1); z = 1.044 - .012 * abs(math.sin((x + 1.43) / 2.86 * math.pi * 5)); w, h = .096, .098; bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); y = .664
        q = [(x - w / 2, y, z), (x - w / 2, y, z - h * .68), (x, y - .004, z - h), (x + w / 2, y, z - h * .68), (x + w / 2, y, z)]; f = bm.faces.new([bm.verts.new(p) for p in q])
        for lp, a in zip(f.loops, ((0, 1), (0, .32), (.5, 0), (1, .32), (1, 1))): lp[uvl].uv = a
        parts.append(look(obj("p", bm, "M_equipo"), "banderin%d" % (i % 6), .85, 0, .40, uv=True))
    group("cartulina_3", parts)
    at = V((-1.80, .82, .70)); parts = []; per = [(-.215 + .43 * i / 7, .386 * k + (.008 if k else -.018)) for k in (0, 1) for i in range(8)] + [(s * .215, .386 * i / 6) for s in (-1, 1) for i in range(1, 6)]
    for i, (x, z) in enumerate(per): parts.append(place(place(ball(.017, None, "blanco", .4, 6, 5, 1.1, .95, .30 if (i % 2) else .55), (x, -.014, z)), at, yw, .06))
    group("cartulina_4", parts)
    parts = [place(o, (.06, .895, 1.083), 0, .16) for o in card(.40, .2125, "neon", 1.0, False, .034, rough=.3)] + [place(bx((.43, .026, .24), (0, .0, .106), "negro", .35), (.06, .895, 1.083), 0, .16)]
    parts += [place(o, (.06, .895, 1.083), math.pi, -.16) for o in card(.40, .2125, "neon", 1.0, False, .034, rough=.3)] + [bx((.05, .06, .012), (.06 + s * .12, .895, 1.08), "negro", .4) for s in (-1, 1)]; group("cartulina_5", parts)

    # --- mayoreo: el huacal del mostrador se va llenando
    C = V((-1.262, -.040, .95)); cy = -.05; parts = []; L, B_, HH = .270, .250, .115
    for sx in (-1, 1):
        for sy in (-1, 1): parts.append(bx((.020, .020, HH + .02), (sx * (L / 2 - .012), sy * (B_ / 2 - .012), HH / 2 + .01), "tabla", .85))
    for k in range(3):
        z = .020 + k * .040
        for s in (-1, 1): parts += [bx((L, .006, .030), (0, s * B_ / 2, z), "tabla", .85, bevel=.001), bx((.006, B_, .030), (s * L / 2, 0, z), "tabla", .85, bevel=.001)]
    parts.append(bx((L - .01, B_ - .01, .006), (0, 0, .006), "tabla", .9))
    rnd = random.Random(4); limes = []
    for i in range(24): a, r = i * 2.4, math.sqrt((i + .5) / 24); limes.append(ball(.0235, (math.cos(a) * r * .105, math.sin(a) * r * .095, .086 + .030 * (1 - r) + rnd.uniform(-.004, .006)), "limon", .35, 8, 6, .90))
    group("mayoreo_1", [place(o, C, cy) for o in parts + limes])
    cebs = []
    for i, (x, y, z) in enumerate(((.070, .062, .135), (.082, -.015, .132), (.020, .050, .150), (.045, .010, .172), (.092, .030, .168))): cebs += [place(turned([(.0001, -.030), (.020, -.027), (.036, -.008), (.036, .008), (.022, .026), (.007, .036), (.004, .050), (.0001, .051)], "morada" if i % 2 else "cebolla", .28, seg=16), (x, y, z), i, rnd.uniform(-.7, .7))]
    group("mayoreo_2", [place(o, C, cy) for o in cebs])
    cil = []                                          # manojo de cilantro amarrado
    for i in range(20): a = i * 2.4; r = .030 * math.sqrt(i / 20); cil.append(rod([(-.075 + r * math.cos(a) * .4, .060 + r * math.sin(a) * .4, .08), (-.075 + r * math.cos(a) * .5, .062 + r * math.sin(a) * .5, .15), (-.075 + r * math.cos(a) * 1.8, .064 + r * math.sin(a) * 1.8, .205)], .0022, "limon", .6, seg=4))
    bm = bmesh.new(); 
    for i in range(330):
        a, r = i * 2.39996, .066 * math.sqrt(((i * 37) % 330) / 330); c = V((-.075 + r * math.cos(a), .064 + r * math.sin(a), .235 - 8.0 * r * r + rnd.uniform(-.030, .012))); u = V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.2, .8))).normalized(); w = u.cross(V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 1))).normalized(); k = rnd.uniform(.009, .015)
        bm.faces.new([bm.verts.new(c + p) for p in (-u * k * .8, w * k * .7, u * k, -w * k * .7)])
    cil.append(look(obj("hojas", bm, "M_equipo", False), "cilantro", .55)); cil.append(rod([(-.075 + .017 * math.cos(a), .061 + .017 * math.sin(a), .135) for a in [k * .5236 for k in range(12)]], .004, "rojo", closed=True)); group("mayoreo_3", [place(o, C, cy) for o in cil])
    jit = []
    for i, (x, y, z) in enumerate(((-.070, -.070, .130), (-.020, -.078, .134), (.030, -.074, .134), (-.045, -.035, .156), (.005, -.038, .162), (-.018, -.066, .180))): jit += [ball(.031, (x, y, z), "jitomate", .22, 14, 9, .84), place(rod([(0, 0, .024), (.003, 0, .036)], .003, "hoja", seg=5), (x, y, z), 0, rnd.uniform(-.6, .6))]
    for i in range(9): a = -.5 + .22 * i; jit.append(place(rod([(0, 0, 0), (.020, .003, .006), (.044, .004, .008), (.066, .000, .002), (.080, -.006, -.006)], .0085, "chile", .22, seg=8, rfun=lambda t: (1 - .82 * t) * (.55 + 1.2 * min(t, .35))), (.060 + .009 * (i % 4), -.085 + .010 * i, .128 + .006 * (i % 3)), a)); 
    group("mayoreo_4", [place(o, C, cy) for o in jit])
    def pin(v, a, r, z): return v + V((v.x, v.y, 0)) * .05 * math.sin(a * 8 + z * 70) * math.sin(a * 8 - z * 70)
    pi = [look(lathe("pina", [(.012, 0), (.040, .006), (.056, .035), (.060, .075), (.056, .115), (.040, .142), (.012, .150)], "M_equipo", 28, None, warp=pin, cap=False), "pina", .5, uv=True)]
    for i in range(22): a = i * 2.4; k = .2 + .8 * i / 22; L_ = .095 - .035 * i / 22; pi.append(rod([(math.cos(a) * k * L_ * t * (.6 + .7 * t), math.sin(a) * k * L_ * t * (.6 + .7 * t), .145 + L_ * t * (1.1 - .45 * k * t)) for t in [j / 5 for j in range(6)]], .0075, "hoja", .5, seg=5, rfun=lambda t: (1 - t) ** .7 + .04))
    group("mayoreo_5", [place(place(o, (.0, .098, .115), .4, -.10), C, cy) for o in pi])

    # --- bote de propinas: cada nivel es más grande y va más lleno
    J = V((1.185, .80, 1.075))
    for lv in range(1, 6):
        s = (.86, .95, 1.04, 1.13, 1.22)[lv - 1]; r, h = .066, .185; fill = (.040, .070, .105, .140, .178)[lv - 1]; parts = [turned([(r + .0016, .052), (r + .0016, .118)], "calcas", .45, seg=24, glow=.16, uv=True), turned([(.0001, .002), (r - .003, .002), (r - .003, fill - .006), (.0001, fill - .003)], "oro", .35, .75, 24)]
        rnd = random.Random(lv)
        for i in range(14 + 3 * lv): a, q = i * 2.4, (r - .015) * math.sqrt(((i * 7) % 13 + .5) / 13); parts.append(place(turned([(.0001, -.0012), (.0145, -.0012), (.0145, .0012), (.0001, .0012)], ("moneda", "cromo")[i % 3 == 0], .28, .9, 9), (q * math.cos(a), q * math.sin(a), fill + rnd.uniform(-.004, .006)), rnd.uniform(0, 6), rnd.uniform(-.6, .6)))
        for i in range(lv - 1 if lv < 5 else 6):       # billetes doblados que se asoman
            a = i * 2.1 + .4; b = card(.052, .105, "billete", .10, True, .001, .010); parts += [place(o, (.026 * math.cos(a), .022 * math.sin(a), max(fill - .02, .095 + .012 * (i % 3))), a, .22 * (1 if i % 2 else -1)) for o in b]
        if lv == 5: parts += [place(turned([(.0001, 0), (.030, 0), (.030, .008), (.010, .012), (.008, .030), (.026, .040), (.034, .072), (.030, .074), (.0001, .050)], "oro", .18, 1.0, 24, .10), (0, 0, h + .050))]
        parts += [turned([(r + .004, h - .010), (r + .006, h - .004), (r + .004, h + .002), (r - .002, h), (r - .002, h - .010)], "cromo", .25, .9, 24)]
        group(f"bote_grande_{lv}_{lv}", [place(o, J, -.55, 0, s) for o in parts])
        g = lathe("g", [(r, 0), (r, h)], "M_vitrina", 24, cap=False); place(g, J, 0, 0, s); g.name = g.data.name = f"bote_grande_{lv}_{lv}_vidrio"; done[g.name] = g

    # --- bocina: monitor de piso sobre el mostrador, recostado hacia el taquero
    def cone(r, at, ring=0.0, blink=.12):
        bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); n = 20; rows = []
        for k, (q, d) in enumerate(((1, 0), (.72, .004), (.30, .024), (.16, .014), (0, .008))): rows.append([bm.verts.new((q * r * math.cos(2 * math.pi * i / n), d * r / .06, q * r * math.sin(2 * math.pi * i / n))) for i in range(n)] if q else [bm.verts.new((0, d * r / .06, 0))]); 
        for A, B2 in zip(rows, rows[1:]):
            for i in range(n):
                j = (i + 1) % n; f = bm.faces.new((A[i], A[j], B2[j], B2[i]) if len(B2) > 1 else (A[i], A[j], B2[0]))
                for lp in f.loops: lp[uvl].uv = (.5 + lp.vert.co.x / r * .5, .5 + lp.vert.co.z / r * .5)
        out = [place(look(obj("c", bm, "M_equipo"), "cono", .5, 0, .05, uv=True), at)]
        if ring: out.append(place(rod([(r * 1.07 * math.cos(a), -.002, r * 1.07 * math.sin(a)) for a in [2 * math.pi * k / 24 for k in range(24)]], .0052, "led", glow=ring, blink=blink, closed=True, seg=5), at))
        return out
    P = V((1.165, -.065, .952)); yw = face(P.x, P.y) * .55
    for lv in range(1, 6):
        w, h, d = ((.196, .140, .11), (.240, .130, .12), (.255, .158, .12), (.262, .162, .12), (.262, .162, .12))[lv - 1]; parts = [bx((w, d, h), (0, d / 2, h / 2), "rojo" if lv == 1 else "negro", .45, bevel=.010), bx((w - (.016 if lv > 1 else .030), .004, h - .016), (0, -.0030, h / 2), "rejilla", .6)]
        if lv > 1: parts.append(bx((w, .004, h), (0, -.0008, h / 2), "rojo", .45, glow=.12))
        if lv == 1: parts += cone(.054, (-.022, -.006, h * .5), .55, 1.0) + [bx((.022, .006, .022), (.066, -.006, h * z), c, .4, 0, .8, bevel=.004) for z, c in ((.70, "led"), (.48, "oro"), (.26, "oro"))]
        else:
            r = .048 if lv == 2 else .050; z = h * .5 if lv == 2 else h * .655
            for sx in (-1, 1): parts += cone(r, (sx * (w * .25), -.006, z), 1.0, .12 if lv < 4 else (.12 if sx < 0 else .20))
        if lv >= 3: parts += [place(o, (0, -.0045, .008)) for o in card(w * .92, .034, "sonido", .55, False)]
        if lv >= 4:
            for i in range(5 if lv == 5 else 9): i += 4 if lv == 5 else 0; hh = (.020, .034, .046, .036, .052, .038, .048, .030, .018)[i]; parts.append(bx((.020, .014, hh), ((i - 4) * .026, .028, h + hh / 2), ("led", "oro", "rojo")[i % 3], .4, 0, 1.0, (.10, .20, .15)[i % 3], .001))
        if lv == 5:
            parts += [ball(.052, (-.100, .070, h + .065), "cromo", .12, 20, 12, glow=.10, metal=1.0), rod([(-.100, .070, h), (-.100, .070, h + .03)], .010, "cromo", .2, 1.0)] + [bx((.013, .013, .013), (-.100 + .055 * math.cos(a) * math.cos(b), .070 + .055 * math.sin(a) * math.cos(b), h + .065 + .055 * math.sin(b)), ("led", "rojo", "oro", "azul")[(i + j) % 4], .3, 0, 1.0, (.10, .15, .20)[(i + j) % 3], .001) for i, a in enumerate([k * .785 for k in range(8)]) for j, b in enumerate((-.1, .5, 1.0))]
        group(f"bocina_{lv}_{lv}", [place(o, P, yw, .42) for o in parts])
    tw = []                                          # y desde el 3, la torre en la banqueta
    for k, (w, h, z) in enumerate(((.62, .74, .0), (.62, .62, .75))):
        o = [bx((w, .46, h), (0, .23, z + h / 2), "negro", .6, bevel=.014), bx((w - .04, .004, h - .04), (0, -.001, z + h / 2), "rejilla", .6)] + (cone(.235, (0, -.008, z + h * .5), .9, .12) if k == 0 else [q for sx in (-1, 1) for q in cone(.115, (sx * .145, -.008, z + h * .34), .9, .20)] + [place(c, (0, -.010, z + h - .16)) for c in card(.54, .10, "sonido", .7, False)])
        tw += o
    group("bocina_3", [place(o, (2.35, 1.72, 0), math.pi * .80) for o in tw])

    # --- tanques de respaldo: chaparritos, arriba del mostrador y detrás de la bocina (en la banqueta no se veían)
    for lv, (at, c) in enumerate((((1.362, .165, .953), "azul"), ((1.205, .175, .953), "verde")), 1):
        r = .070; yw = face(at[0], at[1])
        group(f"tanque_respaldo_{lv}", [place(turned([(r * .86, 0), (r * .86, .010), (r, .020), (r, .125), (r * .86, .148), (r * .50, .160), (r * .42, .164)], c, .30, .1, 32, .16), at), place(turned([(r * .42, .162), (r * .42, .168), (r * .72, .172), (r * .76, .205), (r * .70, .207), (r * .66, .176), (.0001, .172)], "cromo", .35, .6, 24, .10), at), place(rod([(0, 0, .168), (0, 0, .192)], .010, "oro", .3, .9, glow=.10), at), place(bx((.040, .010, .012), (0, 0, .196), "rojo", .4, glow=.25), at)]
            + [place(place(q, (0, -.0512, .058)), at, yw) for q in card(.108, .038, "gas", .30, False, bend=-.0210, rough=.5)])

    # --- permiso en su marco, parado en la barra
    at = V((-.645, .905, 1.078)); parts = [place(o, at, 0, .20) for o in card(.262, .196, "permiso", .30, False, .010, rough=.35)] + [place(bx((.274, .012, .208), (0, .008, .098), "tabla", .6), at, 0, .20)] + [bx((.10, .07, .010), (-.645, .915, 1.079), "tabla", .6)]; group("papeles_1", parts)

    # --- focos LED: tira en la orilla de la barra y dos tubos bajo la lona
    parts = [bx((2.84, .010, .012), (0, .678, 1.054), "led", .3, 0, 1.0, bevel=.001)] + [bx((.95, .035, .022), (s * .72, .50, 2.17), "led", .3, 0, 1.0, bevel=.004) for s in (-1, 1)] + [bx((1.0, .06, .02), (s * .72, .50, 2.19), "blanco", .5) for s in (-1, 1)]; group("focos_led_1", parts)

    # --- doble bola: domo pulido con su segunda bola; en el 2, de cobre
    O = V((-.12, .30, .95 + .0025))
    for lv, (c, ro) in enumerate((("cromo", .16), ("cobre", .20)), 1):
        dome = turned([(.186, .024), (.171, .046), (.151, .074), (.119, .100), (.081, .117), (.040, .126), (.0001, .129)], c, ro, 1.0, 56, .03); top = turned([(.030, .120), (.044, .130), (.058, .152), (.060, .176), (.048, .200), (.026, .214), (.0001, .218)], c, ro, 1.0, 36, .03)
        rim = turned([(.406, .001), (.417, .055), (.423, .078), (.400, .085), (.380, .074)], c, ro, 1.0, 72, .02); group(f"doble_bola_{lv}_{lv}", [place(o, O) for o in (dome, top, rim)])

    # --- machetes (van en la mano, no en el puesto: la vista los cambia por el de siempre)
    for lv, (cb, cm, k) in enumerate((("negro", "rojo", 1.12), ("cromo", "oro", 1.24)), 1):
        outline = [(0, 0), (.005, .075), (.05, .090), (.20, .096), (.240, .082), (.250, .045), (.240, .002)]; bm = bmesh.new(); f = [bm.verts.new((x, -.0022, z)) for x, z in outline]; b = [bm.verts.new((x, .0022, z)) for x, z in outline]; bm.faces.new(f); bm.faces.new(list(reversed(b)))
        for i in range(7): bm.faces.new((f[i], b[i], b[(i + 1) % 7], f[(i + 1) % 7]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); parts = [look(obj("h", bm, "M_equipo", False), cb, .30, .85, .04), bx((.236, .0056, .016), (.121, 0, .011), "cromo", .12, 1.0, .06, bevel=.0005), rod([(-.0, 0, .055), (-.03, 0, .055), (-.07, 0, .052), (-.115, 0, .050), (-.13, 0, .049)], .0155, cm, .35, .1 if lv == 1 else .7, 14, .10, rfun=lambda t: .8 + .35 * math.sin(t * math.pi))]
        parts += [bx((.012, .036, .036), (-.004, 0, .054), "oro", .25, .9)] + ([bx((.10, .0052, .012), (.125, 0, .062), "oro", .25, .9, .10, bevel=.0005)] if lv == 2 else []); group(f"Machete{lv}", [place(o, (0, 0, 0), 0, 0, k) for o in parts])

    # --- el chiquihuite que carga el chalán (él lo pone la vista en CHALAN)
    parts = [turned([(.0001, 0), (.092, 0), (.118, .040), (.128, .092), (.134, .100), (.122, .096), (.110, .040), (.0001, .008)], "palma", .85, 0, 28, .08), turned([(.120, .082), (.146, .096), (.150, .070)], "rojo", .85, 0, 28, .06)] + [place(turned([(.0001, 0), (.074, 0), (.074, .005), (.0001, .005)], "tortilla", .85, 0, 22, .08), (.006 * math.sin(i * 2), .006 * math.cos(i * 2), .040 + i * .0065)) for i in range(11)]; group("chiquihuite", parts)
    group("chiquihuite_refrescos", [place(turned([(.026, 0), (.030, .004), (.030, .05), (.027, .085), (.030, .115), (.026, .145), (.014, .185), (.0145, .224), (.0001, .225)], c, .10, 0, 18, .12), (x, y, .050)) for c, x, y in (("rojo", -.060, .040), ("limon", .062, .036), ("oro", .004, .070))])

    # --- lo que da sombra: la envolvente de cada pieza, con un puñado de triángulos
    for name in [n for n in done if n.split("_")[0] in ("mayoreo", "bote", "bocina", "tanque", "papeles", "chiquihuite") or n in ("cartulina_1", "cartulina_2_4", "cartulina_5")]:
        if name.endswith("vidrio"): continue
        bm = bmesh.new(); bm.from_mesh(done[name].data); r = bmesh.ops.convex_hull(bm, input=bm.verts, use_existing_faces=False); keep = {f for f in r["geom"] if isinstance(f, bmesh.types.BMFace)}
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES"); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS"); bmesh.ops.dissolve_limit(bm, angle_limit=.5, verts=bm.verts, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces)
        o = obj(name + "_sombra", bm, "M_equipo", False); o.data.name = o.name

    # --- local propio: anuncio de caja arriba de la lona
    parts = [place(o, (0, 1.47, 2.44), math.pi) for o in card(2.05, .4324, "taqueria", 1.0, False, .16, rough=.4)] + [bx((2.13, .150, .50), (0, 1.47, 2.655), "rojo", .5, bevel=.012)] + [bx((.05, .05, .5), (s * .95, 1.42, 2.25), "metal", .4, .8) for s in (-1, 1)]; group("taqueria_nocturna_1", parts)
    export("equipo")

# Con nombres al final solo rehace esos: ... -- assets/models calle
for part in sys.argv[sys.argv.index("--") + 2:] or ["puesto", "comida", "clientes", "calle", "equipo"]:
    globals()["build_" + part]()
