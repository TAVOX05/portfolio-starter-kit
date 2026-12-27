"""El ropero del taquero: pinta cada tela sobre la prenda ya puesta (se sabe dónde cae cada punto del cuerpo)
y arma los sombreros. Lo usa build_people.py. Escribe assets/textures/gente/ropa_*.png
Las prendas y sus precios están en data/atuendos.json; aquí solo se decide cómo se ven."""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); TEX = f"{ROOT}/assets/textures/gente"
font = lambda n, s: ImageFont.truetype(f"{ROOT}/assets/fonts/{n}", s)
BIG, HAND = "PassionOne-Bold.woff2", "PermanentMarker-Regular.woff2"
ORO, PLATA = np.array([.86, .62, .20]), np.array([.80, .81, .84])
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def noise(w, h, cell, seed):
    r = np.random.default_rng(seed); a = np.zeros((h, w)); s = 0
    for k in (1, 2, 4, 8):
        a += np.asarray(Image.fromarray((r.random((max(2, h * k // cell), max(2, w * k // cell))) * 255).astype("uint8")).resize((w, h), Image.BICUBIC)).astype(float) / 255 / k; s += 1 / k
    return a / s

class Tela:
    """Una prenda extendida: por cada punto de su textura, en qué parte del cuerpo cae."""
    def __init__(self, co, F, U, w, h):
        self.w, self.h = w, h; self.P = np.zeros((h, w, 3)); self.M = np.zeros((h, w), bool); co = np.asarray(co)
        for f, u in zip(F, U):
            px = [(a * w, (1 - b) * h) for a, b in u]
            for i in range(1, len(f) - 1): self._tri([px[0], px[i], px[i + 1]], co[[f[0], f[i], f[i + 1]]])
        self.x, self.y, self.z = self.P[..., 0], self.P[..., 1], self.P[..., 2]; self.top, self.bot = co[:, 2].max(), co[:, 2].min()
        self.grain = 1 + .05 * (np.random.default_rng(2).random((h, w)) - .5); self.c = np.zeros((h, w, 3))
    def _tri(self, t, c):
        (x0, y0), (x1, y1), (x2, y2) = t; a = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(a) < 1e-9: return
        lx, hx, ly, hy = max(0, int(min(x0, x1, x2)) - 1), min(self.w, int(max(x0, x1, x2)) + 2), max(0, int(min(y0, y1, y2)) - 1), min(self.h, int(max(y0, y1, y2)) + 2)
        if lx >= hx or ly >= hy: return
        X, Y = np.meshgrid(np.arange(lx, hx) + .5, np.arange(ly, hy) + .5); u = ((X - x0) * (y2 - y0) - (x2 - x0) * (Y - y0)) / a; v = ((x1 - x0) * (Y - y0) - (X - x0) * (y1 - y0)) / a
        k = (u > -.03) & (v > -.03) & (u + v < 1.03); s = self.P[ly:hy, lx:hx]; s[k] = (c[0] + u[..., None] * (c[1] - c[0]) + v[..., None] * (c[2] - c[0]))[k]; self.M[ly:hy, lx:hx] |= k
    def base(self, col, luz=None):
        self.c[:] = np.asarray(col); 
        if luz is not None: self.c *= luz[..., None]
        self.c *= self.grain[..., None]; return self
    def put(self, k, col): k = np.clip(k, 0, 1)[..., None]; self.c = self.c * (1 - k) + np.asarray(col) * k; return self
    def mul(self, k, col): k = np.clip(k, 0, 1)[..., None]; self.c = self.c * (1 - k * (1 - np.asarray(col))); return self
    def spot(self, at, r, seed=0):          # mancha de orilla irregular alrededor de un punto del cuerpo
        d = np.linalg.norm(self.P - np.asarray(at), axis=2) / r + 1.1 * (noise(self.w, self.h, 90, seed) - .5); return 1 - smooth(.65, 1.0, d)
    def decal(self, im, cx, cz, w, front=True):   # estampa derecha sobre el pecho o la espalda
        a = np.asarray(im.convert("RGBA")).astype(float) / 255; h = w * im.height / im.width; s = 1 if front else -1
        u, v = (s * (self.x - cx) / w + .5) * im.width, (.5 - (self.z - cz) / h) * im.height; k = (u >= 0) & (u < im.width - 1) & (v >= 0) & (v < im.height - 1) & ((self.y < self.my) == front) & self.torso
        p = a[np.clip(v, 0, im.height - 1).astype(int), np.clip(u, 0, im.width - 1).astype(int)]; k = (k * p[..., 3])[..., None]; self.c = self.c * (1 - k) + p[..., :3] * k; return self
    def save(self, name, ao=None, folds=None):
        c = self.c
        if ao is not None: c = c * (.42 + .58 * ao[..., None])
        if folds is not None: c = c * folds[..., None]
        c = np.where(self.M[..., None], c, 0); m = self.M.astype(float)
        for _ in range(10):                 # la tela sigue tantito más allá de la costura: sin rayas en el corte
            s, n = np.zeros_like(c), np.zeros_like(m)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)): s += np.roll(c * m[..., None], (dy, dx), (0, 1)); n += np.roll(m, (dy, dx), (0, 1))
            new = (m == 0) & (n > 0); c[new] = s[new] / n[new][:, None]; m[new] = 1
        c[m == 0] = c[self.M].mean(0); Image.fromarray((c.clip(0, 1) * 255).astype("uint8")).save(f"{TEX}/ropa_{name}.png")

# ------------------------------------------------------------------ camisas
def camisa(co, F, U, w, h, top):
    t = Tela(co, F, U, w, h); body = np.abs(np.asarray(co)[:, 0]) < .12; t.my = float(np.asarray(co)[body][:, 1].mean()); a = np.asarray(co); far = a[np.abs(a[:, 0]).argmax()]
    sh = np.array([.17, t.my, top - .33]); ax = np.array([abs(far[0]), far[1], far[2]]) - sh; L = np.linalg.norm(ax); ax /= L; q = t.P.copy(); q[..., 0] = np.abs(q[..., 0]); t.arm = ((q - sh) @ ax)      # qué tan abajo va por la manga
    Q = a.copy(); Q[:, 0] = np.abs(Q[:, 0]); t.cuff = float(((Q - sh) @ ax).max()); t.torso = np.abs(t.x) < .215 - .35 * np.clip(t.z - (top - .42), 0, .1); t.sleeve = (t.arm > .06) & (np.abs(t.x) > .20)
    t.neck = np.sqrt(t.x ** 2 + (t.y - t.my) ** 2 * .8); t.hem = float(a[body][:, 2].min()); n = {}
    for f in F:
        for i, j in zip(f, f[1:] + f[:1]): e = (min(i, j), max(i, j)); n[e] = n.get(e, 0) + 1
    ring = np.array([a[i] + (a[j] - a[i]) * q / 5 for (i, j), k in n.items() if k == 1 for q in range(5)]); ring = ring[(np.abs(ring[:, 0]) < .125) & (ring[:, 2] > top - .42)]; t.collar = np.full(t.x.shape, 9.0)      # qué tan lejos queda del cuello
    near = t.M & (t.z > top - .47) & (np.abs(t.x) < .20); p = t.P[near]; t.collar[near] = np.sqrt(np.min([((p - q) ** 2).sum(1) for q in ring], 0)); return t

def button(t, x, zs, r, col, rim):
    for z in zs: d = np.hypot(t.x - x, t.z - z); k = (t.y < t.my) & t.torso; t.put(smooth(r * 1.35, r * 1.1, d) * k, rim); t.put(smooth(r, r * .8, d) * k, col); t.put(smooth(r * .35, r * .2, np.hypot(np.abs(t.x - x) - r * .3, t.z - z)) * k, np.asarray(col) * .45)

def pintar_playera(t, folds, ao, top):
    n = noise(t.w, t.h, 260, 4); belly = top - .78; wet = (.2, 0, 0)
    t.base((.80, .775, .69)).mul(smooth(.45, .75, n) * .55, (.90, .84, .70))
    for i, (x, z, r, k) in enumerate(((.10, belly, .075, .55), (-.09, belly + .10, .05, .5), (.03, belly - .06, .06, .45), (-.13, belly - .08, .055, .5), (.15, belly + .19, .035, .4))): t.mul(t.spot((x, t.my - .17, z), r, 20 + i) * k, (.60, .46, .28))
    for s in (-1, 1): t.mul(t.spot((s * .19, t.my, top - .43), .085, 30 + s) * .45, (.86, .78, .56)); t.mul(smooth(t.cuff - .02, t.cuff, t.arm) * .3, (.7, .6, .45))
    t.mul(smooth(.05, .0, t.collar) * .5, (.78, .66, .46)); t.save("camisa_percudida", ao, folds)
    t.base((.93, .935, .94)); t.save("camisa_blanca", ao, folds)
    t.base((.012, .30, .135), .93 + .14 * noise(t.w, t.h, 60, 9)); stripe = lambda a, b: ((t.arm > t.cuff - a) & (t.arm < t.cuff - b) & t.sleeve).astype(float)
    t.put(stripe(.040, .026), (.93, .93, .92)).put(stripe(.022, .0), (.72, .04, .05)); t.put(smooth(.017, .014, t.collar), (.93, .93, .92)); t.put(smooth(.0055, .0035, t.collar), (.72, .04, .05))
    im = Image.new("RGBA", (400, 520), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.text((200, 60), "EL PAISA", font=font(BIG, 92), fill=(240, 240, 236, 255), anchor="mm"); d.text((200, 310), "10", font=font(BIG, 400), fill=(240, 240, 236, 255), anchor="mm", stroke_width=10, stroke_fill=(150, 16, 18, 255)); t.decal(im, 0, top - .55, .25, False)
    im = Image.new("RGBA", (500, 200), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.text((250, 60), "TACOS", font=font(BIG, 110), fill=(240, 240, 236, 255), anchor="mm"); d.text((250, 148), "EL PAISA", font=font(BIG, 110), fill=(246, 206, 60, 255), anchor="mm"); t.decal(im, 0, top - .50, .22); t.save("camisa_verde", ao, folds)

def pintar_larga(t, folds, ao, top):
    zs = [top - .43 - .078 * i for i in range(7)]; Y, X = np.mgrid[0:t.h, 0:t.w]; p = t.w / 23.0; band = lambda v, a, b: ((v / p) % 1 > a) & ((v / p) % 1 < b)
    t.base((.66, .065, .055)); 
    for v in (X, Y): t.mul(band(v, .0, .46).astype(float) * .72, (.16, .12, .15)); t.put(band(v, .70, .745) * .8, (.93, .86, .70)); t.put(band(v, .21, .25) * .35, (.85, .70, .25))
    flap = (np.abs(t.x) < .017) & (t.y < t.my) & t.torso; t.mul((np.abs(np.abs(t.x) - .017) < .0016) & (t.y < t.my) & t.torso, (.35, .3, .3)); button(t, 0, zs, .0062, (.93, .92, .88), (.25, .05, .05)); t.save("camisa_cuadros", ao, folds)
    t.base((.945, .945, .94)); front = (t.y < t.my) & t.torso; ink = (.055, .055, .065)
    t.mul((np.abs(t.x - .082) < .0014) & front, (.45, .45, .47)); t.put(((t.arm > t.cuff - .070) & t.sleeve & (t.arm < t.cuff - .062)).astype(float), ink); t.put(((t.arm > t.cuff - .008) & t.sleeve).astype(float), ink)
    t.put(smooth(.0045, .003, t.collar), ink)
    for x in (-.058, .058): button(t, x, zs[:6], .0085, ink, (.5, .5, .52))
    im = Image.new("RGBA", (420, 200), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.text((210, 60), "El Paisa", font=font(HAND, 84), fill=(150, 16, 18, 255), anchor="mm"); d.text((210, 145), "CHEF TAQUERO", font=font(BIG, 58), fill=(20, 20, 26, 255), anchor="mm"); t.decal(im, .095, top - .47, .085); t.save("camisa_filipina", ao, folds)

def greca(w=256, h=256):
    """Bordado de roleos, como en los trajes de charro. Se repite a lo largo."""
    im = Image.new("L", (w * 2, h * 2), 0); d = ImageDraw.Draw(im); W, H = w * 2, h * 2
    def roll(cx, cy, r, a0, s, turns=1.6, wd=17):
        pts = [(cx + r * (1 - .72 * i / 60) * math.cos(a0 + s * turns * 2 * math.pi * i / 60), cy + r * (1 - .72 * i / 60) * math.sin(a0 + s * turns * 2 * math.pi * i / 60)) for i in range(61)]; d.line(pts, fill=255, width=wd, joint="curve"); d.ellipse((pts[-1][0] - 15, pts[-1][1] - 15, pts[-1][0] + 15, pts[-1][1] + 15), fill=255)
    for k in (-1, 0, 1): roll(W * .30, H * (.25 + k), W * .19, math.pi / 2, 1); roll(W * .70, H * (.75 + k), W * .19, -math.pi / 2, 1)
    for k in (-1, 0, 1):
        for cx, cy, a in ((.30, .60, .5), (.70, .10, 3.6), (.52, .42, 2.0), (.48, .92, 5.2)): x, y = W * cx, H * (cy + k); d.polygon([(x + 48 * math.cos(a), y + 48 * math.sin(a)), (x + 16 * math.cos(a + 1.57), y + 16 * math.sin(a + 1.57)), (x - 48 * math.cos(a), y - 48 * math.sin(a)), (x - 16 * math.cos(a + 1.57), y - 16 * math.sin(a + 1.57))], fill=255)
    d.rectangle((0, 0, 14, H), fill=255); d.rectangle((W - 14, 0, W, H), fill=255); return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(float) / 255
GRECA = greca()
def bordado(u, v):      # u de 0 a 1 a lo ancho de la franja; v en repeticiones a lo largo
    k = (u >= 0) & (u < 1); return GRECA[((v % 1) * 255).astype(int), (np.clip(u, 0, 1) * 255).astype(int)] * k

def pintar_saco(t, folds, top, shirt, tie):
    ax = np.abs(t.x); front = t.y < t.my; hem = t.hem; t.base((.030, .028, .034), .85 + .3 * noise(t.w, t.h, 80, 3)); g = ORO * (.80 + .4 * noise(t.w, t.h, 12, 6))[..., None]; w = .046
    edge = .030 + .055 * smooth(top - .62, top - .46, t.z); e = np.zeros_like(ax)
    e = np.maximum(e, bordado((ax - edge) / w, t.z / .085) * front * t.torso * (t.z > hem + .05)); e = np.maximum(e, bordado((t.z - hem - .006) / w, t.x / .085) * (~t.sleeve))
    e = np.maximum(e, bordado((t.cuff - .012 - t.arm) / (w * 1.25), np.arctan2(t.y - t.my, t.z) * 3) * t.sleeve); e = np.maximum(e, bordado((top - .305 - t.z) / .055, t.x / .085) * (~front) * t.torso)
    t.c = t.c * (1 - e[..., None]) + g * e[..., None]
    im = Image.new("RGBA", (640, 640), (0, 0, 0, 0)); d = ImageDraw.Draw(im); gold = (224, 166, 56, 255)      # en la espalda, un maguey con su sol
    for i in range(24): a = i * math.pi / 12; d.line((320 + 200 * math.cos(a), 320 + 200 * math.sin(a), 320 + (275 if i % 2 else 245) * math.cos(a), 320 + (275 if i % 2 else 245) * math.sin(a)), fill=gold, width=9)
    d.ellipse((136, 136, 504, 504), outline=gold, width=9)
    for i in range(-4, 5): a = math.radians(-90 + i * 19); L = 165 - 9 * abs(i); bx = 320 + i * 11; d.polygon([(bx - 15, 440), (bx + L * math.cos(a) * .55 - 15, 440 + L * math.sin(a) * .5), (bx + L * math.cos(a) * 1.15, 440 + L * math.sin(a) * 1.45), (bx + L * math.cos(a) * .55 + 13, 440 + L * math.sin(a) * .5), (bx + 15, 440)], fill=gold, outline=(20, 18, 20, 255))
    t.decal(im, 0, top - .53, .25, False)
    for k, col in ((shirt, (.93, .92, .90)), (tie, (.93, .92, .90))): t.put(k.astype(float), np.asarray(col))
    t.save("camisa_charra", None, folds)
    f = f"{TEX}/ropa_camisa_charra.png"; im = Image.open(f); k = int(t.w * .058); m = Image.new("RGB", (k, k), (132, 10, 18)); d = ImageDraw.Draw(m)      # la tela del moño, en una esquina libre
    for q in (.10, .84): d.rectangle((0, k * q, k, k * (q + .07)), fill=(222, 164, 58))
    im.paste(m, (0, 0)); im.save(f)

# ------------------------------------------------------------------ pantalones
def pantalon(co, F, U, w, h):
    t = Tela(co, F, U, w, h); a = np.asarray(co); t.torso = np.ones_like(t.x, bool); t.my = 0; zs = np.linspace(t.bot, t.top, 40); cx, cy, rr = [], [], []
    for z in zs: s = a[(np.abs(a[:, 2] - z) < .03) & (a[:, 0] > 0)]; s = s if len(s) else a[a[:, 0] > 0]; cx.append((s[:, 0].min() + s[:, 0].max()) / 2); cy.append((s[:, 1].min() + s[:, 1].max()) / 2); rr.append((s[:, 1].max() - s[:, 1].min()) / 2)
    t.cx, t.cy, t.r = (np.interp(t.z, zs, q) for q in (cx, cy, rr)); t.ang = np.arctan2(t.y - t.cy, np.abs(t.x) - t.cx); t.side = np.abs(t.ang) * t.r; t.crease = np.abs(t.ang + math.pi / 2) * t.r; t.knee = t.bot + (t.top - t.bot) * .52; return t

def pintar_pantalon(t, jean, ao, folds):
    """`jean`: la mezclilla original (0 a 1), con sus costuras y bolsas."""
    lum = jean.mean(2); det = np.clip(lum / np.maximum(np.asarray(Image.fromarray((lum * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(26))).astype(float) / 255, .05), .6, 1.35)
    n = noise(t.w, t.h, 220, 8); front = t.y < t.cy
    t.base((1, 1, 1)); t.c = (jean * .75 + lum[..., None] * .25) * np.array([1.05, 1.02, .95]); t.mul(smooth(.5, .8, n) * .45, (.62, .55, .42))
    for i, (x, z, r) in enumerate(((.11, .28, .06), (-.10, .16, .07), (-.14, .34, .045), (.12, -.04, .05))): t.mul(t.spot((x, -.09, t.knee + z), r, 40 + i) * .55, (.45, .34, .22))
    for x, z, s in ((-.115, .015, .075), (.13, .13, .06)):       # parche cosido a mano
        dx, dz = np.abs(t.x - x) / s, np.abs(t.z - t.knee - z) / (s * 1.1); k = np.maximum(dx, dz); on = front & (k < 1); weave = .9 + .2 * ((np.mgrid[0:t.h, 0:t.w][1] // 3) % 2); t.c[on] = (np.array([.16, .19, .27]) * weave[..., None])[on]
        t.put((np.abs(k - .88) < .035) & front & (((t.x + t.z) * 190).astype(int) % 2 == 0), (.86, .80, .62)); t.mul((np.abs(k - 1.03) < .06) & front, (.6, .6, .6))
    d = np.hypot((t.x - .115) / .036, (t.z - t.knee + .02) / .017) + 1.0 * (noise(t.w, t.h, 40, 5) - .5); t.put(smooth(1.15, .85, d) * front, (.80, .80, .78)); t.put(smooth(.80, .55, d) * front, (.30, .19, .13)); t.save("pantalon_gastado", ao, folds)
    deep = np.array([.085, .135, .27]) * (.55 + 1.0 * lum[..., None]); seam = (jean[..., 0] > jean[..., 2] * 1.04) & t.M; t.c = deep * t.grain[..., None]; t.put(smooth(.5, 1, np.asarray(Image.fromarray((seam * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1))).astype(float) / 255), (.72, .42, .16)); t.save("pantalon_mezclilla", ao, folds)
    plain = 1 + (det - 1) * .45
    t.base((.60, .47, .30), plain); t.mul(t.crease < .0018, (.80, .78, .74)); t.save("pantalon_caqui", ao, folds)
    t.base((.050, .050, .060), plain); t.put((t.crease < .0022) * .55, (.17, .17, .19)); t.save("pantalon_vestir", ao, folds)
    Y, X = np.mgrid[0:t.h, 0:t.w]; q = 9; a, b = (X // q) % 2, (Y // q) % 2; t.base((.90, .90, .88)); t.put(((a + b) == 1) * .55, (.10, .10, .12)); t.put(((a + b) == 2).astype(float), (.07, .07, .09)); t.save("pantalon_chef", ao, folds)
    t.base((.030, .028, .034), plain); g = ORO * (.8 + .4 * noise(t.w, t.h, 12, 6))[..., None]; s = np.sign(t.ang) * t.side; e = bordado((s - .014) / .030, t.z / .075) + bordado((-s - .014) / .030, t.z / .075); t.c = t.c * (1 - e[..., None]) + g * e[..., None]
    k = (t.z - t.bot) % .048 - .024; d = np.hypot(t.side, k); t.put(smooth(.0125, .0105, d), (.22, .22, .24)); t.put(smooth(.0105, .0085, d), PLATA * .92); t.put(smooth(.0045, .002, np.hypot(s + .003, k - .003)), (1, 1, 1)); t.save("pantalon_charro", ao, folds)

# ------------------------------------------------------------------ mandiles: 640 x 1024, la tira de abajo es de los tirantes
MW, MH, STRAP = 640, 1024, 928
POCKET = (187, 422, 453, 647)          # la bolsa, en pixeles (la malla usa los mismos)
def derecho(layer):
    """El peto es más angosto que la falda: ensancha cada renglón para que el dibujo se vea derecho ya puesto."""
    a = np.asarray(layer); o = np.zeros_like(a); x = np.arange(MW) - MW / 2
    for y in range(STRAP): k = min(1, max(0, (y / STRAP * .685 - .14) / .20)); f = (.115 + .080 * k * k * (3 - 2 * k)) / .195; q = np.round(x * f + MW / 2).astype(int); o[y] = a[y, q.clip(0, MW - 1)]
    return Image.fromarray(o)
def mandiles():
    X, Y = np.meshgrid(np.arange(MW), np.arange(MH)); r = np.random.default_rng(9); weave = 1 + .06 * (r.random((MH, MW)) - .5) + .025 * np.sin(X * 1.9) * np.sin(Y * 1.9); wave = .93 + .14 * noise(MW, MH, 300, 12)
    def img(c): return Image.fromarray((np.asarray(c).clip(0, 1) * 255).astype("uint8"))
    def flat(col, k=1.0): return np.ones((MH, MW, 3)) * np.asarray(col) * (weave * wave)[..., None] * k
    def stitch(d, col, w=3, dash=9, inset=14):
        x0, y0, x1, y1 = POCKET
        for a, b in (((inset, inset), (inset, STRAP - inset)), ((MW - inset, inset), (MW - inset, STRAP - inset)), ((inset, STRAP - inset), (MW - inset, STRAP - inset)), ((inset, inset + 10), (MW - inset, inset + 10)), ((x0 + 9, y0), (x0 + 9, y1 - 9)), ((x1 - 9, y0), (x1 - 9, y1 - 9)), ((x0 + 9, y1 - 9), (x1 - 9, y1 - 9)), ((x0, y0 + 18), (x1, y0 + 18))):
            n = int(math.hypot(b[0] - a[0], b[1] - a[1]) / (dash * 1.7)); 
            for i in range(n): p, q = i / n, (i + .6) / n; d.line((a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p, a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q), fill=col, width=w)
    def out(im, name, shade=.55):
        c = np.asarray(im.convert("RGB")).astype(float) / 255; x0, y0, x1, y1 = POCKET; m = Image.new("L", (MW, MH), 0); d = ImageDraw.Draw(m); d.rectangle((x0 - 5, y0 - 4, x1 + 5, y1 + 10), fill=255); d.rectangle((x0, y0, x1, y1), fill=0)
        k = np.asarray(m.filter(ImageFilter.GaussianBlur(4))).astype(float)[..., None] / 255; Image.fromarray(((c * (1 - k * shade)).clip(0, 1) * 255).astype("uint8")).save(f"{TEX}/ropa_{name}.png")
    # mugroso: blanco que ya no es blanco, con manteca, salsa y las manos limpiadas
    c = flat((.74, .70, .62)); c = c * (1 - (smooth(.46, .74, noise(MW, MH, 330, 21)) * .45)[..., None] * (1 - np.array([.72, .58, .40])))
    def blot(x, y, rx, ry, col, k, seed):
        nonlocal c
        d = np.hypot((X - x) / rx, (Y - y) / ry) + 1.3 * (noise(MW, MH, 70, seed) - .5); a = (1 - smooth(.6, 1.0, d)) * k; ring = np.exp(-((d - .9) / .09) ** 2) * k * .5; c = c * (1 - np.clip(a + ring, 0, 1)[..., None] * (1 - np.asarray(col)))
    for i, q in enumerate(((330, 330, 120, 90, (.62, .47, .28), .75), (200, 560, 90, 120, (.58, .42, .24), .70), (470, 600, 100, 80, (.60, .44, .26), .70), (330, 790, 150, 60, (.66, .52, .34), .6), (120, 760, 60, 80, (.55, .40, .24), .6), (540, 370, 50, 70, (.62, .46, .28), .6))): blot(*q, 50 + i)
    for i, (x, y, s) in enumerate(((250, 250, 30), (285, 285, 16), (430, 455, 34), (160, 410, 22), (520, 730, 28), (300, 640, 20), (395, 210, 14), (90, 610, 18))): blot(x, y, s, s * 1.3, (.62, .10, .05), .95, 70 + i)
    for i, (x, y, s) in enumerate(((370, 520, 20), (230, 700, 24), (500, 500, 14))): blot(x, y, s, s, (.34, .42, .12), .9, 90 + i)
    im = img(c); d = ImageDraw.Draw(im, "RGBA")
    for hx, s in ((120, 1), (520, -1)):       # dedos embarrados a los lados
        for i in range(4): x = hx + s * i * 25; d.line((x, 470 + 9 * i, x + s * 16, 600 + 13 * i), fill=(92, 54, 26, 105), width=17)
    stitch(d, (120, 108, 88, 255)); out(im, "mandil_mugroso")
    im = img(flat((.95, .95, .94))); stitch(ImageDraw.Draw(im), (178, 182, 190, 255)); out(im, "mandil_limpio", .4)
    p = 40; a, b = (X // p) % 2, (Y // p) % 2; c = flat((.95, .94, .92)); red = np.array([.72, .05, .06]); k = np.where(a + b == 2, 1.0, np.where(a + b == 1, .52, 0)); c = c * (1 - k[..., None]) + red * (weave * wave)[..., None] * k[..., None]; im = img(c); d = ImageDraw.Draw(im); stitch(d, (250, 248, 240, 255)); d.rectangle((0, 0, MW, 22), fill=(176, 16, 18)); out(im, "mandil_cuadros")
    # el de la casa: rojo, con el trompo y el nombre
    im = img(flat((.66, .035, .045))).convert("RGBA"); logo = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(logo); cream, gold = (250, 238, 208, 255), (248, 200, 52, 255); d.ellipse((210, 34, 430, 254), fill=(250, 238, 208, 255)); d.ellipse((221, 45, 419, 243), outline=(150, 14, 18, 255), width=6)
    for i in range(11): y = 90 + i * 11.4; w = 57 - i * 3.3 + 3 * (i % 2); d.rounded_rectangle((320 - w, y, 320 + w, y + 10), 5, fill=((196, 70, 22) if i % 2 else (158, 40, 16)) + (255,))
    d.line((320, 62, 320, 232), fill=(70, 66, 62, 255), width=7); d.ellipse((294, 62, 346, 94), fill=(240, 180, 40, 255))
    for q in (-26, -12, 0, 12, 26): d.polygon([(314 + q * .2, 66), (326 + q * .2, 66), (320 + q, 40)], fill=(60, 120, 40, 255))
    d.text((320, 290), "TACOS", font=font(BIG, 84), fill=cream, anchor="mm"); d.text((320, 360), "EL PAISA", font=font(BIG, 98), fill=gold, anchor="mm"); logo = derecho(logo); im.paste(logo, (0, 0), logo); d = ImageDraw.Draw(im); stitch(d, (250, 208, 90, 255)); d.rectangle((0, STRAP - 34, MW, STRAP - 24), fill=gold); out(im, "mandil_paisa")
    # mezclilla con cuero
    tw = .86 + .20 * (((X + Y) // 3) % 2) + .10 * (r.random((MH, MW)) - .5); c = np.ones((MH, MW, 3)) * np.array([.105, .165, .29]) * (tw * wave * (1 + .5 * smooth(.55, .85, noise(MW, MH, 260, 31))))[..., None]; hide = np.array([.36, .185, .085]) * (.85 + .3 * noise(MW, MH, 40, 32))[..., None]
    k = np.zeros((MH, MW), bool); k[STRAP:] = True; k[POCKET[1]:POCKET[1] + 40, POCKET[0]:POCKET[2]] = True; c[k] = hide[k]; im = img(c).convert("RGBA"); logo = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(logo); logo.paste(img(hide * 1.15).crop((210, 60, 430, 170)), (210, 60)); d.rectangle((218, 68, 422, 162), outline=(222, 160, 84, 255), width=4); d.text((320, 117), "EL PAISA", font=font(BIG, 58), fill=(44, 20, 8, 255), anchor="mm"); logo = derecho(logo); im.paste(logo, (0, 0), logo); d = ImageDraw.Draw(im); stitch(d, (222, 140, 52, 255), 4)
    for x, y in ((40, 40), (600, 40), (203, 442), (437, 442)): d.ellipse((x - 13, y - 13, x + 13, y + 13), fill=(196, 116, 60, 255), outline=(90, 48, 22, 255), width=3); d.ellipse((x - 6, y - 8, x + 1, y - 2), fill=(250, 200, 150, 255))
    out(im, "mandil_mezclilla")
    # piel negra bordada en oro
    c = np.ones((MH, MW, 3)) * np.array([.060, .046, .042]) * (.70 + .55 * noise(MW, MH, 24, 41) + .30 * noise(MW, MH, 420, 42))[..., None]; g = ORO * (.8 + .4 * noise(MW, MH, 10, 43))[..., None]; w = 58.0
    e = np.maximum(bordado((X - 26) / w, Y / 108), bordado((MW - 26 - X) / w, Y / 108)); e = np.maximum(e * (Y < STRAP - 30) * (Y > 30), bordado((STRAP - 26 - Y) / w, X / 108) * (X > 84) * (X < MW - 84)); e = np.maximum(e, bordado((Y - POCKET[1] - 6) / 44, X / 80) * (X > POCKET[0] + 6) * (X < POCKET[2] - 6)); e[STRAP:] = bordado((Y[STRAP:] - STRAP) / 96, X[STRAP:] / 180)
    c = c * (1 - e[..., None]) + g * e[..., None]; im = img(c).convert("RGBA"); logo = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(logo); gold = (226, 170, 62, 255); d.arc((230, 66, 410, 282), 130, 410, fill=gold, width=22)       # herradura con las iniciales
    for q in range(7): a = math.radians(142 + q * 42.6); d.ellipse((320 + 79 * math.cos(a) - 5, 174 + 97 * math.sin(a) - 5, 320 + 79 * math.cos(a) + 5, 174 + 97 * math.sin(a) + 5), fill=(30, 22, 20, 255))
    d.text((320, 176), "EP", font=font(BIG, 106), fill=gold, anchor="mm"); d.text((320, 346), "El Paisa", font=font(HAND, 76), fill=gold, anchor="mm"); logo = derecho(logo); im.paste(logo, (0, 0), logo); out(im, "mandil_piel")

# ------------------------------------------------------------------ sombreros
# Cada uno es un perfil que gira: (radio de más, altura) desde la punta hasta la orilla; `side` levanta el ala a los lados y `wear` hunde la copa.
P = 48
def hat(kind, head):
    cx, cy, rx, ry, z0 = head; pts = []; rings = []
    def ring(rad, z, fx=lambda t: 0.0, fz=lambda t: 0.0, ov=1.0):      # rad: metros de más sobre la cabeza (negativo: hacia la punta)
        rings.append([((rx + rad + fx(t)) * math.cos(t) * ov, (ry + rad + fx(t)) * math.sin(t), z0 + z + fz(t)) for t in (2 * math.pi * i / P for i in range(P))])
    if kind == "charro":
        tip = [(-.082, .190), (-.066, .196), (-.050, .186), (-.036, .150), (-.024, .105), (-.012, .060), (.002, .020), (.004, .004)]
        for r, z in tip: ring(r, z, lambda t, z=z: -.012 * smooth(.08, .17, z) * (abs(math.sin(2 * t)) ** 2), lambda t, z=z: .010 * smooth(.12, .19, z) * -math.sin(t))
        for r, z in ((.040, -.004), (.085, -.006), (.130, .002), (.165, .020), (.186, .048), (.192, .070), (.186, .078)): ring(r, z, fz=lambda t, r=r: .030 * (r / .19) ** 2 * math.cos(t) ** 2 - .016 * (r / .19) * max(0, -math.sin(t)))
    elif kind in ("tejana", "palma"):
        T = kind == "tejana"; tip = [(-.074, .112), (-.056, .122), (-.038, .124), (-.020, .110), (-.010, .070), (.000, .030), (.004, .004)]
        for i, (r, z) in enumerate(tip):
            def fz(t, z=z, r=r): return (-.030 * math.exp(-(((rx + r) * math.cos(t)) / .024) ** 2) * smooth(.09, .115, z) if T else -.016 * math.exp(-((rx + r) * math.cos(t) / .03) ** 2) * smooth(.09, .115, z)) + .012 * smooth(.05, .11, z) * -math.sin(t)
            ring(r, z, lambda t, z=z: -.012 * smooth(.04, .10, z) * max(0, math.cos(2 * (t + math.pi / 2)) if False else abs(math.cos(t)) * max(0, -math.sin(t)) * 2), fz)
        up, w = (.062, .092) if T else (.026, .105)
        for q in (.25, .5, .75, .95, 1.0): ring(.004 + w * q, 0, fz=lambda t, q=q: up * q ** 2.1 * abs(math.cos(t)) ** 1.5 - .020 * q * abs(math.sin(t)) ** 2 + (.004 if q == 1 else 0))
    elif kind == "cofia":
        for r, z in ((-.090, .170), (-.045, .182), (.004, .178), (.030, .158), (.036, .132), (.026, .106), (.008, .086), (.000, .074), (.001, .040), (.002, .000), (.003, -.006)):
            k = smooth(.075, .12, z); ring(r, z, lambda t, k=k: k * (.0065 * math.sin(12 * t) + .010 * math.sin(3 * t + 1)), lambda t, k=k: k * (.012 * math.sin(t * 2 + .6) + .014 * math.cos(t)))
    elif kind == "paliacate":
        for r, z in ((-.090, .088), (-.066, .086), (-.040, .076), (-.018, .056), (-.004, .028), (.002, .000), (.0035, -.016)): ring(r, z, lambda t: .0014 * math.sin(9 * t + 2 * math.sin(t)), lambda t, z=z: .016 * math.sin(t) * (1 - z / .09) * -1 + (.0 if z > .02 else .010 * max(0, -math.sin(t))))
    co = [(0, float(np.mean([q[1] for q in rings[0]])), float(np.mean([q[2] for q in rings[0]])) + .001)] + [q for rg in rings for q in rg]; co = [(x + cx, y + (cy if i else cy), z) for i, (x, y, z) in enumerate(co)]
    L = [0.0]
    for a, b in zip([[co[0]] * P] + rings[:-1], rings): L.append(L[-1] + float(np.mean([math.dist(p, q) for p, q in zip([(0, 0, a[0][2])] * P if a[0] == co[0] else a, b)])))
    F = [[0, 1 + i, 1 + (i + 1) % P] for i in range(P)]; U = [[((i + .5) / P, 0), (i / P, L[1] / L[-1]), ((i + 1) / P, L[1] / L[-1])] for i in range(P)]
    for j in range(len(rings) - 1):
        for i in range(P): a, b = 1 + j * P, 1 + (j + 1) * P; n = (i + 1) % P; F.append([a + i, b + i, b + n, a + n]); U.append([(i / P, L[j + 1] / L[-1]), (i / P, L[j + 2] / L[-1]), ((i + 1) / P, L[j + 2] / L[-1]), ((i + 1) / P, L[j + 1] / L[-1])])
    if kind == "paliacate":                # el nudo y las dos puntas, atrás
        by = cy + ry + .006; n0 = len(co); bz = z0 - .006
        for s, ln, sw in ((-1, .105, .030), (1, .090, .026)):
            b0 = len(co)
            for i in range(7): t = i / 6; w = .008 + .016 * t; co += [(cx + s * (.008 + sw * t) - w, by + .012 + .020 * math.sin(t * 2.2), bz - ln * t), (cx + s * (.008 + sw * t) + w, by + .014 + .020 * math.sin(t * 2.2), bz - ln * t + .006)]
            for i in range(6): q = [b0 + 2 * i, b0 + 2 * i + 1, b0 + 2 * i + 3, b0 + 2 * i + 2]; F.append(q); U.append([(.1 + .12 * (k % 2), .45 + .08 * (i + k // 2)) for k in (0, 1, 3, 2)])
        b0 = len(co)
        for j in range(5):
            for i in range(8): a, e = 2 * math.pi * i / 8, math.pi * (j / 4 - .5) * .96; co.append((cx + .021 * math.cos(e) * math.cos(a), by + .008 + .013 * math.cos(e) * math.sin(a), bz + .013 * math.sin(e)))
        for j in range(4):
            for i in range(8): n = (i + 1) % 8; F.append([b0 + j * 8 + i, b0 + j * 8 + n, b0 + (j + 1) * 8 + n, b0 + (j + 1) * 8 + i]); U.append([(.3 + .02 * k, .5 + .02 * j) for k in range(4)])
    return co, F, U, [l / L[-1] for l in L[1:]]
HATS = ("paliacate", "cofia", "palma", "tejana", "charro"); HW, HH = 1024, 512
def hat_uv(U): return [[(u, 1 - (.02 + .96 * v)) for u, v in f] for f in U]

def cachucha():
    """Gorra roja: seis gajos con costura, botón, parche al frente y pespuntes en la visera (franja de abajo)."""
    y, x = np.mgrid[0:HH, 0:HW]; u, v = x / HW, 1 - y / HH; up = (v - .32) / .66; c = np.ones((HH, HW, 3)) * (.70, .035, .040) * (.94 + .12 * noise(HW, HH, 3, 8))[..., None]
    seam = np.abs((u * 6 + .5) % 1 - .5) / 6 * HW; crown = v > .30
    k = np.exp(-(seam / 3) ** 2) * crown * .55; c *= 1 - k[..., None]; k = ((np.abs(seam - 8) < 1.6) & (y % 12 < 7) & crown) * .55; c = c * (1 - k[..., None]) + np.array((.95, .82, .70)) * k[..., None]
    c *= 1 - .35 * (np.exp(-(((up - .06) * 60) ** 2)) * crown)[..., None]; c[up > .95] = (.55, .02, .025)
    for r in (.05, .11, .17, .23): k = ((np.abs(v - r) * HH < 1.6) & (x % 14 < 8)) * .5; c = c * (1 - k[..., None]) + np.array((.95, .82, .70)) * k[..., None]
    im = Image.fromarray((c.clip(0, 1) * 255).astype("uint8")); s = Image.new("RGBA", (380, 200), (0, 0, 0, 0)); d = ImageDraw.Draw(s)
    d.rounded_rectangle((6, 6, 374, 194), 60, fill=(246, 240, 226, 255), outline=(250, 190, 40, 255), width=12); d.text((190, 66), "TACOS", font=font(BIG, 58), fill=(24, 92, 48, 255), anchor="mm"); d.text((190, 132), "EL PAISA", font=font(BIG, 84), fill=(178, 14, 18, 255), anchor="mm")
    s = s.resize((226, 172), Image.LANCZOS); im.paste(s, (int(.75 * HW) - 113, int(HH * (1 - (.32 + .66 * .36))) - 86), s); im.save(f"{TEX}/ropa_cabeza_gorra.png")

def sombreros(bands):
    """A lo ancho da la vuelta a la cabeza; hacia abajo va de la punta a la orilla."""
    r = np.random.default_rng(4); h = HH
    for i, k in enumerate(HATS):
        X, Y = np.meshgrid(np.arange(HW), np.arange(h)); v = np.clip((Y / h - .02) / .96, 0, 1); c = np.ones((h, HW, 3)); st = bands[k]; n = noise(HW, h, 60, 60 + i)
        if k == "paliacate":
            c *= np.array([.68, .035, .045]) * (.9 + .2 * n)[..., None]; im = Image.fromarray((c * 255).astype("uint8")); d = ImageDraw.Draw(im)
            for b, y in enumerate(range(150, h, 74)):          # crece hacia arriba para verse parejo en la redondez
                for a in range(0, HW + 1, 128):
                    x = a + 64 * (b % 2); d.pieslice((x - 26, y - 24, x + 26, y + 24), 20, 300, fill=(246, 240, 230)); d.ellipse((x - 13, y - 12, x + 13, y + 12), fill=(24, 20, 30)); d.ellipse((x + 55, y - 6, x + 69, y + 7), fill=(246, 240, 230))
            c = np.asarray(im).astype(float) / 255; e = (v > .93) | ((v > .86) & (v < .885)); c[e] = (.95, .92, .88)
        elif k == "cofia": pl = .5 + .5 * np.sin(X * 24 * math.pi / HW); up = v < st[7]; c *= np.array([.95, .95, .94]); c *= np.where(up, .86 + .14 * pl, 1.0)[..., None]; c[(np.abs(v - st[7]) < .012)] *= .72
        elif k == "palma":
            w = ((X // 8 + Y // 13) % 2) * .16 + .84; w = w * (.90 + .2 * r.random((h // 13 + 1, HW // 8 + 1)).repeat(13, 0).repeat(8, 1)[:h, :HW]); c *= np.array([.88, .70, .40]) * w[..., None]; b = (v > st[4]) & (v < st[6] - .02); c[b] = np.array([.30, .13, .06]) * (.85 + .3 * n[b])[:, None]; e = v > .955; c[e] *= .72
        elif k == "tejana":
            c *= np.array([.040, .036, .038]) * (.8 + .4 * n)[..., None]; b = (v > st[4] + .012) & (v < st[6] - .02); c[b] = np.array([.16, .075, .035]); u = X / HW; m = (st[4] + st[6]) / 2
            for q in range(26): d = np.hypot((X - (q + .5) * HW / 26) / 11, (v - m) / .020); c[d < 1] = PLATA * .55; c[d < .82] = PLATA; c[d < .35] = PLATA * .5
            d = np.maximum(np.abs(X - HW * .75) / 34, np.abs(v - m) / .034); c[d < 1] = ORO * .7; c[d < .8] = ORO * 1.05; c[(v > .965)] = (.10, .09, .09)
        else:
            c *= np.array([.040, .034, .040]) * (.8 + .4 * n)[..., None]; g = ORO * (.8 + .4 * noise(HW, h, 10, 66))[..., None]; e = np.zeros((h, HW)); rep = lambda m: X * m / HW
            e = np.maximum(e, bordado((v - st[9]) / (st[11] - st[9]), rep(24))); e = np.maximum(e, bordado((v - st[2]) / (st[4] - st[2]), rep(7))); b = (v > st[5]) & (v < st[7])
            c = c * (1 - e[..., None]) + g * e[..., None]; c[b] = np.array([.42, .03, .04]) * (.9 + .2 * n[b])[:, None]; tw = ((X * 64 / HW + v * 30) % 1 > .35); m = (st[5] + st[7]) / 2; c[(np.abs(v - m) < .022) & tw] = ORO * 1.08; c[(np.abs(v - m) < .022) & ~tw] = ORO * .55
            tr = v > .955; tw = ((X * 170 / HW + v * 20) % 1 > .3); c[tr & tw] = ORO * 1.05; c[tr & ~tw] = ORO * .5; c[np.abs(v - st[8] - .02) < .010] = ORO * .95
        Image.fromarray((c.clip(0, 1) * 255).astype("uint8")).save(f"{TEX}/ropa_cabeza_{k}.png")

def bow(neck, z):
    """Moño de charro: dos lazos, el nudo y sus caídas."""
    co, F, U = [], [], []; x0, y0 = neck
    def sheet(fn, n, m, uv):
        b = len(co); co.extend(fn(i / (n - 1), j / (m - 1)) for j in range(m) for i in range(n)); f = [[b + j * n + i, b + j * n + i + 1, b + (j + 1) * n + i + 1, b + (j + 1) * n + i] for j in range(m - 1) for i in range(n - 1)]; F.extend(f); U.extend([[((.006 + .046 * uv(i, j)[0]), 1 - (.006 + .046 * uv(i, j)[1])) for i, j in q] for q in [[(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)] for j in range(m - 1) for i in range(n - 1)]])
    for s in (-1, 1):
        sheet(lambda u, v, s=s: (x0 + s * (.006 + .052 * u), y0 - .012 - .010 * math.sin(math.pi * u) * math.cos((v - .5) * 3) , z + (v - .5) * (.018 + .030 * math.sin(u * 1.9))), 7, 6, lambda i, j: (i / 6, j / 5))
        sheet(lambda u, v, s=s: (x0 + s * (.004 + .024 * v + .013 * (u - .5)), y0 - .010 - .006 * math.sin(v * 2), z - .006 - .085 * v - .008 * s * (u - .5)), 3, 6, lambda i, j: (i / 2, j / 5))
    sheet(lambda u, v: (x0 + .010 * math.cos(math.pi * u), y0 - .016 - .007 * math.sin(math.pi * u), z + (v - .5) * .024), 7, 3, lambda i, j: (i / 6, .3 + j / 5)); return co, F, U
