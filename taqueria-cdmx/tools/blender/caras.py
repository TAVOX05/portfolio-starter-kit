"""Las caras de la gente: facciones de cada quien, maquillaje pintado sobre la forma de verdad, ojos y gestos.
Lo usa build_people.py. Las facciones y los gestos son `targets` de MakeHuman (CC0), en metros y con Z arriba."""
import math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from PIL import Image, ImageDraw, ImageFilter

# Nombre del target -> cuánto. `ojos/x` y `cachete/x` y `oreja/x` van parejos de los dos lados.
RASGOS = {
    "taquero": {"head/head-round": .55, "head/head-fat-incr": .35, "nose/nose-scale-horiz-incr": .30, "nose/nose-volume-incr": .45, "cachete/cheek-volume-incr": .45, "neck/neck-double-incr": .45, "chin/chin-width-incr": .30, "ojos/eye-bag-incr": .25, "mouth/mouth-laugh-lines-in": .35},
    "godin": {"eyebrows/eyebrows-angle-up": 0.35, "head/head-oval": .60, "nose/nose-hump-incr": .30, "nose/nose-scale-vert-incr": .25, "chin/chin-prominent-decr": .35, "chin/chin-width-decr": .25, "oreja/ear-wing-incr": .55, "ojos/eye-scale-incr": .20, "mouth/mouth-lowerlip-volume-incr": .30},
    "taxista": {"eyebrows/eyebrows-angle-up": 0.4, "head/head-square": .45, "head/head-age-incr": .45, "nose/nose-hump-incr": .55, "nose/nose-point-down": .35, "nose/nose-scale-depth-incr": .30, "nose/nose-nostrils-width-incr": .40, "ojos/eye-bag-incr": .70, "ojos/eye-eyefold-down": .35, "mouth/mouth-laugh-lines-in": .60, "neck/neck-double-incr": .40, "oreja/ear-scale-incr": .30},
    "antrero": {"eyebrows/eyebrows-angle-up": 0.55, "head/head-diamond": .30, "chin/chin-bones-incr": .45, "chin/chin-cleft-incr": .30, "chin/chin-width-incr": .25, "nose/nose-width1-decr": .25, "nose/nose-greek-incr": .25, "ojos/eye-height2-decr": .15, "mouth/mouth-lowerlip-volume-incr": .35, "mouth/mouth-upperlip-volume-incr": .20},
    "vecina": {"eyebrows/eyebrows-angle-up": 0.45, "head/head-round": .65, "cachete/cheek-volume-incr": .55, "nose/nose-volume-incr": .30, "nose/nose-point-up": .25, "nose/nose-scale-horiz-incr": .20, "neck/neck-double-incr": .35, "mouth/mouth-upperlip-volume-incr": .30, "mouth/mouth-lowerlip-volume-incr": .30, "ojos/eye-bag-incr": .25, "mouth/mouth-laugh-lines-in": .35},
    "antrera": {"eyebrows/eyebrows-angle-up": 0.75, "head/head-invertedtriangular": .35, "ojos/eye-scale-incr": .40, "ojos/eye-corner2-up": .30, "cachete/cheek-bones-incr": .40, "nose/nose-scale-horiz-decr": .30, "nose/nose-point-up": .20, "mouth/mouth-upperlip-volume-incr": .55, "mouth/mouth-lowerlip-volume-incr": .50, "chin/chin-width-decr": .25},
    "poli": {"eyebrows/eyebrows-angle-up": 0.35, "head/head-square": .55, "head/head-fat-incr": .30, "nose/nose-scale-horiz-incr": .45, "nose/nose-flaring-incr": .30, "chin/chin-width-incr": .40, "cachete/cheek-volume-incr": .35, "neck/neck-double-incr": .50, "ojos/eye-bag-incr": .30},
    "oficial": {"eyebrows/eyebrows-angle-up": 0.6, "head/head-oval": .45, "cachete/cheek-bones-incr": .45, "ojos/eye-corner2-up": .25, "ojos/eye-scale-incr": .25, "nose/nose-hump-incr": .20, "nose/nose-point-width-incr": .25, "mouth/mouth-lowerlip-volume-incr": .40, "mouth/mouth-upperlip-volume-incr": .30, "chin/chin-height-decr": .20},
}
LADOS = {"ojos": "eyes", "cachete": "cheek", "oreja": "ears"}

