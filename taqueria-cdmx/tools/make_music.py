#!/usr/bin/env python3
"""Compone y sintetiza la música del puesto. Todo es original: ni muestras ni melodías ajenas.
  organillo.ogg   vals de organillero, para la pantalla de inicio y el mercado
  cumbia_1.ogg    cumbia sonidera en la menor, para el turno
  cumbia_2.ogg    cumbia rebajada en re menor, para la noche
Uso: python3 tools/make_music.py [assets/music]   (necesita ffmpeg)"""
import os, subprocess, sys
import numpy as np
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/music"; SR = 32000
os.makedirs(OUT, exist_ok=True); rng = np.random.default_rng(12)
STEP = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}

def midi(n):                       # "a4", "g#5", "bb3"
    k = STEP[n[0]] + (1 if "#" in n else -1 if n[1:2] == "b" and len(n) == 3 else 0)
    return k + 12 * (int(n[-1]) + 1)
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)

class Track:
    """Pista circular: lo que suena después del final regresa al principio, así el loop no brinca."""
    def __init__(s, bpm, beats): s.spb = 60 / bpm; s.n = int(round(beats * s.spb * SR)); s.x = np.zeros(s.n)
    def put(s, beat, y, g=1.0):
        i = (int(beat * s.spb * SR) + np.arange(len(y))) % s.n; np.add.at(s.x, i, y * g)

def tt(d): return np.arange(int(d * SR)) / SR
def adsr(t, d, a=.01, r=.06): return np.clip(t / a, 0, 1) * np.clip((d + r - t) / r, 0, 1)

def reed(f, d, bright=.62, vib=.004):          # acordeón: dos lengüetas apenas desafinadas
    t = tt(d + .07); y = 0
    for det in (-.0035, .0035):
        ph = 2 * np.pi * f * (1 + det) * t + vib * f / 5.5 * np.sin(2 * np.pi * 5.5 * t)
        y = y + sum(bright ** (k - 1) * np.sin(k * ph) for k in range(1, 9) if k * f < SR / 2.2)
    return y * adsr(t, d, .018) * .3
def organ(f, d):                               # teclado de sonidero, con trémolo
    t = tt(d + .05); w = 2 * np.pi * f * t
    return (np.sin(w) + .7 * np.sin(2 * w) + .4 * np.sin(3 * w) + .3 * np.sin(4 * w)) * adsr(t, d, .006, .05) * (1 + .25 * np.sin(2 * np.pi * 6.3 * t)) * .3
def bass(f, d):
    t = tt(d + .05); w = 2 * np.pi * f * t
    return np.tanh(1.6 * (np.sin(w) + .45 * np.sin(2 * w) + .15 * np.sin(3 * w))) * adsr(t, d, .008, .05) * np.exp(-t / .55)
def pipe(f, d):                                # flautado de organillo, con su soplido
    t = tt(d + .05); w = 2 * np.pi * f * t * (1 + .0015 * np.sin(2 * np.pi * 4.1 * t) / 1)
    return (np.sin(w) + .32 * np.sin(2 * w) + .22 * np.sin(3 * w) + .06 * np.sin(5 * w) + .03 * rng.standard_normal(len(t)) * np.exp(-t / .03)) * adsr(t, d, .022, .05) * .4
def hiss(n, lo, hi):
    s = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); s[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(s, n); return y / (y.std() + 1e-9)
def guiro(d):                                  # raspado: ruido cortado por los dientes
    t = tt(d); return hiss(len(t), 2600, 9500) * (.35 + .65 * (np.sin(2 * np.pi * (70 + 60 * t / d) * t) > 0)) * np.sin(np.pi * np.clip(t / d, 0, 1)) ** .6 * .22
def drum(f0, f1, d, slap=0.0):
    t = tt(d * 4); ph = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / .018)) / SR
    return np.sin(ph) * np.exp(-t / d) + slap * hiss(len(t), 900, 5000) * np.exp(-t / .012) * .5
def bell(f=562):
    t = tt(.28); return (np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.504 * t))) * np.exp(-t / .055) * .28

def line(tr, voice, bars, per_bar, g, up=0, start=0.0):
    """Cada compás: notas separadas por espacio en partes iguales; '-' alarga, '.' calla."""
    ev, unit = [], None
    for b, bar in enumerate(bars):
        cells = bar.split(); unit = per_bar / len(cells)
        for i, c in enumerate(cells):
            at = start + b * per_bar + i * unit
            if c == "-" and ev: ev[-1][1] += unit
            elif c not in ".-": ev.append([at, unit, c])
            elif c == ".": ev.append([at, 0, None])
    for at, d, c in ev:
        if c: tr.put(at + rng.normal(0, .006), voice(hz(midi(c) + up), d * tr.spb * .88), g * rng.uniform(.88, 1.0))

