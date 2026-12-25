#!/usr/bin/env python3
"""Genera los juegos PBR (albedo, normal, ORM) de forma procedural y tileable.

Uso: python3 tools/textures/make_textures.py [salida]
ORM = oclusión (R), rugosidad (G), metal (B), el empaquetado que espera Godot.
Son texturas de producción interina: ver docs/GDD.md §3 para el reemplazo por escaneos.
"""
import sys, os
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/textures"

def fbm(n, base, octaves, seed, gain=0.5, stretch=(1, 1)):
    """Ruido fractal tileable: rejilla periódica + interpolación quintica."""
    rng = np.random.default_rng(seed)
    out = np.zeros((n, n)); amp = 1.0; tot = 0.0
    for o in range(octaves):
        fy, fx = int(base * stretch[0] * 2**o), int(base * stretch[1] * 2**o)
        if max(fx, fy) > n: break
        g = rng.random((fy, fx))
        y = np.arange(n) * fy / n; x = np.arange(n) * fx / n
        yi, xi = y.astype(int), x.astype(int)
        ty, tx = y - yi, x - xi
        ty = ty**3 * (ty * (ty * 6 - 15) + 10); tx = tx**3 * (tx * (tx * 6 - 15) + 10)
        a = g[yi % fy][:, xi % fx]; b = g[yi % fy][:, (xi + 1) % fx]
        c = g[(yi + 1) % fy][:, xi % fx]; d = g[(yi + 1) % fy][:, (xi + 1) % fx]
        out += amp * ((a * (1 - tx) + b * tx) * (1 - ty[:, None]) + (c * (1 - tx) + d * tx) * ty[:, None])
        tot += amp; amp *= gain
    out /= tot
    return (out - out.min()) / (np.ptp(out) + 1e-9)

def worley(n, cells, seed):
    """Distancia al primer y segundo punto más cercano, tileable."""
    rng = np.random.default_rng(seed)
    pts = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing="ij"), -1) + rng.random((cells, cells, 2))) / cells
    yy, xx = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij")
    f1 = np.full((n, n), 9.0); f2 = np.full((n, n), 9.0); idx = np.zeros((n, n), int)
    cy, cx = (yy * cells).astype(int), (xx * cells).astype(int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gy, gx = (cy + dy) % cells, (cx + dx) % cells
            p = pts[gy, gx]
            ddy = np.abs(p[..., 0] - yy); ddx = np.abs(p[..., 1] - xx)
            ddy = np.minimum(ddy, 1 - ddy); ddx = np.minimum(ddx, 1 - ddx)
            d = np.hypot(ddy, ddx) * cells
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d)); idx = np.where(closer, gy * cells + gx, idx); f1 = np.where(closer, d, f1)
    return f1, f2, idx

def normal_from(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])       # convención OpenGL (Y+)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5

def mix(a, b, t):
    t = np.clip(t, 0, 1)
    t = t[..., None] if np.ndim(t) == 2 else t
    return np.asarray(a) * (1 - t) + np.asarray(b) * t

def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def save(name, alb, h, rough, strength, metal=0.0, ao=None):
    n = h.shape[0]
    f = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    ao = np.clip(0.55 + 0.45 * sm(0.0, 0.6, h), 0, 1) if ao is None else ao
    f(alb).save(f"{OUT}/{name}_albedo.png"); f(normal_from(h, strength * n / 512)).save(f"{OUT}/{name}_normal.png")
    f(np.dstack([ao, np.broadcast_to(rough, h.shape), np.broadcast_to(metal, h.shape)])).save(f"{OUT}/{name}_orm.png")

def rgb(*c): return np.array(c) / 255.0

def carne(n=1024):
    """Fibras de carne picada/confitada. El color lo decide el shader; aquí va la variación."""
    warp = fbm(n, 4, 4, 1)
    fib = fbm(n, 4, 6, 2, 0.6, (1, 9))
    row = (np.arange(n)[:, None] + (warp * 70).astype(int)) % n
    fib = fib[row, np.arange(n)[None, :]]
    f1, f2, idx = worley(n, 14, 3)
    grain = fbm(n, 32, 4, 4)
    h = 0.5 * fib + 0.3 * sm(0, 0.35, f2 - f1) + 0.2 * grain
    fat = sm(0.60, 0.74, fbm(n, 6, 5, 5))
    alb = mix(rgb(150, 150, 150), rgb(225, 225, 225), h * 0.7 + 0.3 * grain)
    alb = mix(alb, rgb(250, 246, 236), fat * 0.6)
    save("carne", alb, h, np.clip(0.62 - 0.25 * fat + 0.2 * (grain - 0.5), 0, 1), 5.0)

