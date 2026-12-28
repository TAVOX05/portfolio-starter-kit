"""El coche estacionado enfrente: sedán noventero de tres volúmenes, de los que hay en cada cuadra, medio tuneado.
   blender -b -P tools/blender/build_coche.py
Todo va en un solo material: la carrocería se viste con vistas pintadas (costado, arriba, frente y atrás) en un lienzo
de 2048x1024, así que cuesta un dibujo. Sin marca ni escudo de nadie. Escribe assets/models/coche.glb y
assets/textures/coche_{albedo,orm,emision}.png y neon.png. Metros, Z arriba, el frente hacia -X."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); TEX = f"{ROOT}/assets/textures"
AF, AR, WR, WZ, ARCH = -1.245, 1.185, .300, .300, .350      # ejes, llanta, hueco de la salpicadera
X0, X1, SILL = -2.085, 2.125, .165
PX = 400                                                     # pixeles por metro
W, H, SS = 2048, 1024, 2                                      # lienzo; se pinta al doble y se reduce
SIDE, TOP = (0, 0), (0, 548)                                  # esquina de cada vista: x crece hacia atrás
FRONT, REAR = (1712, 0), (1712, 308)                          # medio frente: la otra mitad es su espejo
BAND = 886

lerp = lambda a, b, t: a + (b - a) * t
def curve(pts):
    xs, ys = zip(*pts)
    return lambda x: float(np.interp(x, xs, ys))
def smooth(pts, r=.05): f = curve(pts); return lambda x: sum(f(x + r * k / 4) for k in range(-4, 5)) / 9

ztop = smooth([(-2.085, .705), (-2.03, .745), (-1.90, .775), (-1.40, .835), (-.80, .885), (-.5, .895), (1.2, .915), (1.34, .935), (2.03, .930), (2.10, .900), (2.125, .86)], .05)
wide = smooth([(-2.085, .715), (-1.98, .770), (-1.70, .812), (-1.2, .828), (1.2, .828), (1.75, .812), (2.03, .775), (2.125, .730)], .10)
zcab = smooth([(-.83, .885), (-.225, 1.275), (-.05, 1.318), (.25, 1.330), (.62, 1.326), (.845, 1.288), (1.315, .935)], .045)

# ------------------------------------------------------------------ malla
bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); sharp = set()
def normal(c):
    n = Vector()
    for i in range(1, len(c) - 1): n += (c[i] - c[0]).cross(c[i + 1] - c[0])
    return n
def face(vs, uvs, flat=False, out=None):
    """`out`: hacia dónde debe mirar; si quedó al revés, se voltea."""
    if len({v for v in vs}) < 3: return
    q = [(v, u) for i, (v, u) in enumerate(zip(vs, uvs)) if v not in vs[:i]]
    if out is not None and normal([v.co for v, _ in q]).dot(out) < 0: q.reverse()
    try: f = bm.faces.new([v for v, _ in q])
    except ValueError: return
    f.smooth = not flat
    for l, (_, u) in zip(f.loops, q): l[uvl].uv = (u[0] / W, 1 - u[1] / H)
def u_side(c): return (SIDE[0] + 4 + (c[0] - X0) * PX, SIDE[1] + 4 + (1.345 - c[2]) * PX)
def u_top(c): return (TOP[0] + 4 + (c[0] - X0) * PX, TOP[1] + 2 + abs(c[1]) * PX)
def u_front(c): return (FRONT[0] + 2 + abs(c[1]) * PX, FRONT[1] + 2 + (.90 - c[2]) * PX)
def u_rear(c): return (REAR[0] + 2 + abs(c[1]) * PX, REAR[1] + 2 + (.95 - c[2]) * PX)
CELL = {}
def cell(name): x, y = CELL[name]; return (x, y)
for i, n in enumerate(("hule", "negro", "plastico", "cromo", "rin", "rin_osc", "pintura", "vidrio", "ambar", "rojo", "blanco", "neon", "gris", "oro")): CELL[n] = (1716 + 24 * (i % 14) + 8, 668)

def by_view(vs, view=None):
    """La vista que mejor le queda a esta cara."""
    c = [v.co for v in vs]; n = normal(c)
    if n.length < 1e-12: return
    n.normalize(); mid = sum(c, Vector()) / len(c)
    out = Vector((-1 if mid.x < X0 + .03 else 1 if mid.x > X1 - .03 else 0, mid.y, mid.z - .55))
    f = view or (u_top if abs(n.z) > .5 else u_side if abs(n.y) > .55 else u_front if mid.x < 0 else u_rear)
    face(vs, [f(q) for q in c], out=out)

def loft(rows, side, cut):
    for A, B in zip(rows, rows[1:]):
        for i in range(len(A) - 1): by_view([A[i], A[i + 1], B[i + 1], B[i]] if side > 0 else [B[i], B[i + 1], A[i + 1], A[i]], u_side if i < cut else u_top)

def stations(a, b, n, extra=()):
    s = set(np.round(np.linspace(a, b, n), 4)) | set(extra)
    for c in (AF, AR):
        for k in range(15): s.add(round(c - ARCH * math.cos(math.pi * k / 14), 4))
    s = sorted(x for x in s if a - 1e-6 <= x <= b + 1e-6); out = [s[0]]
    for x in s[1:]:
        if x - out[-1] > .012: out.append(x)
    out[-1] = b; return out

def arch(x):
    for c in (AF, AR):
        d = abs(x - c)
        if d < ARCH: return WZ + math.sqrt(ARCH ** 2 - d * d)
    return SILL

def body(side):
    rows = []
    for x in stations(X0, X1, 44):
        w, zt, zb = wide(x), ztop(x), arch(x); end = min(1, min(x - X0, X1 - x) / .10); lo = SILL + .03 * (1 - end)
        prof = [(w - .045, lo), (w - .014, lo + .02), (w - .006, .32), (w - .001, .44), (w, .52), (w - .004, .60), (w - .014, .675), (w - .017, .70), (w - .030, lerp(.70, zt, .55)), (w - .040, zt - .040), (w - .052, zt - .016), (w - .075, zt - .003), (w - .12, zt + .002), (w * .62, zt + .010), (w * .32, zt + .014), (0, zt + .015)]
        ys, zs = [p[0] for p in prof[:10]], [p[1] for p in prof[:10]]; row = []
        for k, (y, z) in enumerate(prof):
            if z < zb + k * .003 and k < 10: z = zb + k * .003; y = float(np.interp(z, zs, ys))
            row.append(bm.verts.new((x, side * y, z)))
        rows.append(row)
    loft(rows, -side, 10)
    for r in (rows[0], rows[-1]):                 # tapa de cada punta: tiras hasta el centro
        low = [bm.verts.new((v.co.x, 0, v.co.z)) for v in r[:-1]] + [r[-1]]
        for i in range(len(r) - 1): by_view([r[i], r[i + 1], low[i + 1], low[i]] if (side > 0) == (r is rows[0]) else [low[i], low[i + 1], r[i + 1], r[i]])
    # Filo de la salpicadera y hueco de la llanta
    for c in (AF, AR):
        P = [(c - ARCH * math.cos(math.pi * k / 20), WZ + ARCH * math.sin(math.pi * k / 20)) for k in range(21)]; P = [(c - ARCH, SILL)] + P + [(c + ARCH, SILL)]
        ring = []
        for x, z in P:
            w = wide(x) - (.008 if z > .5 else .012); d = Vector((x - c, 0, z - WZ)).normalized()
            ring.append([bm.verts.new((x + d.x * r, side * (w + o), z + d.z * r)) for r, o in ((.030, -.002), (.020, .011), (.002, .013), (-.008, .004), (-.008, -.30))])
        for A, B in zip(ring, ring[1:]):
            for i in range(4): q = [A[i], B[i], B[i + 1], A[i + 1]]; m = sum((v.co for v in q), Vector()) / 4; face(q, [cell("pintura" if i < 3 else "negro")] * 4, out=Vector((0, side, 0)) if i < 3 else Vector((c - m.x, 0, WZ - m.z)))

def cabin(side):
    rows = []
    for x in sorted(set(np.round(np.linspace(-.83, 1.315, 40), 4))):
        zb, zt = ztop(x) - .012, max(zcab(x), ztop(x) - .010); y_at = lambda z: .772 - .175 * max(0, (z - .90) / .40) ** 1.12 - .02 * max(0, (x - .95) / .37)
        r = min(.045, max(.0, zt - zb) * .5); prof = [(y_at(lerp(zb, zt - r, t)), lerp(zb, zt - r, t)) for t in (0, .12, .35, .6, .85, 1)]; ye = y_at(zt - r)
        prof += [(ye - r * .25, zt - r * .42), (ye - r * .75, zt - r * .12), (ye - r * 1.5, zt), (ye * .62, zt + .010), (ye * .3, zt + .015), (0, zt + .017)]
        rows.append([bm.verts.new((x, side * y, z)) for y, z in prof])
    loft(rows, -side, 6)

def box(c, s, mat, taper=(1, 1), rot=0.0):
    """Caja: centro, medidas, celda; taper encoge la cara de arriba en x, y."""
    v = []
    for z in (-1, 1):
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            k = taper if z > 0 else (1, 1); p = Vector((x * s[0] / 2 * k[0], y * s[1] / 2 * k[1], z * s[2] / 2))
            if rot: p = Vector((p.x * math.cos(rot) + p.z * math.sin(rot), p.y, -p.x * math.sin(rot) + p.z * math.cos(rot)))
            v.append(bm.verts.new(p + Vector(c)))
    for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): face([v[i] for i in f], [cell(mat)] * 4, True)

def quad(c, u, out): face([bm.verts.new(p) for p in c], u, True, Vector(out))

def sweep(path, prof, mat, view=None):
    """Un perfil (hacia afuera, alto) que corre por un camino en planta: defensas, estribos y faldones."""
    rows = []
    for i, p in enumerate(path):
        a, b = Vector(path[max(0, i - 1)]), Vector(path[min(len(path) - 1, i + 1)]); t = (b - a).normalized(); n = Vector((t.y, -t.x)) * min(1, .12 + .45 * min(i, len(path) - 1 - i))
        rows.append([bm.verts.new((p[0] + n.x * o, p[1] + n.y * o, z)) for o, z in prof])
    for A, B in zip(rows, rows[1:]):
        for i in range(len(prof) - 1):
            q = [A[i], B[i], B[i + 1], A[i + 1]]; m = sum((v.co for v in q), Vector()) / 4; o = Vector((m.x * .02 if abs(m.x) < 1.6 else m.x, m.y, 0)).normalized() * .03; o.z = m.z - sum(z for _, z in prof) / len(prof); face(q, [view(v.co) if view else cell(mat) for v in q], out=o)

def bumper(front):
    s = -1 if front else 1; e = X0 if front else X1; tip = .035
    P = [(e - s * .47, .824), (e - s * .30, .822), (e - s * .16, .800), (e - s * .07, .755), (e - s * .015, .66), (e + s * .012, .50), (e + s * .022, .25), (e + s * .024, 0)]
    P = P + [(x, -y) for x, y in P[-2::-1]]
    if not front: P = P[::-1]
    z1 = .505 if front else .545
    prof = [(-.03, .150), (tip * .6, .152), (tip, .175), (tip * .9, .30), (tip * 1.05, .33), (tip * 1.05, z1 - .05), (tip * .8, z1 - .018), (tip * .2, z1), (-.04, z1 + .002)]
    sweep(P[::-1], prof, "pintura", u_front if front else u_rear)
    if front: sweep(P[::-1], [(-.04, .112), (.062, .114), (.066, .126), (.020, .160), (-.04, .160)], "negro")       # el labio
    else: sweep(P[2:-2][::-1], [(-.04, .118), (.045, .120), (.040, .150), (.0, .165), (-.04, .165)], "negro")

def wheel(x, side):
    y0 = side * .822; seg = 36
    def P(r, a, d): return bm.verts.new((x + r * math.cos(a), y0 - side * d, WZ + r * math.sin(a)))
    def ring(prof, mats):
        rows = [[P(r, 2 * math.pi * k / seg, d) for k in range(seg)] for r, d in prof]
        for i, m in enumerate(mats):
            for k in range(seg): q = [rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]]; c = sum((v.co for v in q), Vector()) / 4; d = Vector((c.x - x, 0, c.z - WZ)); face(q, [cell(m)] * 4, out=c - Vector((x, y0 - side * .10, WZ)) - d.normalized() * .262 if i < 4 else Vector((0, side, 0)) - d * .3)
    ring([(.292, .20), (WR, .185), (WR, .035), (.292, .012), (.268, .004), (.232, .010), (.226, .012), (.222, .002), (.205, .006), (.198, .05), (.192, .13), (.02, .135)], ["hule", "hule", "hule", "hule", "hule", "negro", "cromo", "cromo", "rin", "rin_osc", "rin_osc"])
    for k in range(5):                             # cinco pares de rayos
        for d in (-.16, .16):
            a = 2 * math.pi * k / 5 + math.pi / 2; b = a + d; t = lambda r, an, off, dep: bm.verts.new((x + r * math.cos(an) - off * math.sin(an), y0 - side * dep, WZ + r * math.sin(an) + off * math.cos(an)))
            i0, i1 = [t(.045, a + d * .55, o, dp) for o, dp in ((-.013, .050), (-.009, .028), (.009, .028), (.013, .050))], [t(.200, b, o, dp) for o, dp in ((-.015, .030), (-.010, .008), (.010, .008), (.015, .030))]
            for j, m in ((0, "rin"), (1, "rin"), (2, "rin")): q = [i0[j], i0[j + 1], i1[j + 1], i1[j]]; face(q, [cell(m)] * 4, True, Vector((0, side, 0)) + (Vector((-math.sin(a), 0, math.cos(a))) * (j - 1) * .5))
    rows = [[P(r, 2 * math.pi * k / 14, d) for k in range(14)] for r, d in ((.058, .055), (.054, .026), (.030, .020), (.026, .012), (.001, .010))]
    for i, m in enumerate(("rin", "rin", "negro", "oro")):
        for k in range(14): q = [rows[i][k], rows[i][(k + 1) % 14], rows[i + 1][(k + 1) % 14], rows[i + 1][k]]; c = sum((v.co for v in q), Vector()) / 4; face(q, [cell(m)] * 4, out=Vector((c.x - x, side * .03, c.z - WZ)))
    # disco de freno y mordaza
    q = [bm.verts.new((x + r * math.cos(a), y0 - side * .075, WZ + r * math.sin(a))) for a in (.3, .7, 1.1) for r in (.10, .16)]
    for i in (0, 2): f = [q[i], q[i + 1], q[i + 3], q[i + 2]]; face(f, [cell("rojo")] * 4, out=Vector((0, side, 0)))

def tube(a, b, r, mat, seg=12, cap=None):
    a, b = Vector(a), Vector(b); t = (b - a).normalized(); s = t.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .01 else Vector((1, 0, 0)); u = s.cross(t)
    A, B = [[bm.verts.new(p + (s * math.cos(2 * math.pi * k / seg) + u * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)] for p in (a, b)]
    for k in range(seg): face([A[k], B[k], B[(k + 1) % seg], A[(k + 1) % seg]], [cell(mat)] * 4, out=(A[k].co + A[(k + 1) % seg].co) / 2 - a)
    if cap: face(B, [cell(cap)] * seg, True, t)

def model():
    for s in (-1, 1): body(s); cabin(s)
    bumper(True); bumper(False)
    for x in (AF, AR):
        wheel(x, -1); wheel(x, 1)
    # Faldón de los costados y la barra de neón
    for s in (-1, 1):
        a, b = AF + ARCH + .01, AR - ARCH - .01; path = [(a, s * .80), (a + .10, s * .822), (b - .10, s * .822), (b, s * .80)]
        sweep(path if s < 0 else path[::-1], [(-.05, .108), (.030, .110), (.040, .130), (.012, .185), (-.03, .190)], "pintura")
        box(((a + b) / 2, s * .74, .104), (b - a - .1, .02, .016), "neon")
        box((-.63, s * .872, .945), (.115, .15, .092), "pintura", (.8, .9)); box((-.575, s * .872, .945), (.012, .13, .076), "cromo"); box((-.62, s * .79, .915), (.06, .06, .035), "negro")
        for x in (.045, .865): box((x, s * .826, .765), (.135, .018, .028), "negro")          # manijas
        box((-.02, s * .8285, .50), (1.74, .016, .040), "plastico")                               # moldura
    # Alerón de lado a lado, con luz de freno
    for s in (-1, 1): box((1.90, s * .52, .985), (.13, .022, .12), "pintura", (.8, 1), .12)
    box((1.93, 0, 1.046), (.21, 1.40, .020), "pintura", (.90, 1), -.07); box((2.035, 0, 1.038), (.012, .46, .012), "rojo")
    for s in (-1, 1): box((1.93, s * .705, 1.036), (.235, .014, .078), "pintura", (.85, 1), -.07)
    # Toma de aire del cofre negro
    z = ztop(-1.42) + .030; box((-1.42, 0, z), (.34, .46, .042), "negro", (.55, .86), .11); box((-1.590, 0, z - .012), (.012, .36, .024), "gris")
    # Escape de bote y antena
    tube((1.90, -.46, .185), (2.215, -.46, .190), .050, "cromo", 18); tube((2.17, -.46, .189), (2.2151, -.46, .190), .042, "negro", 16, "negro")
    tube((.70, 0, 1.33), (.80, 0, 1.50), .0035, "negro", 5); box((.70, 0, 1.335), (.05, .03, .015), "negro")
    # Letrero del parabrisas y placas: sin espejo, por eso van aparte
    a, b = -.345, -.235
    quad([(b, -.50, zcab(b) + .021), (a, -.555, zcab(a) + .021), (a, .555, zcab(a) + .021), (b, .50, zcab(b) + .021)], [(680, BAND + 8), (680, BAND + 120), (16, BAND + 120), (16, BAND + 8)], (-1, 0, 1))
    x = X0 - .064; quad([(x, -.155, .235), (x, .155, .235), (x + .01, .155, .385), (x + .01, -.155, .385)][::-1], [(912, BAND + 8), (700, BAND + 8), (700, BAND + 116), (912, BAND + 116)], (-1, 0, 0))
    x = X1 + .064; quad([(x, -.155, .335), (x, .155, .335), (x - .006, .155, .485), (x - .006, -.155, .485)], [(700, BAND + 116), (912, BAND + 116), (912, BAND + 8), (700, BAND + 8)], (1, 0, 0))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
    me = bpy.data.meshes.new("Coche"); bm.to_mesh(me); o = bpy.data.objects.new("Coche", me); bpy.context.collection.objects.link(o)
    me.use_auto_smooth = True; me.auto_smooth_angle = math.radians(38)
    m = bpy.data.materials.new("M_coche"); m.use_backface_culling = True; me.materials.append(m)
    # Resplandor del neón en el piso
    g = bpy.data.meshes.new("Neon"); s = (2.75, 1.60); g.from_pydata([(-s[0], -s[1], .012), (s[0], -s[1], .012), (s[0], s[1], .012), (-s[0], s[1], .012)], [], [(0, 1, 2, 3)]); q = bpy.data.objects.new("CocheNeon", g); bpy.context.collection.objects.link(q)
    l = g.uv_layers.new(name="UVMap").data
    for i, u in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): l[i].uv = u
    g.materials.append(bpy.data.materials.new("M_neon")); return o, q

# ------------------------------------------------------------------ pintura
ROJO, NEGRO, GOMA = (112, 8, 22), (15, 15, 17), (7, 7, 8)
class Sheet:
    """Tres lienzos a la vez: color, (sombra, aspereza, metal) y luz."""
    def __init__(self):
        size = (W * SS, H * SS); self.im = [Image.new("RGB", size, c) for c in (ROJO, (255, 66, 90), (0, 0, 0))]; self.d = [ImageDraw.Draw(i) for i in self.im]
    def fill(self, kind, pts, col=None, rough=None, metal=0, glow=None, width=0):
        q = [(x * SS, y * SS) for x, y in pts]
        for d, c in zip(self.d, (col, None if rough is None else (255, int(rough * 255), int(metal * 255)), glow if glow is not None else ((0, 0, 0) if col and kind == "poly" else None))):
            if c is None: continue
            if kind == "poly": d.polygon(q, fill=c)
            elif kind == "line": d.line(q, fill=c, width=max(1, int(width * SS)), joint="curve")
            elif kind == "oval": d.ellipse(q[0] + q[1], fill=c)
    def rect(self, x0, y0, x1, y1, **k): self.fill("poly", [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], **k)

def rounded(pts, r=.03, n=5):
    out = []
    for i, p in enumerate(pts):
        a, b = pts[i - 1], pts[(i + 1) % len(pts)]; p = np.array(p, float); u, v = np.array(a) - p, np.array(b) - p; u, v = u / np.linalg.norm(u) * min(r, np.linalg.norm(u) / 2), v / np.linalg.norm(v) * min(r, np.linalg.norm(v) / 2)
        for k in range(n + 1): t = k / n; out.append(tuple((1 - t) ** 2 * (p + u) + 2 * t * (1 - t) * p + t * t * (p + v)))
    return out

def paint():
    s = Sheet(); S = lambda pts: [u_side((x, 0, z)) for x, z in pts]; T = lambda pts: [u_top((x, y, 0)) for x, y in pts]; F = lambda pts: [u_front((0, y, z)) for y, z in pts]; R = lambda pts: [u_rear((0, y, z)) for y, z in pts]
    GLASS = dict(col=(9, 11, 14), rough=.06, metal=0); GAP = dict(col=(16, 2, 4), rough=.9)
    font = lambda n, k: ImageFont.truetype(f"{ROOT}/assets/fonts/{n}", int(k * SS))
    # --- costado
    s.fill("poly", S([(X0, SILL), (X1, SILL), (X1, .22), (X0, .22)]), col=(70, 8, 14), rough=.7)
    def vinyl(z0, z1, col):                       # vinil: nace en la salpicadera de adelante y se deshace atrás
        s.fill("poly", S([(-.88, z0), (.55, z0), (.62, z0 + (z1 - z0) * .5), (.60, z1), (-.86, z1)]), col=col, rough=.35)
        for i in range(5): a = .66 + i * .055; w = .040 - i * .007; s.fill("poly", S([(a, z0), (a + w, z0), (a + w + .03, z1), (a + .03, z1)]), col=col, rough=.35)
    vinyl(.250, .315, (196, 200, 206)); vinyl(.330, .345, (232, 120, 22))
    frame = [(-.655, .925), (-.165, 1.235), (-.03, 1.272), (.25, 1.284), (.62, 1.281), (.815, 1.252), (1.075, .948), (1.045, .925)]
    s.fill("poly", S(rounded(frame, .02)), col=GOMA, rough=.55)
    s.fill("poly", S(rounded([(-.585, .945), (-.155, 1.218), (-.03, 1.255), (.150, 1.263), (.165, .945)], .025)), **GLASS)
    s.fill("poly", S(rounded([(.225, .945), (.215, 1.265), (.61, 1.262), (.785, 1.238), (.825, 1.18), (.845, .945)], .025)), **GLASS)
    s.fill("poly", S(rounded([(.880, .945), (.862, 1.165), (1.035, .953)], .02)), **GLASS)
    for poly in ([(-.40, .95), (-.28, .95), (.0, 1.24), (-.06, 1.228)], [(.42, .95), (.60, .95), (.74, 1.21), (.60, 1.245)]): s.fill("poly", S(poly), col=(24, 29, 36))      # reflejo
    s.fill("line", S([(-.62, .932), (1.04, .932)]), col=(150, 152, 156), rough=.25, metal=1, width=2.2)
    gap = lambda p, w=2.4: (s.fill("line", p, **GAP, width=w), s.fill("line", [(x + 1.7, y + 1.7) for x, y in p], col=(176, 40, 52), width=.9))
    gap(S([(-.775, .915), (-.80, .80), (-.80, .30), (-.775, .225)])); gap(S([(.195, .93), (.195, .225)])); gap(S([(1.075, .925), (1.06, .80), (.985, .66), (.865, .56), (.80, .44), (.79, .225)])); gap(S([(-.775, .225), (.79, .225)]))
    gap(S([(-.80, .862), (-1.40, .812), (-2.02, .725)]), 1.8); gap(S([(1.40, .905), (2.06, .885)]), 1.8)
    s.fill("line", S([(-1.98, .665), (2.06, .690)]), col=(80, 4, 14), width=2.5); s.fill("line", S([(-1.98, .672), (2.06, .697)]), col=(170, 34, 48), width=1.5)
    for x in (.045, .865): s.fill("poly", S(rounded([(x - .08, .742), (x + .08, .742), (x + .08, .788), (x - .08, .788)], .012)), col=(40, 3, 8), rough=.6)
    s.fill("poly", S(rounded([(1.52, .69), (1.66, .69), (1.66, .81), (1.52, .81)], .02)), col=(58, 3, 11)); s.fill("poly", S(rounded([(1.525, .695), (1.655, .695), (1.655, .805), (1.525, .805)], .02)), col=ROJO, rough=.26, metal=.35)
    s.fill("poly", S(rounded([(-1.80, .560), (-1.68, .560), (-1.68, .590), (-1.80, .590)], .008)), col=(214, 96, 10), rough=.2, glow=(60, 22, 0))
    s.fill("poly", S([(-2.09, .590), (-1.96, .590), (-1.94, .705), (-2.09, .705)]), col=(222, 108, 14), rough=.15, glow=(150, 62, 4))                                     # cuarto que da la vuelta
    s.fill("poly", S([(1.93, .60), (2.13, .60), (2.13, .765), (1.95, .765)]), col=(150, 6, 10), rough=.12, glow=(150, 5, 8))
    # --- arriba
    s.fill("poly", T([(-2.03, 0), (-.835, 0), (-.835, .705), (-1.98, .665)]), col=(17, 17, 19), rough=.62, metal=0)                                                          # cofre negro mate
    s.fill("line", T([(-.835, .71), (-1.985, .67), (-2.03, 0)]), **GAP, width=3); s.fill("line", T([(-1.92, .40), (-.95, .47)]), col=(38, 38, 42), width=3)
    s.rect(*T([(-.84, 0)])[0], *T([(-.785, .74)])[0], col=(12, 12, 13), rough=.8)
    s.fill("poly", T([(-.795, 0), (-.215, 0), (-.215, .545), (-.795, .700)]), col=GOMA, rough=.55); s.fill("poly", T([(-.775, 0), (-.230, 0), (-.230, .527), (-.775, .680)]), **GLASS)
    s.fill("poly", T([(-.74, .10), (-.58, .10), (-.27, .36), (-.38, .36)]), col=(22, 27, 34))
    s.fill("line", T([(-.775, .05), (-.725, .62)]), col=(3, 3, 3), rough=.6, width=5)
    s.fill("poly", T([(.845, 0), (1.300, 0), (1.300, .690), (.845, .550)]), col=GOMA, rough=.55); s.fill("poly", T([(.862, 0), (1.282, 0), (1.282, .665), (.862, .530)]), **GLASS)
    for i in range(9): x = .895 + i * .043; s.fill("line", T([(x, 0), (x, .50 + i * .013)]), col=(46, 24, 16), width=.9)                                                       # desempañante
    s.fill("line", T([(1.355, 0), (1.355, .68), (2.07, .68)]), **GAP, width=3)
    s.fill("line", T([(-.12, .515), (.80, .515)]), col=(60, 3, 12), width=2)                                                                                                    # canaleta
    FU = lambda pts: F([(y, z + .035) for y, z in pts])
    # --- frente (medio)
    s.fill("poly", FU([(0, .545), (.80, .545), (.80, .69), (0, .69)]), col=(14, 14, 16), rough=.6)
    s.fill("poly", FU([(0, .575), (.335, .575), (.335, .672), (0, .672)]), col=(6, 6, 7), rough=.7)
    for i in range(4): z = .588 + i * .024; s.fill("line", FU([(0, z), (.33, z)]), col=(92, 94, 100), rough=.3, metal=1, width=2.4)
    s.fill("line", FU([(0, .574), (.34, .574), (.34, .674), (0, .674)]), col=(150, 152, 158), rough=.2, metal=1, width=3); s.fill("oval", FU([(-.035, .652), (.035, .592)]), col=(200, 170, 90), rough=.2, metal=1)
    s.fill("poly", FU(rounded([(.352, .562), (.655, .562), (.655, .682), (.352, .682)], .012)), col=(30, 32, 36), rough=.1)
    s.fill("poly", FU(rounded([(.362, .572), (.645, .572), (.645, .672), (.362, .672)], .010)), col=(150, 156, 164), rough=.08, metal=.8, glow=(26, 26, 30))
    for cy in (.435, .575):                                                                                                                                                        # faros de proyector con aro de luz
        for r, c, g in ((.047, (20, 20, 24), (0, 0, 0)), (.043, (235, 240, 250), (210, 222, 255)), (.034, (16, 17, 20), (0, 0, 0)), (.026, (120, 130, 150), (18, 22, 34)), (.012, (225, 230, 240), (60, 66, 80))): s.fill("oval", FU([(cy - r, .622 + r), (cy + r, .622 - r)]), col=c, rough=.05, metal=.3, glow=g)
    s.fill("poly", FU(rounded([(.668, .562), (.80, .562), (.80, .682), (.668, .682)], .010)), col=(224, 108, 14), rough=.12, glow=(170, 72, 6))
    s.fill("poly", F([(0, .185), (.52, .185), (.56, .29), (0, .29)]), col=(6, 6, 7), rough=.8)                                                                                     # boca de la defensa
    for i in range(16): y = i * .037; s.fill("line", F([(y, .19), (y + .05, .285)]), col=(34, 34, 38), rough=.5, width=1.3); s.fill("line", F([(y + .05, .19), (y, .285)]), col=(34, 34, 38), rough=.5, width=1.3)
    s.fill("oval", F([(.60, .275), (.69, .185)]), col=(12, 12, 14), rough=.5); s.fill("oval", F([(.612, .263), (.678, .197)]), col=(236, 226, 170), rough=.05, metal=.4, glow=(190, 160, 70))
    s.fill("line", F([(0, .335), (.80, .335)]), col=(60, 3, 12), width=2.5)
    # --- atrás (medio)
    s.fill("poly", R([(0, .585), (.80, .585), (.80, .775), (0, .775)]), col=(15, 15, 17), rough=.45)
    s.fill("poly", R(rounded([(.335, .597), (.80, .597), (.80, .765), (.335, .765)], .014)), col=(140, 5, 9), rough=.12, glow=(120, 4, 6))
    s.fill("poly", R([(.345, .605), (.79, .605), (.79, .660), (.345, .660)]), col=(208, 88, 14), rough=.12, glow=(46, 14, 0)); s.fill("poly", R([(.345, .605), (.47, .605), (.47, .660), (.345, .660)]), col=(210, 212, 214), rough=.12, glow=(10, 10, 10))
    s.fill("poly", R([(.36, .690), (.78, .690), (.78, .745), (.36, .745)]), col=(255, 26, 26), rough=.1, glow=(255, 18, 18))
    for i in range(10): y = .345 + i * .046; s.fill("line", R([(y, .60), (y, .762)]), col=(70, 3, 6), width=1)
    s.fill("line", R([(0, .905), (.70, .905), (.72, .79), (.72, .57), (0, .57)]), **GAP, width=2.5); s.fill("line", R([(0, .345), (.80, .345)]), col=(60, 3, 12), width=2.5)
    s.fill("poly", R([(0, .16), (.60, .16), (.57, .245), (0, .245)]), col=(8, 8, 9), rough=.8)
    for y in (.12, .24, .36, .48): s.fill("line", R([(y, .165), (y, .24)]), col=(34, 34, 38), width=4)
    s.fill("poly", R(rounded([(.62, .27), (.76, .27), (.76, .30), (.62, .30)], .006)), col=(150, 8, 10), rough=.15, glow=(30, 0, 0))
    # --- celdas lisas
    P = dict(hule=(dict(col=(17, 17, 18), rough=.88)), negro=dict(col=(12, 12, 13), rough=.55), plastico=dict(col=(24, 24, 26), rough=.7), cromo=dict(col=(205, 207, 212), rough=.16, metal=1), rin=dict(col=(176, 180, 188), rough=.28, metal=.85), rin_osc=dict(col=(20, 20, 23), rough=.5, metal=.4),
        pintura=dict(col=ROJO, rough=.26, metal=.35), vidrio=GLASS, ambar=dict(col=(224, 108, 14), rough=.15, glow=(90, 40, 0)), rojo=dict(col=(190, 14, 16), rough=.3, glow=(120, 4, 4)), blanco=dict(col=(230, 230, 230), rough=.4), neon=dict(col=(150, 60, 255), rough=.4, glow=(170, 50, 255)), gris=dict(col=(46, 47, 50), rough=.7), oro=dict(col=(214, 170, 74), rough=.25, metal=1))
    for n, k in P.items(): x, y = CELL[n]; s.rect(x - 11, y - 11, x + 11, y + 11, **k)
    # --- letreros
    s.rect(8, BAND, 688, BAND + 128, col=(232, 120, 22), rough=.4); s.d[0].text((348 * SS, (BAND + 64) * SS), "EL CONSENTIDO", font=font("PassionOne-Bold.woff2", 104), fill=(250, 246, 236), anchor="mm")
    s.rect(692, BAND, 920, BAND + 124, col=(24, 24, 26), rough=.5); s.rect(700, BAND + 8, 912, BAND + 116, col=(226, 228, 226), rough=.45); s.rect(700, BAND + 8, 912, BAND + 28, col=(150, 26, 66), rough=.45)
    s.d[0].text((806 * SS, (BAND + 18) * SS), "CDMX", font=font("PassionOne-Bold.woff2", 18), fill=(245, 245, 245), anchor="mm"); s.d[0].text((806 * SS, (BAND + 72) * SS), "TKO-13-A", font=font("PassionOne-Bold.woff2", 50), fill=(22, 22, 26), anchor="mm")
    col, orm, glow = (i.resize((W, H), Image.LANCZOS) for i in s.im)
    # Mugre: polvo abajo y tantito desgaste, solo en las vistas de la carrocería
    a = np.asarray(col).astype(float); o = np.asarray(orm).astype(float); r = np.random.default_rng(5); Y = np.arange(H)[:, None]
    def bleed(m):      # la orilla del medio cofre y del medio frente se repite hacia afuera: sin esto se ve una raya roja al centro
        m[TOP[1] - 12:TOP[1] + 4] = m[TOP[1] + 5]; m[:, 1704:1716] = m[:, 1717:1718]
    bleed(a); bleed(o); n = sum(np.asarray(Image.fromarray(r.integers(0, 255, (H // k, W // k)).astype("uint8")).resize((W, H), Image.BICUBIC)).astype(float) / 255 * w for k, w in ((64, .5), (16, .3), (4, .2)))
    low = np.clip((Y - 330) / 160, 0, 1) * (Y < 546); k = (low * (.10 + .55 * np.clip(n - .38, 0, 1)))[..., None]; k[:, 1705:] = 0
    a = a * (1 - k) + np.array([92, 80, 66]) * k; o[..., 1:2] = np.clip(o[..., 1:2] + k * 330, 0, 255)
    o[..., 1] = np.clip(o[..., 1] + (n - .5) * 22 * (Y < BAND) * (o[..., 1] > 40), 8, 255)
    Image.fromarray(a.clip(0, 255).astype("uint8")).save(f"{TEX}/coche_albedo.png"); Image.fromarray(o.astype("uint8")).resize((W // 2, H // 2), Image.LANCZOS).save(f"{TEX}/coche_orm.png")
    g = ImageChops.lighter(glow, glow.filter(ImageFilter.GaussianBlur(2.5))); g.resize((W // 2, H // 2), Image.LANCZOS).save(f"{TEX}/coche_emision.png")
    # Charco de luz: más fuerte bajo los estribos y apagado antes de la orilla
    y, x = np.mgrid[0:128, 0:256]; X, Z = np.abs(x / 255 * 2 - 1) * 2.75, np.abs(y / 127 * 2 - 1) * 1.60; d = np.hypot(np.maximum(0, X - 1.55), np.maximum(0, Z - .62)); f = np.exp(-(d / .34) ** 1.25) * np.clip((1.0 - np.maximum(X / 2.75, Z / 1.60)) / .18, 0, 1)
    Image.fromarray((f[..., None] * np.array([150, 38, 255])).astype("uint8")).save(f"{TEX}/neon.png")

bpy.ops.wm.read_factory_settings(use_empty=True)
paint(); car, _ = model()
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/models/coche.glb", export_format="GLB", export_apply=True, export_tangents=False, export_animations=False, export_materials="EXPORT", export_image_format="NONE", export_yup=True)
print("COCHE", len(car.data.polygons), "caras", sum(len(p.vertices) - 2 for p in car.data.polygons), "triángulos", [round(v, 3) for v in car.dimensions])
