#!/usr/bin/env python3
"""Pinta los letreros: el rótulo del título, la barda, la cenefa de la lona, las cartulinas, la pinza y el disco.
Uso: python3 tools/make_signs.py carpeta_con_ttf   (shrikhand.ttf y permanent-marker.ttf)
Necesita pillow y numpy."""
import os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
F = sys.argv[1]; HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); UI = f"{HERE}/assets/ui"; TX = f"{HERE}/assets/textures"
os.makedirs(UI, exist_ok=True); rng = np.random.default_rng(5)
font = lambda n, s: ImageFont.truetype(f"{F}/{n}.ttf", int(s))
def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def ramp(size, stops):
    y = np.linspace(0, 1, size[1])[:, None]; c = np.stack([np.interp(y[:, 0], [s[0] for s in stops], [rgb(s[1])[k] for s in stops]) for k in range(3)], 1)
    return Image.fromarray(np.repeat(c[:, None], size[0], 1).astype("uint8"))
def cloud(w, h, cell, seed=0):
    r = np.random.default_rng(seed); a = np.zeros((h, w)); 
    for k in (1, 2, 4): a += np.asarray(Image.fromarray((r.random((max(2, h * k // cell), max(2, w * k // cell))) * 255).astype("uint8")).resize((w, h), Image.BICUBIC)).astype(float) / 255 / k
    return a / a.max()

def rotulo(text, f, stops, block, depth, line, lw, shine="fff7d0", bend=0.0, float_=True):
    """Letra de rotulista: relleno degradado, filo claro, contorno y bloque de sombra en diagonal."""
    b = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=f, stroke_width=lw); pad = depth + lw + 40
    w, h = b[2] - b[0] + 2 * pad, b[3] - b[1] + 2 * pad + int(abs(bend)); m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m); d.text((pad - b[0], pad - b[1]), text, font=f, fill=255)
    if bend:
        a = np.asarray(m); o = np.zeros_like(a)
        for x in range(w): s = int(bend * (2 * x / w - 1) ** 2); o[:, x] = np.roll(a[:, x], s)
        m = Image.fromarray(o)
    grow = lambda im, r: im.filter(ImageFilter.GaussianBlur(r * .55)).point(lambda v: min(255, max(0, int((v - 18) * 6))))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0)); edge = grow(m, lw); blk = np.zeros((h, w), "uint8"); e = np.asarray(edge)
    for i in range(depth + 1): blk = np.maximum(blk, np.roll(np.roll(e, i, 0), int(i * .8), 1))
    if float_: sh = Image.fromarray(blk).filter(ImageFilter.GaussianBlur(14)); out.paste(Image.new("RGBA", (w, h), (0, 0, 0, 255)), (10, 16), sh.point(lambda v: int(v * .55)))
    out.paste(ramp((w, h), block).convert("RGBA"), (0, 0), Image.fromarray(blk)); out.paste(Image.new("RGBA", (w, h), rgb(line) + (255,)), (0, 0), edge); out.paste(ramp((w, h), stops).convert("RGBA"), (0, 0), m)
    # filo de luz arriba a la izquierda, como el último pincelazo
    k = max(3, lw // 2); inner = m.filter(ImageFilter.MinFilter(2 * (k // 2) + 3)); hi = ImageChops.subtract(inner, ImageChops.offset(inner, k, k)); out.paste(Image.new("RGBA", (w, h), rgb(shine) + (255,)), (0, 0), hi.point(lambda v: int(v * .92))); return out

def paint(im, strength=.10, seed=1):
    """Brochazos y desgaste: que se note la mano."""
    a = np.asarray(im).astype(float); w, h = im.size; s = np.asarray(Image.fromarray((np.random.default_rng(seed).random((h, max(2, w // 60))) * 255).astype("uint8")).resize((w, h), Image.BICUBIC)).astype(float) / 255
    a[..., :3] *= 1 - strength + 2 * strength * (.5 * s + .5 * cloud(w, h, 90, seed))[..., None]; return Image.fromarray(a.clip(0, 255).astype("uint8"), im.mode)

def titulo():
    K = 2; big = rotulo("La Última", font("shrikhand", 205 * K), [(0, "fff04a"), (.42, "ffd21f"), (.55, "ff9a1a"), (1, "f0301c")], [(0, "12306e"), (1, "0a1c46")], 20 * K, "14100e", 9 * K, bend=-26 * K)
    small = rotulo("y Nos Vamos", font("shrikhand", 104 * K), [(0, "ffffff"), (.6, "fff3d6"), (1, "ffd9a0")], [(0, "7a0f34"), (1, "520a24")], 9 * K, "14100e", 6 * K, "ffffff")
    W, H = max(big.width, small.width) + 160 * K, 470 * K; c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # listón rosa mexicano detrás del segundo renglón
    y = 292 * K; x0, x1 = 118 * K, 118 * K + small.width - 60 * K; h = 128 * K; d = ImageDraw.Draw(c)
    for s in (1, -1):
        e = x0 if s > 0 else x1; d.polygon([(e + s * 34 * K, y + 24 * K), (e - s * 74 * K, y + 32 * K), (e - s * 40 * K, y + 32 * K + h / 2), (e - s * 80 * K, y + 32 * K + h), (e + s * 34 * K, y + h + 20 * K)], fill=rgb("9c1246") + (255,), outline=rgb("14100e") + (255,), width=4 * K)
    d.polygon([(x0, y), (x1, y - 6 * K), (x1, y + h - 2 * K), (x0, y + h)], fill=rgb("ee1f6e") + (255,), outline=rgb("14100e") + (255,), width=5 * K)
    for o in (11, h / K - 15): d.line([(x0 + 12 * K, y + o * K), (x1 - 12 * K, y + (o - 5) * K)], fill=rgb("ffd21f") + (255,), width=3 * K)
    c.alpha_composite(big, (0, 0)); c.alpha_composite(small, (62 * K, y + h // 2 - small.height // 2 - 4 * K))
    c = paint(c, .07).rotate(4, Image.BICUBIC, expand=True); c = c.crop(c.getbbox()); w = 1180; c.resize((w, c.height * w // c.width), Image.LANCZOS).save(f"{UI}/titulo.png"); print("titulo", w, c.height * w // c.width)

def barda():
    """Pared del local: guardapolvo de color y rótulos deslavados."""
    W, H = 2048, 700; im = Image.new("RGB", (W, H), rgb("d9c9a3")); d = ImageDraw.Draw(im); d.rectangle((0, 430, W, H), fill=rgb("0f5f63")); d.rectangle((0, 418, W, 432), fill=rgb("b3202a")); im = im.convert("RGBA")
    def put(i, cx, cy): im.alpha_composite(i, (int(cx - i.width / 2), int(cy - i.height / 2)))
    put(rotulo("Tacos", font("shrikhand", 270), [(0, "f7d02a"), (.5, "f0921e"), (1, "c8231c")], [(0, "173a7a"), (1, "102a58")], 20, "1a1512", 9, bend=-24, float_=False), 1040, 190)
    put(rotulo("suadero · tripa", font("shrikhand", 66), [(0, "b3202a"), (1, "8c141e")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 330, 130); put(rotulo("longaniza", font("shrikhand", 66), [(0, "173a7a"), (1, "102a58")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 340, 250)
    put(rotulo("al pastor", font("shrikhand", 96), [(0, "ef6a1a"), (1, "b3202a")], [(0, "f2e2b4"), (1, "f2e2b4")], 6, "1a1512", 5, float_=False), 1720, 140); put(rotulo("¡Provecho!", font("shrikhand", 66), [(0, "0f5f63"), (1, "0b4447")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 1725, 275)
    put(rotulo("La Última y Nos Vamos", font("shrikhand", 92), [(0, "fff0c0"), (1, "f7d02a")], [(0, "08383b"), (1, "08383b")], 9, "0a2a2c", 5, float_=False), 1024, 560)
    a = np.asarray(im.convert("RGB")).astype(float); n = cloud(W, H, 260, 3)[..., None]; g = cloud(W, H, 22, 4)[..., None]; low = np.linspace(0, 1, H)[:, None, None] ** 4
    a = a * (.62 + .5 * n) * (.90 + .18 * g) * (1 - .45 * low); chip = (cloud(W, H, 46, 9) > .86)[..., None]; a = np.where(chip, a * .55 + np.array([120, 112, 100]) * .4, a); Image.fromarray(a.clip(0, 255).astype("uint8")).save(f"{TX}/barda.png")
    # cenefa de la lona
    W, H = 2048, 200; c = Image.new("RGBA", (W, H), rgb("b3121f") + (255,)); d = ImageDraw.Draw(c); d.rectangle((0, 0, W, 12), fill=rgb("f2e6c8")); 
    t = rotulo("Tacos «La Última»   suadero · tripa · pastor", font("shrikhand", 88), [(0, "ffffff"), (.6, "fff0b0"), (1, "ffd23a")], [(0, "3d060c"), (1, "3d060c")], 7, "2a0508", 4); c.alpha_composite(t, ((W - t.width) // 2, 88 - t.height // 2))
    a = np.asarray(c).copy(); yy, xx = np.mgrid[0:H, 0:W]; a[..., 3] = np.where(yy < H - 34 + 26 * np.abs(np.sin(xx * np.pi / 128)), 255, 0); n = cloud(W, H, 120, 8)[..., None]; a[..., :3] = (a[..., :3] * (.72 + .36 * n)).clip(0, 255); Image.fromarray(a).save(f"{TX}/cenefa.png")

def papel(mask, seed):
    """Cartulina blanca (el juego la tiñe): grano, dobleces y sombra propia."""
    w, h = mask.size; v = 246 - 16 * cloud(w, h, 150, seed) - 5 * np.random.default_rng(seed).random((h, w)); y, x = np.mgrid[0:h, 0:w]; v += 7 * np.tanh((x * .9 + y * .35 - w * .55) / 5) - 4
    e = np.asarray(mask.filter(ImageFilter.GaussianBlur(5))).astype(float) / 255; v *= .86 + .14 * e.clip(0, 1); a = np.dstack([v] * 3 + [np.asarray(mask).astype(float)]).clip(0, 255).astype("uint8"); sh = Image.new("RGBA", (w, h), (0, 0, 0, 0)); sh.paste((0, 0, 0, 120), (5, 9), mask.filter(ImageFilter.GaussianBlur(7))); sh.alpha_composite(Image.fromarray(a)); return sh
def cartulinas():
    K = 3; m = Image.new("L", (720 * K, 720 * K), 0); n = 18; pts = []
    for i in range(2 * n): r = (342 if i % 2 == 0 else 262) * K * (1 + .035 * rng.uniform(-1, 1)); a = np.pi * i / n + .015 * rng.uniform(-1, 1); pts.append((360 * K + r * np.cos(a), 355 * K + r * np.sin(a)))
    ImageDraw.Draw(m).polygon(pts, fill=255); papel(m.resize((720, 720), Image.LANCZOS), 2).save(f"{UI}/estrella.png")
    for k in range(2):
        m = Image.new("L", (460 * K, 280 * K), 0); e = lambda: rng.uniform(-4, 4) * K; ImageDraw.Draw(m).polygon([(16 * K + e(), 14 * K + e()), (230 * K, 13 * K + e()), (442 * K + e(), 15 * K + e()), (441 * K + e(), 258 * K + e()), (220 * K, 260 * K + e()), (18 * K + e(), 257 * K + e())], fill=255); papel(m.resize((460, 280), Image.LANCZOS), 6 + k).save(f"{UI}/cartulina_{k}.png")
def pinza():
    w, h, K = 34, 96, 4; im = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im); g = np.asarray(ramp((w * K, h * K), [(0, "c99a5e"), (1, "a87440")])).astype(float) * (.78 + .34 * np.asarray(Image.fromarray((rng.random((3, w)) * 255).astype("uint8")).resize((w * K, h * K), Image.BICUBIC)) / 255)[..., None]
    m = Image.new("L", im.size, 0); q = ImageDraw.Draw(m); q.polygon([(5 * K, 2 * K), (15 * K, 2 * K), (16 * K, 92 * K), (8 * K, 94 * K), (4 * K, 40 * K)], fill=255); q.polygon([(19 * K, 2 * K), (29 * K, 2 * K), (30 * K, 40 * K), (26 * K, 94 * K), (18 * K, 92 * K)], fill=235); im.paste(Image.fromarray(g.clip(0, 255).astype("uint8")), (0, 0), m); d.rounded_rectangle((2 * K, 40 * K, 32 * K, 50 * K), 4 * K, fill=rgb("8d9196") + (255,)); d.line((4 * K, 43 * K, 30 * K, 43 * K), fill=rgb("dfe3e6") + (255,), width=K); im.resize((w, h), Image.LANCZOS).save(f"{UI}/pinza.png")
def disco():
    """Disco quemado: anillos tornasol que cambian con el ángulo."""
    N = 720; y, x = (np.mgrid[0:N, 0:N] - N / 2 + .5) / (N / 2); r = np.hypot(x, y); a = np.arctan2(y, x); hue = (r * 1.6 + .35 * np.cos(2 * a)) % 1; beam = np.exp(-((np.abs(np.sin(a - .7)) / .30) ** 2)) + .8 * np.exp(-((np.abs(np.sin(a + .95)) / .16) ** 2))
    c = np.stack([.5 + .5 * np.cos(2 * np.pi * (hue - k)) for k in (0, .33, .67)], -1); s = .60 + .10 * np.cos(4 * a) + .03 * np.sin(r * 420); col = s[..., None] * np.array([.92, .95, 1.0]) + beam[..., None] * (c * .42 - .02) ; col = np.where((r < .36)[..., None], col * .92 + .06, col); col = np.where((np.abs(r - .36) < .006)[..., None], .42, col)
    al = ((r < .985) & (r > .135)).astype(float); al = np.where(r < .30, np.where(r > .135, .55, 0), al); im = Image.fromarray((np.dstack([col, al]).clip(0, 1) * 255).astype("uint8")); im.resize((360, 360), Image.LANCZOS).save(f"{UI}/disco.png")
titulo(); barda(); cartulinas(); pinza(); disco()
