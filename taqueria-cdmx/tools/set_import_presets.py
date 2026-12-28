#!/usr/bin/env python3
"""Fija la compresión de cada textura en su .import (correr tras el primer --import).

Godot 4.7 solo exporta dos familias en Android: high_quality=true -> ASTC 4x4 (8 bpp) y
high_quality=false -> ETC2 (4 bpp RGB). ASTC 6x6 (3.56 bpp) no existe en su importador;
ETC2 RGB ocupa casi lo mismo y ocupa su lugar en el entorno."""
import glob, re, sys
HERO = ("carne", "trompo", "tortilla", "madera", "salsa")
CHICAS = ("pared_orm", "pared_normal", "lona_orm", "lona_normal", "lamina_orm", "lamina_normal", "coche_emision", "asfalto_orm", "asfalto_normal", "banqueta_orm", "banqueta_normal")      # solo se ven de lejos o a oscuras: a la mitad
changed = 0
for f in glob.glob("assets/textures/*.import"):
    s = open(f).read(); name = f.split("/")[-1]
    hq = name.startswith(HERO)
    new = re.sub(r"compress/high_quality=\w+", f"compress/high_quality={'true' if hq else 'false'}", s)
    new = re.sub(r"compress/mode=\d", "compress/mode=2", new); new = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", new)
    new = re.sub(r"compress/normal_map=\d", f"compress/normal_map={1 if '_normal' in name else 2}", new)
    if name.startswith(CHICAS): new = re.sub(r"process/size_limit=\d+", "process/size_limit=512", new)
    if new != s: open(f, "w").write(new); changed += 1
print("actualizados:", changed); 
