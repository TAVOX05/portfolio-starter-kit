"""Dónde va cada cosa en assets/textures/equipo.png (2048×1024). Lo leen quien la pinta
(tools/make_signs.py equipo) y quien modela el equipo del puesto (build_models.py)."""
W, H = 2048, 1024
REG = {
    "cartulina": (0, 0, 480, 448), "pasele": (480, 0, 992, 256), "neon": (992, 0, 1504, 272), "permiso": (1504, 0, 2048, 408),
    "billete": (1248, 272, 1504, 448), "taqueria": (0, 448, 1024, 664), "calcas": (1024, 448, 1792, 576), "sonido": (1024, 576, 1792, 664), "cono": (1792, 448, 2008, 664), "gas": (1504, 408, 1624, 448),
}
for i in range(6): REG["banderin%d" % i] = (480 + 128 * i, 272, 608 + 128 * i, 448)
MUESTRAS = ["tabla", "limon", "cebolla", "morada", "jitomate", "chile", "pina", "hoja", "cilantro", "moneda", "palma", "tortilla",
            "negro", "metal", "cromo", "cobre", "azul", "verde", "rojo", "led", "oro", "blanco", "palo", "rejilla"]
for i, n in enumerate(MUESTRAS): REG[n] = (170 * (i % 12), 672 + 176 * (i // 12), 170 * (i % 12) + 170, 848 + 176 * (i // 12))
