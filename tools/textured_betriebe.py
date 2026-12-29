"""Betriebe der Warenketten: Holzfaellerhuette, Saegewerk, Bergwerk, Grube, Koehlerei, Schmelze,
ihre beweglichen Teile, Fundschilder, Handkarren, Lastwagen und Ladung.

Erste Fassung: ein Aussehen fuer alle Bauregionen und Epochen. Alles selbst entworfen.
Aufruf: cd tools && python3 -B textured_betriebe.py"""
from math import cos, pi, sin, tau

from textured_buildings import FOLDER, FRONT, Model, mul, write
from textured_early import EARTH, ridge_roof, rock, yard
from textured_kits import cart, disc, wheel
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


def lumber_camp(m):
    yard(m, 4.6, 4.2)
    m.box(-0.75, 0.05, -0.85, 2.1, 1.05, 1.5, "logs", 1.0)
    ridge_roof(m, -0.75, 1.1, -0.85, 2.1, 1.5, 0.85, 0.26, "thatch", (0.72, 0.64, 0.5), "x", 0.0, "planks", 0.95)
    m.picture((-0.75, 0.08, -0.09), FRONT, 0.5, 0.78, "plank_door", crop=(.08, .08, .92, 1))
    trunks(m, 1.25, -0.85, 4, 1.5, 0.12, along="z")
    trunks(m, -1.2, 1.15, 2, 1.3, 0.12)
    m.round(0.35, 0.05, 1.0, 0.24, 0.32, 0.22, "logs", 10, LOG, top="planks")
    m.beam((0.35, 0.36, 1.0), (0.62, 0.86, 1.1), 0.045, 1.2)
    m.box(0.35, 0.36, 1.0, 0.05, 0.2, 0.16, "metal", 0.8, skip=())
    pine(m, 1.85, 1.5, 1.15)
    pine(m, 1.35, 1.75, 0.7)
    pine(m, -2.0, -1.75, 1.5)
    m.flag(-2.05, 0.05, 0.4, 1.7, 0.42, 0.3)


def sawmill(m):
    yard(m, 5.8, 4.9)
    m.box(-0.5, 0.05, -1.75, 3.9, 1.35, 0.1, "planks", 0.95)
    for x in (-2.4, -0.5, 1.4):
        for z in (-1.75, 0.35):
            m.beam((x, 0.05, z), (x, 1.5, z), 0.14, 0.95)
    m.beam((-2.5, 1.45, 0.35), (1.5, 1.45, 0.35), 0.13)
    m.gable(-0.5, 1.45, -0.7, 4.0, 2.3, 0.95, "planks", 0.22, wall="planks", stripe=True, tint=0.8)
    m.box(-0.5, 0.05, -0.5, 3.0, 0.5, 0.5, "beam", 0.9)
    m.box(0.75, 0.55, -0.5, 0.9, 0.06, 0.4, "planks", FRESH, skip=())
    wheel(m, 1.55, 0.72, -1.2, 0.62)
    trunks(m, -2.0, 1.45, 3, 1.4, 0.12)
    boards(m, 0.1, 1.4, 6, 1.5, 0.6)
    boards(m, 2.05, 0.95, 4, 0.95, 0.6)
    boards(m, 1.75, 1.85, 3, 1.3, 0.45)
    m.lathe(0.55, 0.05, 0.35, [(0.4, 0), (0.24, 0.13), (0, 0.24)], "thatch", (1.0, 0.86, 0.55), 11, 2)
    m.flag(2.5, 0.05, -1.9, 2.0, 0.45, 0.32)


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