def cejas(up=0, inner=0, outer=0, down=0): return {f"eyebrows-{s}-{k}": w for s in ("left", "right") for k, w in (("up", up), ("inner-up", inner), ("extern-up", outer), ("down", down)) if w}
def ojos(k, w): return {f"eye-{s}-{k}": w for s in ("left", "right")}
# El gesto de reposo de cada quien. Ninguno en cero: la cara neutra parece enojada.
REPOSO = {
    "taquero": {"mouth-corner-puller": .60, **cejas(.45, .50)}, "godin": {"mouth-corner-puller": .28, **cejas(.50, .70)},
    "taxista": {"mouth-corner-puller": .35, **cejas(.25, .55), **ojos("slit", .15)}, "antrero": {"mouth-corner-puller": .42, **cejas(.45, .75)},
    "vecina": {"mouth-corner-puller": .65, **cejas(.45, .60)}, "antrera": {"mouth-corner-puller": .48, **cejas(.45, .60)},
    "poli": {"mouth-corner-puller": .20, **cejas(.30, .55)}, "oficial": {"mouth-corner-puller": .36, **cejas(.40, .45)},
}
# Gestos que prende view/person.gd: se suman al de reposo.
GESTOS = {
    "parpadea": ojos("closure", 1.0),
    "feliz": {"mouth-corner-puller": .75, "mouth-part-later": .35, "mouth-elevation": .20, **cejas(.35), **ojos("slit", .35)},
    "molesto": {"mouth-depression": .55, "mouth-compression": .35, "nose-compression": .30, **cejas(down=.95)},
    "abre": {"mouth-open": .55},
}

# color de labios (o None), cuánta barba, chapas, lunar (lado, alto y fuera respecto a la boca, en metros)
PINTA = {
    "taquero": dict(barba=.42, chapa=.35), "godin": dict(barba=.16, chapa=.22, lunar=(-.031, .030)), "taxista": dict(barba=.50, chapa=.25, cana=.55),
    "antrero": dict(barba=.62, chapa=.15, corta=True), "vecina": dict(labio=(150, 46, 52), chapa=.60, lunar=(.024, .017)), "antrera": dict(labio=(158, 22, 44), chapa=.50, delinea=.85, sombra=(92, 58, 70)),
    "poli": dict(barba=.34, chapa=.28), "oficial": dict(labio=(142, 62, 58), chapa=.35, delinea=.45),
}

def facciones(who, add):
    for name, w in RASGOS[who].items():
        d, t = name.split("/")
        if d in LADOS: add(f"{LADOS[d]}/l-{t}", w); add(f"{LADOS[d]}/r-{t}", w)
        else: add(name, w)

