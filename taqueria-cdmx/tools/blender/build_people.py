"""Gente del puesto: el taquero, cinco clientes y una pareja de policías, con ropa, esqueleto y animaciones.
Base: cuerpos, ropa, pelo y pieles de MakeHuman, que sus autores liberaron como CC0.
  blender -b --python tools/blender/build_people.py -- <carpeta data de MakeHuman> [quien ...]
Escribe assets/models/gente_*.glb y assets/textures/gente/*.png"""
import bpy, bmesh, json, math, os, sys
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFilter, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True; import atuendos, caras
A = sys.argv[sys.argv.index("--") + 1:]; D = A[0]; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
MOD, TEX = f"{ROOT}/assets/models", f"{ROOT}/assets/textures/gente"; FPS = 30
STEP, CYCLE = .29, 28 / 30        # medio paso (m) y ciclo (s): view/person.gd usa la misma velocidad, 2·STEP / (0.6·CYCLE)
BASE = dict(np.load(f"{D}/3dobjs/base.npz")); TG = np.load(f"{D}/targets.npz")
RIG = json.load(open(f"{D}/rigs/game_engine.mhskel")); DEF = json.load(open(f"{D}/rigs/default.mhskel")); WE = json.load(open(f"{D}/rigs/default_weights.mhw"))["weights"]

# sexo, edad (0 joven, 1 viejo), músculo, peso (-1..1), estatura (-1..1), mezcla (caucásico, asiático, africano), ropa, pelo, zapatos, piel clara/oscura y cuánto de oscura, tono
WHO = {
    "taquero": dict(sex="male", age=.45, mus=.25, wei=.62, hei=-.25, mix=(.42, .43, .15), cloth="male_casualsuit06", hair="short04", shoe="shoes05", skin=("old_lightskinned_male_diffuse2", "middleage_darkskinned_male_diffuse", .22), tint=(.92, .86, .82), brow=6),
    "godin": dict(sex="male", age=.12, mus=-.1, wei=.18, hei=-.1, mix=(.42, .46, .12), cloth="male_casualsuit01", hair="short04", shoe="shoes03", skin=("young_lightskinned_male_diffuse", "young_darkskinned_male_diffuse", .30), tint=(.93, .84, .78), brow=2),
    "taxista": dict(sex="male", age=.62, mus=0, wei=.45, hei=-.3, mix=(.40, .45, .15), cloth="male_casualsuit05", hair="short02", shoe="shoes01", skin=("old_lightskinned_male_diffuse2", "old_darkskinned_male_diffuse", .30), tint=(.90, .84, .80), brow=8),
    "antrero": dict(sex="male", age=0, mus=.25, wei=-.1, hei=.1, mix=(.45, .40, .15), cloth="male_casualsuit03", hair="short01", shoe="shoes06", skin=("young_lightskinned_male_diffuse3", "young_darkskinned_male_diffuse", .26), tint=(.95, .86, .80), brow=4),
    "vecina": dict(sex="female", age=.42, mus=0, wei=.42, hei=0.0, mix=(.40, .46, .14), cloth="female_casualsuit01", hair="ponytail01", shoe="shoes02", skin=("middleage_lightskinned_female_diffuse", "middleage_darkskinned_female_diffuse", .30), tint=(.93, .84, .78), brow=10),
    "antrera": dict(sex="female", age=0, mus=0, wei=0, hei=-.15, mix=(.45, .42, .13), cloth="female_elegantsuit01", hair="long01", shoe="shoes03", skin=("young_lightskinned_female_diffuse3", "young_darkskinned_female_diffuse", .26), tint=(.93, .83, .77), brow=11),
    "poli": dict(sex="male", age=.35, mus=.15, wei=.50, hei=-.1, mix=(.38, .47, .15), cloth="male_casualsuit01", hair="short04", shoe="shoes03", skin=("old_lightskinned_male_diffuse2", "middleage_darkskinned_male_diffuse", .38), tint=(.90, .82, .77), brow=6),
    "oficial": dict(sex="female", age=.22, mus=.1, wei=.15, hei=.05, mix=(.40, .46, .14), cloth="male_casualsuit01", hair="ponytail01", shoe="shoes03", skin=("young_lightskinned_female_diffuse3", "middleage_darkskinned_female_diffuse", .36), tint=(.92, .83, .77), brow=10),
}
COPS = ("poli", "oficial"); FONT = "PassionOne-Bold.woff2"

def B(v): v = np.asarray(v); return np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1) * .1      # MakeHuman (dm, Y arriba) -> Blender (m, Z arriba)

# ------------------------------------------------------------------ cuerpo
def shape(who, p):
    v = BASE["coord"].astype(float).copy()
    def add(name, w):
        if w > 1e-4 and f"targets/{name}.index" in TG.files: v[TG[f"targets/{name}.index"]] += TG[f"targets/{name}.vector"] * .001 * w
    ages = {"young": 1 - p["age"], "old": p["age"]}
    tri = lambda x, lo, mid, hi: {lo: max(0, -x), mid: 1 - abs(x), hi: max(0, x)}
    mus, wei = tri(p["mus"], "minmuscle", "averagemuscle", "maxmuscle"), tri(p["wei"], "minweight", "averageweight", "maxweight")
    for a, wa in ages.items():
        for r, wr in zip(("caucasian", "asian", "african"), p["mix"]): add(f"macrodetails/{r}-{p['sex']}-{a}", wa * wr)
        for m, wm in mus.items():
            for w, ww in wei.items():
                add(f"macrodetails/universal-{p['sex']}-{a}-{m}-{w}", wa * wm * ww)
                add(f"macrodetails/height/{p['sex']}-{a}-{m}-{w}-{'max' if p['hei'] > 0 else 'min'}height", wa * wm * ww * abs(p["hei"]))
    caras.facciones(who, add); return v + gesture(p, caras.REPOSO[who])

def gesture(p, units):
    """Lo que mueve un gesto a cada vértice, según la mezcla de la persona."""
    d = np.zeros((len(BASE["coord"]), 3))
    for r, wr in zip(("caucasian", "asian", "african"), p["mix"]):
        for u, w in units.items(): n = f"targets/expression/units/{r}/{u}"; d[TG[n + ".index"]] += TG[n + ".vector"] * .001 * w * wr
    return d

def mhclo(path, v):
    """Ajusta una prenda al cuerpo: cada vértice cuelga de tres del cuerpo."""
    sc = {}; ref = []; dele = []; mode = ""
    for l in open(path):
        t = l.split("#")[0].split()
        if not t: continue
        if t[0] in ("x_scale", "y_scale", "z_scale"): i = "xyz".index(t[0][0]); sc[i] = abs(v[int(t[1])][i] - v[int(t[2])][i]) / float(t[3])
        elif t[0] == "verts": mode = "v"
        elif t[0] == "delete_verts": mode = "d"
        elif mode == "v" and len(t) in (1, 9): ref.append([float(x) for x in t] if len(t) == 9 else [float(t[0])] * 3 + [1, 0, 0, 0, 0, 0])
        elif mode == "d":
            j = 0
            while j < len(t):
                if j + 1 < len(t) and t[j + 1] == "-": dele += range(int(t[j]), int(t[j + 2]) + 1); j += 3
                else: dele.append(int(t[j])); j += 1
    r = np.array(ref); ix = r[:, :3].astype(int); w = r[:, 3:6]
    co = (v[ix] * w[..., None]).sum(1) + r[:, 6:9] * np.array([sc[0], sc[1], sc[2]])
    return co, ix, w, dele

def bone_weights():
    """Pesos del esqueleto completo resumidos a los 53 huesos del de juego."""
    to = {}
    for b, d in RIG["bones"].items():
        for r in (d.get("weights_reference") or d["reference"] or []): to[r] = b
    names = list(RIG["bones"]); W = np.zeros((len(BASE["coord"]), len(names)))
    for b, l in WE.items():
        k = b
        while k is not None and k not in to: k = DEF["bones"][k]["parent"]
        j = names.index(to.get(k, "pelvis"))
        for i, w in l: W[i, j] += w
    return names, W / np.maximum(W.sum(1, keepdims=True), 1e-6)

def mesh(name, co, faces, uvs, mat, W, names):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(c) for c in co], [], faces); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    lay = me.uv_layers.new(name="UVMap").data
    k = 0
    for f in uvs:
        for u in f: lay[k].uv = (float(u[0]), float(u[1])); k += 1
    m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); m.use_nodes = True; m.use_backface_culling = True; me.materials.append(m)
    for j, n in enumerate(names):
        ix = np.nonzero(W[:, j] > .004)[0]
        if len(ix):
            g = o.vertex_groups.new(name=n)
            for i in ix: g.add([int(i)], float(W[i, j]), "REPLACE")
    for p in me.polygons: p.use_smooth = True
    return o

def polys(z):
    """Caras y UV de un .npz; los triángulos vienen repitiendo el primer vértice."""
    F, U = [], []; z = dict(z)      # de una vez: cada consulta a un .npz lo vuelve a descomprimir
    for f, u in zip(z["fvert"], z["fuvs"]):
        f, u = [int(i) for i in f], [z["texco"][i] for i in u]
        if len(set(f)) < 4:
            q = [(a, b) for i, (a, b) in enumerate(zip(f, u)) if a not in f[:i]]; f, u = [a for a, _ in q], [b for _, b in q]
        if len(f) >= 3: F.append(f); U.append(u)
    return F, U

# ------------------------------------------------------------------ atlas de piel: cabeza grande, manos y brazos chicos, ojo y zapato
S = 2048; N = 1024
FACE = (1552, 796, 1912, 1344)      # la cara dentro del lienzo de MakeHuman: va aparte y al doble de tamaño que el resto
RECTS = {"cara": (FACE, (0, 0, 500, 760)), "cabeza": ((1290, 340, 2048, 1760), (508, 0, 796, 540)), "brazos": ((0, 0, 1560, 760), (0, 768, 460, 1022)), "piernas": ((180, 980, 1290, 1780), (468, 794, 800, 1022)), "manos": ((700, 1590, 1560, 2048), (508, 546, 960, 786))}
TEETH, BAG = (940, 208, 1020, 304), (940, 312, 1020, 336)      # dientes y fondo de la boca
EYE, SHOE, SHOE2 = (804, 0, 1004, 200), (804, 208, 932, 336), (804, 344, 932, 472)
def chart(u, arm):
    """A qué pedazo del lienzo va un polígono, y sus pixeles en el de MakeHuman."""
    px = [(x * S, (1 - y) * S) for x, y in u]; cx, cy = np.mean(px, 0)
    if cx > 1290 and cy > 1800: return "boca", px
    if all(FACE[0] + 5 < x < FACE[2] - 5 and FACE[1] + 5 < y < FACE[3] - 5 for x, y in px): return "cara", px
    return "manos" if cy > 1590 and cx > 700 and cx < 1560 else "brazos" if arm and cy < 760 else "cabeza" if cx > 1290 else "brazos" if cy < 760 else "piernas", px
