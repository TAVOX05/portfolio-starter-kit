#!/usr/bin/env python3
"""Sintetiza el audio diegético interino. Mono, 32 kHz, 16 bits; los *_loop cierran sin clic.
Uso: python3 tools/make_audio.py [assets/audio]"""
import sys, os, wave
import numpy as np
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"; SR = 32000; rng = np.random.default_rng(3)
os.makedirs(OUT, exist_ok=True)

def save(name, x, peak=.8):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())

def band(n, lo, hi, tilt=0.0):
    """Ruido filtrado en frecuencia: por construcción es periódico, o sea que ya es loop."""
    f = np.fft.rfftfreq(n, 1 / SR); s = np.exp(2j * np.pi * rng.random(len(f)))
    s *= 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6) * np.maximum(f, 20) ** tilt
    x = np.fft.irfft(s, n); return x / x.std()

def env(n, a, d): t = np.arange(n) / SR; return np.minimum(t / a, 1) * np.exp(-t / d)

def crackle(n, rate, lo, hi, dur):
    out = np.zeros(n); k = int(dur * SR)
    for _ in range(int(rate * n / SR)):
        i = rng.integers(0, n); m = int(k * rng.uniform(.4, 1.6)); f = rng.uniform(lo, hi); t = np.arange(m) / SR
        g = np.sin(2 * np.pi * f * t * (1 + rng.uniform(-.1, .3) * t / dur)) * np.exp(-t / (dur * .22)) * rng.pareto(2.6)
        out[(i + np.arange(m)) % n] += np.clip(g, -6, 6)
    return out / (out.std() + 1e-9)

n = SR * 4
# Manteca suave: burbuja húmeda y grave. Dorado: truena más agudo y seco. Son capas que se mezclan.
save("sizzle_low_loop", .7 * band(n, 500, 2600, -.3) * (1 + .25 * band(n, .4, 5)) + .5 * crackle(n, 170, 700, 2200, .012), .6)
save("sizzle_high_pitch_crisp", .45 * band(n, 4200, 11000) + 1.0 * crackle(n, 330, 3800, 9800, .005), .6)
save("sizzle_burn_loop", .8 * band(n, 1500, 5200, -.2) + .5 * crackle(n, 60, 900, 2500, .02), .6)
m = int(SR * .9); save("sizzle_drop", band(m, 1200, 9000) * env(m, .012, .26) + .6 * crackle(m, 420, 1800, 7000, .008) * env(m, .02, .3))
m = int(SR * .35); save("sizzle_pull", band(m, 2500, 9000) * env(m, .03, .08))
for i in range(4):      # machete sobre tronco: golpe grave de madera + clic de acero
    m = int(SR * .28); t = np.arange(m) / SR; f = 142 + 12 * i
    body = np.sin(2 * np.pi * f * t * (1 - .35 * t)) * np.exp(-t / .045) + .55 * np.sin(2 * np.pi * f * 2.63 * t) * np.exp(-t / .022)
    steel = sum(np.sin(2 * np.pi * q * (1 + .01 * i) * t) for q in (3110, 4670, 6890)) * np.exp(-t / .018) * .10
    save(f"chop_{i}", body + steel + .5 * band(m, 600, 5000) * np.exp(-t / .006), .9)