# ------------------------------------------------------------------ lienzo de la cabeza
SRC, K = (1290, 340, 2048, 1760), 1.5          # pedazo del lienzo de MakeHuman (2048) y cuánto se agranda para pintar
class Lienzo:
    """La cabeza extendida, con la posición y la normal de cada pixel: así el maquillaje cae donde debe."""
    def __init__(self, bv, faces, uvs, extra):
        self.w, self.h = int((SRC[2] - SRC[0]) * K), int((SRC[3] - SRC[1]) * K); n = 3 + extra.shape[1]; self.a = np.zeros((self.h, self.w, n), "f4"); self.m = np.zeros((self.h, self.w), bool); val = np.concatenate([bv, extra], 1).astype("f4")
        for f, u in zip(faces, uvs):
            px = [((x * 2048 - SRC[0]) * K, ((1 - y) * 2048 - SRC[1]) * K) for x, y in u]
            for i in range(1, len(f) - 1): self._tri([px[0], px[i], px[i + 1]], val[[f[0], f[i], f[i + 1]]])
        for _ in range(10):                     # se desborda tantito para que la costura no se note
            for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)): r, q = np.roll(self.a, s, ax), np.roll(self.m, s, ax) & ~self.m; self.a[q] = r[q]; self.m |= q
    def _tri(self, p, v):
        (x0, y0), (x1, y1), (x2, y2) = p; d = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        a, b, c, e = max(0, int(min(x0, x1, x2))), min(self.w - 1, int(max(x0, x1, x2)) + 1), max(0, int(min(y0, y1, y2))), min(self.h - 1, int(max(y0, y1, y2)) + 1)
        if abs(d) < 1e-9 or b < a or e < c: return
        X, Y = np.meshgrid(np.arange(a, b + 1) + .5, np.arange(c, e + 1) + .5); l0 = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / d; l1 = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / d; l2 = 1 - l0 - l1; k = (l0 >= -.01) & (l1 >= -.01) & (l2 >= -.01)
        self.a[c:e + 1, a:b + 1][k] = (l0[..., None] * v[0] + l1[..., None] * v[1] + l2[..., None] * v[2])[k]; self.m[c:e + 1, a:b + 1] |= k

def puntos(o, img, size, thr=110):
    """Puntos de una malla de pelo donde su textura sí pinta."""
    im = np.asarray(img)[..., 3]; me = o.data; me.calc_loop_triangles(); uv = me.uv_layers[0].data; out = []
    B_ = [(a, b) for a in np.linspace(0, 1, 9) for b in np.linspace(0, 1, 9) if a + b <= 1.001]
    for t in me.loop_triangles:
        c = [me.vertices[i].co for i in t.vertices]; u = [uv[i].uv for i in t.loops]
        for a, b in B_:
            e = 1 - a - b; x, y = u[0] * a + u[1] * b + u[2] * e; px, py = int(x * size[0]), int((1 - y) * size[1])
            if 0 <= px < size[0] and 0 <= py < size[1] and im[py, px] > thr: out.append(c[0] * a + c[1] * b + c[2] * e)
    return out
def lejos(pts, pos, mask, n=1):
    """Distancia de cada pixel de `mask` al punto más cercano, o al `n`: así un cabello suelto no cuenta."""
    k = KDTree(len(pts)); [k.insert(p, i) for i, p in enumerate(pts)]; k.balance(); d = np.full(mask.shape, 1.0, "f4"); ys, xs = np.nonzero(mask); d[ys, xs] = [k.find(p)[2] if n == 1 else k.find_n(p, n)[-1][2] for p in pos[ys, xs]]; return d