def mine(m):
    """Stollen im Fels: hinten liegt der Berg."""
    yard(m, 5.6, 5.2, (0.62, 0.55, 0.46))
    for x, z, r, h in ((-1.55, -1.45, 1.05, 1.9), (1.5, -1.5, 1.1, 2.1), (0.0, -1.9, 1.25, 2.9), (-0.75, -1.75, 0.95, 2.4), (0.85, -1.85, 0.95, 2.6), (-2.2, -0.6, 0.55, 0.9), (2.2, -0.75, 0.5, 0.8)):
        rock(m, x, 0.03, z, r, h, ROCK)
    m.box(0, 0.05, -0.75, 1.05, 1.2, 0.5, "rubble", (0.1, 0.09, 0.08))
    for z in (-0.4, 0.05):
        for s in (-1, 1):
            m.beam((s * 0.62, 0.05, z), (s * 0.5, 1.35, z), 0.17, 1.0)
        m.beam((-0.78, 1.4, z), (0.78, 1.4, z), 0.19, 1.05)
    for i in range(5):
        m.beam((-0.66 + i * 0.33, 1.52, -0.75), (-0.66 + i * 0.33, 1.52, 0.2), 0.13, 0.95, "planks")
    rails(m, 0, -0.5, 2.35)
    m.box(-1.75, 0.05, 0.85, 1.3, 0.95, 1.15, "planks", 0.9)
    m.gable(-1.75, 1.0, 0.85, 1.3, 1.15, 0.5, "planks", 0.16, wall="planks", stripe=True, tint=0.75)
    m.picture((-1.75, 0.08, 1.44), FRONT, 0.45, 0.72, "plank_door", crop=(.08, .08, .92, 1))
    lumps(m, 1.45, 0.05, 0.55, ORES["iron"], 14, 0.5, 0.17)
    lumps(m, 1.6, 0.05, 1.65, ORES["coal"], 12, 0.42, 0.15)
    m.barrel(0.75, 1.95, y=0.05)
    m.flag(2.45, 0.05, 2.2, 1.9, 0.42, 0.3)


def pit(m):
    """Schacht mit Foerderturm im flachen Land."""
    yard(m, 4.6, 4.6, (0.6, 0.48, 0.36))
    for a, b in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        m.box(a * 0.62, 0.05, b * 0.62 - 0.3, 1.4 if b else 0.16, 0.26, 0.16 if b else 1.4, "logs", 0.95)
    m.box(0, 0.06, -0.3, 1.1, 0.06, 1.1, "plaster", (0.05, 0.045, 0.04))
    top = 3.1
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((a * 0.95, 0.05, b * 0.95 - 0.3), (a * 0.24, top, b * 0.24 - 0.3), 0.14, 1.0)
        m.beam((a * 0.72, 1.05, -1.02), (a * 0.72, 1.05, 0.42), 0.09, 0.9)
        m.beam((-0.72, 1.05, a * 0.72 - 0.3), (0.72, 1.05, a * 0.72 - 0.3), 0.09, 0.9)
        m.beam((-0.86, 0.35, a * 0.86 - 0.3), (0.5, 1.95, a * 0.5 - 0.3), 0.075, 0.9)
    m.box(0, top, -0.3, 0.85, 0.09, 0.75, "planks", 0.9, skip=())
    m.gable(0, top + 0.62, -0.3, 1.0, 0.95, 0.4, "planks", 0.14, stripe=True, tint=0.75)
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((a * 0.36, top, b * 0.3 - 0.3), (a * 0.36, top + 0.66, b * 0.3 - 0.3), 0.07)
    m.box(-1.55, 0.05, 1.2, 1.0, 0.8, 0.95, "planks", 0.95)
    m.gable(-1.55, 0.85, 1.2, 1.0, 0.95, 0.42, "thatch", 0.15, wall="planks", tint=(0.72, 0.64, 0.5))
    m.picture((-1.55, 0.07, 1.69), FRONT, 0.4, 0.64, "plank_door", crop=(.08, .08, .92, 1))
    lumps(m, 1.5, 0.05, 1.2, (0.52, 0.4, 0.3), 18, 0.62, 0.2)
    lumps(m, -1.75, 0.05, -1.4, (0.52, 0.4, 0.3), 12, 0.45, 0.17)
    trunks(m, 1.65, -1.35, 2, 1.1, 0.1, along="z")
    m.flag(2.0, 0.05, 2.0, 1.9, 0.42, 0.3)


def dome(m, x, z, r, h, tint, y=0.05):
    m.lathe(x, y, z, [(r, 0), (r * 0.98, h * 0.3), (r * 0.8, h * 0.62), (r * 0.45, h * 0.9), (r * 0.16, h)], "plaster", tint, 14, 4)
    m.lathe(x, y + h, z, [(r * 0.16, 0), (0.0, 0.01)], "plaster", (0.05, 0.04, 0.04), 10, 1)
    for i in range(6):
        a = i * tau / 6 + 0.3
        m.box(x + cos(a) * r * 0.99, y + 0.04, z + sin(a) * r * 0.99, 0.13, 0.13, 0.13, "plaster", (0.08, 0.06, 0.05), skip=())