m = int(SR * .30); save("slice", band(m, 2200, 8000) * np.sin(np.pi * np.arange(m) / m) ** 2, .5)
m = int(SR * .35); save("whoosh", band(m, 400, 1800) * np.sin(np.pi * np.arange(m) / m) ** 2, .5)
m = int(SR * .22); t = np.arange(m) / SR; save("catch", np.sin(2 * np.pi * (300 + 900 * t) * t) * np.exp(-t / .05) + .7 * band(m, 500, 3000) * np.exp(-t / .012))
m = int(SR * .9); t = np.arange(m) / SR; save("lid", sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in ((523, 1, .25), (1312, .7, .3), (2230, .5, .2), (3470, .3, .15))) + .5 * band(m, 1000, 6000) * np.exp(-t / .01), .5)
m = int(SR * .45); t = np.arange(m) / SR; save("coin", sum(a * np.sin(2 * np.pi * f * np.maximum(t - o, 0)) * np.exp(-np.maximum(t - o, 0) / .08) * (t > o) for o in (0, .07, .12) for f, a in ((4180, 1), (6630, .6), (9100, .3))), .5)
m = int(SR * .5); t = np.arange(m) / SR; save("bill", band(m, 2500, 9000) * (np.sin(2 * np.pi * 9 * t) ** 8 + .1) * np.exp(-t / .2), .35)
m = int(SR * .4); t = np.arange(m) / SR; save("fail", (np.sign(np.sin(2 * np.pi * 116 * t)) * .3 + np.sin(2 * np.pi * 110 * t)) * np.exp(-t / .12), .5)
m = int(SR * .7); t = np.arange(m) / SR; save("perfect", sum(np.sin(2 * np.pi * f * np.maximum(t - o, 0)) * np.exp(-np.maximum(t - o, 0) / .18) * (t > o) for f, o in ((784, 0), (988, .07), (1175, .14), (1568, .21))), .45)
# Calle: rumor de motores y cláxones lejanos, 16 s. El rumor sube y baja despacio: al paso de las sílabas parece que alguien murmura.
n = SR * 16; t = np.arange(n) / SR
bed = band(n, 40, 260, -.6) * (1 + .3 * band(n, .05, .3)); hum = .14 * band(n, 280, 1100, -.4) * (1 + .2 * band(n, .05, .3))
for o, f, d in ((2.1, 415, .22), (2.45, 415, .5), (9.3, 349, .9), (13.2, 494, .16), (13.45, 494, .16)):
    e = np.clip((t - o) / .02, 0, 1) * np.clip((o + d - t) / .05, 0, 1); bed += .10 * e * (np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.26 * t)))
save("calle_loop", bed + hum, .5)
n = SR * 4; save("lluvia_loop", band(n, 900, 9000, -.35) + .4 * crackle(n, 500, 1500, 5000, .004), .5)
print(sorted(os.listdir(OUT)))
m = int(SR * .35); t = np.arange(m) / SR; save("bottle", (sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in ((2150, 1, .09), (3480, .6, .06), (5230, .35, .04))) + .5 * band(m, 1500, 6000) * np.exp(-t / .006)), .4)
def bell(m, notes, ring=.16, parts=((1, 1), (2.76, .35), (5.4, .12))):   # campanitas: (nota, inicio, volumen)
    t = np.arange(m) / SR
    return sum(v * a * np.sin(2 * np.pi * f * k * np.maximum(t - o, 0)) * np.exp(-np.maximum(t - o, 0) / (ring / k ** .5)) * (t > o) for f, o, v in notes for k, a in parts)