def paso(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(x, r): return np.asarray(Image.fromarray((x.clip(0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))).astype("f4") / 255

def oclusion(bv, faces, hair, used, n=44):
    """Qué tan tapado está cada vértice: cuencas, nariz, labios, orejas y debajo del pelo."""
    tris = [tuple(f) for f in faces]; tr = BVHTree.FromPolygons([tuple(c) for c in bv], tris); nr = np.zeros_like(bv)
    for f in tris: c = np.cross(bv[f[1]] - bv[f[0]], bv[f[2]] - bv[f[0]]); nr[list(f)] += c
    nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9); rng = np.random.default_rng(1); ray = rng.normal(size=(n, 3)); ray /= np.linalg.norm(ray, axis=1, keepdims=True); ao = np.ones(len(bv)); far = .055
    for i in used:
        q = nr[i]; o = Vector(bv[i] + q * .0012); s = w = 0
        for r in ray:
            c = float(r @ q); r = r if c > 0 else -r; c = abs(c); w += c; d = Vector(r); h = tr.ray_cast(o, d, far)[3]; g = hair.ray_cast(o, d, far)[3] if hair else None
            s += c * (min(1, (h / far) ** .6) if h is not None else 1) * (.62 if g is not None else 1)
        ao[i] = s / w
    return ao, nr

def pinta_cabeza(who, img, C, eyes, lid, lips, hair_pts, brow_pts, seed):
    """`img`: el pedazo SRC de la piel. Devuelve el lienzo agrandado, ya maquillado."""
    P = PINTA[who]; rng = np.random.default_rng(seed); x = np.asarray(img.resize((C.w, C.h), Image.BICUBIC)).astype("f4"); pos, ao, lipm = C.a[..., :3], C.a[..., 3], C.a[..., 4]; M = C.m
    dx, dy, dz = pos[..., 0] - lips.x, pos[..., 1] - lips.y, pos[..., 2] - lips.z; ax = np.abs(dx); face = M & (dy < .075) & (dz > -.05)
    mix = lambda col, k: x + (np.array(col, "f4") - x) * np.clip(k, 0, 1)[..., None]
    n1 = rng.normal(size=(C.h, C.w)).astype("f4"); soft = lambda r, g: (lambda q: (q - q.mean()) / q.std() * g)(np.asarray(Image.fromarray(((n1 * 30 + 128).clip(0, 255)).astype("uint8")).filter(ImageFilter.GaussianBlur(r))).astype("f4"))
    # más contraste del que ya trae la foto, y manchitas de color: la piel nunca es pareja
    low = np.asarray(Image.fromarray(x.clip(0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(14))).astype("f4"); x = low + (x - low) * 1.35; x *= (1 + soft(9, .016) + soft(1.1, .017))[..., None]; x[..., 0] *= 1 + soft(16, .014)
    # sombra de la forma, tirando a rojo y no a negro
    k = np.clip((1 - ao) * 1.25, 0, .82) * M; x *= 1 - k[..., None] * np.array([.62, .78, .84], "f4")
    # chapas, nariz y orejas
    for ex in eyes: g = np.exp(-(((pos[..., 0] - ex.x * 1.18) / .017) ** 2 + ((pos[..., 2] - (ex.z - .031)) / .014) ** 2)) * (dy < .06); x = mix((186, 74, 60), g * P["chapa"] * .55)
    x = mix((176, 80, 64), np.exp(-(ax / .013) ** 2 - ((dz - .036) / .012) ** 2) * (dy < .012) * .24)
    # barba: rasurada azulosa con puntitos, o de unos días
    if P.get("barba"):
        limit = np.interp(ax, [.026, .040, .058, .072], [-.004, .002, .022, .060]); beard = paso(limit - dz, -.004, .010) * paso(dz, -.082, -.050) * paso(.105 - dy, 0, .03); stache = paso(.034 - ax, 0, .010) * paso(dz, .001, .006) * paso(.022 - dz, 0, .006) * (dy < .03)
        if P.get("corta"): beard = np.maximum(beard * .55, paso(.030 - ax, 0, .008) * paso(-.008 - dz, 0, .008) * paso(dz, -.055, -.035))
        b = np.maximum(beard, stache) * (1 - paso(lipm, .30, .55)) * M; dots = blur(np.clip(n1 * .5 + .15, 0, 1), .55); tone = np.array((52, 46, 48) if not P.get("cana") else (96, 92, 92)); x = mix(tone, b * P["barba"] * (.45 + .95 * dots))
    # labios
    red = x[..., 0] / np.maximum(1, x[..., 1]); red = blur(paso(red / np.median(red[face & (lipm < .05)]), 1.06, 1.22), 1.2); lp = np.maximum(paso(lipm, .30, .55) * red, paso(lipm, .72, .88) * .7) * face * (np.abs(dz) < .014); line = np.exp(-(dz / .0013) ** 2) * paso(.025 - ax, 0, .004) * (dy < .02)
    if P.get("labio"): lum = x.mean(2, keepdims=True) / max(1, x[lp > .5].mean()); x = x + (np.array(P["labio"], "f4") * (.45 + .55 * lum) - x) * (lp * .80)[..., None]
    else: x = mix((142, 74, 66), lp * .42)
    x = mix((58, 20, 20), blur(line, 1.0) * .65); x = mix((40, 14, 14), paso(.62 - ao, 0, .15) * (lipm > .15) * (np.abs(dz) < .010) * .8)
    # ojos: pliegue del párpado, orilla de las pestañas y ojera
    lidd = lejos([Vector(q) for q in lid], pos, face & (dz > .035) & (dz < .11)); x = mix((44, 24, 20), np.exp(-(lidd / .0022) ** 2) * (.62 + .38 * P.get("delinea", 0)))
    for ex in eyes:
        r = np.sqrt((pos[..., 0] - ex.x) ** 2 + ((pos[..., 2] - ex.z) * 1.25) ** 2); up = paso(pos[..., 2] - ex.z, .000, .006); x = mix(P.get("sombra", (96, 50, 40)), paso(.021 - r, 0, .009) * up * (.55 if P.get("sombra") else .26) * face); x = mix((104, 60, 56), np.exp(-((r - .017) / .006) ** 2) * (1 - up) * .20 * face)
    # cejas pintadas debajo de las de malla, y sombra del pelo en la orilla
    if brow_pts: d = lejos(brow_pts, pos, face & (dz > .05)); x = mix((34, 24, 20) if not P.get("cana") else (70, 64, 62), paso(.0030 - d, 0, .0026) * (.70 + .25 * blur(np.clip(n1 * .5 + .5, 0, 1), .8)))
    if P.get("lunar"): lx, lz = P["lunar"]; x = mix((60, 32, 26), paso(.0017 - np.hypot(dx - lx, dz - lz), 0, .0007) * (dy < .05))
    if hair_pts: d = lejos(hair_pts, pos, M & (dz > .030), 18); edge = paso(dz, .030, .062); x = mix((30, 23, 20), edge * paso(.013 - d + soft(1.6, .0011), 0, .0125) * (.62 + .30 * blur(np.clip(n1 * .5 + .5, 0, 1), .8)))
    return Image.fromarray(x.clip(0, 255).astype("uint8"))

def pinta_ojo(px=200):
    """El par de ojos: café oscuro, con brillo. Los centros son los del lienzo de MakeHuman."""
    N = px * 4; y, x = np.mgrid[0:N, 0:N] / N; out = np.zeros((N, N, 3)); out[:] = (196, 182, 172); rng = np.random.default_rng(2)
    for cx, cy in ((.705, .2975), (.29, .71)):
        r = np.hypot(x - cx, y - cy); a = np.arctan2(y - cy, x - cx); white = np.array([214, 204, 196]) * (1 - .42 * paso(r, .13, .27))[..., None] * np.array([1, .985, .97]); k = r < .30; out[k] = white[k]
        R = .122; ray = np.interp(a, np.linspace(-math.pi, math.pi, 90), rng.uniform(.7, 1.3, 90)); iris = np.array([74, 42, 22]) * (.55 + .75 * paso(r, .03, .10) * ray)[..., None]; iris *= (1 - .75 * paso(r, .094, .122))[..., None]
        f = paso(R - r, -.006, .006)[..., None]; out = out * (1 - f) + iris * f; f = paso(.050 - r, -.005, .005)[..., None]; out = out * (1 - f) + np.array([8, 6, 6]) * f
    return Image.fromarray(out.clip(0, 255).astype("uint8")).resize((px, px), Image.LANCZOS)

def pinta_dientes(size):
    w, h = size; y, x = np.mgrid[0:h, 0:w]; u = np.abs(x / (w - 1) * 2 - 1); edge = [0, .20, .37, .55, .72, .88, 1.01]; k = np.searchsorted(edge, u, side="right") - 1; a = np.array(edge)[k]; b = np.array(edge)[np.minimum(k + 1, 6)]; t = np.minimum(u - a, b - u) / (b - a) * 2
    c = np.array([226, 214, 194]) * ((.62 + .38 * paso(t, 0, .30)) * (1 - .55 * u ** 2) * (.80 + .20 * y / h))[..., None]; gum = paso(.34 - y / h + .10 * t, 0, .08)[..., None]; return Image.fromarray((c * (1 - gum) + np.array([132, 58, 56]) * gum).clip(0, 255).astype("uint8"))

# ------------------------------------------------------------------ gestos
def gestos(o, tree, tris, bv, deltas, group="gesto"):
    """Pasa cada gesto del cuerpo de MakeHuman a la malla ya aligerada: cada vértice sigue al punto de piel que tiene más cerca."""
    g = o.vertex_groups.get(group)
    if not g: return
    o.shape_key_add(name="Basis", from_mix=False); me = o.data; hit = []
    for q in me.vertices:
        if any(e.group == g.index and e.weight > .5 for e in q.groups):
            at, _, i, d = tree.find_nearest(q.co, .02)
            if i is None: continue
            a, b, c = (bv[j] for j in tris[i]); p = np.array(at); v0, v1, v2 = b - a, c - a, p - a; d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1; den = d00 * d11 - d01 * d01
            if abs(den) < 1e-18: continue
            t, u = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den; hit.append((q.index, tris[i], (1 - t - u, t, u)))
    for name, dl in deltas.items():
        k = o.shape_key_add(name=name, from_mix=False)
        for i, f, w in hit: k.data[i].co = me.vertices[i].co + Vector(dl[f[0]] * w[0] + dl[f[1]] * w[1] + dl[f[2]] * w[2])
    o.vertex_groups.remove(g)

# ------------------------------------------------------------------ lo que traen en la cara
def tubo(path, r, seg=6, close=False):
    """Alambre redondo por un camino: lentes y arracadas."""
    co, F, n = [], [], len(path)
    for i, p in enumerate(path):
        a, b = path[(i - 1) % n] if close or i else p, path[(i + 1) % n] if close or i < n - 1 else p; t = (Vector(b) - Vector(a)).normalized(); s = t.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .1 else t.cross(Vector((0, 1, 0))).normalized(); u = s.cross(t)
        co += [tuple(Vector(p) + (s * math.cos(2 * math.pi * k / seg) + u * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)]
    for i in range(n if close else n - 1):
        for k in range(seg): F.append([i * seg + k, i * seg + (k + 1) % seg, ((i + 1) % n) * seg + (k + 1) % seg, ((i + 1) % n) * seg + k])
    return co, F
def lentes(eyes, front, ear):
    """Armazón de pasta: dos aros, puente y patitas hasta la oreja. `front(x, z)` da la piel."""
    out = []; y = min(front(e.x + s * .012, e.z - .004) for e in eyes for s in (-1, 1)) - .010
    for e in eyes:
        ring = [(e.x + .0245 * math.copysign(abs(math.cos(t)) ** .75, math.cos(t)), y + .10 * abs(e.x + .0245 * math.cos(t)) ** 1.5 * 1.6, e.z - .003 + .0185 * math.copysign(abs(math.sin(t)) ** .75, math.sin(t))) for t in np.linspace(0, 2 * math.pi, 23)[:-1]]
        out.append(tubo(ring, .0015, 5, True)); s = math.copysign(1, e.x); a = (e.x + s * .0245, y + .16 * abs(e.x + s * .0245) ** 1.5, e.z + .004); out.append(tubo([a, (a[0] + s * .006, a[1] + .010, a[2] + .001), (s * ear[0], ear[1], ear[2])], .0015, 5))
    a = abs(eyes[0].x) - .0245; out.append(tubo([(-a, y, eyes[0].z + .004), (0, y - .002, eyes[0].z + .007), (a, y, eyes[0].z + .004)], .0015, 5)); return out
