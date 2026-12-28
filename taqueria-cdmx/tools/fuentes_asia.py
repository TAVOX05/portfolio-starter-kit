#!/usr/bin/env python3
"""Recorta las letras japonesas y chinas a las que de verdad usa el juego.

    pip install fonttools brotli
    python tools/fuentes_asia.py CARPETA_CON_LOS_TTF

Hay que correrlo cada vez que cambie un texto japonés o chino en data/idiomas.json o data/habla.json.
Las originales son de github.com/google/fonts (carpeta ofl), todas con licencia OFL.
"""
import json
import pathlib
import re
import sys
from concurrent.futures import ProcessPoolExecutor

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

HOME = pathlib.Path(__file__).resolve().parent.parent
OUT = HOME / "assets" / "fonts"
FONTS = {  # idioma y estilo -> archivo original y grosor, si es variable
    "ja_titulo": ("MPLUSRounded1c-Black.ttf", None),
    "ja_texto": ("NotoSansJP[wght].ttf", 650),
    "ja_plumon": ("YuseiMagic-Regular.ttf", None),
    "zh_titulo": ("NotoSansSC[wght].ttf", 900),
    "zh_texto": ("NotoSansSC[wght].ttf", 650),
    "zh_plumon": ("ZCOOLKuaiLe-Regular.ttf", None),
}
# La letra del puesto que acompaña cada una, y qué tan grande se ve a su lado.
PAIR = {"titulo": ("PassionOne-Bold", 0.88), "texto": ("BarlowCondensed-SemiBold", 0.93), "plumon": ("PermanentMarker-Regular", 0.95)}


def letters(lang: str) -> set[int]:
    table = json.loads((HOME / "data" / "idiomas.json").read_text())
    col = table["_"].index(lang)
    used = "".join(row[col] for key, row in table.items() if key != "_")
    used += json.dumps(json.loads((HOME / "data" / "habla.json").read_text())[lang], ensure_ascii=False)
    used += re.search(f'"{lang}": "(.+?)"', (HOME / "core" / "idioma.gd").read_text())[1]  # cómo se llama
    return {ord(c) for c in used if ord(c) >= 0x2E80 or c in "“”…"}


def cut(name: str) -> str:
    file, weight = FONTS[name]
    font = TTFont(pathlib.Path(sys.argv[1]) / file)
    want = letters(name[:2])
    missing = "".join(map(chr, want - set(font.getBestCmap())))
    trim = subset.Subsetter(subset.Options(layout_features=["kern", "palt"], hinting=False, notdef_outline=True))
    trim.populate(unicodes=want)
    trim.subset(font)
    if weight:
        font = instancer.instantiateVariableFont(font, {"wght": weight})
    # Mismo alto de renglón que su pareja: si no, crecen todos los letreros del juego, también en español.
    base, scale = PAIR[name[3:]]
    pair = TTFont(OUT / f"{base}.woff2")
    font["head"].unitsPerEm = round(font["head"].unitsPerEm / scale)
    em = font["head"].unitsPerEm / pair["head"].unitsPerEm
    up, down = round(pair["hhea"].ascent * em), round(pair["hhea"].descent * em)
    font["hhea"].ascent = font["OS/2"].sTypoAscender = up
    font["hhea"].descent = font["OS/2"].sTypoDescender = down
    font["hhea"].lineGap = font["OS/2"].sTypoLineGap = 0
    font["OS/2"].usWinAscent, font["OS/2"].usWinDescent = up, -down
    font.flavor = "woff2"
    font.save(OUT / f"{name}.woff2")
    return f"{name}: {len(want)} letras, {(OUT / f'{name}.woff2').stat().st_size // 1024} KB" + (f", FALTAN {missing}" if missing else "")


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        print("\n".join(pool.map(cut, FONTS)))
