"""Bewegliche Teile, Ladung, Karren, Lastwagen und Fundschilder der Warenketten, dazu Bausteine fuer die Betriebe.

Die Betriebe selbst baut tools/betriebe_regionen.py. Alles selbst entworfen.
Aufruf: cd tools && python3 -B textured_betriebe.py [Namensteil ...]"""
import sys
from math import cos, pi, sin, tau

from textured_buildings import FOLDER, FRONT, Model, mul, write
from textured_early import EARTH, ridge_roof, rock, yard
from textured_kits import cart, disc, sack, wheel
from textured_regions import pine

FRESH, LOG = (1.0, 0.82, 0.55), (0.8, 0.62, 0.45)


def trunks(m, x, z, count, long=1.3, r=0.1, y=0.05, along="x"):
    """Stapel runder Staemme mit hellen Schnittflaechen."""
    for row in range(count):
        for i in range(count - row):
            a, h = (i - (count - row - 1) / 2) * r * 2.05, y + r + row * r * 1.75
            if along == "x":
                m.beam((x - long / 2, h, z + a), (x + long / 2, h, z + a), r * 1.8, LOG)
                m.beam((x - long / 2 - 0.01, h, z + a), (x + long / 2 + 0.01, h, z + a), r * 1.35, FRESH, "planks")
            else:
                m.beam((x + a, h, z - long / 2), (x + a, h, z + long / 2), r * 1.8, LOG)
                m.beam((x + a, h, z - long / 2 - 0.01), (x + a, h, z + long / 2 + 0.01), r * 1.35, FRESH, "planks")


def boards(m, x, z, layers=5, long=1.3, wide=0.55, y=0.05):
    """Bretterstapel mit Lagerhoelzern."""
    for i in range(layers):
        for a in (-1, 1):
            m.box(x + a * long * 0.32, y + i * 0.09, z, 0.06, 0.035, wide, "beam", 0.8, skip=())
        for k in range(3):
            m.box(x + 0.02 * ((i + k) % 2), y + 0.035 + i * 0.09, z + (k - 1) * wide / 3, long, 0.05, wide / 3 - 0.02, "planks", mul(FRESH, 0.92 + 0.05 * ((i + k) % 3)), skip=())


def handcart(m):
    """Vorn (Deichsel) ist +Z; die Ladung ist ein eigenes Modell, damit der Rueckweg leer sein kann."""
    cart(m, 0, 0, "", -pi / 2)


def lorry(m):
    """Lastwagen; vorn ist +Z."""
    m.box(0, 0.3, -0.35, 0.78, 0.08, 1.5, "beam", 0.6, skip=())
    m.box(0, 0.32, 0.72, 0.74, 0.62, 0.55, "plaster", player=True, skip=())
    m.picture((0, 0.62, 1.0), FRONT, 0.6, 0.26, "dark")
    m.box(0, 0.3, 1.08, 0.66, 0.3, 0.32, "plaster", player=True, skip=())
    for s in (-1, 1):
        for z in (-0.75, 0.85):
            m.place(s * 0.38, 0, z, pi / 2)
            disc(m, 0, 0.2, 0, 0.2, 0.12, "metal", 0.35, 12)
            m.place()
        m.box(s * 0.38, 0.38, -0.35, 0.04, 0.22, 1.4, "planks", 0.9, skip=())


def stack(m):
    boards(m, 0, 0, 5, 1.2, 0.85, 0.0)


def timber(m):
    trunks(m, 0, 0, 3, 1.2, 0.13, 0.0)


ROCK = (0.47, 0.44, 0.41)
ORES = {"gold": (1.0, 0.78, 0.2), "iron": (0.72, 0.42, 0.3), "coal": (0.13, 0.13, 0.15), "stone": (0.8, 0.8, 0.76), "oil": (0.05, 0.05, 0.06)}


def lumps(m, x, y, z, tint, count=9, spread=0.32, size=0.12):
    """Haufen aus kantigen Brocken."""
    for i in range(count):
        a, far = i * 2.4, spread * (i / count) ** 0.5
        r = size * (0.75 + 0.5 * ((i * 7) % 5) / 5)
        m.round(x + far * cos(a), y + (spread - far) * 0.55, z + far * sin(a), r, r * 1.3, r * 0.45, "rubble", 6, mul(tint, 0.8 + 0.1 * (i % 4)), skip=())


