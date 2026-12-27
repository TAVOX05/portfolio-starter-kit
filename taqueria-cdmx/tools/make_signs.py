#!/usr/bin/env python3
"""Pinta los letreros: el rótulo del título, la barda, la cenefa de la lona, las cartulinas, la pinza y el disco.
Uso: python3 tools/make_signs.py carpeta_con_ttf   [titulo,barda,…] [muestra.png]   (shrikhand, permanent-marker, bowlby-one y lobster, .ttf)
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

def esmalte(m, f_ramp, block, depth, line, lw, shine="fff7d0"):
    """Lo mismo que `rotulo`, pero en dos piezas: atrás (sombra y contorno) y cara. El juego las mueve por separado."""
    w, h = m.size; grow = lambda im, r: im.filter(ImageFilter.GaussianBlur(r * .55)).point(lambda v: min(255, max(0, int((v - 18) * 6))))
    e = np.asarray(grow(m, lw)); blk = np.zeros((h, w), "uint8")
    for i in range(depth + 1): blk = np.maximum(blk, np.roll(np.roll(e, i, 0), int(i * .7), 1))
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0)); sh = Image.fromarray(blk).filter(ImageFilter.GaussianBlur(16)); back.paste(Image.new("RGBA", (w, h), (0, 0, 0, 255)), (8, 18), sh.point(lambda v: int(v * .6)))
    back.paste(ramp((w, h), block).convert("RGBA"), (0, 0), Image.fromarray(blk)); back.paste(Image.new("RGBA", (w, h), rgb(line) + (255,)), (0, 0), Image.fromarray(e))
    face = Image.new("RGBA", (w, h), (0, 0, 0, 0)); face.paste(f_ramp.convert("RGBA"), (0, 0), m)
    k = max(3, lw // 2); inner = m.filter(ImageFilter.MinFilter(2 * (k // 2) + 5)); hi = ImageChops.subtract(inner, ImageChops.offset(inner, k, k)); lo = ImageChops.subtract(inner, ImageChops.offset(inner, -k, -k))
    face.paste(Image.new("RGBA", (w, h), (120, 20, 10, 255)), (0, 0), lo.point(lambda v: int(v * .35))); face.paste(Image.new("RGBA", (w, h), rgb(shine) + (255,)), (0, 0), hi.point(lambda v: int(v * .92))); return back, face

def titulo():
    """El rótulo «Tacos el Paisa» por piezas: placa con focos, listón, letras, trompo (la «i») y piña. Todo a un atlas."""
    import json
    K = 2; W, H = 1200, 620; piezas = {}; crudas = {}; focos = []; big = font("shrikhand", 322 * K); base = 506; ink = "1a0d0a"
    def add(name, im, x, y):           # x, y: esquina de `im` en el rótulo, a escala 1
        b = im.getbbox(); im = im.crop(b); crudas[name] = (im, x * K + b[0], y * K + b[1]); im = im.resize((max(1, im.width // K), max(1, im.height // K)), Image.LANCZOS); piezas[name] = (im, x + b[0] / K, y + b[1] / K)
    # --- placa: lámina esmaltada con rayos y marco crema
    x0, y0, x1, y1 = 44, 120, 1156, 576; pw, ph = x1 - x0, y1 - y0; pad = 40; w, h = (pw + 2 * pad) * K, (ph + 2 * pad) * K; c = Image.new("RGBA", (w, h), (0, 0, 0, 0)); box = lambda g: (int((pad + g) * K), int((pad + g) * K), int((pad + pw - g) * K), int((pad + ph - g) * K))
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle(box(0), 78 * K, fill=255); c.paste(Image.new("RGBA", (w, h), (0, 0, 0, 255)), (0, 14 * K), m.filter(ImageFilter.GaussianBlur(11 * K)).point(lambda v: int(v * .7)))
    d = ImageDraw.Draw(c); d.rounded_rectangle((box(0)[0], box(0)[1] + 9 * K, box(0)[2], box(0)[3] + 9 * K), 78 * K, fill=rgb("5a0d12") + (255,)); c.paste(ramp((w, h), [(0, "fff3cf"), (.5, "f4dca4"), (1, "d9b36c")]).convert("RGBA"), (0, 0), m)
    d.rounded_rectangle(box(0), 78 * K, outline=rgb(ink) + (255,), width=4 * K); d.rounded_rectangle(box(37), 46 * K, fill=rgb(ink) + (255,))
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle(box(42), 42 * K, fill=255); yy, xx = np.mgrid[0:h, 0:w].astype(float); cx, cy = w / 2, h * .62; a = np.arctan2(yy - cy, xx - cx); r = np.hypot((xx - cx) / w, (yy - cy) / h); ray = (.5 + .5 * np.tanh(9 * np.sin(a * 14)))[..., None]
    col = np.array(rgb("b0101f")) * (1 - ray) + np.array(rgb("d32a20")) * ray; col = col + np.exp(-(r / .30) ** 2)[..., None] * np.array([48, 58, 14]); col *= (1.06 - .75 * r ** 1.5)[..., None]; c.paste(Image.fromarray(col.clip(0, 255).astype("uint8")).convert("RGBA"), (0, 0), m)
    d.rounded_rectangle(box(50), 36 * K, outline=rgb("ffcf3a") + (255,), width=3 * K); add("placa", paint(c, .06, 3), x0 - pad, y0 - pad)
    # focos sobre el marco, repartidos parejo por la orilla
    g, R = 18.5, 78 - 18.5; L, T, RR, B = x0 + g, y0 + g, x1 - g, y1 - g; pts = []
    for (ax, ay, a0) in ((RR - R, T + R, -90), (RR - R, B - R, 0), (L + R, B - R, 90), (L + R, T + R, 180)): pts += [(ax + R * np.cos(np.radians(a0 + q)), ay + R * np.sin(np.radians(a0 + q))) for q in range(0, 91, 3)]
    pts.append(pts[0]); pts = np.array(pts); acc = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]; n = 51
    for i in range(n): q = acc[-1] * i / n; focos.append([round(float(np.interp(q, acc, pts[:, 0])), 1), round(float(np.interp(q, acc, pts[:, 1])), 1)])
    # --- letras de «Pa·sa»: la «i» es un trompo
    x = 112.0; letters = []; fill = [(0, "fff56a"), (.34, "ffe02a"), (.56, "ffab1c"), (1, "f2401c")]; done = {}
    for ch in "Paisa":
        if ch == "i": letters.append(["i", round(x + 72, 1), base]); x += 160; continue
        adv = big.getlength(ch) / K
        if ch not in done:
            b = big.getbbox(ch, anchor="ls"); q = 60 * K; m = Image.new("L", (b[2] - b[0] + 2 * q, b[3] - b[1] + 2 * q), 0); ImageDraw.Draw(m).text((q - b[0], q - b[1]), ch, font=big, fill=255, anchor="ls"); k = 322 * K; o = np.asarray(ramp((m.width, k), fill)); top = q - b[1] - int(.74 * k); rr = np.zeros((m.height, m.width, 3), "uint8"); idx = np.clip(np.arange(m.height) - top, 0, k - 1); rr = o[idx]
            bk, fc = esmalte(m, Image.fromarray(rr), [(0, "123a7c"), (1, "081a44")], 22 * K, ink, 10 * K); done[ch] = 1
            add(ch + "0", bk, b[0] / K - q / K, b[1] / K - q / K); add(ch + "1", paint(fc, .06, ord(ch)), b[0] / K - q / K, b[1] / K - q / K)
        letters.append([ch, round(x, 1), base]); x += adv - 4
    print("ancho de Paisa", x)
    # --- el trompo: capas de carne que se mueven solas en el juego; origen abajo al centro
    hh, tw = 182, 80; q = 60; w, h = (2 * tw + 2 * q) * K, (hh + 2 * q) * K; m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m); X = lambda v: (tw + q + v) * K; Y = lambda v: (hh + q + v) * K; caps = 9; wid = lambda u: 34 + 46 * np.sin(np.clip(u * 1.02 + .08, 0, 1) * np.pi * .56) ** 1.1 - 10 * max(0, u - .82) / .18   # u: 0 abajo, 1 arriba
    layer = Image.new("RGB", (w, h), rgb("5e130c")); ld = ImageDraw.Draw(layer)
    a = np.asarray(layer).astype(float).copy(); yy, xx = np.mgrid[0:h, 0:w].astype(float); gx, gy = xx / K - tw - q, yy / K - hh - q; mk = np.zeros((h, w), bool); veta = cloud(w, h, 60, 21)
    for i in range(caps):
        u0, u1 = i / caps, (i + 1) / caps; y_b, y_t = -14 - (hh - 14) * u0, -14 - (hh - 14) * u1; ww = wid((u0 + u1) / 2) + (4 if i % 2 else -1); r1, r2 = rng.uniform(0, 6, 2)
        up = y_t + 1.6 * np.sin(gx * .11 + r1) + 1.2 * np.sin(gx * .27 + r2); dn = y_b + 1.6 * np.sin(gx * .11 + r2); v = np.clip((gy - up) / (dn - up), 0, 1); edge = ww * (1 - .16 * np.abs(2 * v - 1) ** 3); inn = (gy >= up - 1) & (gy <= dn + 1) & (np.abs(gx) <= edge); mk |= inn
        k_ = gx / ww; li = .34 + .78 * np.exp(-((k_ + .30) / .42) ** 2) + .30 * np.exp(-((k_ - .92) / .16) ** 2); li = li * (1.12 - .62 * v ** 2.2) * (.80 + .34 * veta); hot = np.clip(li, 0, 1.25)[..., None]
        c_ = np.where(hot < .62, np.array(rgb("5a120a")) + (np.array(rgb("cf4312")) - np.array(rgb("5a120a"))) * hot / .62, np.array(rgb("cf4312")) + (np.array(rgb("ffb648")) - np.array(rgb("cf4312"))) * (hot - .62) / .55); c_ = np.where((v < .16)[..., None] & (hot > .7), np.array(rgb("ffe0a0")), c_); c_ = np.where((v > .90)[..., None], np.array(rgb("43100a")), c_); a = np.where(inn[..., None], c_, a)
    layer = Image.fromarray(a.clip(0, 255).astype("uint8")); ld = ImageDraw.Draw(layer); m = Image.fromarray((mk * 255).astype("uint8")); d = ImageDraw.Draw(m)
    d.rounded_rectangle((X(-46), Y(-14), X(46), Y(0)), 6 * K, fill=255); ld.rectangle((X(-60), Y(-13), X(60), Y(6)), fill=rgb("cfd6dc")); ld.rectangle((X(-60), Y(-6), X(60), Y(6)), fill=rgb("7f8a93"))
    bk, fc = esmalte(m, layer, [(0, "123a7c"), (1, "081a44")], 22 * K, ink, 10 * K, "ffe2a0"); add("i0", bk, -tw - q, -hh - q); add("i1", fc, -tw - q, -hh - q)
    # --- la piña, que hace de punto
    w, h = 220 * K, 220 * K; m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m); layer = Image.new("RGB", (w, h), rgb("2f9e3f")); ld = ImageDraw.Draw(layer); P = lambda a, b: ((110 + a) * K, (150 + b) * K)
    for a, l in ((-62, 40), (62, 40), (-38, 54), (38, 54), (-16, 64), (16, 64), (0, 70)):
        t = np.radians(a); tip = P(l * np.sin(t), -28 - l * np.cos(t)); nx, ny = np.cos(t) * 9, np.sin(t) * 9; poly = [P(-nx, -26 - ny), tip, P(nx, -26 + ny)]; d.polygon(poly, fill=255); ld.polygon(poly, fill=rgb("35b24a" if a < 1 else "1f7f36")); ld.line([P(0, -26), tip], fill=rgb("176a2b"), width=2 * K)
    d.ellipse((*P(-40, -40), *P(40, 36)), fill=255); e = Image.new("L", (w, h), 0); ImageDraw.Draw(e).ellipse((*P(-40, -40), *P(40, 36)), fill=255); yy, xx = np.mgrid[0:h, 0:w].astype(float); gx, gy = (xx / K - 110) / 40, (yy / K - 148) / 38; z = np.sqrt(np.clip(1 - gx ** 2 - gy ** 2, 0, 1)); li = np.clip(.45 + .5 * (-gx * .5 - gy * .6 + z * .6), 0, 1.15)[..., None]; cross = np.minimum(np.abs(np.sin((gx + gy) * 6.5)), np.abs(np.sin((gx - gy) * 6.5)))[..., None]
    pc = np.array([255, 196, 40]) * (.45 + .6 * li) * (.62 + .38 * np.clip(cross * 5, 0, 1)); layer.paste(Image.fromarray(pc.clip(0, 255).astype("uint8")), (0, 0), e)
    bk, fc = esmalte(m, layer, [(0, "123a7c"), (1, "081a44")], 14 * K, ink, 9 * K); add("o0", bk, -110, -186); add("o1", fc, -110, -186)
    # --- listón con «Tacos el»
    f = font("shrikhand", 128 * K); t = "Tacos el"; b = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), t, font=f, anchor="ls"); tw = b[2] - b[0]; rh = 142 * K; ex = 96 * K; pad = 30 * K; w, h = tw + 2 * ex + 2 * pad + 50 * K, rh + 2 * pad + 90 * K; c = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(c); lx, rx = pad + ex, w - pad - ex; y = pad + 20 * K
    for s_ in (1, -1):
        e0 = lx if s_ > 0 else rx; tail = [(e0 + s_ * 40 * K, y + 26 * K), (e0 - s_ * 88 * K, y + 34 * K), (e0 - s_ * 50 * K, y + 34 * K + rh / 2), (e0 - s_ * 92 * K, y + 34 * K + rh), (e0 + s_ * 40 * K, y + rh + 22 * K)]; d.polygon(tail, fill=rgb("8e0f43") + (255,)); d.line(tail + [tail[0]], fill=rgb(ink) + (255,), width=5 * K, joint="curve"); d.polygon([(e0, y + rh), (e0 + s_ * 40 * K, y + rh), (e0 + s_ * 40 * K, y + rh + 22 * K)], fill=rgb("4c0522") + (255,))
    face = ramp((w, h), [(0, "ff4f96"), (.45, "f0236f"), (.8, "c9155a"), (1, "c9155a")]).convert("RGBA"); m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rectangle((lx, y, rx, y + rh), fill=255); sh = m.filter(ImageFilter.GaussianBlur(8 * K)); c.paste(Image.new("RGBA", (w, h), (0, 0, 0, 255)), (0, 8 * K), sh.point(lambda v: int(v * .55))); c.paste(face, (0, 0), m); d.rectangle((lx, y, rx, y + rh), outline=rgb(ink) + (255,), width=5 * K)
    for o in (12, 130): d.line([(lx + 8 * K, y + o * K), (rx - 8 * K, y + o * K)], fill=rgb("ffd21f") + (255,), width=3 * K)
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).text(((w - tw) // 2 - b[0] - 4 * K, y + 109 * K), t, font=f, fill=255, anchor="ls"); bk, fc = esmalte(m, ramp((w, h), [(0, "ffffff"), (.55, "fffaf0"), (.75, "ffdf9e"), (1, "ffdf9e")]), [(0, "6e0a32"), (1, "3f041c")], 11 * K, ink, 7 * K, "ffffff"); c.alpha_composite(bk); c.alpha_composite(fc); add("liston", paint(c, .05, 7), 150, 0)
    # --- foco apagado, foco prendido, resplandor y eslabón
    N = 40 * K; yy, xx = (np.mgrid[0:N, 0:N] - N / 2 + .5) / (N / 2); r = np.hypot(xx, yy); ball = np.clip((.60 - r) * 14, 0, 1); rim = np.clip((.82 - r) * 14, 0, 1); hl = np.exp(-(((xx + .2) ** 2 + (yy + .22) ** 2) / .025))
    def foco(core, edge): col = np.array(core) * np.clip(1 - (r / .62) ** 2, 0, 1)[..., None] + np.array(edge) * np.clip((r / .62) ** 2, 0, 1)[..., None] + 200 * hl[..., None]; col = col * ball[..., None] + np.array([70, 42, 20]) * (1 - ball[..., None]); return Image.fromarray(np.dstack([col.clip(0, 255), rim * 255]).astype("uint8"))
    add("foco0", foco((150, 104, 58), (92, 56, 28)), 0, 0); add("foco1", foco((255, 252, 226), (255, 196, 74)), 0, 0)
    N = 128 * K; yy, xx = (np.mgrid[0:N, 0:N] - N / 2 + .5) / (N / 2); r = np.hypot(xx, yy); g = (np.exp(-(r / .22) ** 2) * .55 + np.exp(-(r / .46) ** 2) * .45) * np.clip((1 - r) * 3, 0, 1); im = Image.fromarray(np.dstack([np.full_like(g, 255), 170 + 70 * g, 70 + 130 * g, g * 255]).astype("uint8")).resize((128, 128), Image.LANCZOS); piezas["luz"] = (im, 0, 0)
    c = Image.new("RGBA", (30 * K, 46 * K), (0, 0, 0, 0)); d = ImageDraw.Draw(c); d.rounded_rectangle((5 * K, 3 * K, 25 * K, 43 * K), 10 * K, outline=rgb("2b2622") + (255,), width=8 * K); d.rounded_rectangle((7 * K, 5 * K, 23 * K, 41 * K), 8 * K, outline=rgb("b9ad98") + (255,), width=4 * K); add("eslabon", c, 0, 0)
    # --- atlas por renglones
    AW, x, y, row = 2048, 4, 4, 0; at = {}; order = sorted(piezas, key=lambda n: -piezas[n][0].height)
    for n in order:
        im = piezas[n][0]
        if x + im.width + 4 > AW: x, y, row = 4, y + row + 8, 0
        at[n] = [x, y, im.width, im.height, round(piezas[n][1], 1), round(piezas[n][2], 1)]; x += im.width + 8; row = max(row, im.height)
    AH = (y + row + 4 + 3) // 4 * 4; atlas = Image.new("RGBA", (AW, AH), (0, 0, 0, 0))
    for n in order: atlas.paste(piezas[n][0], (at[n][0], at[n][1]))
    atlas.save(f"{UI}/titulo.png"); json.dump({"ancho": W, "alto": H, "piezas": at, "letras": letters, "focos": focos}, open(f"{HERE}/data/titulo.json", "w"), ensure_ascii=False, separators=(",", ":")); print("titulo", atlas.size)
    # ícono: el trompo del rótulo sobre los rayos. El de Android va en dos capas; el centro (66 %) siempre se ve
    N = 1024; yy, xx = (np.mgrid[0:N, 0:N] - N / 2 + .5) / (N / 2); r = np.hypot(xx, yy); ray = (.5 + .5 * np.tanh(14 * np.sin(np.arctan2(yy - .15, xx) * 10)))[..., None]; col = np.array(rgb("b0101f")) * (1 - ray) + np.array(rgb("e0381f")) * ray
    col = (col + np.exp(-(r / .55) ** 2)[..., None] * np.array([60, 120, 34])) * (1.05 - .42 * r[..., None] ** 2); fondo = Image.fromarray(col.clip(0, 255).astype("uint8")).convert("RGBA")
    fig = Image.new("RGBA", (900, 900), (0, 0, 0, 0))
    for n, dy in (("i0", 0), ("i1", 0), ("o0", -192 * K), ("o1", -192 * K)): im, ax, ay = crudas[n]; fig.alpha_composite(im, (int(450 + ax), int(760 + ay + dy)))
    fig = fig.crop(fig.getbbox()); IC = f"{HERE}/assets/icon"
    def capa(lado, alto, base_=None): c = base_.resize((lado, lado), Image.LANCZOS) if base_ else Image.new("RGBA", (lado, lado), (0, 0, 0, 0)); g = fig.resize((int(fig.width * alto / fig.height), int(alto)), Image.LANCZOS); c.alpha_composite(g, ((lado - g.width) // 2 + int(lado * .012), (lado - g.height) // 2 + int(lado * .01))); return c
    capa(512, 440, fondo).convert("RGB").save(f"{HERE}/icon.png"); capa(192, 165, fondo).save(f"{IC}/icon_192.png"); capa(432, 262).save(f"{IC}/adaptive_fg_432.png"); fondo.resize((432, 432), Image.LANCZOS).convert("RGB").save(f"{IC}/adaptive_bg_432.png")
    # muestra armada, para revisar sin abrir el juego
    if len(sys.argv) > 3:
        o = Image.new("RGBA", (W, H), rgb("20242c") + (255,)); put = lambda n, X, Y: o.alpha_composite(piezas[n][0], (max(0, int(X + piezas[n][1])), max(0, int(Y + piezas[n][2]))))
        put("placa", 0, 0); [put("foco1", fx - 20, fy - 20) for fx, fy in focos]
        for k in "01": [put(c_ + k, lx_, ly_) for c_, lx_, ly_ in letters]
        ix = letters[2][1]; [put("o" + k, ix, base - 192) for k in "01"]; put("liston", 0, 0); o.save(sys.argv[3])

def barda():
    """Pared del local: guardapolvo de color y rótulos deslavados."""
    W, H = 2048, 700; im = Image.new("RGB", (W, H), rgb("d9c9a3")); d = ImageDraw.Draw(im); d.rectangle((0, 430, W, H), fill=rgb("0f5f63")); d.rectangle((0, 418, W, 432), fill=rgb("b3202a")); im = im.convert("RGBA")
    def put(i, cx, cy): im.alpha_composite(i, (int(cx - i.width / 2), int(cy - i.height / 2)))
    put(rotulo("Tacos", font("shrikhand", 270), [(0, "f7d02a"), (.5, "f0921e"), (1, "c8231c")], [(0, "173a7a"), (1, "102a58")], 20, "1a1512", 9, bend=-24, float_=False), 1040, 190)
    put(rotulo("suadero · tripa", font("shrikhand", 66), [(0, "b3202a"), (1, "8c141e")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 330, 130); put(rotulo("longaniza", font("shrikhand", 66), [(0, "173a7a"), (1, "102a58")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 340, 250)
    put(rotulo("al pastor", font("shrikhand", 96), [(0, "ef6a1a"), (1, "b3202a")], [(0, "f2e2b4"), (1, "f2e2b4")], 6, "1a1512", 5, float_=False), 1720, 140); put(rotulo("¡Provecho!", font("shrikhand", 66), [(0, "0f5f63"), (1, "0b4447")], [(0, "e8d9b0"), (1, "e8d9b0")], 0, "f4e8c8", 5, float_=False), 1725, 275)
    put(rotulo("Tacos El Paisa", font("shrikhand", 104), [(0, "fff0c0"), (1, "f7d02a")], [(0, "08383b"), (1, "08383b")], 9, "0a2a2c", 5, float_=False), 1024, 560)
    a = np.asarray(im.convert("RGB")).astype(float); n = cloud(W, H, 260, 3)[..., None]; g = cloud(W, H, 22, 4)[..., None]; low = np.linspace(0, 1, H)[:, None, None] ** 4
    a = a * (.62 + .5 * n) * (.90 + .18 * g) * (1 - .45 * low); chip = (cloud(W, H, 46, 9) > .86)[..., None]; a = np.where(chip, a * .55 + np.array([120, 112, 100]) * .4, a); Image.fromarray(a.clip(0, 255).astype("uint8")).save(f"{TX}/barda.png")
    # cenefa de la lona
    W, H = 2048, 200; c = Image.new("RGBA", (W, H), rgb("b3121f") + (255,)); d = ImageDraw.Draw(c); d.rectangle((0, 0, W, 12), fill=rgb("f2e6c8")); 
    t = rotulo("Tacos «El Paisa»   suadero · tripa · pastor", font("shrikhand", 88), [(0, "ffffff"), (.6, "fff0b0"), (1, "ffd23a")], [(0, "3d060c"), (1, "3d060c")], 7, "2a0508", 4); c.alpha_composite(t, ((W - t.width) // 2, 88 - t.height // 2))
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
def equipo():
    """Todo lo que se compra para el puesto en una sola textura: letreros, permiso, calcomanías y muestras de material."""
    sys.path.insert(0, f"{HERE}/tools/blender"); from equipo_atlas import REG, W, H
    out = Image.new("RGB", (W, H), (90, 90, 90)); size = lambda n: (REG[n][2] - REG[n][0], REG[n][3] - REG[n][1])
    def put(n, im): out.paste(im.convert("RGB").resize(size(n), Image.LANCZOS), REG[n][:2])
    def words(d, at, text, f, fill, stroke=0, line=(0, 0, 0), anchor="mm"): d.text(at, text, font=f, fill=fill, stroke_width=stroke, stroke_fill=line, anchor=anchor)
    def fosfo(n, color, seed):         # cartulina fosforescente con su doblez
        w, h = size(n); im = Image.new("RGB", (w, h), rgb(color)); a = np.asarray(im).astype(float); a *= (.93 + .10 * cloud(w, h, 120, seed))[..., None]; a[:, w // 2 - 1:w // 2 + 1] *= .90; return Image.fromarray(a.clip(0, 255).astype("uint8"))
    ink = (22, 14, 18); mk = lambda s: font("permanent-marker", s)
    im = fosfo("cartulina", "ff2f8e", 1); d = ImageDraw.Draw(im); words(d, (240, 78), "TACOS", mk(118), ink, 3, ink); words(d, (232, 226), "$13", font("bowlby-one", 178), (255, 242, 60), 11, ink)
    words(d, (240, 352), "suadero y longaniza", mk(43), ink, 1, ink); words(d, (240, 408), "¡bien servidos!", mk(43), (255, 255, 255), 2, ink); put("cartulina", im)
    im = fosfo("pasele", "7dff2a", 2); d = ImageDraw.Draw(im); words(d, (256, 82), "¡PÁSELE!", font("bowlby-one", 96), (226, 24, 60), 8, ink); words(d, (256, 194), "aquí es, joven", mk(66), ink, 2, ink); put("pasele", im)
    # letrero de neón: tubo claro con su resplandor sobre negro
    w, h = size("neon"); big = 2; base = np.zeros((h * big, w * big, 3)); base += np.array([10, 7, 16])
    def tube(draw, col, core, r):
        nonlocal base; m = Image.new("L", (w * big, h * big), 0); draw(ImageDraw.Draw(m)); a = np.asarray(m).astype(float) / 255
        for rad, k in ((r * 7, .9), (r * 3, .8)): base += (np.asarray(m.filter(ImageFilter.GaussianBlur(rad))).astype(float) / 255)[..., None] * np.array(rgb(col)) * k
        base[:] = base * (1 - a[..., None]) + a[..., None] * np.array(rgb(core))
    f = font("lobster", 178 * big); tube(lambda d: d.text((w * big * .5, h * big * .44), "Tacos", font=f, fill=255, anchor="mm"), "ff2a7a", "ffd9e6", 9)
    tube(lambda d: d.rounded_rectangle((14 * big, 14 * big, (w - 14) * big, (h - 14) * big), 34 * big, outline=255, width=7 * big), "28c8ff", "d9f6ff", 7); f2 = font("bowlby-one", 34 * big); tube(lambda d: d.text((w * big * .5, h * big * .86), "ABIERTO", font=f2, fill=255, anchor="mm"), "ffb21a", "fff0c8", 5)
    put("neon", Image.fromarray(base.clip(0, 255).astype("uint8")))
    # permiso con marco, sello y firma
    w, h = size("permiso"); im = Image.new("RGB", (w, h), (92, 58, 32)); d = ImageDraw.Draw(im); d.rectangle((0, 0, w - 1, h - 1), outline=(140, 96, 56), width=8); d.rectangle((30, 30, w - 30, h - 30), fill=(248, 243, 228)); d.rectangle((44, 44, w - 44, h - 44), outline=(40, 110, 84), width=5)
    words(d, (w / 2, 96), "PERMISO", font("bowlby-one", 74), (24, 88, 66)); words(d, (w / 2, 158), "para vender tacos", mk(36), ink); d.line((80, 196, w - 80, 196), fill=(170, 160, 140), width=3); words(d, (w / 2, 236), "Tacos el Paisa", font("lobster", 58), (178, 28, 36))
    for y in (290, 316): d.line((84, y, 300, y), fill=(178, 170, 150), width=5)
    st = Image.new("RGBA", (190, 190), (0, 0, 0, 0)); q = ImageDraw.Draw(st); q.ellipse((6, 6, 184, 184), outline=(28, 74, 196, 235), width=10); q.ellipse((24, 24, 166, 166), outline=(28, 74, 196, 235), width=4); q.text((95, 95), "EN REGLA", font=font("bowlby-one", 27), fill=(28, 74, 196, 245), anchor="mm"); st = st.rotate(14, Image.BICUBIC); im.paste(st, (330, 205), st)
    d.line([(96 + 7 * i, 346 + 12 * np.sin(i * 1.7) * (1 - i / 30)) for i in range(28)], fill=(30, 40, 120), width=4); put("permiso", im)
    # banderines de colores con letra
    for i, (c, l) in enumerate(zip(("ff2f8e", "ffe81a", "2fe0ff", "7dff2a", "ff8a1a", "ff2f8e"), "TACOS*")):
        im = fosfo(f"banderin{i}", c, 5 + i); d = ImageDraw.Draw(im); words(d, (64, 78 if l != "*" else 92), l if l != "*" else "$", font("bowlby-one", 104), ink); put(f"banderin{i}", im)
    w, h = size("billete"); im = fosfo("billete", "7fae6c", 20); d = ImageDraw.Draw(im); d.rectangle((10, 10, w - 10, h - 10), outline=(40, 84, 44), width=5); d.ellipse((w / 2 - 52, h / 2 - 52, w / 2 + 52, h / 2 + 52), fill=(210, 226, 190), outline=(40, 84, 44), width=4); words(d, (w / 2, h / 2), "$", font("bowlby-one", 74), (40, 84, 44)); put("billete", im)
    w, h = size("taqueria"); im = ramp((w, h), [(0, "fff2c4"), (.5, "ffe07a"), (1, "ffc14a")]).convert("RGBA"); d = ImageDraw.Draw(im); d.rectangle((0, 0, w - 1, h - 1), outline=rgb("b3121f") + (255,), width=16); t = rotulo("Taquería El Paisa", font("shrikhand", 94), [(0, "e02030"), (1, "a50f1c")], [(0, "3d060c"), (1, "3d060c")], 6, "fff7e0", 6, float_=False); im.alpha_composite(t, ((w - t.width) // 2, h // 2 - t.height // 2)); put("taqueria", im)
    # calcomanías que le dan la vuelta al bote
    w, h = size("calcas"); im = Image.new("RGB", (w, h), (250, 214, 40)); d = ImageDraw.Draw(im); d.rectangle((0, 0, w, 9), fill=(214, 30, 44)); d.rectangle((0, h - 9, w, h), fill=(214, 30, 44))
    for x0 in (0, w // 2):
        words(d, (x0 + 150, h // 2), "PROPINAS", font("bowlby-one", 44), (30, 18, 14)); cx = x0 + 330; d.ellipse((cx - 40, 24, cx + 40, 104), fill=(226, 28, 62), outline=(255, 255, 255), width=5); words(d, (cx, 63), "$", font("bowlby-one", 50), (255, 255, 255))
    put("calcas", im)
    w, h = size("sonido"); im = Image.new("RGB", (w, h), (12, 10, 22)); d = ImageDraw.Draw(im); words(d, (w / 2, h / 2), "SONIDO EL PAISA", font("bowlby-one", 58), (255, 226, 60), 3, (220, 20, 100)); put("sonido", im)
    w, h = size("gas"); im = Image.new("RGB", (w, h), (250, 250, 246)); d = ImageDraw.Draw(im); words(d, (w / 2, h / 2), "GAS", font("bowlby-one", 34), (214, 20, 34)); put("gas", im)
    N = 432; y, x = (np.mgrid[0:N, 0:N] - N / 2 + .5) / (N / 2); r = np.hypot(x, y); a = np.arctan2(y, x); v = np.where(r > .97, .05, np.where(r > .90, .55 + .25 * np.cos(2 * a), np.where(r > .74, .10 + .16 * np.sin((r - .74) / .16 * np.pi), np.where(r > .30, .10 + .10 * r + .03 * np.sin(r * 90), .16 + .30 * np.clip(1 - np.hypot(x + .10, y + .12) / .26, 0, 1)))))
    put("cono", Image.fromarray((np.stack([v, v, v * 1.05], -1) * 255).clip(0, 255).astype("uint8")))
    def tela(n, col, k=.12, cell=30, fn=None):
        w, h = size(n); a = np.ones((h, w, 3)) * np.array(rgb(col)); a *= (1 - k + 2 * k * (cloud(w, h, cell, sum(map(ord, n))) - .25))[..., None]
        if fn: a = fn(a, *np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h)))
        put(n, Image.fromarray(a.clip(0, 255).astype("uint8")))
    grano = lambda f, k: (lambda a, x, y: a * (1 + k * np.sin((x * 1.0 + .04 * np.sin(y * 9)) * f) * np.sin(x * f * .37 + 1))[..., None])
    tela("tabla", "b98d58", .16, 40, lambda a, x, y: a * (1 + .07 * np.sin((y + .010 * np.sin(x * 6)) * 70) + .05 * np.sin((y + .008 * np.sin(x * 4 + 2)) * 173) + .05 * np.sin((y + .01 * np.sin(x * 3)) * 31))[..., None]); tela("palo", "b98a52", .12, 24, grano(60, .10)); tela("palma", "d8b878", .10, 10, lambda a, x, y: a * (.80 + .28 * (np.sin(x * 75) * np.sin(y * 75) > 0))[..., None])
    tela("limon", "4f9a1c", .14, 12); tela("cebolla", "f2ead8", .06, 60, grano(44, .05)); tela("morada", "8c2a63", .12, 60, grano(44, .12)); tela("jitomate", "d8281a", .08, 90); tela("chile", "1f7a24", .10, 50); tela("hoja", "3f7d2c", .16, 26); tela("cilantro", "2f8a1f", .30, 14)
    tela("pina", "d99420", .12, 30, lambda a, x, y: a * (.62 + .55 * np.abs(np.sin((x + y) * 28) * np.sin((x - y) * 28)) ** .5)[..., None])
    tela("moneda", "e0b23c", .08, 20, lambda a, x, y: a * (1 - .35 * (np.abs(np.hypot(x - .5, y - .5) - .40) < .035) - .30 * (np.abs(np.hypot(x - .5, y - .5) - .20) < .03))[..., None]); tela("tortilla", "e8d3a0", .10, 24, lambda a, x, y: a * (1 - .30 * (cloud(a.shape[1], a.shape[0], 22, 40) > .80))[..., None])
    for n, c, k in (("negro", "1c1b20", .10), ("metal", "9a9ca0", .06), ("cromo", "e6e9ee", .03), ("cobre", "e08a4a", .06), ("azul", "1668d8", .08), ("verde", "1c9a4a", .08), ("rojo", "d0202a", .08), ("led", "eaf6ff", .0), ("oro", "f0bc3a", .05), ("blanco", "f0eee8", .05)): tela(n, c, k, 40)
    tela("rejilla", "303038", .05, 30, lambda a, x, y: a * (.55 + .75 * ((np.sin(x * 150) > -.2) | (np.sin(y * 150) > -.2)))[..., None]); out.save(f"{TX}/equipo.png")
def local():
    """El local propio: piso de mosaico y azulejo para el frente del mostrador."""
    N = 512; y, x = np.mgrid[0:N, 0:N]; h = N // 2; chk = ((x // h + y // h) % 2)[..., None]; a = np.where(chk, np.array([226., 214, 190]), np.array([126., 24, 26])); a *= (.90 + .16 * cloud(N, N, 60, 3) - .10 * (cloud(N, N, 14, 4) > .84))[..., None]
    j = np.minimum(np.minimum(x % h, h - 1 - x % h), np.minimum(y % h, h - 1 - y % h)); a = np.where((j < 3)[..., None], np.array([70., 64, 58]), a); Image.fromarray(a.clip(0, 255).astype("uint8")).resize((256, 256), Image.LANCZOS).save(f"{TX}/piso.png")
    # talavera: flor azul y amarilla sobre blanco, un azulejo que se repite
    u, v = (x + .5) / N * 2 - 1, (y + .5) / N * 2 - 1; r = np.hypot(u, v); t = np.arctan2(v, u); a = np.ones((N, N, 3)) * np.array([238., 234, 222]); blue, yel, red = np.array([26., 74, 168]), np.array([240., 176, 34]), np.array([200., 58, 30])
    def put(m, c): a[m] = c
    put(r < .74 + .10 * np.cos(8 * t), blue); put(r < .66 + .10 * np.cos(8 * t), np.array([238., 234, 222])); put(r < .52 * np.abs(np.cos(4 * t)) ** .5, blue); put(r < .40 * np.abs(np.cos(4 * t)) ** .6, np.array([92., 150, 214])); put(r < .20, yel); put(r < .10, red)
    q = np.hypot(1 - np.abs(u), 1 - np.abs(v)); put(q < .46, blue); put(q < .40, yel); put(q < .24, blue); a *= (.94 + .10 * cloud(N, N, 90, 6))[..., None]; put(np.maximum(np.abs(u), np.abs(v)) > .985, np.array([150., 146, 136])); Image.fromarray(a.clip(0, 255).astype("uint8")).resize((256, 256), Image.LANCZOS).save(f"{TX}/azulejo.png")
for paso in (sys.argv[2].split(",") if len(sys.argv) > 2 else ["titulo", "barda", "cartulinas", "pinza", "disco", "equipo", "local"]): globals()[paso]()