CH = {"Am": ("a2", "e2", ["a3", "c4", "e4"]), "E7": ("e2", "b2", ["g#3", "b3", "d4"]), "Dm": ("d2", "a2", ["a3", "d4", "f4"]), "G": ("g2", "d2", ["g3", "b3", "d4"]),
      "C": ("c3", "g2", ["g3", "c4", "e4"]), "F": ("f2", "c3", ["a3", "c4", "f4"]), "A7": ("a2", "e2", ["g3", "c#4", "e4"]), "Gm": ("g2", "d2", ["g3", "bb3", "d4"]), "Bb": ("bb2", "f2", ["bb3", "d4", "f4"])}

def cumbia(name, bpm, prog, lead, answer, intro_perc):
    bars = len(prog); tr = Track(bpm, bars * 4)
    for b, ch in enumerate(prog):
        o = b * 4; root, fifth, notes = CH[ch]; third = notes[1] if ch != "E7" else "g#3"
        lo = hz(midi(root))
        for at, f, d in ((0, lo, 1.6), (2, hz(midi(fifth)), .85), (3, lo * (2 if midi(root) < 45 else 1), .8)): tr.put(o + at, bass(f, d * tr.spb), .60)
        for q in range(4):
            tr.put(o + q, guiro(.42 * tr.spb), .62); tr.put(o + q + .5, guiro(.17 * tr.spb), .42); tr.put(o + q + .75, guiro(.17 * tr.spb), .48)
            tr.put(o + q, bell(), .16 if q % 2 == 0 else .10)
            if b >= intro_perc:
                for n in notes: tr.put(o + q + .5, organ(hz(midi(n)), .26 * tr.spb), .17)
        tr.put(o, drum(120, 52, .13), .62); tr.put(o + 2, drum(120, 52, .13), .50)
        for at, hi, g in ((1, 0, .34), (1.75, 1, .18), (3, 1, .40), (3.5, 1, .42)): tr.put(o + at, drum(330 if hi else 260, 215 if hi else 172, .085, .9 if not hi else .3), g)
        if b % 8 == 7:                          # remate de timbal
            for i, at in enumerate((2.5, 2.75, 3, 3.25, 3.5, 3.75)): tr.put(o + at, drum(520 - 40 * i, 330 - 26 * i, .09, .8), .34)
    line(tr, reed, lead, 4, .40); line(tr, organ, answer, 4, .26)
    finish(name, tr, 150, 7200)

def finish(name, tr, lo, hi, echo=.16):
    x = tr.x + echo * np.roll(tr.x, int(tr.spb * .75 * SR)) + echo * .5 * np.roll(tr.x, int(tr.spb * 1.5 * SR))
    s = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)      # suena por una bocina de puesto
    s *= 1 / np.sqrt(1 + (lo * .55 / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / hi) ** 6) * (1 + .5 * np.exp(-((f - 1900) / 900) ** 2))
    x = np.fft.irfft(s, len(x)); x = np.tanh(x / x.std() * .30); x *= .15 / x.std()
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", f"{OUT}/{name}.ogg"], input=(x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR:.1f} s", os.path.getsize(f"{OUT}/{name}.ogg") // 1024, "KB"); p.check_returncode()