def rails(m, x, z0, z1, y=0.06):
    for s in (-1, 1):
        m.beam((x + s * 0.2, y + 0.05, z0), (x + s * 0.2, y + 0.05, z1), 0.045, 0.7, "metal")
    steps = int((z1 - z0) / 0.32)
    for i in range(steps + 1):
        m.box(x, y - 0.02, z0 + (z1 - z0) * i / steps, 0.62, 0.05, 0.1, "beam", 0.75)


def dome(m, x, z, r, h, tint, y=0.05):
    m.lathe(x, y, z, [(r, 0), (r * 0.98, h * 0.3), (r * 0.8, h * 0.62), (r * 0.45, h * 0.9), (r * 0.16, h)], "plaster", tint, 14, 4)
    m.lathe(x, y + h, z, [(r * 0.16, 0), (0.0, 0.01)], "plaster", (0.05, 0.04, 0.04), 10, 1)
    for i in range(6):
        a = i * tau / 6 + 0.3
        m.box(x + cos(a) * r * 0.99, y + 0.04, z + sin(a) * r * 0.99, 0.13, 0.13, 0.13, "plaster", (0.08, 0.06, 0.05), skip=())


def tank(m, x, z, r, h, tint=(0.86, 0.88, 0.9), stripe=False):
    m.round(x, 0.05, z, r, h, r, "metal", 16, tint, top="metal")
    m.round(x, 0.05 + h * 0.7, z, r + 0.015, h * 0.12, r + 0.015, "cloth" if stripe else "metal", 16, 1.0 if stripe else 0.6, player=stripe)
    m.lathe(x, 0.05 + h, z, [(r, 0.0), (r * 0.5, 0.12), (0.0, 0.16)], "metal", tint, 16, 2)


def part_pump(m):
    """Schwinge des Pumpjacks, Drehpunkt auf dem Bock."""
    yellow = (0.9, 0.62, 0.15)
    m.box(0.1, -0.08, 0, 2.7, 0.2, 0.18, "metal", yellow, skip=())
    m.box(-1.3, -0.45, 0, 0.26, 0.75, 0.26, "metal", yellow, skip=())
    m.box(1.35, -0.5, 0, 0.4, 0.5, 0.36, "metal", 0.45, skip=())
    m.beam((-1.36, -0.4, 0), (-1.36, -1.6, 0), 0.03, 0.4, "metal")


def spears(m):
    for i in range(5):
        z = (i - 2) * 0.12
        m.beam((-0.62, 0.08 + 0.05 * (i % 2), z), (0.5, 0.08 + 0.05 * (i % 2), z), 0.05, 1.2)
        m.beam((0.5, 0.08 + 0.05 * (i % 2), z), (0.72, 0.08 + 0.05 * (i % 2), z), 0.1, 1.15, "metal")
    m.round(-0.1, 0.18, 0.0, 0.34, 0.08, 0.3, "metal", 14, 0.9, skip=())
    m.round(-0.1, 0.24, 0.0, 0.1, 0.08, 0.07, "metal", 10, (1.0, 0.8, 0.35), skip=())


def bricks(m):
    for row in range(3):
        for i in range(4):
            for k in (-1, 1):
                m.box(k * 0.28, row * 0.15, (i - 1.5) * 0.24, 0.52, 0.14, 0.22, "plaster", mul((0.78, 0.36, 0.24), 0.85 + 0.08 * ((i + row + k) % 3)), skip=())


def barrels(tint):
    def build(m):
        for x in (-0.42, 0.0, 0.42):
            m.round(x, 0, 0, 0.19, 0.55, 0.19, "metal", 12, tint, top="metal")
            for y in (0.16, 0.36):
                m.round(x, y, 0, 0.205, 0.035, 0.205, "metal", 12, mul(tint, 0.7) if isinstance(tint, tuple) else 0.6, skip=())
    return build


GREY, DARK, YELLOW = (0.72, 0.72, 0.7), (0.3, 0.32, 0.35), (0.95, 0.72, 0.15)