def charcoal_kiln(m):
    """Zwei erdbedeckte Meiler, einer noch als Holzstapel offen."""
    yard(m, 5.0, 4.6, (0.42, 0.36, 0.31))
    dome(m, -0.95, -0.75, 1.15, 1.75, (0.36, 0.27, 0.2))
    for i in range(18):
        a = i * tau / 18
        m.beam((1.35 + 0.62 * cos(a), 0.05, 0.15 + 0.62 * sin(a)), (1.35 + 0.2 * cos(a), 1.05, 0.15 + 0.2 * sin(a)), 0.13, LOG)
    trunks(m, 1.3, -1.6, 3, 1.4, 0.12)
    trunks(m, -1.6, 1.55, 2, 1.1, 0.11)
    lumps(m, 0.2, 0.05, 1.45, ORES["coal"], 16, 0.55, 0.16)
    m.box(1.55, 0.05, 1.6, 0.9, 0.5, 0.6, "planks", 0.85)
    lumps(m, 1.55, 0.42, 1.6, ORES["coal"], 8, 0.3, 0.12)
    m.flag(-2.2, 0.05, 1.9, 1.8, 0.42, 0.3)


def smelter(m):
    """Schmelzofen mit Schlot, Blasebalg und Giessplatz."""
    yard(m, 6.0, 5.2, (0.5, 0.44, 0.39))
    m.box(-0.6, 0.05, -1.1, 3.7, 1.5, 2.1, "brick", 0.95)
    m.gable(-0.6, 1.55, -1.1, 3.7, 2.1, 0.95, "tiles", 0.2, wall="brick", stripe=True, tint=0.8)
    m.box(-0.6, 0.05, 0.12, 1.5, 1.35, 0.55, "rubble", (0.75, 0.68, 0.62), taper=0.08)
    m.box(-0.6, 0.12, 0.405, 0.72, 0.62, 0.02, "plaster", (0.12, 0.05, 0.03), skip=())
    m.box(1.75, 0.05, -1.35, 1.0, 3.4, 1.0, "brick", 0.85, taper=0.2)
    m.box(1.75, 3.42, -1.35, 0.74, 0.16, 0.74, "ashlar", 0.8, skip=())
    m.box(1.75, 3.57, -1.35, 0.42, 0.02, 0.42, "plaster", (0.04, 0.03, 0.03), skip=())
    for x in (-1.9, 0.7):
        m.picture((x, 0.55, -0.03), FRONT, 0.45, 0.6, "lattice")
    for i in range(4):
        m.box(-1.95 + i * 0.32, 0.05, 1.55, 0.2, 0.12, 0.85, "metal", (0.85, 0.88, 0.95), skip=())
        m.box(-1.95 + i * 0.32, 0.17, 1.55, 0.18, 0.1, 0.75, "metal", (0.75, 0.78, 0.86), skip=())
    lumps(m, 1.35, 0.05, 0.55, ORES["iron"], 12, 0.45, 0.16)
    lumps(m, 2.2, 0.05, 1.35, ORES["coal"], 12, 0.42, 0.15)
    m.box(0.45, 0.05, 1.5, 0.34, 0.34, 0.34, "beam", 0.8)
    m.box(0.45, 0.39, 1.5, 0.5, 0.16, 0.2, "metal", 0.55, skip=())
    m.flag(-2.65, 0.05, 2.1, 2.0, 0.45, 0.32)