m = int(SR * .55); save("cash", bell(m, ((1760, 0, .6), (2349, .075, 1)), .13) + .5 * band(m, 3000, 9000) * env(m, .002, .03), .5)
m = int(SR * .10); save("tick", bell(m, ((2093, 0, 1),), .03), .35)
m = int(SR * .6); save("combo", bell(m, ((523, 0, .8), (659, .06, .9), (784, .12, 1), (1047, .18, 1)), .16), .5)
m = int(SR * 1.0); save("star", bell(m, ((1047, 0, .7), (1319, .09, .8), (1568, .18, .9), (2093, .27, 1)), .34), .5)
# Fiesta: golpe de timbal y tres trompetazos.
m = int(SR * 1.3); t = np.arange(m) / SR
horn = sum(np.clip((t - o) / .015, 0, 1) * np.clip((o + d - t) / .05, 0, 1) * sum(np.sin(2 * np.pi * f * h * t + .25 * np.sin(2 * np.pi * 5.5 * t)) / h ** 1.1 for h in range(1, 9) for f in ch) for o, d, ch in ((.10, .13, (523, 659)), (.27, .13, (523, 659)), (.44, .62, (659, 784))))
drum = sum(np.sin(2 * np.pi * (190 - 60 * np.minimum(np.maximum(t - o, 0) * 4, 1)) * np.maximum(t - o, 0)) * np.exp(-np.maximum(t - o, 0) / .09) * (t > o) for o in (0, .055, .11, .27, .44))
save("party", .28 * horn + 1.1 * drum, .6)
# Plástico de la carne al vapor: truenitos secos y muy juntos, con dos jalones.
m = int(SR * .5); t = np.arange(m) / SR; pull = np.exp(-((t - .09) / .05) ** 2) + .8 * np.exp(-((t - .27) / .08) ** 2)
save("plastico", (crackle(m, 900, 2600, 9500, .003) + .35 * band(m, 2500, 9000)) * pull, .45)
# Puesto lleno: trastes, vasos, charolas, bolsitas y pasos. Sin voces a propósito: las sintéticas espantan. Tampoco lleva
# compás, para no pelearse con la canción, ni notas agudas y largas, que se confunden con las de cobrar.
n = SR * 12; busy = np.zeros(n); r = np.random.default_rng(11)
def put(x, i, v): busy[(i + np.arange(len(x))) % n] += x * v
def clack(parts, noise, lo, hi, sec=.22):       # un traste: sus tonos, que se apagan luego luego, y el golpecito
    m = int(SR * sec); t = np.arange(m) / SR; x = sum(a * np.sin(2 * np.pi * f * t + a) * np.exp(-t / d) for f, a, d in parts)
    return (x + noise * band(m, lo, hi) * np.exp(-t / .007)) * np.minimum(t / .001, 1)
kinds = r.permutation([0] * 14 + [1] * 14 + [2] * 11 + [3] * 5)      # revueltos: un «shh» parejo parece respiración
for k in range(44):
    i = int((k + r.uniform(.1, .9)) * n / 44); q = r.uniform(.85, 1.18); v = r.uniform(.35, 1); kind = kinds[k]
    if kind == 0:                               # plato que se encima en otro: dos toques
        for o, w in ((0, 1), (r.uniform(.05, .10), .55)): put(clack(((880 * q, 1, .030), (1730 * q, .6, .020), (2890 * q, .3, .012)), .35, 900, 4500), i + int(SR * o), .8 * v * w)
    elif kind == 1: put(clack(((410 * q, 1, .022), (1080 * q, .4, .012)), .5, 400, 2600), i, .9 * v)      # vaso en la barra
    elif kind == 2: put(clack(((1450 * q, .7, .035), (2380 * q, .4, .022)), .25, 1500, 5000), i, .55 * v)  # cuchara en la salsa
    else: m = int(SR * r.uniform(.12, .2)); put(crackle(m, 420, 2000, 6000, .004) * np.sin(np.pi * np.arange(m) / m) ** 2, i, .10 * v)   # servilletas
for k in range(30): put(clack(((92 * r.uniform(.9, 1.1), 1, .035),), .22, 150, 900, .16), int((k + r.uniform(0, 1)) * n / 30), r.uniform(.25, .5))   # pasos
save("gente_loop", busy, .5)
# El aviso de la banda: tamborazo y trompetas para arriba, corto y alegre.
m = int(SR * 1.35); t = np.arange(m) / SR
horn = sum(np.clip((t - o) / .012, 0, 1) * np.clip((o + d - t) / .05, 0, 1) * sum(np.sin(2 * np.pi * f * h * t) / h ** 1.15 for h in range(1, 9) for f in ch) for o, d, ch in ((.12, .10, (392, 523)), (.26, .10, (523, 659)), (.40, .10, (659, 784)), (.54, .50, (784, 1047))))
hit = sum(v * np.sin(2 * np.pi * (175 - 55 * np.minimum(np.maximum(t - o, 0) * 5, 1)) * np.maximum(t - o, 0)) * np.exp(-np.maximum(t - o, 0) / .08) * (t > o) for o, v in ((0, 1), (.12, .6), (.26, .6), (.40, .6), (.54, 1), (.68, .5), (.82, .8)))
save("banda", .25 * horn + 1.0 * hit + .10 * band(m, 2500, 7000) * sum(np.exp(-np.maximum(t - o, 0) / .03) * (t > o) for o in (.26, .54, .82)), .6)