def trompo(n=1024):
    """Capas de bistec apiladas, adobo de achiote y orillas tostadas."""
    y = np.arange(n)[:, None] / n; warp = fbm(n, 5, 5, 11)
    layers = 26
    p = (y * layers + (warp - 0.5) * 1.5) % 1.0
    lid = np.floor(y * layers + (warp - 0.5) * 1.5) % layers
    edge = sm(0.0, 0.22, p) * sm(1.0, 0.72, p)
    var = np.random.default_rng(12).random(layers)[lid.astype(int)]
    g = fbm(n, 24, 5, 13); big = fbm(n, 5, 4, 14)
    h = 0.6 * edge * (0.7 + 0.3 * var) + 0.25 * g + 0.15 * big
    alb = mix(rgb(112, 24, 8), rgb(196, 66, 18), 0.25 + 0.5 * g + 0.25 * var)
    alb = mix(alb, rgb(222, 146, 84), sm(0.72, 0.9, fbm(n, 9, 5, 15)) * 0.6)      # vetas de grasa
    alb = mix(alb * 0.35, alb, sm(0.05, 0.5, edge))
    save("trompo", alb, h, 0.36 + 0.35 * g, 7.0)

def madera(n=1024):
    """Tronco visto de frente: anillos, tajos de machete y grasa embebida."""
    yy, xx = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n), indexing="ij")
    r = np.hypot(xx, yy) + 0.10 * (fbm(n, 3, 4, 21) - 0.5)
    ring = 0.5 + 0.5 * np.sin(r * 95 + 5 * fbm(n, 4, 3, 22)); g = fbm(n, 48, 4, 23)
    cuts = np.zeros((n, n)); rng = np.random.default_rng(24)
    for _ in range(420):                                                    # tajos
        a = rng.normal(0.25, 0.5); cx, cy = rng.normal(0, .36, 2); L = rng.uniform(.07, .24)
        u = (xx - cx) * np.cos(a) + (yy - cy) * np.sin(a); v = -(xx - cx) * np.sin(a) + (yy - cy) * np.cos(a)
        cuts = np.maximum(cuts, np.exp(-(v / 0.0032) ** 2) * (np.abs(u) < L) * rng.uniform(.35, 1))
    h = 0.55 + 0.12 * ring + 0.13 * g - 0.5 * cuts
    alb = mix(rgb(112, 74, 42), rgb(176, 130, 82), 0.45 * ring + 0.45 * g)
    greasy = sm(0.75, 0.1, r + 0.35 * (fbm(n, 5, 4, 25) - .5))
    alb = mix(alb, alb * rgb(150, 122, 96), greasy); alb = mix(alb, rgb(44, 26, 14), cuts * 0.75)
    save("madera", alb, h, np.clip(0.78 - 0.36 * greasy + 0.1 * g, 0, 1), 6.0)

def acero(n=1024):
    """Lámina de acero inoxidable tallada con fibra: rayas finas, huellas y golpes."""
    br = fbm(n, 2, 8, 31, 0.8, (128, 1)); swirl = fbm(n, 8, 5, 32); sm_ = sm(0.5, 0.8, fbm(n, 4, 5, 33))
    h = 0.5 + 0.10 * br + 0.14 * fbm(n, 3, 2, 34)
    alb = mix(rgb(176, 176, 172), rgb(208, 207, 202), br); alb = mix(alb, rgb(160, 146, 124), 0.08 * sm_)
    save("acero", alb, h, np.clip(0.30 + 0.16 * br + 0.07 * sm_ + 0.08 * swirl, 0, 1), 2.0, 1.0, np.ones((n, n)))

def asfalto(n=1024):
    """Asfalto parchado. La altura decide dónde se encharca en el shader."""
    f1, f2, idx = worley(n, 96, 41); tone = np.random.default_rng(42).random(96 * 96)[idx]
    stones = 1 - sm(0.15, 0.62, f1); low = fbm(n, 3, 4, 43)
    c1, c2, _ = worley(n, 5, 44); w = fbm(n, 12, 4, 45)
    crack = 1 - sm(0.0, 0.035, np.abs(c2 - c1) + 0.05 * (w - 0.4)); crack *= sm(0.45, 0.6, fbm(n, 3, 3, 46))
    h = 0.45 * low + 0.35 * stones + 0.1 * tone - 0.4 * crack
    alb = mix(rgb(30, 30, 31), rgb(92, 90, 87), stones * (0.35 + 0.65 * tone)); alb = mix(alb, rgb(16, 16, 17), crack)
    save("asfalto", alb, h, 0.9 - 0.1 * tone, 6.0)