def warehouse(m):
    """Lagerhaus: breite Halle mit offenem Tor und Laderampe, davor Kisten, Faesser und Saecke."""
    yard(m, 7.0, 5.8, (0.58, 0.52, 0.44))
    m.box(0, 0.05, -1.15, 5.4, 0.35, 3.0, "rubble", (0.8, 0.77, 0.72))
    m.box(0, 0.4, -1.25, 5.1, 1.5, 2.6, "planks", 0.92)
    m.gable(0, 1.9, -1.25, 5.3, 2.8, 1.3, "tiles", 0.28, wall="planks", stripe=True, tint=(0.75, 0.6, 0.5))
    for x in (-2.5, -0.95, 0.95, 2.5):
        m.beam((x, 0.4, 0.09), (x, 1.92, 0.09), 0.15, 0.8)
    m.box(0, 0.42, 0.06, 1.7, 1.3, 0.03, "plaster", (0.1, 0.08, 0.06), skip=())
    for s in (-1, 1):
        m.box(s * 1.32, 0.42, 0.13, 0.86, 1.32, 0.07, "planks", 0.75, skip=())
        m.beam((s * 0.95, 0.5, 0.19), (s * 1.7, 1.65, 0.19), 0.08, 0.9)
        m.picture((s * 2.12, 0.95, 0.07), FRONT, 0.42, 0.5, "lattice")
    m.beam((0, 2.55, 0.1), (0, 2.55, 0.85), 0.13, 0.9)
    m.beam((0, 2.55, 0.75), (0, 1.75, 0.75), 0.03, 0.7)
    m.box(0, 1.45, 0.75, 0.36, 0.32, 0.36, "planks", FRESH, skip=())
    for x, z, w, h in ((-2.6, 1.0, 0.7, 0.6), (-1.95, 0.85, 0.5, 0.45), (-2.5, 1.85, 0.55, 0.5), (2.75, 0.85, 0.6, 0.55)):
        m.box(x, 0.05, z, w, h, w, "planks", mul(FRESH, 0.9), skip=())
        for s in (-1, 1):
            m.beam((x + s * w * 0.5, 0.05, z + w * 0.5), (x + s * w * 0.5, 0.05 + h, z + w * 0.5), 0.07, 0.75)
    m.box(-2.55, 0.65, 1.0, 0.45, 0.4, 0.45, "planks", mul(FRESH, 0.8), skip=())
    for x, z in ((2.1, 1.0), (2.45, 1.4), (2.0, 1.5)):
        m.barrel(x, z, 0.2, 0.5, 0.05)
    m.flag(3.1, 0.05, 2.4, 2.1, 0.45, 0.32)


def armory(m):
    """Waffenschmiede: offene Esse, Amboss, Schleifstein und Staender mit Speeren und Schilden."""
    yard(m, 5.6, 5.0, (0.5, 0.45, 0.4))
    m.box(-0.7, 0.05, -1.35, 3.4, 1.45, 1.7, "rubble", (0.8, 0.76, 0.7))
    m.gable(-0.7, 1.5, -1.35, 3.4, 1.7, 0.85, "tiles", 0.22, wall="planks", stripe=True, tint=(0.6, 0.62, 0.7))
    m.box(1.6, 0.05, -1.3, 1.1, 0.75, 1.1, "brick", 0.85)
    m.box(1.6, 0.8, -1.3, 0.8, 0.05, 0.8, "plaster", (0.1, 0.05, 0.03), skip=())
    for s in (-1, 1):
        for z in (-1.75, -0.85):
            m.beam((1.6 + s * 0.48, 0.8, z), (1.6 + s * 0.3, 1.7, -1.3), 0.09, 0.8, "metal")
    m.box(1.6, 1.65, -1.3, 0.75, 1.5, 0.75, "brick", 0.75, taper=0.14)
    m.picture((-1.5, 0.08, -0.49), FRONT, 0.55, 0.95, "plank_door", crop=(.08, .08, .92, 1))
    m.picture((-0.2, 0.6, -0.49), FRONT, 0.45, 0.55, "lattice")
    m.box(0.6, 0.05, 0.9, 0.34, 0.36, 0.34, "beam", 0.8)
    m.box(0.6, 0.41, 0.9, 0.55, 0.17, 0.2, "metal", 0.55, skip=())
    for x in (-2.15, -0.75):
        m.beam((x, 0.05, 1.35), (x, 1.15, 1.35), 0.09, 0.9)
    for y in (0.45, 1.05):
        m.beam((-2.25, y, 1.35), (-0.65, y, 1.35), 0.07, 0.9)
    for i in range(5):
        x = -2.0 + i * 0.27
        m.beam((x, 0.08, 1.55), (x, 1.75, 1.28), 0.045, 1.2)
        m.beam((x, 1.75, 1.28), (x, 1.98, 1.24), 0.09, 1.1, "metal")
    for i in range(3):
        m.place(1.15 + i * 0.5, 0.0, 1.75, 0)
        disc(m, 0, 0.36, 0, 0.3, 0.06, "metal", 0.95 - 0.12 * i, 14)
        disc(m, 0, 0.36, 0.05, 0.1, 0.06, "planks", 0.8, 10)
        m.place()
    lumps(m, 2.2, 0.05, 0.1, ORES["coal"], 12, 0.36, 0.14)
    m.flag(-2.45, 0.05, 2.0, 1.9, 0.42, 0.3)