def remap(u, arm):
    k, px = chart(u, arm)
    if k == "boca": return into(BAG, [(.5, .5)] * len(px))
    (a, b, c, d), (e, f, g, h) = RECTS[k]
    return [((e + (x - a) / (c - a) * (g - e)) / N, 1 - (f + (y - b) / (d - b) * (h - f)) / N) for x, y in px]
def eye_points(v): return [Vector(B(v[DEF["joints"][DEF["bones"][f"eye.{s}"]["head"]]].mean(0))) for s in "LR"]
def into(rect, u): return [((rect[0] + (x % 1.0001) * (rect[2] - rect[0])) / N, 1 - (rect[1] + (1 - y % 1.0001) * (rect[3] - rect[1])) / N) for x, y in u]

def paint_skin(who, p, v, hair, brows, lash):
    """La piel: la foto de MakeHuman, con la cabeza maquillada sobre su propia forma (caras.py)."""
    a, b = (Image.open(f"{D}/skins/textures/{n}.png").convert("RGB") for n in p["skin"][:2])
    t = np.asarray(Image.blend(a, b, p["skin"][2])).astype(float) * np.array(p["tint"]); t = t + (t.mean(2, keepdims=True) - t) * .22; src = Image.fromarray(t.clip(0, 255).astype("uint8"))
    out = Image.new("RGB", (N, N), tuple(int(x) for x in t[20, 20]))
    bv = B(v); F, U = [], []
    for f, u, g in zip(BASE["fvert"], BASE["fuvs"], BASE["group"]):
        if g == 0:
            q = [BASE["texco"][i] for i in u]; k = chart(q, abs(np.mean([v[int(i)][0] for i in f])) > 1.4)[0]
            if k in ("cara", "cabeza"): F.append([int(i) for i in f]); U.append(q)
    used = sorted({i for f in F for i in f}); dg = bpy.context.evaluated_depsgraph_get(); img = Image.open(f"{TEX}/{who}_pelo.png").convert("RGBA"); at = lambda o, thr=110: caras.puntos(o, img, img.size, thr)
    ao, _ = caras.oclusion(bv, F, BVHTree.FromObject(hair, dg), used); lip = np.zeros(len(bv))
    for n in ("mouth-upperlip-volume-incr", "mouth-lowerlip-volume-incr"): d = np.linalg.norm(TG[f"targets/mouth/{n}.vector"].astype(float), axis=1); i = TG[f"targets/mouth/{n}.index"]; lip[i] = np.maximum(lip[i], d / d.max())
    head = caras.pinta_cabeza(who, src.crop(caras.SRC), caras.Lienzo(bv, F, U, np.stack([ao, lip], 1)), eye_points(v), at(lash, 40), lip_point(v, 0), at(hair), at(brows, 90), sum(map(ord, who)))
    for n, (s, d) in RECTS.items():
        if n in ("cara", "cabeza"): im = head.crop([int((q - caras.SRC[i % 2]) * caras.K) for i, q in enumerate(s)])
        else: im = src.crop(s)
        out.paste(im.resize((d[2] - d[0], d[3] - d[1]), Image.LANCZOS), d[:2])
    out.paste(caras.pinta_ojo(200), EYE[:2]); out.paste((46, 14, 14), BAG)
    out.paste(caras.pinta_dientes((TEETH[2] - TEETH[0], TEETH[3] - TEETH[1])), TEETH[:2])
    for shoe, at in ((p["shoe"], SHOE), (DRESS_SHOE if who == "taquero" else None, SHOE2)):
        if shoe: f = [x for x in os.listdir(f"{D}/clothes/{shoe}") if x.endswith("diffuse.png")][0]; out.paste(Image.open(f"{D}/clothes/{shoe}/{f}").convert("RGB").resize((128, 128), Image.LANCZOS), at[:2])
    out.save(f"{TEX}/{who}_piel.png")
DRESS_SHOE = "shoes03"      # el taquero cambia de zapatos con el pantalón