R = ". . . . . . . ."
A = ["a4 . c5 a4 . e5 - .", "d5 c5 . a4 c5 - - .", ". e5 . d5 . b4 - .", "g#4 b4 . d5 b4 - - .", ". e5 . e5 f5 e5 d5 .", "d5 b4 . g#4 b4 - - .", ". c5 . b4 . a4 - .", "e4 g#4 . b4 a4 - - ."]
A2 = A[:6] + [". c5 d5 e5 . a5 - .", "g5 e5 . c5 a4 - - ."]
B = ["f5 . f5 e5 . d5 - .", "a4 d5 . f5 a5 - - .", "e5 . e5 d5 . c5 - .", "a4 c5 . e5 g5 - - .", "b4 . d5 e5 . g#5 - .", "f5 e5 . d5 b4 - - .", "c5 . b4 a4 . e4 - .", "g#4 b4 . e5 a4 - - ."]
PA = ["Am", "Am", "E7", "E7", "E7", "E7", "Am", "Am"]; PB = ["Dm", "Dm", "Am", "Am", "E7", "E7", "Am", "Am"]
call = [R, ". . . . . a5 g5 e5", R, ". . . . . g#5 e5 d5", R, ". . . . . b5 g#5 e5", R, ". . . . . e5 g5 a5"]
solo = ["a5 - - e5 - - c5 -", "e5 - - - . c5 d5 e5", "g#5 - - e5 - - b4 -", "d5 - - - . b4 d5 e5", "b5 - - g#5 - - e5 -", "f5 e5 d5 b4 - - - .", "c5 - - e5 - - a5 -", "a5 - - - - . . ."]
# intro de percusión y bajo, A, A', B, solo de teclado, B, A'
cumbia("cumbia_1", 92, PA[:4] + PA + PA + PB + PA + PB + PA, [R] * 4 + A + A2 + B + [R] * 8 + B + A2, [R] * 4 + call + call + [R] * 8 + solo + [R] * 8 + call, 2)

def down(bars):  # a re menor, una quinta abajo
    names = ["c", "c#", "d", "d#", "e", "f", "f#", "g", "g#", "a", "bb", "b"]
    f = lambda c: c if c in ".-" else (lambda m: names[m % 12] + str(m // 12 - 1))(midi(c) - 7)
    return [" ".join(f(c) for c in bar.split()) for bar in bars]
C = ["d5 - . f5 - . e5 d5", "a4 - - - . . a4 c5", "bb4 - . d5 - . c5 bb4", "a4 - - - . . . .", "g4 - . bb4 - . a4 g4", "a4 - - f5 - . e5 d5", "c#5 - . e5 - . g5 e5", "d5 - - - . . . ."]
D = ["f5 - . e5 f5 . a5 -", "g5 - . f5 e5 - - .", "e5 - . d5 e5 . g5 -", "f5 - . e5 d5 - - .", "d5 - . c5 d5 . f5 -", "e5 - . d5 c#5 - - .", "a4 c#5 e5 g5 - . e5 c#5", "d5 - - - . . . ."]
PC = ["Dm", "Dm", "Bb", "Dm", "Gm", "Dm", "A7", "Dm"]; PD = ["Dm", "C", "C", "Dm", "Bb", "A7", "A7", "Dm"]
call2 = [R, ". . . . f5 e5 d5 .", R, ". . . . f5 a5 f5 .", R, ". . . . a5 g5 f5 .", R, ". . . . a4 d5 f5 ."]
cumbia("cumbia_2", 80, PC[:4] + PC + PC + PD + PC + PD, [R] * 4 + C + C + D + [R] * 8 + D, [R] * 4 + call2 + call2 + [R] * 8 + C + [R] * 8, 2)

def organillo():
    prog = ["C", "C", "G", "G", "G", "G", "C", "C", "F", "F", "C", "C", "G", "G", "C", "C"] * 2
    tr = Track(138, len(prog) * 3)
    for b, ch in enumerate(prog):
        root, fifth, notes = CH[ch]
        tr.put(b * 3, pipe(hz(midi(root if b % 2 == 0 else fifth) + 12), .8 * tr.spb), .42)
        for q in (1, 2):
            for n in notes: tr.put(b * 3 + q + rng.normal(0, .02), pipe(hz(midi(n)), .45 * tr.spb), .17)
    V = ["e5 - g5", "c6 - b5", "a5 - g5", "d5 - -", "f5 - a5", "b5 - a5", "g5 - f5", "e5 - -", "a5 - c6", "f6 - e6", "d6 - c6", "g5 - -", "f5 g5 a5", "b5 - d6", "c6 - -", "- . ."]
    W = ["c6 b5 c6 d6 e6 -", "g5 - - - e5 g5", "b5 a#5 b5 c6 d6 -", "g5 - - - d5 g5", "a5 g#5 a5 b5 c6 a5", "g5 - f5 - d5 -", "e5 f5 g5 a5 b5 c6", "e6 - - - - .", "f6 - e6 d6 c6 a5", "c6 - - - a5 -", "e6 - d6 c6 b5 a5", "g5 - - - e5 -", "f5 g5 a5 b5 c6 d6", "b5 - g5 - b5 -", "c6 - - - - -", "- - - . . ."]
    line(tr, pipe, V + W, 3, .55); line(tr, pipe, V + W, 3, .16, up=12)
    finish("organillo", tr, 220, 6000, .10)
organillo()