def brickworks(m):
    """Ziegelei: Lehmgrube, gewoelbter Brennofen und Stapel fertiger Ziegel."""
    yard(m, 5.8, 5.2, (0.66, 0.5, 0.38))
    for i in range(7):
        a, b = pi * i / 7, pi * (i + 1) / 7
        m.face([(-0.9 - 1.25 * cos(a), 0.05 + 1.35 * sin(a), z) for z in (-2.1,)] + [(-0.9 - 1.25 * cos(b), 0.05 + 1.35 * sin(b), -2.1), (-0.9 - 1.25 * cos(b), 0.05 + 1.35 * sin(b), 0.0), (-0.9 - 1.25 * cos(a), 0.05 + 1.35 * sin(a), 0.0)],
               "brick", 0.95, outward=(-cos((a + b) / 2), sin((a + b) / 2), 0))
    for z, out in ((0.0, 1), (-2.1, -1)):
        m.face([(-0.9 - 1.25 * cos(pi * i / 7), 0.05 + 1.35 * sin(pi * i / 7), z) for i in range(8)], "brick", 0.8, outward=(0, 0, out))
    m.box(-0.9, 0.05, 0.02, 0.72, 0.7, 0.04, "plaster", (0.12, 0.05, 0.03), skip=())
    m.box(-0.9, 1.2, -1.5, 0.7, 1.5, 0.7, "brick", 0.8, taper=0.1)
    m.lathe(1.55, 0.02, -1.35, [(1.05, 0.0), (0.95, 0.16), (0.8, 0.05)], "plaster", (0.62, 0.36, 0.22), 14, 3)
    m.lathe(1.55, 0.06, -1.35, [(0.8, 0.0), (0.0, 0.01)], "plaster", (0.42, 0.24, 0.15), 14, 1)
    lumps(m, 2.3, 0.05, -0.2, (0.62, 0.36, 0.22), 10, 0.36, 0.15)
    for x, z, high in ((-2.1, 1.3, 4), (-1.1, 1.45, 3), (1.7, 1.5, 5)):
        for row in range(high):
            for i in range(3):
                m.box(x + (i - 1) * 0.27, 0.05 + row * 0.13, z, 0.25, 0.12, 0.75, "plaster", mul((0.78, 0.36, 0.24), 0.88 + 0.08 * ((i + row) % 3)), skip=())
    m.box(0.4, 0.05, 1.1, 0.95, 0.42, 0.55, "planks", 0.9)
    for i in range(3):
        m.box(0.12 + i * 0.28, 0.47, 1.1, 0.24, 0.1, 0.42, "plaster", (0.62, 0.36, 0.22), skip=())
    m.flag(2.5, 0.05, 2.1, 1.9, 0.42, 0.3)


def tank(m, x, z, r, h, tint=(0.86, 0.88, 0.9), stripe=False):
    m.round(x, 0.05, z, r, h, r, "metal", 16, tint, top="metal")
    m.round(x, 0.05 + h * 0.7, z, r + 0.015, h * 0.12, r + 0.015, "cloth" if stripe else "metal", 16, 1.0 if stripe else 0.6, player=stripe)
    m.lathe(x, 0.05 + h, z, [(r, 0.0), (r * 0.5, 0.12), (0.0, 0.16)], "metal", tint, 16, 2)


