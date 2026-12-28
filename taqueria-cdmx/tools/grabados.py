#!/usr/bin/env python3
"""Prepara los dos sonidos que dio el autor del juego. Necesita ffmpeg.
Uso: python3 tools/grabados.py murmullo.wav grito_de_fiesta.wav [assets/audio]
  gente_loop.wav   el murmullo de una taquería llena: sin soplido, parejo y con la punta cosida al principio
  es_fiesta.wav    «¡Es hora de la fiesta!», sin los silencios de las orillas"""
import subprocess, sys, wave
import numpy as np
SR = 32000; OUT = sys.argv[3] if len(sys.argv) > 3 else "assets/audio"

def read(path, chain):
    cmd = ["ffmpeg", "-v", "error", "-i", path, "-af", chain, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, "<f4").astype(float)

def save(name, x):
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())

# Viene muy bajito (-42 dB): se sube, se le quita el soplido y se emparejan los golpes de trastes y las risas.
x = read(sys.argv[1], "pan=mono|c0=.5*c0+.5*c1,highpass=f=110,highpass=f=110,volume=20dB,afftdn=nr=14:nf=-40:tn=1,lowpass=f=9000,"
         "acompressor=threshold=-24dB:ratio=3:attack=8:release=250:knee=6")
x = x[SR // 10:-SR // 10]; k = 2 * SR; u = np.linspace(0, np.pi / 2, k)      # dos segundos en que se cruzan el final y el principio
x = np.concatenate([x[-k:] * np.cos(u) + x[:k] * np.sin(u), x[k:-k]])
x *= 10 ** (-25 / 20) / x.std()
save("gente_loop", .5 * np.tanh(x / .5))

v = read(sys.argv[2], "highpass=f=70"); loud = np.flatnonzero(np.abs(v) > .01)
v = v[max(0, loud[0] - SR // 50):loud[-1] + SR // 10]; f = SR // 50
v[:f] *= np.linspace(0, 1, f); v[-f * 3:] *= np.linspace(1, 0, f * 3)
save("es_fiesta", v / np.abs(v).max() * .85)