def banqueta(n=1024):
    """Concreto de banqueta con juntas y chicles."""
    g = fbm(n, 48, 4, 51); big = fbm(n, 4, 5, 52); u = np.arange(n) / n
    j = np.minimum(np.abs((u * 2) % 1 - 0.5), 1) ; joint = 1 - sm(0.004, 0.014, 0.5 - np.abs(((u * 2) % 1) - 0.5))
    J = np.maximum(joint[:, None], joint[None, :])
    gum = np.zeros((n, n)); rng = np.random.default_rng(53); yy, xx = np.mgrid[0:n, 0:n] / n
    for _ in range(26):
        cy, cx = rng.random(2); gum = np.maximum(gum, 1 - sm(0.005, 0.011, np.hypot(yy - cy, xx - cx)))
    h = 0.6 + 0.2 * g + 0.15 * big - 0.6 * J + 0.05 * gum
    alb = mix(rgb(96, 93, 88), rgb(146, 141, 132), 0.5 * g + 0.5 * big); alb = mix(alb, rgb(40, 38, 36), np.maximum(J * .8, gum * .7))
    save("banqueta", alb, h, 0.85 - 0.12 * big, 4.0)

def tortilla(n=512):
    """Tortilla de maíz: poro fino y manchas del comal."""
    g = fbm(n, 40, 4, 61); blot = fbm(n, 9, 5, 62); f1, _, _ = worley(n, 26, 63)
    spot = sm(0.66, 0.86, blot) * sm(0.7, 0.2, f1)
    h = 0.5 + 0.22 * g + 0.25 * fbm(n, 7, 3, 64)
    alb = mix(rgb(222, 192, 132), rgb(240, 218, 166), g * 0.6 + 0.4 * blot); alb = mix(alb, rgb(116, 70, 30), spot * 0.85)
    save("tortilla", alb, h, 0.82, 3.0)

def lona(n=1024):
    """Lona de rafia plastificada: trama y arrugas largas."""
    y, x = np.mgrid[0:n, 0:n] / n
    weave = 0.5 + 0.25 * np.sin(x * 2 * np.pi * 128) * np.sign(np.sin(y * 2 * np.pi * 64)) + 0.25 * np.sin(y * 2 * np.pi * 128)
    wr = 1 - np.abs(fbm(n, 3, 4, 71) - 0.5) * 2; g = fbm(n, 5, 5, 72)
    h = 0.12 * weave + 0.88 * wr
    alb = mix(rgb(178, 178, 178), rgb(238, 238, 238), 0.7 * g + 0.3 * weave)
    save("lona", alb, h, 0.42 + 0.2 * g, 5.0)

def pared(n=1024):
    """Muro de aplanado con pintura vieja, humedad y desconchones."""
    g = fbm(n, 40, 4, 81); big = fbm(n, 3, 6, 82); chip = sm(0.62, 0.66, fbm(n, 6, 6, 83))
    h = 0.6 + 0.2 * g + 0.15 * big - 0.3 * chip
    alb = mix(rgb(150, 140, 122), rgb(196, 186, 164), 0.6 * big + 0.4 * g); alb = mix(alb, rgb(112, 104, 94), chip)
    alb = alb * (0.7 + 0.3 * sm(0.2, 0.7, fbm(n, 2, 4, 84)))[..., None]
    save("pared", alb, h, 0.88, 4.0)

def lamina(n=1024):
    """Lámina pintada del puesto: esmalte con rayones y óxido en los golpes."""
    r = sm(0.80, 0.90, fbm(n, 7, 6, 91)); g = fbm(n, 64, 3, 92); s = sm(0.80, 0.86, fbm(n, 2, 7, 93, .8, (24, 1)))
    h = 0.6 + 0.05 * g + 0.15 * fbm(n, 3, 2, 94) - 0.2 * r - 0.06 * s
    alb = mix(rgb(236, 236, 236), rgb(214, 214, 214), g); alb = mix(alb, rgb(150, 150, 148), s * .6); alb = mix(alb, rgb(104, 50, 22), r * .9)
    save("lamina", alb, h, np.clip(0.30 + 0.5 * r + 0.08 * g, 0, 1), 3.0)

def salsas(n=512):
    """Salsa molcajeteada: semillas, piel de chile y brillo. Neutra; el color va por material."""
    f1, _, idx = worley(n, 22, 101); g = fbm(n, 10, 5, 102); seeds = (1 - sm(0.12, 0.2, f1)) * (np.random.default_rng(1).random(22 * 22)[idx] > .72)
    h = 0.5 * g + 0.3 * (1 - sm(0, .6, f1)) + 0.2 * seeds
    alb = mix(rgb(150, 150, 150), rgb(245, 245, 245), g); alb = mix(alb, rgb(255, 240, 200), seeds)
    save("salsa", alb, h, 0.18 + 0.25 * g, 4.0)

JOBS = [carne, trompo, madera, acero, asfalto, banqueta, tortilla, lona, pared, lamina, salsas]

def _run(j): j(); return j.__name__

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor() as ex:
        for name in ex.map(_run, JOBS): print("ok", name)