def oil_pump(m):
    """Pumpjack: Bock, Antrieb und Tank; der Pferdekopf ist ein bewegliches Teil."""
    yard(m, 5.0, 5.0, (0.45, 0.42, 0.4))
    m.box(0.2, 0.05, -0.4, 3.0, 0.14, 0.9, "metal", 0.6)
    for s in (-1, 1):
        for x in (-0.45, 0.45):
            m.beam((x, 0.15, -0.4 + s * 0.42), (0.0, 2.0, -0.4 + s * 0.1), 0.12, (0.85, 0.6, 0.15), "metal")
    m.box(1.35, 0.19, -0.4, 0.6, 0.6, 0.62, "metal", (0.35, 0.45, 0.4))
    m.box(-1.25, 0.05, -0.4, 0.3, 0.5, 0.3, "metal", 0.5)
    m.beam((-1.25, 0.2, -0.4), (-1.25, 0.2, 1.3), 0.12, 0.7, "metal")
    m.beam((-1.25, 0.2, 1.3), (0.2, 0.2, 1.3), 0.12, 0.7, "metal")
    tank(m, 1.0, 1.35, 0.72, 1.15, stripe=True)
    for x, z in ((-1.9, -1.7), (-1.5, -1.8), (-1.75, -1.35)):
        m.barrel(x, z, y=0.05)
    m.flag(-2.1, 0.05, 2.0, 1.9, 0.42, 0.3)