def paint_cloth(who, p):
    cd = f"{D}/clothes/{p['cloth']}/{p['cloth']}"; im = Image.open(cd + "_diffuse.png").convert("RGB"); w = im.width
    ao = Image.open(cd + "_ao.png").convert("L").resize(im.size) if os.path.exists(cd + "_ao.png") else None
    def patch(box, frm):                      # tapa los logotipos con tela del mismo lienzo
        s = im.crop((frm[0], frm[1], frm[0] + box[2] - box[0], frm[1] + box[3] - box[1])); m = Image.new("L", s.size, 0); ImageDraw.Draw(m).rectangle((10, 10, s.width - 10, s.height - 10), fill=255); im.paste(s, box[:2], m.filter(ImageFilter.GaussianBlur(6)))
    if who == "vecina": patch((1360, 280, 1780, 680), (180, 280, 600, 680))
    x = np.asarray(im).astype(float) / 255
    if who == "vecina":                       # playera azul con vivos naranjas -> guinda
        sat = x.max(2) - x.min(2); mask = ((x[..., 2] > x[..., 0] * 1.5) | (x[..., 0] > x[..., 2] * 1.6)) & (sat > .22); mask[880:, :1480] = False; g = x.mean(2, keepdims=True)
        x = np.where(mask[..., None], g * np.array([1.35, .30, .50]), x)
    if who == "godin": x = np.where((x[..., 2:] > x[..., :1] * 1.22) & ((np.arange(w)[None, :, None] < 670) | (np.arange(w)[None, :, None] > 1430)), (x.mean(2, keepdims=True) * 2.0) ** .9 * np.array([.62, .78, 1.0]), x)
    if who == "antrera": x = np.where(x[..., :1] > x[..., 1:2] * 1.12, x.mean(2, keepdims=True) * np.array([2.1, 1.45, .55]) + np.array([.10, .06, .0]), x)
    if who in COPS: x = x.mean(2, keepdims=True) * np.array([.24, .30, .47])      # azul marino, parejo de camisa y pantalón
    if who == "antrero": x = x * np.array([.72, .80, 1.1])
    if ao is not None: x = x * (.35 + .65 * np.asarray(ao).astype(float)[..., None] / 255)
    Image.fromarray((x.clip(0, 1) * 255).astype("uint8")).resize((N, N), Image.LANCZOS).save(f"{TEX}/{ropa_de(who)}_ropa.png")
    Image.open(cd + "_normal.png").convert("RGB").resize((N // 2, N // 2), Image.LANCZOS).save(f"{TEX}/{ropa_de(who)}_ropa_n.png")

def paint_hair(who, p):
    # pelo a la izquierda, ceja y pestaña a la derecha
    h = Image.new("RGBA", (AW(who), 512), (14, 10, 9, 0)); hd = f"{D}/hair/{p['hair']}/"; f = [x for x in os.listdir(hd) if x.endswith("diffuse.png")][0]
    for im2, box in ((Image.open(hd + f), (0, 0, 512, 512)), (Image.open(f"{D}/eyebrows/eyebrow{p['brow']:03d}/eyebrow{p['brow']:03d}.png"), (512, 0, 768, 256)), (Image.open(f"{D}/eyelashes/eyelashes01/eyelashes01.png"), (512, 256, 768, 512))):
        y = np.asarray(im2.convert("RGBA").resize((box[2] - box[0], box[3] - box[1]), Image.LANCZOS)).astype(float); lum = y[..., :3].mean(2, keepdims=True); grey = .30 if who in ("taxista",) else 0
        col = lum / max(1, np.percentile(lum[y[..., 3] > 128], 95)) * np.array([78, 58, 47]) * (1 + grey) + grey * 40
        h.paste(Image.fromarray(np.concatenate([col, y[..., 3:]], 2).clip(0, 255).astype("uint8"), "RGBA"), box[:2])
    d = ImageDraw.Draw(h); [d.rectangle((512 + 16 * i, 0, 527 + 16 * i, 15), fill=c) for i, c in enumerate(((22, 20, 22, 255), (206, 160, 74, 255), (30, 23, 20, 255)))]      # pasta de lentes, oro y bigote
    if who in ("taxista", "poli"):          # pelitos del bigote, con la orilla de abajo dispareja
        rng = np.random.default_rng(7); w, hh = 128, 40; base = np.array((74, 66, 62) if who == "taxista" else (36, 27, 23), float); st = np.repeat(rng.uniform(.55, 1.5, (1, w)), hh, 0) * rng.uniform(.85, 1.15, (hh, w)); a = np.where(np.arange(hh)[:, None] < hh - rng.integers(0, 9, w)[None], 255, 0)
        h.paste(Image.fromarray(np.dstack([(base * st[..., None]).clip(0, 255), a]).astype("uint8"), "RGBA"), (564, 2))
    if who in COPS: uniform(h)
    h.save(f"{TEX}/{who}_pelo.png")
def ropa_de(who): return "poli" if who in COPS else who       # el uniforme es el mismo: una sola textura
def AW(who): return 1280 if who in COPS else 768      # a los polis se les agrega gorra y chaleco en el mismo lienzo: ni un dibujo más
FRONT, BACK, CAP = (768, 0, 1024, 256), (1024, 0, 1280, 256), (768, 256, 1024, 512)
def uniform(h):
    """Chaleco y gorra genéricos: dicen POLICÍA y traen una estrella; no copian el escudo de nadie."""
    d = ImageDraw.Draw(h); rng = np.random.default_rng(3); font = lambda s: ImageFont.truetype(f"{ROOT}/assets/fonts/{FONT}", s)
    d.rectangle((768, 0, 1280, 512), fill=(17, 19, 25, 255)); d.rectangle(CAP, fill=(19, 25, 42, 255))
    def star(cx, cy, r, col): d.polygon([(cx + r * (1 if i % 2 == 0 else .45) * math.sin(math.pi * i / 5), cy - r * (1 if i % 2 == 0 else .45) * math.cos(math.pi * i / 5)) for i in range(10)], fill=col)
    for (x, y, _, _), size in ((FRONT, 38), (BACK, 52)):
        cx = x + 128
        for k in range(5): d.line((x + 20, y + 118 + k * 26, x + 236, y + 118 + k * 26), fill=(32, 35, 44, 255), width=7)      # cintas del chaleco
        d.rectangle((cx - 100, y + 44, cx + 100, y + 104), fill=(12, 13, 18, 255)); d.text((cx, y + 74), "POLICÍA", font=font(size), fill=(226, 228, 232, 255), anchor="mm")
    x, y = FRONT[:2]; d.line((x + 128, y, x + 128, y + 42), fill=(40, 43, 52, 255), width=5)
    for bx in (34, 170): d.rounded_rectangle((x + bx, y + 158, x + bx + 54, y + 226), 6, fill=(25, 28, 36, 255), outline=(44, 48, 58, 255), width=3)
    cx, cy = CAP[0] + 128, CAP[1] + 122; d.ellipse((cx - 25, cy - 25, cx + 25, cy + 25), fill=(168, 138, 62, 255)); star(cx, cy, 21, (236, 214, 150, 255))
    a = np.asarray(h).astype(float).copy(); a[:, 768:, :3] *= rng.uniform(.86, 1.12, (512, 512, 1)); h.paste(Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA"))
HB, BB, LB = (0, 0, 512, 512), (512, 0, 768, 256), (512, 256, 768, 512)
def hair_uv(r, u, w=768): return [((r[0] + x * (r[2] - r[0])) / w, 1 - (r[1] + (1 - y) * (r[3] - r[1])) / 512) for x, y in u]

# ------------------------------------------------------------------ persona
def build(who):
    p = WHO[who]; bpy.ops.wm.read_factory_settings(use_empty=True); paint_hair(who, p)
    if who != "taquero": paint_cloth(who, p)
    v = shape(who, p); names, W = bone_weights(); parts = []
    joint = lambda n: B(v[RIG["joints"][n]].mean(0))
    skinp, ropa, pelo = f"M_gente_{who}_piel", f"M_gente_{ropa_de(who)}_ropa", f"M_gente_{who}_pelo"
    dele = set(); floor = 1e9
    def wear(kind, name, mat, uvf, off=0.0, cut=None):
        nonlocal floor
        base = f"{D}/{kind}/{name}/"; f = [x for x in os.listdir(base) if x.endswith(".mhclo")][0]; co, ix, w, dl = mhclo(base + f, v); z = np.load([base + x for x in os.listdir(base) if x.endswith(".npz")][0])
        dele.update(dl); F, U = polys(z); ww = (W[ix] * w[..., None]).sum(1).clip(0, None); ww /= np.maximum(ww.sum(1, keepdims=True), 1e-6); c = B(co); floor = min(floor, c[:, 2].min())
        o = mesh(name, c, F, [uvf(u) for u in U], mat, ww, names); parts.append(o); return o
    if who == "taquero": cloth, skins = ropero(v, W, names, p, parts); dele.update(set.intersection(*skins.values()))
    else: cloth = wear("clothes", p["cloth"], ropa, lambda u: u)
    before = set(dele)
    if p["shoe"]: wear("clothes", p["shoe"], skinp, lambda u: into(SHOE, u))
    if who == "taquero":
        dele_shoe = dele - before; tenis = parts[-1]; tenis.name = "Zapatos_tenis"; low = floor; vestir = wear("clothes", DRESS_SHOE, skinp, lambda u: into(SHOE2, u)); vestir.name = "Zapatos_vestir"; tenis["aparte"] = vestir["aparte"] = True
        vestir.data.transform(Matrix.Translation((0, 0, low - min(q.co.z for q in vestir.data.vertices)))); floor = low
    keep_head = set(dele); hair = wear("hair", p["hair"], pelo, lambda u: hair_uv(HB, u, AW(who))); dele = keep_head
    brows = wear("eyebrows", f"eyebrow{p['brow']:03d}", pelo, lambda u: hair_uv(BB, u, AW(who))); lash = wear("eyelashes", "eyelashes01", pelo, lambda u: hair_uv(LB, u, AW(who))); paint_skin(who, p, v, hair, brows, lash); wear("eyes", "low-poly", skinp, lambda u: into(EYE, u)); dele = keep_head
    # cuerpo sin lo que tapa la ropa
    F, U = [], []; edge = set()
    if who == "taquero":                    # cada camisa enseña distinto: lo que no comparten va en mallas aparte
        own = {k: {n for n, (f, g) in enumerate(zip(BASE["fvert"], BASE["group"])) if g == 0 and not any(int(i) in d | dele_shoe for i in f)} for k, d in skins.items()}; common = set.intersection(*own.values())
        for k, l in own.items():
            E = [[int(i) for i in BASE["fvert"][n]] for n in sorted(l - common)]; edge |= {i for f in E for i in f}; ix = sorted({i for f in E for i in f}); at = {i: q for q, i in enumerate(ix)}
            if E: o = mesh(f"Piel_{k}", B(v)[ix], [[at[i] for i in f] for f in E], [remap([BASE["texco"][i] for i in BASE["fuvs"][n]], abs(np.mean([v[int(i)][0] for i in BASE["fvert"][n]])) > 1.4) for n in sorted(l - common)], skinp, W[ix], names); parts.append(o); o["aparte"] = True
    for n, (f, u, g) in enumerate(zip(BASE["fvert"], BASE["fuvs"], BASE["group"])):
        if g == 0 and (n in common if who == "taquero" else not any(int(i) in dele for i in f)): F.append([int(i) for i in f]); U.append(remap([BASE["texco"][i] for i in u], abs(np.mean([v[i][0] for i in f])) > 1.4))
    used = sorted({i for f in F for i in f}); inv = {i: k for k, i in enumerate(used)}; bv = B(v)
    body = mesh("Cuerpo", bv[used], [[inv[i] for i in f] for f in F], U, skinp, W[used], names); parts.append(body); floor = min(floor, bv[used][:, 2].min())
    hz = bv[used]; body.vertex_groups.new(name="gesto").add([i for i, q in enumerate(hz) if q[2] > hz[:, 2].max() - .27], 1.0, "REPLACE")      # sin aligerar: de lejos ya baja el detalle Godot, y una cara recortada se ve de palo
    for o in (brows, lash): o.vertex_groups.new(name="gesto").add(range(len(o.data.vertices)), 1.0, "REPLACE")
    if who == "taquero": extras_taquero(v, W, names, cloth, body, parts)
    adornos(who, v, names, body, pelo, parts)
    if who in COPS: extras_poli(v, W, names, cloth, hair, pelo, parts)
    if os.environ.get("SOLO_TELAS"): return      # para retocar colores sin rehacer la malla
    # esqueleto
    arm = bpy.data.objects.new("Esqueleto", bpy.data.armatures.new("Esqueleto")); bpy.context.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
    for n, d in RIG["bones"].items():
        e = arm.data.edit_bones.new(n); e.head = joint(d["head"]); e.tail = joint(d["tail"]); e.roll = d["roll"]
    for n, d in RIG["bones"].items():
        if d["parent"]: arm.data.edit_bones[n].parent = arm.data.edit_bones[d["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {}
    for o in parts: groups.setdefault(o.name if o.get("aparte") else o.data.materials[0].name, []).append(o)
    final = []
    for mat, l in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in l: 
            bpy.context.view_layer.objects.active = o
            for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
            o.select_set(True)
        bpy.context.view_layer.objects.active = l[0]
        if len(l) > 1: bpy.ops.object.join()
        if not l[0].get("aparte"): l[0].name = {"piel": "Piel", "ropa": "Ropa", "pelo": "Pelo", "mandil": "Mandil"}.get(mat.split("_")[-1], mat)
        final.append(l[0])
    skin = [[int(i) for i in f] for f, g in zip(BASE["fvert"], BASE["group"]) if g == 0 and bv[int(f[0])][2] > bv[used][:, 2].max() - .30]; tris = [(f[0], f[i], f[i + 1]) for f in skin for i in range(1, len(f) - 1) if len({f[0], f[i], f[i + 1]}) == 3]; tree = BVHTree.FromPolygons([tuple(c) for c in bv], tris)
    for o in final: caras.gestos(o, tree, tris, bv, {k: B(gesture(p, u)) for k, u in caras.GESTOS.items()})
    if who == "taquero": final.append(machete(arm))
    else: final += [taco(arm), billete(arm)]
    for o in final: o.data.transform(Matrix.Translation((0, 0, -floor)), shape_keys=True); o.parent = arm; o.modifiers.new("a", "ARMATURE").object = arm
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
    for e in arm.data.edit_bones: e.head.z -= floor; e.tail.z -= floor
    # translate dos veces no: los hijos conectados comparten extremo, por eso no se conectan
    bpy.ops.object.mode_set(mode="OBJECT")
    mouth = Vector(B(v[[RIG["joints"]["head____head"][0]]].mean(0))); lips = lip_point(v, floor)
    animate(who, arm, lips)
    print("PERSONA", who, "gestos", [len(o.data.shape_keys.key_blocks) - 1 for o in final if o.data.shape_keys], "alto %.2f" % (bv[used][:, 2].max() - floor), {o.name: sum(len(q.vertices) - 2 for q in o.data.polygons) for o in final})
    bpy.ops.export_scene.gltf(filepath=f"{MOD}/gente_{who}.glb", export_format="GLB", export_yup=True, export_image_format="NONE", export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=False, export_optimize_animation_size=True, export_def_bones=False, export_materials="EXPORT", export_tangents=False, export_apply=False)

class Front:
    """Varias prendas a la vez: el rayo pega en la que quede más afuera, para que el mandil les venga a todas."""
    def __init__(self, trees): self.trees = trees
    def ray_cast(self, at, d):
        h = [q for q in (t.ray_cast(at, d) for t in self.trees) if q[0] is not None]; return min(h, key=lambda q: q[3]) if h else (None, None, None, None)

def lip_point(v, floor):
    """Donde se juntan los labios, al frente de la cara."""
    b = B(v[:13380]); ix = TG["targets/mouth/mouth-scale-vert-decr.index"]; w = np.linalg.norm(TG["targets/mouth/mouth-scale-vert-decr.vector"].astype(float), axis=1); k = ix < 13380; z = (b[ix[k]][:, 2] * w[k]).sum() / w[k].sum()
    h = b[(np.abs(b[:, 0]) < .012) & (np.abs(b[:, 2] - z) < .008)]; return Vector((0, h[:, 1].min(), z - floor))

def nearest(co, v, W):
    b = B(v[:13380]); ix = np.array([((b - c) ** 2).sum(1).argmin() for c in co]); return W[ix]

# ------------------------------------------------------------------ la ropa del taquero (telas y sombreros en atuendos.py)
CUTS = {"playera": "male_casualsuit06", "larga": "male_casualsuit03", "saco": "male_elegantsuit01"}
def islands(F, n):
    """A qué pedazo suelto pertenece cada vértice."""
    r = list(range(n))
    def root(i):
        while r[i] != i: r[i] = r[r[i]]; i = r[i]
        return i
    for f in F:
        for i in f[1:]: r[root(i)] = root(f[0])
    return np.array([root(i) for i in range(n)])

def ropero(v, W, names, p, parts):
    """Tres cortes de camisa y un pantalón, cada uno en su malla: view/person.gd prende los que trae puestos."""
    top = B(v[:13380])[:, 2].max(); skins, shirts = {}, []; grey = lambda im: np.asarray(im.convert("L")).astype(float) / 255
    def piece(name, faces, c, U, ww, uvf):
        used = sorted({i for f in faces for i in f[0]}); inv = {i: k for k, i in enumerate(used)}; F, V = [[inv[i] for i in f] for f, _ in faces], [[uvf(u) for u in q] for _, q in faces]
        o = mesh(name, c[used], F, V, "M_atuendo", ww[used], names); o["aparte"] = True; parts.append(o); return o, c[used], F, V
    for cut, suit in CUTS.items():
        base = f"{D}/clothes/{suit}/{suit}"; co, ix, w, dl = mhclo(base + ".mhclo", v); skins[cut] = set(dl); F, U = polys(np.load(base + ".npz")); c = B(co); ww = (W[ix] * w[..., None]).sum(1).clip(0, None); ww /= np.maximum(ww.sum(1, keepdims=True), 1e-6)
        isl = islands(F, len(c)); low = {k: c[isl == k][:, 2].min() for k in set(isl)}; high = {k: c[isl == k][:, 2].max() for k in set(isl)}; up = [(f, u) for f, u in zip(F, U) if low[isl[f[0]]] > top - 1.15]; legs = [(f, u) for f, u in zip(F, U) if low[isl[f[0]]] <= top - 1.15 and high[isl[f[0]]] > top - 1.0]
        im = Image.open(base + "_diffuse.png").convert("RGB"); nm, ao = (Image.open(base + x) if os.path.exists(base + x) else None for x in ("_normal.png", "_ao.png")); S_ = im.width
        if cut == "playera":
            k = .425; o, c1, F1, V1 = piece("Camisa_playera", up, c, U, ww, lambda u: (u[0], 1 - (1 - u[1]) / k)); t = atuendos.camisa(c1, F1, V1, 1024, 512, top); box = (0, 0, S_, int(S_ * k)); shirts.append(o)
            atuendos.pintar_playera(t, None, grey(ao.crop([int(q * ao.width / S_) for q in box]).resize((1024, 512))), top); nm.convert("RGB").crop([int(q * nm.width / S_) for q in box]).resize((512, 256), Image.LANCZOS).save(f"{TEX}/ropa_playera_n.png")
            kx, ky = .765, .425; o, c2, F2, V2 = piece("Pantalon", legs, c, U, ww, lambda u: (u[0] / kx, 1 - ((1 - u[1]) - ky) / (1 - ky))); shirts.append(o); box = (0, int(S_ * ky), int(S_ * kx), S_); t = atuendos.pantalon(c2, F2, V2, 1024, 1024)
            atuendos.pintar_pantalon(t, np.asarray(im.crop(box).resize((1024, 1024), Image.LANCZOS)).astype(float) / 255, grey(ao.crop([int(q * ao.width / S_) for q in box]).resize((1024, 1024))), None); nm.convert("RGB").crop([int(q * nm.width / S_) for q in box]).resize((512, 512), Image.LANCZOS).save(f"{TEX}/ropa_pantalon_n.png")
        elif cut == "larga":
            o, c1, F1, V1 = piece("Camisa_larga", up, c, U, ww, tuple); shirts.append(o); atuendos.pintar_larga(atuendos.camisa(c1, F1, V1, 1024, 1024, top), None, grey(ao.resize((1024, 1024))), top); nm.convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{TEX}/ropa_larga_n.png")
        else:
            o, c1, F1, V1 = piece("Camisa_saco", up, c, U, ww, tuple); t = atuendos.camisa(c1, F1, V1, 1024, 1024, top); shirts.append(o); x = np.asarray(im.resize((1024, 1024), Image.LANCZOS)).astype(float) / 255; Y, X = np.mgrid[0:1024, 0:1024]
            parts_ = islands(F1, len(c1)); tie = Image.new("L", (1024, 1024), 0); d = ImageDraw.Draw(tie); white = x.min(2) > .45      # la camisa de abajo: los pedazos que casi todos son blancos
            for q in set(parts_):
                m = Image.new("L", (1024, 1024), 0); e = ImageDraw.Draw(m)
                for f, u in zip(F1, V1):
                    if parts_[f[0]] == q: e.polygon([(a * 1024, (1 - b) * 1024) for a, b in u], fill=255)
                k = np.asarray(m) > 0
                b_ = m.getbbox()
                if white[k].mean() > .10 or (b_ and b_[0] > 330 and b_[2] < 530 and b_[3] < 235): tie.paste(255, (0, 0), m)      # y la corbata
            tie = np.asarray(tie.filter(ImageFilter.MaxFilter(5))) > 0; lum = x.mean(2); folds = np.where(white | tie, np.where(white, np.clip(lum * 1.1, .75, 1), .92), np.clip(lum / np.median(lum[t.M]), .55, 1.6)); atuendos.pintar_saco(t, folds, top, white, tie)
            tr = BVHTree.FromPolygons([tuple(q) for q in c1], F1); z = top - .322; hit = tr.ray_cast(Vector((0, -1, z)), Vector((0, 1, 0)))[0]; bc, bF, bU = atuendos.bow((0, (hit.y if hit else -.1) + .004), z)
            WB = np.zeros((len(bc), len(names))); WB[:, names.index("spine_03")] = 1; b = mesh("Moño", bc, bF, bU, "M_atuendo", WB, names); m = b.modifiers.new("s", "SOLIDIFY"); m.thickness = .003; bpy.context.view_layer.objects.active = b; bpy.ops.object.modifier_apply(modifier="s")
            bpy.ops.object.select_all(action="DESELECT"); b.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.join(); o.name = "Camisa_saco"
    atuendos.mandiles(); return shirts, skins

def extras_taquero(v, W, names, shirts, body, parts):
    dg = bpy.context.evaluated_depsgraph_get(); fits = [BVHTree.FromObject(o, dg) for o in shirts]; tr = Front(fits); fb = BVHTree.FromObject(body, dg); top = B(v[:13380])[:, 2].max()
    uvw = lambda rect, F, co, fx: [[fx(co[i]) for i in f] for f in F]
    # Mandil: rejilla que se recarga en la panza y de ahí cuelga
    rows = []; R, C = 34, 25; shoulder = top - .335; hem = top - 1.02
    for r in range(R):
        z = shoulder + (hem - shoulder) * r / (R - 1); k = min(1, max(0, (shoulder - .14 - z) / .20)); half = .115 + (.195 - .115) * (k * k * (3 - 2 * k)); row = []
        for c in range(C):
            x = half * (2 * c / (C - 1) - 1); hit = tr.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0]; row.append(Vector((x, (hit.y if hit else .05) - .016, z)))
        rows.append(row)
    for r in range(1, R):
        for c in range(C): rows[r][c].y = min(rows[r][c].y, rows[r - 1][c].y + .010)
    for _ in range(6):
        ys = [[q.y for q in row] for row in rows]
        for r in range(R):
            for c in range(C): s = [ys[a][b] for a, b in ((r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)) if 0 <= a < R and 0 <= b < C]; rows[r][c].y = min(ys[r][c], .5 * ys[r][c] + .5 * sum(s) / len(s))
    for r in range(R):
        for c in range(C): rows[r][c].y -= .006 * math.sin(c * 1.35 + .4) * max(0, (r - 14) / R)
    co = [tuple(q) for row in rows for q in row]; F = [[r * C + c, (r + 1) * C + c, (r + 1) * C + c + 1, r * C + c + 1] for r in range(R - 1) for c in range(C - 1)]
    # bolsa del frente
    n0 = len(co); pr, pc = range(15, 24), range(7, 18); mw, mh = atuendos.MW, atuendos.MH; px = lambda i: ((i % C) / (C - 1) * mw, (i // C) / (R - 1) * atuendos.STRAP) if i < n0 else (atuendos.POCKET[0] + (i - n0) % len(pc) / (len(pc) - 1) * (atuendos.POCKET[2] - atuendos.POCKET[0]), atuendos.POCKET[1] + (i - n0) // len(pc) / (len(pr) - 1) * (atuendos.POCKET[3] - atuendos.POCKET[1])); strap = lambda i: (mw * (.02 + .08 * (i // 2)), atuendos.STRAP + 6 + (i % 2) * (mh - atuendos.STRAP - 12))
    for r in pr:
        for c in pc: q = rows[r][c]; co.append((q.x, q.y - .007, q.z))
    w = len(pc); F += [[n0 + a * w + b, n0 + (a + 1) * w + b, n0 + (a + 1) * w + b + 1, n0 + a * w + b + 1] for a in range(len(pr) - 1) for b in range(w - 1)]
    o = mesh("Mandil", co, F, [[(px(i)[0] / mw, 1 - px(i)[1] / mh) for i in f] for f in F], "M_mandil", nearest(co, v, W), names); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .003; parts.append(o)
    # tirantes al cuello y cinta a la cintura
    def ribbon(pts, wd, up):
        co, F = [], []
        for i, q in enumerate(pts): u = Vector(up(q)); co += [tuple(q - u * wd), tuple(q + u * wd)]
        for i in range(len(pts) - 1): F.append([2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2])
        o = mesh("Cinta", co, F, [[(strap(i)[0] / mw, 1 - strap(i)[1] / mh) for i in f] for f in F], "M_mandil", nearest(co, v, W), names); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .003; m.offset = 0; parts.append(o)
    for s in (-1, 1):
        a = rows[0][0 if s < 0 else C - 1] + Vector((.012 * -s, -.002, -.01)); pts = []
        for i in range(13):
            t = i / 12; x = a.x + (s * .062 - a.x) * t; yy = a.y + t * (.055 - a.y); hit = tr.ray_cast(Vector((x, yy, top)), Vector((0, 0, -1)))[0]; hf = tr.ray_cast(Vector((x, -1, a.z + .16 * t)), Vector((0, 1, 0)))[0]
            pts.append(Vector((x, min(yy, hf.y - .006) if hf and t < .55 else yy, (hit.z + .009) if hit and t >= .55 else a.z + .16 * t)))
        ribbon(pts, .010, lambda q: (1, 0, 0))
    head = gorra(v, names, "M_atuendo", None, parts, .100); parts[-1].name = "Cabeza_gorra"; parts[-1]["aparte"] = True; bands = {}
    for kind in atuendos.HATS:
        co, F, U, bands[kind] = atuendos.hat(kind, head); WH = np.zeros((len(co), len(names))); WH[:, names.index("head")] = 1; o = mesh(f"Cabeza_{kind}", co, F, atuendos.hat_uv(U), "M_atuendo", WH, names); o["aparte"] = True; parts.append(o)
        if kind != "cofia": m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .003; m.offset = 0
    atuendos.sombreros(bands); atuendos.cachucha(); bigote(v, names, fb, parts)

def gorra(v, names, mat, uv, parts, vis=.072, low=.070, tilt=.016, dome=.62):
    """Casquete ajustado a la cabeza y visera curva. Sin `uv`, la tela es la de atuendos.cachucha()."""
    top = B(v[:13380])[:, 2].max(); hb = B(v[:13380]); hd = hb[hb[:, 2] > top - (.115 if uv is None else low + .012)]; cx, cy = 0, (hd[:, 1].min() + hd[:, 1].max()) / 2; rx, ry = np.abs(hd[:, 0]).max() + .010, (hd[:, 1].max() - hd[:, 1].min()) / 2 + .012; z0 = top - low; co, F = [], []
    P, Q = 28, 9
    for q in range(Q):
        a = q / (Q - 1) * math.pi / 2; k = math.cos(a) ** dome if q < Q - 1 else .02
        for i in range(P): t = 2 * math.pi * i / P; co.append((cx + rx * k * math.cos(t), cy + ry * k * math.sin(t), z0 + tilt * math.sin(t) * (1 - q / Q) + (low + .012) * math.sin(a)))
    F = [[q * P + i, q * P + (i + 1) % P, (q + 1) * P + (i + 1) % P, (q + 1) * P + i] for q in range(Q - 1) for i in range(P)]
    n0 = len(co); K, J = 17, 5
    for j in range(J):
        for i in range(K): t = -math.pi / 2 + (i / (K - 1) - .5) * 2.1; u = j / (J - 1); g = math.cos((i / (K - 1) - .5) * math.pi) ** .6; co.append((cx + rx * math.cos(t) * (1 + .04 * u), cy + ry * math.sin(t) - vis * u * g, z0 + tilt * math.sin(t) + .004 - .020 * u * g - .012 * u * abs(math.cos(t)) ** 2))
    F += [[n0 + j * K + i, n0 + (j + 1) * K + i, n0 + (j + 1) * K + i + 1, n0 + j * K + i + 1] for j in range(J - 1) for i in range(K - 1)]
    WH = np.zeros((len(co), len(names))); WH[:, names.index("head")] = 1
    def flat(f):            # la vuelta a la cabeza a lo ancho; la visera, en la franja de abajo
        if f[0] >= n0: return [(.1 + .8 * ((i - n0) % K) / (K - 1), .02 + .26 * (1 - (i - n0) // K / (J - 1))) for i in f]
        last = any(i % P == P - 1 for i in f); return [((i % P or (P if last else 0)) / P, .32 + .66 * (i // P) / (Q - 1)) for i in f]
    o = mesh("Gorra", co, F, [flat(f) if uv is None else [uv(co[i]) for i in f] for f in F], mat, WH, names); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .0025; parts.append(o)
    return cx, cy, rx, ry, z0

def extras_poli(v, W, names, cloth, hair, mat, parts):
    """Gorra, chaleco sobre la camisa y cola de caballo que no atraviesa la gorra."""
    top = B(v[:13380])[:, 2].max(); at = lambda r, a, b: ((r[0] + a * (r[2] - r[0])) / 1280, 1 - (r[1] + b * (r[3] - r[1])) / 512)
    cx, cy, rx, ry, z0 = gorra(v, names, mat, lambda c: at(CAP, min(.98, max(.02, .5 + c[0] * 5.4)), min(.98, max(.02, .476 + (top - .014 - c[2]) * 5.4))), parts, .058, .058, -.012, .74)
    for q in hair.data.vertices:
        c = q.co; k = max(0, min(1, (c.z - z0 + .012) / .012)); d = math.hypot((c.x - cx) / rx, (c.y - cy) / ry); h = max(0, (c.z - z0) / .070)
        lim = .90 * math.sqrt(max(.0, 1 - min(1, h) ** 2)); f = min(1, lim / d) if d > 1e-6 else 1
        c.x += (cx + (c.x - cx) * f - c.x) * k; c.y += (cy + (c.y - cy) * f - c.y) * k; c.z = min(c.z, z0 + .058) if k > 0 else c.z
    me = cloth.data; me.update(); torso = [names.index(n) for n in names if n.startswith(("spine", "clavicle", "neck", "pelvis"))]
    gn = {g.index: names.index(g.name) for g in cloth.vertex_groups}; share = [sum(g.weight for g in q.groups if gn[g.group] in torso) for q in me.vertices]
    lo, hi = top - .72, top - .285; ok = lambda i: share[i] > .55 and lo < me.vertices[i].co.z < hi and abs(me.vertices[i].co.x) < .185
    F = [list(p.vertices) for p in me.polygons if all(ok(i) for i in p.vertices)]; used = sorted({i for f in F for i in f}); inv = {i: k for k, i in enumerate(used)}
    nr = [me.vertices[i].normal.copy() for i in used]; co = [me.vertices[i].co + n * .013 for i, n in zip(used, nr)]
    edges = {}                                          # orilla pareja, como costura y no como tijeretazo
    for f in F:
        for a, b in zip(f, f[1:] + f[:1]): k = (min(a, b), max(a, b)); edges[k] = edges.get(k, 0) + 1
    rim = {}
    for (a, b), n in edges.items():
        if n == 1: rim.setdefault(inv[a], []).append(inv[b]); rim.setdefault(inv[b], []).append(inv[a])
    for _ in range(14): new = {i: co[i] * .4 + sum((co[j] for j in q), Vector()) * (.6 / len(q)) for i, q in rim.items()}; [co.__setitem__(i, q) for i, q in new.items()]
    co = [tuple(q) for q in co]; xs = max(abs(c[0]) for c in co); zs = [c[2] for c in co]
    def uvf(f):
        r = FRONT if sum(nr[i].y for i in f) < 0 else BACK; s = 1 if r is FRONT else -1
        return [at(r, .5 + s * .47 * co[i][0] / xs, .03 + .94 * (max(zs) - co[i][2]) / (max(zs) - min(zs))) for i in f]
    F = [[inv[i] for i in f] for f in F]; WC = np.zeros((len(co), len(names)))
    for k, i in enumerate(used):
        for g in me.vertices[i].groups: WC[k, gn[g.group]] = g.weight
    o = mesh("Chaleco", co, F, [uvf(f) for f in F], mat, WC, names); d = o.modifiers.new("d", "DECIMATE"); d.ratio = .30; m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .010; m.offset = -1; m.use_rim_only = True; parts.append(o)
    # La camisa que tapa el chaleco no se ve: fuera. Y al resto le sobran polígonos.
    edge = [me.vertices[used[i]].co.copy() for i in rim]; deep = {i for i in used if min((me.vertices[i].co - q).length for q in edge) > .045}
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(q.index in deep for q in f.verts)], context="FACES"); bm.to_mesh(me); bm.free()
    cloth.modifiers.new("d", "DECIMATE").ratio = .5

def bigote(v, names, fb, parts, mat="M_bigote", spot=None, wide=1.0):
    """Bigote pegado al labio. Con `spot`, el color sale de ese punto del lienzo del pelo."""
    lp = lip_point(v, 0); co, F = [], []; K, J = 21, 6
    for j in range(J):
        for i in range(K):
            u = 2 * i / (K - 1) - 1; zz = lp.z + .0150 - .010 * u * u + (.0062 * (1 - abs(u) ** 2.4) + .001) * (1 - 2 * j / (J - 1)); x = .030 * wide * u; h = fb.ray_cast(Vector((x, -1, zz)), Vector((0, 1, 0)))[0]
            co.append((x, (h.y if h else lp.y) - (.0058 if spot else .0045) * math.sin(math.pi * (j + .15) / (J - .7)) * (1 - .5 * u * u) - .0004 * ((i * 7 + j * 3) % 4), zz))
    F = [[j * K + i, (j + 1) * K + i, (j + 1) * K + i + 1, j * K + i + 1] for j in range(J - 1) for i in range(K - 1)]; WH = np.zeros((len(co), len(names))); WH[:, names.index("head")] = 1
    parts.append(mesh("Bigote", co, F, [[spot((i % K) / (K - 1), (i // K) / (J - 1)) if spot else (co[i][0] * 8, co[i][2] * 8) for i in f] for f in F], mat, WH, names))

def adornos(who, v, names, body, mat, parts):
    """Lentes, aretes y bigotes: van en la malla del pelo, no cuestan ni un dibujo."""
    fb = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get()); b = B(v); spot = lambda i: [(520 + 16 * i) / AW(who), 1 - 8 / 512]
    def put(name, co, F, i): WH = np.zeros((len(co), len(names))); WH[:, names.index("head")] = 1; parts.append(mesh(name, co, F, [[spot(i)] * len(f) for f in F], mat, WH, names))
    lp = lip_point(v, 0); K = 13; row = []        # los dientes de arriba: una tirita curva detrás del labio
    for i in range(K): x = .021 * (2 * i / (K - 1) - 1); h = [fb.ray_cast(Vector((x, -1, lp.z + z)), Vector((0, 1, 0)))[0] for z in (-.006, .006)]; row.append((x, max([q.y for q in h if q] or [lp.y]) + .0065))
    co = [(x, y + .001 * j, lp.z + (.009, -.0015)[j]) for j in (0, 1) for x, y in row]; WH = np.zeros((len(co), len(names))); WH[:, names.index("head")] = 1
    F = [[i, K + i, K + i + 1, i + 1] for i in range(K - 1)]; parts.append(mesh("Dientes", co, F, [into(TEETH, [((i % K) / (K - 1), 1 - i // K) for i in f]) for f in F], body.data.materials[0].name, WH, names))
    ear = b[TG["targets/ears/l-ear-scale-incr.index"]]; ear = ear[ear[:, 0] * np.sign(ear[:, 0].mean()) > 0]; ear[:, 0] = np.abs(ear[:, 0]); i, d = TG["targets/ears/l-ear-lobe-incr.index"], np.linalg.norm(TG["targets/ears/l-ear-lobe-incr.vector"].astype(float), axis=1); lobe = b[i[d.argmax()]]; lx = abs(lobe[0])
    if who == "godin":
        front = lambda x, z: (lambda h: h.y if h else -.1)(fb.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0])
        for k, (co, F) in enumerate(caras.lentes(eye_points(v), front, (np.percentile(ear[:, 0], 30), ear[:, 1].mean(), np.percentile(ear[:, 2], 82)))): put(f"Lentes{k}", co, F, 0)
    if who in ("antrera", "vecina"):
        R, w = (.015, .0012) if who == "antrera" else (.0045, .0021)
        for s in (-1, 1): put("Arete", *caras.tubo([(s * (lx + .002), lobe[1] + R * math.sin(t), lobe[2] - R * .8 + R * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 17)[:-1]], w, 5, True), 1)
    if who in ("taxista", "poli"): bigote(v, names, fb, parts, mat, lambda a, b: ((564 + 2 + 124 * a) / AW(who), 1 - (2 + 38 * b) / 512), 1.0 if who == "taxista" else .72)

# ------------------------------------------------------------------ lo que traen en la mano
def hand_frame(arm, s):
    b = arm.data.bones; h = b[f"hand_{s}"]; d = (b[f"middle_01_{s}"].head_local - h.head_local).normalized(); ac = (b[f"pinky_01_{s}"].head_local - b[f"index_01_{s}"].head_local).normalized(); n = d.cross(ac).normalized()
    if (b[f"thumb_03_{s}"].tail_local - h.head_local).dot(n) < 0: n = -n                 # el pulgar cae hacia la palma
    return h.head_local.copy(), d, n
def rigid(name, co, F, U, mat, arm, bone): 
    names = [b.name for b in arm.data.bones]; W = np.zeros((len(co), len(names))); W[:, names.index(bone)] = 1; return mesh(name, co, F, U, mat, W, names)

def taco(arm):
    """Taco doblado en la mano derecha, con su carne asomada."""
    o, d, n = hand_frame(arm, "r"); side = d.cross(n).normalized(); c = o + d * .118 + n * .040; co, F = [], []; K, J = 19, 9
    for j in range(J):
        for i in range(K):
            a = (i / (K - 1) - .5) * 2; u = (j / (J - 1) - .5) * 2; L = .058 * math.sqrt(max(0, 1 - (a * .96) ** 2)); ang = a * 1.25; q = Vector((math.sin(ang) * .024, 0, .040 * (abs(a) ** 1.3) - .014)); co.append(tuple(c + side * 0 + d * (L * u) + side * q.x + n * (-q.z + .008)))
    F = [[j * K + i, j * K + i + 1, (j + 1) * K + i + 1, (j + 1) * K + i] for j in range(J - 1) for i in range(K - 1)]
    t = rigid("Taco", co, F, [[((i % K) / (K - 1) * .9 + .05, (i // K) / (J - 1) * .9 + .05) for i in f] for f in F], "M_taco", arm, "hand_r"); m = t.modifiers.new("s", "SOLIDIFY"); m.thickness = .003
    bpy.context.view_layer.objects.active = t; bpy.ops.object.modifier_apply(modifier="s"); rng = np.random.default_rng(4); bm = bmesh.new()
    for k in range(46):
        r = .0042 + .0035 * rng.random(); q = c + d * float(rng.uniform(-.046, .046)) + side * float(rng.uniform(-.013, .013)) + n * float(rng.uniform(-.026, -.006)); g = bmesh.ops.create_cube(bm, size=2 * r); bmesh.ops.transform(bm, matrix=Matrix.Translation(q) @ Matrix.Rotation(float(rng.uniform(0, 6)), 4, Vector(rng.normal(size=3))) @ Matrix.Diagonal((1.3, .8, .7, 1)), verts=g["verts"])
    me = bpy.data.meshes.new("r"); bm.to_mesh(me); co = [tuple(x.co) for x in me.vertices]; F = [list(x.vertices) for x in me.polygons]; rl = rigid("Relleno", co, F, [[(.1 + .7 * (i % 7) / 7, .1 + .6 * (i % 5) / 5) for i in f] for f in F], "M_taco_carne", arm, "hand_r")
    for q in rl.data.polygons: q.use_smooth = False
    bpy.ops.object.select_all(action="DESELECT"); rl.select_set(True); t.select_set(True); bpy.context.view_layer.objects.active = t; bpy.ops.object.join(); return t

def billete(arm):
    """Billete entre los dedos, para pagar."""
    o, d, n = hand_frame(arm, "r"); side = d.cross(n).normalized(); c = o + d * .165 + n * .030; K = 7; co = []
    for i in range(K):
        a = i / (K - 1); 
        for b in (-1, 1): co.append(tuple(c + d * (.134 * (a - .35)) + side * (.033 * b) + n * (.010 * math.sin(a * 4) - .012 * a * a)))
    F = [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(K - 1)]
    return rigid("Billete", co, F, [[((j // 2) / (K - 1), j % 2) for j in f] for f in F], "M_billete", arm, "hand_r")

def machete(arm):
    """Hacha taquera: mango en el puño, filo hacia abajo."""
    o, d, n = hand_frame(arm, "r"); side = d.cross(n).normalized()
    if (arm.data.bones["thumb_01_r"].head_local - o).dot(side) < 0: side = -side
    c = o + d * .072 + n * .026; side, d = (side * .64 + d * .77), (d * .64 - side * .77); co, F = [], []; P = 10
    for i in range(7):
        z = -.055 + i * .026; r = .0135 + .002 * math.sin(i * 1.1)
        for k in range(P): a = 2 * math.pi * k / P; co.append(tuple(c + side * z + d * (r * 1.25 * math.cos(a)) + n * (r * math.sin(a))))
    F = [[i * P + k, i * P + (k + 1) % P, (i + 1) * P + (k + 1) % P, (i + 1) * P + k] for i in range(6) for k in range(P)]
    h = rigid("Mango", co, F, [[(co[i][0] * 6, co[i][2] * 6) for i in f] for f in F], "M_madera_mango", arm, "hand_r")
    prof = [(.095, -.018), (.105, -.030), (.30, -.034), (.335, -.018), (.345, .040), (.330, .078), (.10, .070), (.092, .020)]; co = [tuple(c + side * a + d * b + n * s) for s in (-.0016, .0016) for a, b in prof]; K = len(prof)
    F = [list(range(K)), [2 * K - 1 - i for i in range(K)]] + [[i, i + K, (i + 1) % K + K, (i + 1) % K] for i in range(K)]
    m = rigid("Hoja", co, F, [[(co[i][0] * 4, co[i][2] * 4) for i in f] for f in F], "M_machete", arm, "hand_r")
    for q in m.data.polygons: q.use_smooth = False
    bpy.ops.object.select_all(action="DESELECT"); m.select_set(True); h.select_set(True); bpy.context.view_layer.objects.active = h; bpy.ops.object.join(); h.name = "Machete"; return h

# ------------------------------------------------------------------ animación: IK de brazos, luego se hornea
def animate(who, arm, lips):
    for o in bpy.data.objects:
        for m in o.modifiers: m.show_viewport = False      # sin deformar mallas en cada cuadro es mucho más rápido
    pb = arm.pose.bones; rest = {b.name: b.bone.matrix_local.copy() for b in pb}; em = {}
    for s in "lr":
        for k in ("mano", "codo"): e = bpy.data.objects.new(k + s, None); bpy.context.collection.objects.link(e); em[k + s] = e
        c = pb[f"lowerarm_{s}"].constraints.new("IK"); c.target = em["mano" + s]; c.pole_target = em["codo" + s]; c.chain_count = 2; c.iterations = 80
        up, lo = pb[f"upperarm_{s}"].bone, pb[f"lowerarm_{s}"].bone; c.pole_angle = pole_angle(up, lo)
        c = pb[f"hand_{s}"].constraints.new("COPY_ROTATION"); c.target = em["mano" + s]
    fr = {s: hand_frame(arm, s) for s in "lr"}
    def hand(s, at, d, n, elbow):
        _, d0, n0 = fr[s]; d = Vector(d).normalized(); n = Vector(n); n = (n - d * n.dot(d)).normalized(); f = lambda a, b: Matrix((a, b, a.cross(b))).transposed(); n0 = (n0 - d0 * n0.dot(d0)).normalized()
        em["mano" + s].matrix_world = Matrix.Translation(at) @ ((f(d, n) @ f(d0, n0).inverted()) @ rest[f"hand_{s}"].to_3x3()).to_4x4(); em["codo" + s].location = Vector(elbow)
    def turn(b, ax, deg):
        r = rest[b].to_3x3().to_quaternion(); q = Quaternion(ax, math.radians(deg)); pb[b].rotation_mode = "QUATERNION"; pb[b].rotation_quaternion = (r.inverted() @ q @ r) @ pb[b].rotation_quaternion
    def curl(s, deg, thumb=20, spread=0):
        _, d0, n0 = fr[s]; ax = d0.cross(n0).normalized()
        for f in ("index", "middle", "ring", "pinky"):
            for k in (1, 2, 3): turn(f"{f}_0{k}_{s}", ax, deg * (.8 if k == 1 else 1.0))
        t0 = (rest[f"thumb_03_{s}"].translation - rest[f"thumb_02_{s}"].translation).normalized(); side = (rest[f"pinky_01_{s}"].translation - rest[f"index_01_{s}"].translation).normalized(); tx = t0.cross(side + n0 * .5).normalized()
        for k, q in ((1, .5), (2, .7), (3, .9)): turn(f"thumb_0{k}_{s}", tx, thumb * q)
    X, Z, Y = Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)); lerp = lambda a, b, t: Vector(a).lerp(Vector(b), t); ease = lambda t: t * t * (3 - 2 * t); si = math.sin; T2 = 2 * math.pi
    ph = {"godin": .1, "taxista": .35, "antrero": .6, "vecina": .8, "antrera": .45}.get(who, 0); slim = .92 if WHO[who]["sex"] == "female" else 1.0
    q_ = lambda s: -1 if s == "r" else 1
    leg0 = {s: [rest[f"{b}_{s}"].translation.copy() for b in ("thigh", "calf", "foot")] for s in "lr"}; FWD = Vector((0, -1, 0)); swag = {"antrera": 1.5, "vecina": 1.25, "antrero": 1.15, "taxista": .8}.get(who, 1.0)
    def aim(a, b, a0, b0): f = lambda u, w: (lambda x, y: Matrix((x, y, x.cross(y))).transposed())(u.normalized(), (w - u.normalized() * w.dot(u.normalized())).normalized()); return f(a, b) @ f(a0, b0).inverted()
    def hips(x=0, y=0, z=0): pb["pelvis"].location = rest["pelvis"].to_3x3().inverted() @ Vector((x, y, z))
    def leg(s, at, pitch=0, yaw=0):
        """Dos huesos con solución exacta: el tobillo va a `at` y la rodilla mira al frente."""
        H0, K0, A0 = leg0[s]; fw = Matrix.Rotation(math.radians(yaw), 3, "Z") @ FWD; a, b = (K0 - H0).length, (A0 - K0).length; H = pb[f"thigh_{s}"].matrix.translation.copy(); u = Vector(at) - H; L = min(u.length, (a + b) * .9985); u.normalize()
        k = (a * a - b * b + L * L) / (2 * L); pr = (fw - u * fw.dot(u)).normalized(); K = H + u * k + pr * math.sqrt(max(0, a * a - k * k)); E = H + u * L
        for bone, at_, m in ((f"thigh_{s}", H, aim(K - H, fw, K0 - H0, FWD)), (f"calf_{s}", K, aim(E - K, fw, A0 - K0, FWD)), (f"foot_{s}", E, Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(pitch), 3, "X"))):
            pb[bone].matrix = Matrix.Translation(at_) @ (m @ rest[bone].to_3x3()).to_4x4(); bpy.context.view_layer.update()
        if pitch > 0: turn(f"ball_{s}", X, -pitch * .85)
    def stand(w, sway=.026, tap=0):
        """Pies plantados; el peso pasa de una pierna a la otra (w de -1 a 1)."""
        hips(sway * w, .012, -.003 - .006 * abs(w)); turn("pelvis", Y, 2.6 * w * swag); turn("spine_01", Y, -2.2 * w * swag); bpy.context.view_layer.update()
        for s in "lr": g = leg0[s][2]; tp = tap if s == "r" else 0; leg(s, g + Vector((-g.x * .34, .030 if (s == "l") == (ph > .5) else -.040, .004 * tp)), -13 * tp, q_(s) * 9)
    soft = lambda x: math.tanh(2.4 * x) / math.tanh(2.4)
    def bar(s, t):          # mano descansando en la barra
        q = q_(s); return (q * (.150 + .02 * si(ph * 20)), -.262 + .004 * si(T2 * t + ph * 9), 1.112), (-q * .42, -.9, -.10), (0, 0, -1), (q * .52, .12, .85)
    def down(s, deg=0.0, bend=0.0):   # brazo colgando, `deg` hacia el frente
        q = q_(s); h = pb[f"upperarm_{s}"].matrix.translation; L = (rest[f"lowerarm_{s}"].translation - rest[f"upperarm_{s}"].translation).length + (rest[f"hand_{s}"].translation - rest[f"lowerarm_{s}"].translation).length; a = math.radians(deg); e = L * (.965 - .10 * bend); b = a * .75 + math.radians(9 + 26 * bend)
        return h + Vector((q * (.050 + .02 * WHO[who]["wei"]), -math.sin(a + .10 * bend) * e, -math.cos(a) * e + .02 * bend)), (-q * .06, -math.sin(b), -math.cos(b)), (-q, .25, 0), tuple(h + Vector((q * .16, .80, -.35)))
    def mix(a, b, k): return tuple(lerp(x, y, k) for x, y in zip(a, b))
    bump = lambda t, a, b, w: ease(min(1, max(0, (t - a) / w))) - ease(min(1, max(0, (t - b) / w)))
    def espera(t):
        a = si(T2 * (t + ph)); b = si(2 * T2 * (t + ph * .7)); stand(soft(si(T2 * (t + ph * .5))))
        turn("spine_01", X, 3 + .8 * a); turn("spine_02", Z, 2.5 * a); turn("spine_03", X, 2 + .9 * si(3 * T2 * t)); look = si(T2 * (t + ph)) ** 3
        turn("neck_01", X, 6); turn("head", X, 7 + 3 * b); turn("head", Z, 20 * look); turn("head", Y, 3 * a)
        for s in "lr": hand(s, *bar(s, t)); curl(s, 12 + 3 * si(T2 * t + ph * 8 + (2 if s == "l" else 0)), 14)
    def mira(t):            # ve qué se le antoja, con la mano en la barbilla, y voltea a la calle
        chin = bump(t, .10, .52, .09); back = bump(t, .62, .88, .09); stand(soft(si(T2 * t + .6)), .030)
        turn("spine_01", X, 3 - 3 * back); turn("spine_02", Z, 9 * chin - 22 * back); turn("spine_03", X, 2 + .9 * si(3 * T2 * t)); turn("neck_01", X, 6 - 4 * back); turn("neck_01", Z, -16 * back)
        turn("head", X, 8 + 4 * chin - 8 * back); turn("head", Z, 12 * chin * si(T2 * t * 2) - 30 * back); turn("head", Y, 5 * chin); bpy.context.view_layer.update(); lip = pb["head"].matrix @ rest["head"].inverted() @ lips
        c = (lip + Vector((-.055, -.045, -.150)), (.30, .10, .95), (.45, .85, 0), (-.40, -.10, .95)); hand("r", *mix(bar("r", t), c, chin)); curl("r", 14 + 34 * chin, 14 + 10 * chin); hand("l", *bar("l", t)); curl("l", 14, 14)
    def apura(t):           # levanta la mano, tamborilea, zapatea y se asoma
        up = bump(t, .06, .40, .07); peek = bump(t, .50, .84, .08); wag = si(T2 * 11 * t) * up; tap = max(0, si(T2 * 12 * t)) * (1 - up); stand(-.6 + 1.3 * peek, .030, tap)
        turn("spine_01", X, 3 + 5 * peek); turn("spine_02", Y, 5 * peek); turn("spine_03", X, 2 - 3 * up); turn("neck_01", X, 5 - 4 * up); turn("head", X, 5 - 6 * up + 5 * peek); turn("head", Z, 7 * si(T2 * 6 * t) * bump(t, .86, .97, .03) + 16 * peek); turn("head", Y, 6 * peek)
        hand("r", *mix(bar("r", t), ((-.235 + .022 * wag, -.300, 1.500), (.12 * wag, -.22, 1), (.1, -1, -.2), (-.50, .05, 1.0)), up)); curl("r", 14 - 6 * up, 14); hand("l", *bar("l", t))
        _, d0, n0 = fr["l"]; ax = d0.cross(n0).normalized()
        curl("l", 16, 14)
        for i, f in enumerate(("index", "middle", "ring", "pinky")): turn(f"{f}_01_l", ax, -16 * max(0, si(T2 * 15 * t - i * .8)) * (1 - up))
    def paga(t):            # estira el billete hacia el taquero
        k = si(T2 * t); sh = si(T2 * 5 * t) * bump(t, .35, .60, .05); stand(.5 + .2 * k); turn("spine_01", X, 8 + k); turn("spine_02", X, 4); turn("spine_02", Z, 9); turn("neck_01", X, 1); turn("head", X, 1 + 4 * sh); turn("head", Z, -6 + 4 * k)
        hand("r", (-.10 + .008 * sh, -.450 - .008 * k, 1.265 + .014 * sh), (.10, -1, .16), (.92, .1, -.35), (-.42, .05, .90)); curl("r", 34, 44); hand("l", *bar("l", t)); curl("l", 14, 14)
    def saluda(t):          # llega, levanta la cara y la mano, y se recarga
        up = bump(t, .04, .42, .22); rest_ = ease(min(1, max(0, (t - .52) / .42))); nod = bump(t, .10, .28, .14); stand(.4 * rest_)
        turn("spine_01", X, 1 + 2 * rest_); turn("neck_01", X, 2 - 5 * nod + 4 * rest_); turn("head", X, 1 - 10 * nod + 6 * rest_)
        hi = ((-.265 + .02 * si(T2 * 2.5 * t), -.255, 1.365), (.10, -.25, 1), (.15, -1, -.1), (-.45, .15, .95))
        hand("r", *mix(mix(down("r", 6), hi, up), bar("r", 0), rest_)); hand("l", *mix(down("l", 4), bar("l", 0), rest_))
        for s in "lr": curl(s, 18 - 4 * rest_, 14)
    def adios(t):           # gracias, provecho
        up = bump(t, .02, .66, .24); nod = bump(t, .16, .36, .14); stand(.4 * (1 - t)); turn("spine_01", X, 2 + 4 * nod); turn("neck_01", X, 3 + 5 * nod); turn("head", X, 3 + 10 * nod); off = ease(min(1, t / .5))
        hi = ((-.255 + .035 * si(T2 * 3 * t), -.24, 1.46), (.22 * si(T2 * 3 * t), -.2, 1), (.1, -1, -.1), (-.48, .12, 1.0))
        hand("r", *mix(mix(bar("r", 0), down("r", 4), off), hi, up)); hand("l", *mix(bar("l", 0), down("l", 4), off)); curl("r", 18 - 10 * up, 14); curl("l", 18, 14)
    def reniega(t):         # avienta la mano y niega con la cabeza
        up = bump(t, .0, .30, .20); fling = bump(t, .30, .70, .13); no = si(T2 * 3.2 * t) * bump(t, .08, .86, .12); stand(-.5 * (1 - t)); turn("spine_01", X, 2 - 4 * fling); turn("spine_02", Z, -8 * fling); turn("neck_01", X, 4); turn("head", X, 6 - 3 * fling); turn("head", Z, 17 * no); off = ease(min(1, t / .4))
        a = ((-.18, -.27, 1.38), (.35, -.45, .8), (.2, -.2, -1), (-.48, .1, 1.0)); b = ((-.36, -.36, 1.22), (-.35, -.9, -.15), (.1, .2, -1), (-.50, .15, .95))
        hand("r", *mix(mix(mix(bar("r", 0), down("r", 4), off), a, up), b, fling)); hand("l", *mix(bar("l", 0), down("l", 4), off)); curl("r", 26 - 16 * fling, 18); curl("l", 24, 18)
    def paso(t, a, lift, amp):
        """Un ciclo de dos pasos; el pie de apoyo se va para atrás a velocidad pareja para que no patine."""
        hips(.020 * swag * amp * math.cos(T2 * (t - .30)), 0, -.020 * (.3 + .7 * amp) - .017 * amp * math.cos(2 * T2 * (t - .05))); c = math.cos(T2 * t); turn("pelvis", Z, -6 * c * amp); turn("pelvis", Y, 2.4 * swag * amp * math.cos(T2 * (t - .30))); turn("spine_01", Y, -2.0 * swag * amp * math.cos(T2 * (t - .30)))
        turn("spine_01", X, 3); turn("spine_01", Z, 6 * c * amp); turn("spine_03", Z, 5 * c * amp); turn("neck_01", X, 3); turn("neck_01", Z, -5 * c * amp); turn("head", X, 1.5 * amp * math.cos(2 * T2 * (t - .10))); bpy.context.view_layer.update()
        for s in "lr":
            p = (t + (0 if s == "l" else .5)) % 1; u = (p - .6) / .4
            if p < .6: y = -a + 2 * a * p / .6; h = ease(max(0, (p - .38) / .22)); pitch = 34 * amp * h - 16 * amp * (1 - ease(min(1, p / .12))); z = .010 * amp * (1 - ease(min(1, p / .12)))
            else: e = u * u * u * (u * (6 * u - 15) + 10); m = 2 * a * .4 / .6; y = a + m * u * (1 - u) ** 2 - 2 * a * e - m * (u - 1) * u * u * -1; pitch = amp * (34 * (1 - ease(min(1, u / .7))) - 16 * ease(max(0, (u - .45) / .55))); z = .010 * amp * u + lift * si(math.pi * u)
            g = leg0[s][2]; toe = g - rest[f"ball_{s}"].translation; roll = Matrix.Rotation(math.radians(max(0, pitch)), 3, "X") @ toe - toe      # el talón se levanta girando sobre la punta
            leg(s, (g.x * (.50 if amp > .5 else .62), g.y + y + roll.y, g.z + z + roll.z), pitch, q_(s) * 6)
        for s in "lr": k = -c * q_(s); hand(s, *down(s, 3 + 20 * amp * k * (1.0 if k > 0 else .8), max(0, k) * amp * .5 + .10)); curl(s, 20, 14)
    def camina(t): paso(t, STEP, .030, 1.0)
    def pasitos(t): paso(t, .012, .050, .22)
    def come(t):
        k = (t + ph) % 1; up = ease(min(1, max(0, (k - .10) / .17))) - ease(min(1, max(0, (k - .47) / .17))); bite = math.exp(-((k - .33) / .05) ** 2); chew = si(T2 * 9 * k) * (1 if .38 < k < .92 else 0); stand(soft(si(T2 * t + ph * 5)), .018)
        turn("spine_01", X, 4 + 6 * up); turn("spine_02", Z, 1.5 * si(T2 * k)); turn("neck_01", X, 6 + 8 * up); turn("head", X, 8 + 5 * up + 5 * bite + 1.6 * chew); turn("head", Z, 14 * (1 - up) * si(T2 * (k + .3))); turn("head", Y, 6 * up)
        bpy.context.view_layer.update(); lip = pb["head"].matrix @ rest["head"].inverted() @ lips
        d = Vector(lerp((.72, -.62, -.12), (.80, .56, .10), up)).normalized(); n = Vector(lerp((-.05, .10, -1), (-.12, .34, -1), up)); n = (n - d * n.dot(d)).normalized()
        at = Vector((-.17, -.285, 1.205)).lerp(lip - d * .158 - n * .030 + Vector((0, 0, .004)), up)
        hand("r", at, d, n, (-.56, -.02, .86 + .26 * up)); curl("r", 30, 46)
        a, d, n, e = bar("l", t); hand("l", a, d, n, e); curl("l", 14, 14)
    def pica(t):
        # Cuatro tajos, acomoda la carne, y voltea a ver a la gente
        k = t; hit = 0.0
        if k < .62: c = (k / .62 * 7) % 1; hit = 1 - ease(min(1, c / .55)) if c < .55 else ease((c - .55) / .45)
        else: hit = .35 * (1 - ease(min(1, (k - .62) / .1))) + .35 * ease(max(0, (k - .92) / .08)) + (.65 * ease(max(0, (k - .92) / .08)))
        look = ease(min(1, max(0, (k - .62) / .08))) - ease(min(1, max(0, (k - .90) / .08)))
        turn("spine_01", X, 9 - 2 * look); turn("spine_02", X, 6 - 4 * look + 1.2 * hit); turn("spine_02", Z, 3 * si(T2 * t)); turn("neck_01", X, 14 - 14 * look); turn("head", X, 20 - 24 * look); turn("head", Z, 4 + 22 * look)
        sweep = .05 * si(T2 * k * 2)
        hand("r", (-.14 + sweep, -.27, 1.215 + .13 * hit), (.22, -.75, -.62 + .60 * hit), (.95, .22, .06), (-.50, .16, 1.02)); curl("r", 62, 60)
        hand("l", (.165 + .3 * sweep, -.360, 1.160 + .01 * look), (-.45, -.85, -.40), (-.25, .1, -1), (.52, .0, .95)); curl("l", 26, 20)
    def ayuda(t):           # el chalán: carga el chiquihuite de tortillas y va volteando a ver qué falta
        look = ease(min(1, max(0, (t - .30) / .10))) - ease(min(1, max(0, (t - .72) / .10))); bob = .006 * si(T2 * t * 3)
        turn("spine_01", X, 1.5 + .8 * si(T2 * t * 2)); turn("spine_02", Z, 3 * si(T2 * t)); turn("neck_01", X, 9 - 5 * look); turn("head", X, 12 - 12 * look); turn("head", Z, -16 + 40 * look)
        hand("r", (-.150, -.285, 1.095 + bob), (.42, -.90, .05), (.62, .16, .76), (-.46, .10, .96)); curl("r", 26, 24)
        hand("l", (.150, -.285, 1.095 + bob), (-.42, -.90, .05), (-.62, .16, .76), (.46, .10, .96)); curl("l", 26, 24)
    def posa(t):            # en el probador: derecho, brazos sueltos y separados para que se vea la ropa
        a = si(T2 * t); stand(.55 * a); turn("spine_01", X, .5 + .6 * a); turn("spine_03", X, .8 * si(2 * T2 * t)); turn("neck_01", X, 1); turn("head", X, 1 + 1.5 * si(2 * T2 * t)); turn("head", Z, 9 * a)
        for s in "lr": at, d, n, e = down(s, 5 + 1.5 * a, .5); hand(s, Vector(at) + Vector((q_(s) * .10, -.02, .02)), d, n, e); curl(s, 24, 18)
    clips = {"pica": (pica, 6.0), "ayuda": (ayuda, 7.0), "posa": (posa, 6.0)} if who == "taquero" else {"espera": (espera, 7.0), "come": (come, 6.0), "mira": (mira, 8.0), "apura": (apura, 6.0), "paga": (paga, 4.0), "saluda": (saluda, 1.6), "adios": (adios, 1.5), "reniega": (reniega, 1.5), "camina": (camina, CYCLE), "pasitos": (pasitos, .8)}; baked = {}
    order = [b for b in arm.data.bones]
    for name, (fn, sec) in clips.items():
        n = round(sec * FPS); step = 1 if sec < 2 else 2; fr_l = []; once = name in ("saluda", "adios", "reniega")
        for f in range(0, n + 1, step):
            for b in pb: b.rotation_mode = "QUATERNION"; b.rotation_quaternion = (1, 0, 0, 0); b.location = (0, 0, 0)
            fn(f / n if once or f < n else 0.0); bpy.context.view_layer.update(); m = {b.name: b.matrix.copy() for b in pb}; q = {}
            for b in order: pr = b.parent; loc = (rest[pr.name].inverted() @ rest[b.name]) if pr else rest[b.name]; q[b.name] = (loc.inverted() @ (m[pr.name].inverted() @ m[b.name] if pr else m[b.name])).to_quaternion()
            fr_l.append((f, q, pb["pelvis"].location.copy()))
        baked[name] = fr_l
    for b in pb:
        for c in list(b.constraints): b.constraints.remove(c)
    arm.animation_data_create(); bpy.context.scene.render.fps = FPS
    for name, fr_l in baked.items():
        act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act; last = {}
        for f, q, at in fr_l:
            pb["pelvis"].location = at; pb["pelvis"].keyframe_insert("location", frame=f)
            for b in pb:
                r = q[b.name]
                if b.name in last and last[b.name].dot(r) < 0: r = -r
                last[b.name] = r; b.rotation_quaternion = r; b.keyframe_insert("rotation_quaternion", frame=f)
        for fc in act.fcurves:
            for kp in fc.keyframe_points: kp.interpolation = "LINEAR"
        tr = arm.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 0, act)
    arm.animation_data.action = None
    for e in em.values(): bpy.data.objects.remove(e)
    for o in bpy.data.objects:
        for m in o.modifiers: m.show_viewport = True

def pole_angle(up, lo):
    """Ángulo que deja el codo apuntando al polo sin torcer el brazo (fórmula usual del IK de Blender)."""
    axis = up.tail_local - up.head_local; mid = up.head_local; pole = up.tail_local + Vector((0, .3, -.1)); ik = lo.tail_local
    pn = (ik - mid).cross(pole - mid); px = pn.cross(axis); a = up.x_axis.angle(px) if False else up.matrix_local.to_3x3().col[0].angle(px)
    return -a if up.matrix_local.to_3x3().col[0].cross(px).angle(axis) < 1 else a

for w in (A[1:] or WHO): build(w)