def drum(m, x, y, z, r, long, cell, tint, count=14):
    """Liegender Zylinder entlang Z, rundum aus einem Stoff."""
    ring = [(x + r * cos(i * tau / count), y + r * sin(i * tau / count)) for i in range(count)]
    for s in (-1, 1):
        m.face([(a, b, z + s * long / 2) for a, b in ring], cell, tint, outward=(0, 0, s))
    for (a, b), (c, d) in zip(ring, ring[1:] + ring[:1]):
        m.face([(a, b, z - long / 2), (c, d, z - long / 2), (c, d, z + long / 2), (a, b, z + long / 2)], cell, tint, outward=((a + c) / 2 - x, (b + d) / 2 - y, 0))


def loaf(m, x, y, z, s=1.0, tint=(0.68, 0.42, 0.2)):
    m.lathe(x, y, z, [(0.1 * s, 0), (0.15 * s, 0.05 * s), (0.11 * s, 0.12 * s), (0, 0.15 * s)], "plaster", tint, 9, 1)


def transformer(m, x, z):
    m.box(x, 0.05, z, 0.62, 0.62, 0.42, "metal", (0.5, 0.58, 0.55), skip=())
    for i in range(5):
        m.box(x - 0.24 + i * 0.12, 0.12, z + 0.25, 0.04, 0.46, 0.1, "metal", 0.6, skip=())
    for i in (-1, 0, 1):
        m.lathe(x + i * 0.18, 0.67, z, [(0.05, 0), (0.07, 0.06), (0.04, 0.1), (0.07, 0.16), (0.03, 0.26)], "plaster", (0.75, 0.38, 0.25), 8, 1)


def panel_row(m, x, z, long):
    """Geneigte Solarmodule auf einem Gestell, nach vorn geneigt."""
    low, high = 0.35, 1.15
    m.face([(x - long / 2, low, z + 0.55), (x + long / 2, low, z + 0.55), (x + long / 2, high, z - 0.4), (x - long / 2, high, z - 0.4)], "metal", (0.16, 0.24, 0.5), outward=(0, 1, 0.6))
    m.face([(x - long / 2, low - 0.04, z + 0.55), (x + long / 2, low - 0.04, z + 0.55), (x + long / 2, high - 0.04, z - 0.4), (x - long / 2, high - 0.04, z - 0.4)], "metal", 0.5, outward=(0, -1, -0.6))
    count = round(long / 0.6)
    for i in range(count + 1):
        a = x - long / 2 + long * i / count
        m.beam((a, low + 0.01, z + 0.55), (a, high + 0.01, z - 0.4), 0.035, 1.1, "metal")
    for t in (0.0, 0.5, 1.0):
        m.beam((x - long / 2, low + (high - low) * t + 0.01, z + 0.55 - 0.95 * t), (x + long / 2, low + (high - low) * t + 0.01, z + 0.55 - 0.95 * t), 0.035, 1.1, "metal")
    for a in (x - long * 0.35, x + long * 0.35):
        m.beam((a, 0.05, z - 0.3), (a, high - 0.1, z - 0.3), 0.08, 0.6, "metal")
        m.beam((a, 0.05, z + 0.4), (a, low + 0.08, z + 0.4), 0.08, 0.6, "metal")


def part_rotor(m):
    """Rotor des Windrads, Achse entlang Z."""
    m.lathe(0, -0.16, 0, [(0, 0), (0.16, 0.06), (0.16, 0.26), (0, 0.32)], "plaster", (0.9, 0.91, 0.93), 12, 1)
    for i in range(3):
        a = i * tau / 3 + pi / 2
        c, s = cos(a), sin(a)
        for way in (-1, 1):
            m.face([(c * 0.12 - s * 0.09, s * 0.12 + c * 0.09, 0.06 + way * 0.02), (c * 0.6 - s * 0.17, s * 0.6 + c * 0.17, 0.06 + way * 0.02),
                    (c * 2.15, s * 2.15, 0.06 + way * 0.02), (c * 0.6 + s * 0.08, s * 0.6 - c * 0.08, 0.06 + way * 0.02), (c * 0.12 + s * 0.09, s * 0.12 - c * 0.09, 0.06 + way * 0.02)],
                   "plaster", (0.97, 0.98, 1.0), outward=(0, 0, way))