def refinery(m):
    """Raffinerie: Tanks, zwei Destillationstuerme, Rohrbruecke und Fackel."""
    yard(m, 7.4, 6.6, (0.5, 0.5, 0.5))
    m.box(-1.9, 0.05, -1.9, 2.6, 1.3, 1.7, "brick", 0.9)
    m.box(-1.9, 1.35, -1.9, 2.75, 0.14, 1.85, "plaster", (0.35, 0.37, 0.4), skip=())
    m.box(-1.9, 1.02, -1.9, 2.64, 0.2, 1.74, "cloth", player=True, skip=())
    for x in (-2.6, -1.9, -1.2):
        m.picture((x, 0.4, -1.04), FRONT, 0.42, 0.5, "lattice")
    for x, h, r in ((0.35, 3.9, 0.4), (1.35, 3.1, 0.34)):
        m.round(x, 0.05, -1.7, r, h, r, "metal", 14, (0.8, 0.84, 0.88), top="metal")
        for k in range(1, 4):
            m.round(x, h * k / 4, -1.7, r + 0.1, 0.07, r + 0.1, "metal", 14, 0.55, skip=())
    m.beam((2.9, 0.05, -2.4), (2.9, 4.2, -2.4), 0.16, 0.6, "metal")
    m.round(2.9, 4.2, -2.4, 0.16, 0.2, 0.2, "metal", 10, 0.5)
    tank(m, 2.35, 0.3, 0.95, 1.35, stripe=True)
    tank(m, 2.35, 2.2, 0.7, 1.0)
    for y in (0.75, 1.0):
        m.beam((0.35, y, -1.25), (0.35, y, 0.3), 0.11, (0.8, 0.5, 0.15), "metal")
        m.beam((0.35, y, 0.3), (1.6, y, 0.3), 0.11, (0.8, 0.5, 0.15), "metal")
    m.beam((0.35, 0.05, 0.3), (0.35, 1.05, 0.3), 0.1, 0.6, "metal")
    for i in range(7):
        m.barrel(-2.6 + (i % 4) * 0.42, 1.55 + (i // 4) * 0.45, y=0.05)
    m.flag(-3.3, 0.05, 2.8, 2.0, 0.45, 0.32)


def oil_rig(m):
    """Bohrinsel: vier Beine im Wasser, Plattform mit Bohrturm, Kran, Haus und Hubschrauberplatz. Wasserlinie auf y = 0."""
    for x in (-2.6, 2.6):
        for z in (-2.6, 2.6):
            m.round(x, -2.6, z, 0.34, 4.6, 0.34, "metal", 12, (0.9, 0.62, 0.15))
            m.round(x, -0.2, z, 0.42, 0.45, 0.42, "metal", 12, (0.75, 0.2, 0.12), skip=())
    for a, b in (((-2.6, -2.6), (2.6, -2.6)), ((-2.6, 2.6), (2.6, 2.6)), ((-2.6, -2.6), (-2.6, 2.6)), ((2.6, -2.6), (2.6, 2.6))):
        m.beam((a[0], 0.1, a[1]), (b[0], 1.7, b[1]), 0.12, (0.9, 0.62, 0.15), "metal")
        m.beam((a[0], 1.7, a[1]), (b[0], 0.1, b[1]), 0.12, (0.9, 0.62, 0.15), "metal")
    m.box(0, 1.9, 0, 6.6, 0.4, 6.6, "metal", (0.55, 0.57, 0.6), skip=())
    m.box(0, 2.02, 0, 6.68, 0.16, 6.68, "cloth", player=True, skip=("top", "bottom"))
    top = 2.3
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((-1.0 + a * 0.95, top, -0.9 + b * 0.95), (-1.0 + a * 0.22, top + 4.4, -0.9 + b * 0.22), 0.13, (0.85, 0.25, 0.15), "metal")
        for k in range(4):
            w0, w1 = 0.95 - 0.18 * k, 0.95 - 0.18 * (k + 1)
            y0, y1 = top + 1.1 * k, top + 1.1 * (k + 1)
            m.beam((-1.0 - w0, y0, -0.9 + a * w0), (-1.0 + w1, y1, -0.9 + a * w1), 0.06, 0.9, "metal")
            m.beam((-1.0 + a * w0, y0, -0.9 - w0), (-1.0 + a * w1, y1, -0.9 + w1), 0.06, 0.9, "metal")
    m.box(-1.0, top + 4.4, -0.9, 0.7, 0.16, 0.7, "metal", 0.6, skip=())
    m.box(1.75, top, -1.7, 2.2, 1.1, 1.7, "plaster", (0.9, 0.91, 0.92))
    m.box(1.75, top + 1.1, -1.7, 2.35, 0.1, 1.85, "metal", 0.6, skip=())
    for x in (1.15, 1.75, 2.35):
        m.picture((x, top + 0.35, -0.84), FRONT, 0.4, 0.45, "lattice")
    m.round(1.9, top, 1.75, 1.15, 0.12, 1.15, "metal", 18, (0.35, 0.4, 0.38), top="metal")
    m.box(1.9, top + 0.125, 1.75, 0.16, 0.01, 1.0, "plaster", (0.95, 0.9, 0.3), skip=())
    for z in (1.15, 2.3):
        m.round(-2.2, top, z, 0.5, 1.0, 0.5, "metal", 14, (0.85, 0.87, 0.9), top="metal")
    m.beam((-0.6, top, 2.6), (-0.6, top + 1.7, 2.6), 0.2, (0.9, 0.62, 0.15), "metal")
    m.beam((-0.6, top + 1.7, 2.6), (0.4, top + 2.4, 4.0), 0.12, (0.9, 0.62, 0.15), "metal")
    m.flag(3.1, top, 3.1, 1.5, 0.45, 0.32)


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
    buildings = {"lumber_camp_02": lumber_camp, "sawmill_03": sawmill, "mine_02": mine, "pit_01": pit, "charcoal_kiln_03": charcoal_kiln, "smelter_05": smelter,
                 "warehouse_02": warehouse, "armory_05": armory, "brickworks_03": brickworks, "oil_pump_09": oil_pump, "refinery_09": refinery, "oil_rig_10": oil_rig}
    small = {"karren": handcart, "lastwagen": lorry, "ware_bretter": stack, "ware_staemme": timber, "ware_metall": ingots, "gepaeck_geologe": pack, "symbol_geologe": tools,
             "teil_saege": part_saw, "teil_stamm": part_log, "teil_lore": part_tram, "teil_seilscheibe": part_pulley, "teil_kuebel": part_bucket, "teil_pumpe": part_pump,
             "ware_waffen": spears, "ware_ziegel": bricks, "ware_treibstoff": barrels((0.75, 0.16, 0.12))}
    small |= {"ware_" + ore: heap(tint) for ore, tint in ORES.items() if ore != "oil"} | {"ware_oil": barrels((0.16, 0.17, 0.19))} | {"schild_" + ore: sign(ore) for ore in ("gold", "iron", "coal", "oil")}
    jobs = [(FOLDER / f"bld_{key}.glb", build, "") for key, build in buildings.items()]
    jobs += [(vehicles / f"{key}.glb", build, "../buildings/") for key, build in small.items()]
    for path, build, texture in jobs:
        model = Model()
        # Gebaeude und ihre Teile behalten den Ursprung, damit die Teile an ihren Platz passen
        model.centered = path.stem.startswith("ware_") or path.stem in ("karren", "lastwagen")
        build(model)
        write(path, model, texture + "textures/buildings.png")
