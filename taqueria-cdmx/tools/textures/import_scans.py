#!/usr/bin/env python3
"""Convierte materiales escaneados de ambientCG (CC0) a los juegos albedo/normal/orm del proyecto.

    python3 tools/textures/import_scans.py carpeta_con_scans [assets/textures]

La carpeta trae un directorio por material (Metal009/, Asphalt031/...) con los JPG de 1K.
El detalle es el del escaneo; el promedio de color y rugosidad se iguala al que ya estaba
calibrado para la luz del puesto, así no hay que volver a iluminar la escena."""
import glob, os, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]; OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/textures"
# destino: (escaneo, contraste, promedio de albedo, promedio de rugosidad, metálico); None = el del procedural
SETS = {"acero": ("Metal009", 1.25, None, None, 1.0), "asfalto": ("Asphalt031", 1.0, None, None, 0.0),
        "banqueta": ("Concrete034", 1.5, None, None, 0.0), "pared": ("PaintedPlaster015", 1.0, None, None, 0.0),
        "tela": ("Fabric066", 1.1, 0.62, 0.86, 0.0)}

def load(scan, kind, mode="RGB"):
    f = glob.glob(os.path.join(SRC, scan, f"*_{kind}.jpg"))
    return np.asarray(Image.open(f[0]).convert(mode).resize((1024, 1024), Image.LANCZOS), np.float32) / 255 if f else None

def old(name, kind):
    return np.asarray(Image.open(f"{OUT}/{name}_{kind}.png").convert("RGB"), np.float32) / 255

for name, (scan, contrast, a_mean, r_mean, metal) in SETS.items():
    alb = load(scan, "Color"); rough = load(scan, "Roughness", "L"); ao = load(scan, "AmbientOcclusion", "L")
    a_mean = old(name, "albedo").mean((0, 1)) if a_mean is None else a_mean
    r_mean = old(name, "orm")[..., 1].mean() if r_mean is None else r_mean
    if name != "pared": alb = np.repeat(alb.mean(2, keepdims=True), 3, 2)      # el tinte lo pone el material
    alb = (alb / alb.mean((0, 1)) - 1) * contrast + 1
    rough = (rough - rough.mean()) * 1.6 + r_mean
    ao = np.ones_like(rough) if ao is None else ao
    nor = load(scan, "NormalGL")
    if name == "banqueta":                          # losas coladas: junta cada medio mosaico
        t = np.minimum(np.arange(1024) % 512, 512 - np.arange(1024) % 512).astype(np.float32)
        d = np.minimum.outer(t, t); j = np.clip((7 - d) / 3, 0, 1); alb = alb * (1 - .60 * j)[..., None]; rough = rough + .1 * j; ao = ao * (1 - .5 * j)
        gy, gx = np.gradient(np.clip(d / 10, 0, 1)); nor = nor - np.stack([gx, -gy, 0 * gx], 2) * 2.2; v = nor * 2 - 1; nor = v / np.linalg.norm(v, axis=2, keepdims=True) * .5 + .5
    save = lambda kind, a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{OUT}/{name}_{kind}.png", optimize=True)
    save("albedo", alb * a_mean); save("normal", nor)
    save("orm", np.stack([ao, np.clip(rough, .05, 1), np.full_like(rough, metal)], 2)); print(name, "<-", scan, np.round(a_mean, 2), round(float(r_mean), 2))