def part_drum(m):
    """Mischtrommel des Betonwerks, Achse entlang Z."""
    for z, r in ((-0.36, 0.3), (0.0, 0.42), (0.36, 0.3)):
        drum(m, 0, 0, z, r, 0.36, "metal", (0.92, 0.6, 0.15))
    for i in range(4):
        a = i * tau / 4
        m.beam((0.42 * cos(a), 0.42 * sin(a), -0.2), (0.42 * cos(a + 0.5), 0.42 * sin(a + 0.5), 0.2), 0.07, 0.4, "metal")
    drum(m, 0, 0, 0.55, 0.17, 0.05, "plaster", 0.2)


def basket(m):
    m.box(0, 0, 0, 1.1, 0.22, 0.75, "planks", 0.85, taper=-0.06)
    for i in range(10):
        loaf(m, -0.36 + (i % 4) * 0.24 + 0.1 * (i // 8), 0.18 + 0.1 * (i // 8), -0.2 + ((i // 4) % 2) * 0.36, 1.05, mul((0.7, 0.43, 0.2), 0.9 + 0.05 * (i % 3)))


def slabs(m):
    for i in range(4):
        m.box(0, i * 0.15, 0, 1.15, 0.12, 0.8, "plaster", mul(GREY, 0.92 + 0.06 * (i % 2)), skip=())


def circuit(m):
    m.box(0, 0, 0, 1.05, 0.3, 0.75, "metal", (0.35, 0.4, 0.46), skip=())
    for i in range(6):
        m.box(-0.42 + i * 0.17, 0.26, 0, 0.04, 0.26, 0.6, "plaster", (0.15, 0.62, 0.3), skip=())
        m.box(-0.39 + i * 0.17, 0.36, 0.05, 0.04, 0.1, 0.18, "plaster", (0.95, 0.8, 0.3), skip=())


# --- bewegliche Teile, siehe scripts/game/view/workshop_view.gd; Drehpunkt im Ursprung ---
def part_saw(m):
    disc(m, 0, 0, 0, 0.42, 0.035, "metal", 1.1, 18)
    for i in range(18):
        a = i * tau / 18
        m.box(0.43 * cos(a), 0.43 * sin(a) - 0.025, 0, 0.05, 0.05, 0.03, "metal", 0.8, skip=())
    disc(m, 0, 0, 0, 0.09, 0.07, "beam", 0.8, 8)


def part_log(m):
    m.beam((-0.9, 0, 0), (0.9, 0, 0), 0.26, LOG)
    m.beam((-0.91, 0, 0), (0.91, 0, 0), 0.2, FRESH, "planks")


def part_tram(m):
    m.box(0, 0.16, 0, 0.52, 0.34, 0.74, "planks", 0.8, skip=())
    m.box(0, 0.46, 0, 0.56, 0.05, 0.78, "metal", 0.6, skip=())
    for s in (-1, 1):
        for z in (-0.22, 0.22):
            m.place(s * 0.22, 0.1, z, pi / 2)
            disc(m, 0, 0, 0, 0.1, 0.05, "metal", 0.5, 9)
            m.place()
    lumps(m, 0, 0.42, 0, (0.55, 0.47, 0.4), 9, 0.24, 0.12)


def part_pulley(m):
    for r, t in ((0.34, 0.9), (0.27, 0.6)):
        disc(m, 0, 0, 0, r, 0.09 if r > 0.3 else 0.12, "planks", t, 14)
    for i in range(3):
        a = i * pi / 3
        m.beam((-0.33 * cos(a), -0.33 * sin(a), 0.075), (0.33 * cos(a), 0.33 * sin(a), 0.075), 0.05, 1.3)


def part_bucket(m):
    m.beam((0, 0.3, 0), (0, 2.6, 0), 0.03, 0.7)
    m.round(0, 0, 0, 0.17, 0.34, 0.23, "planks", 10, 0.95, skip=())
    m.round(0, 0.24, 0, 0.225, 0.05, 0.235, "metal", 10, 0.6, skip=())
    lumps(m, 0, 0.26, 0, (0.55, 0.47, 0.4), 6, 0.14, 0.09)


def sign(ore):
    def build(m):
        m.beam((0, 0, 0), (0, 1.75, 0), 0.1, 1.0)
        m.box(0, 1.05, 0.07, 0.95, 0.55, 0.06, "planks", FRESH, skip=())
        m.box(0, 1.17, 0.11, 0.42, 0.3, 0.03, "plaster", ORES[ore], skip=())
        lumps(m, 0.1, 0, 0.42, ORES[ore], 8, 0.3, 0.13)
    return build


def heap(tint):
    def build(m):
        lumps(m, -0.28, 0, 0, tint, 10, 0.34, 0.17)
        lumps(m, 0.28, 0, 0, tint, 10, 0.34, 0.17)
    return build


def ingots(m):
    for row in range(3):
        for i in range(4 - row):
            m.box(0, row * 0.17, (i - (3 - row) / 2) * 0.25, 1.1, 0.16, 0.22, "metal", mul((0.86, 0.9, 1.0), 0.9 + 0.07 * ((i + row) % 3)), taper=0.03, skip=())


def pack(m):
    """Rucksack mit Kartenrolle und Fahne des Geologen; sitzt hinter der Figur."""
    m.box(0, 0.95, -0.27, 0.36, 0.44, 0.2, "plaster", (0.62, 0.4, 0.2), skip=())
    m.beam((-0.3, 1.45, -0.27), (0.3, 1.45, -0.27), 0.11, (1.0, 0.92, 0.72), "plaster")
    m.beam((0.2, 0.9, -0.36), (0.2, 2.35, -0.4), 0.035, 1.2)
    m.face([(0.2, 2.3, -0.4), (0.62, 2.18, -0.4), (0.2, 2.02, -0.4)], "cloth", player=True, outward=(0, 0, 1))
    m.face([(0.2, 2.3, -0.4), (0.62, 2.18, -0.4), (0.2, 2.02, -0.4)], "cloth", player=True, outward=(0, 0, -1))


def tools(m):
    """Nur fuer das Knopfsymbol: Hammer vor Gestein."""
    rock(m, 0, 0, -0.35, 0.75, 0.8, ROCK)
    lumps(m, 0.45, 0, 0.35, ORES["gold"], 8, 0.32, 0.16)
    m.beam((-0.75, 0.15, 0.3), (0.35, 1.25, 0.3), 0.12, 1.25)
    m.beam((0.05, 1.5, 0.3), (0.62, 0.95, 0.3), 0.24, 0.95, "metal")


if __name__ == "__main__":
    vehicles = FOLDER.parent / "vehicles"
    small = {"karren": handcart, "lastwagen": lorry, "ware_bretter": stack, "ware_staemme": timber, "ware_metall": ingots, "gepaeck_geologe": pack, "symbol_geologe": tools,
             "teil_saege": part_saw, "teil_stamm": part_log, "teil_lore": part_tram, "teil_seilscheibe": part_pulley, "teil_kuebel": part_bucket, "teil_pumpe": part_pump,
             "ware_waffen": spears, "ware_ziegel": bricks, "ware_treibstoff": barrels((0.75, 0.16, 0.12)),
             "teil_rotor": part_rotor, "teil_trommel": part_drum, "ware_brot": basket, "ware_beton": slabs, "ware_elektronik": circuit}
    small |= {"ware_" + ore: heap(tint) for ore, tint in ORES.items() if ore != "oil"} | {"ware_oil": barrels((0.16, 0.17, 0.19))} | {"schild_" + ore: sign(ore) for ore in ("gold", "iron", "coal", "oil")}
    jobs = [(vehicles / f"{key}.glb", build, "../buildings/") for key, build in small.items()]
    if sys.argv[1:]:
        # Nur die genannten Modelle neu schreiben
        jobs = [job for job in jobs if any(name in job[0].stem for name in sys.argv[1:])]
    for path, build, texture in jobs:
        model = Model()
        # Gebaeude und ihre Teile behalten den Ursprung, damit die Teile an ihren Platz passen
        model.centered = path.stem.startswith("ware_") or path.stem in ("karren", "lastwagen")
        build(model)
        write(path, model, texture + "textures/buildings.png")
