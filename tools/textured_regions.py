"""Eigene Bauformen der vier weiteren Regionen fuer tools/textured_buildings.py. Alles selbst entworfen.

Mittelmeer: heller Putz, Hohlziegel, Arkaden. Zentralasien: Lehm, Fliesen, Kuppeln, Jurten.
Ostasien: Holzhallen mit geschwungenen Ziegeldaechern. Nordamerika: Blockhaeuser und Palisaden."""
from math import atan2, cos, hypot, pi, sin, tau

BACK, FRONT, EAST, WEST = (-1.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 0.0, -1.0), (0.0, 0.0, 1.0)
OCHRE, ROSE, CREAM = (1.0, 0.76, 0.46), (1.0, 0.62, 0.44), (1.0, 0.92, 0.76)
CLAY, SAND = (0.86, 0.62, 0.4), (1.0, 0.8, 0.55)
TURQUOISE = (0.1, 0.62, 0.62)
RED, GREY, JADE, GOLDEN = (0.62, 0.1, 0.07), (0.2, 0.24, 0.27), (0.08, 0.36, 0.24), (0.95, 0.52, 0.06)
SHINGLE, LOG = (0.95, 0.62, 0.4), 1.0


def walls(x, z, w, d):
    """Liefert zu einer Wandseite und einem Abstand von deren Mitte den Punkt knapp vor der Wand."""
    def at(side, off, y, out=0.008):
        return {"F": (x + off, y, z + d / 2 + out), "B": (x - off, y, z - d / 2 - out), "E": (x + w / 2 + out, y, z - off), "W": (x - w / 2 - out, y, z + off)}[side]
    return at


SIDE = {"F": FRONT, "B": BACK, "E": EAST, "W": WEST}


def openings(m, at, side, offs, y, w, h, part="round", half=0.41, crop=None):
    for off in offs:
        if part in ("round", "open"):
            m.arched(*at(side, off, y), w, h, part, SIDE[side], half)
        else:
            m.picture(at(side, off, y), SIDE[side], w, h, part, crop=crop or (0.05, 0.04, 0.95, 1))


# --- Mittelmeerraum ---
def cypress(m, x, z, h=1.3, y=0.05):
    m.beam((x, y, z), (x, y + 0.2, z), 0.07)
    m.lathe(x, y + 0.14, z, [(0.08, 0), (0.17, h * 0.22), (0.14, h * 0.55), (0, h)], "thatch", (0.13, 0.3, 0.1), 8, 2)


def pot(m, x, z, y=0.05, s=1.0, plant=True):
    m.lathe(x, y, z, [(0.07 * s, 0), (0.14 * s, 0.13 * s), (0.09 * s, 0.24 * s), (0.12 * s, 0.28 * s)], "plaster", (0.85, 0.36, 0.18), 9, 1)
    if plant:
        m.lathe(x, y + 0.24 * s, z, [(0.1 * s, 0), (0.17 * s, 0.1 * s), (0, 0.26 * s)], "thatch", (0.18, 0.4, 0.1), 7, 1)


def arcade(m, x, y, z, w, h, count, tint, deep=0.36):
    """Bogengang vor einer Wand mit Saeulen und Pultdach."""
    step = w / count
    for i in range(count + 1):
        a = x - w / 2 + step * i
        m.round(a, y, z, 0.065, h * 0.62, 0.055, "marble", 8)
        m.box(a, y + h * 0.62, z, 0.18, 0.06, 0.18, "marble")
    n = 6
    for i in range(count):
        mid, r = x - w / 2 + step * (i + 0.5), step / 2 - 0.05
        low, top = y + h * 0.66, y + h
        ring = [(mid + r * cos(pi - k * pi / n), low + (h * 0.27) * sin(k * pi / n)) for k in range(n + 1)]
        for face_z, way in ((z + 0.07, 1), (z - 0.07, -1)):
            for p, q in zip(ring, ring[1:]):
                m.face([(p[0], p[1], face_z), (q[0], q[1], face_z), (q[0], top, face_z), (p[0], top, face_z)], "plaster", tint, outward=(0, 0, way))
            for e, f in ((mid - step / 2, mid - r), (mid + r, mid + step / 2)):
                m.face([(e, low, face_z), (f, low, face_z), (f, top, face_z), (e, top, face_z)], "plaster", tint, outward=(0, 0, way))
        for p, q in zip(ring, ring[1:]):
            m.face([(p[0], p[1], z - 0.07), (q[0], q[1], z - 0.07), (q[0], q[1], z + 0.07), (p[0], p[1], z + 0.07)], "plaster", 0.7, outward=(mid - p[0], y - p[1], 0))
    m.face([(x - w / 2 - 0.12, y + h + 0.28, z - deep), (x + w / 2 + 0.12, y + h + 0.28, z - deep), (x + w / 2 + 0.12, y + h - 0.02, z + 0.2), (x - w / 2 - 0.12, y + h - 0.02, z + 0.2)],
           "pantile", outward=(0, 1, 0.3))
    m.beam((x - w / 2 - 0.12, y + h - 0.02, z + 0.17), (x + w / 2 + 0.12, y + h - 0.02, z + 0.17), 0.06)


def med_house(m):
    m.ground(3.1, 2.9)
    m.box(-0.35, 0.05, -0.35, 1.9, 1.75, 1.7, "plaster", OCHRE)
    m.box(-0.35, 0.05, -0.35, 1.96, 0.28, 1.76, "rubble")
    m.hip(-0.35, 1.87, -0.35, 1.9, 1.7, 0.55, "pantile", 0.16, 0.4)
    m.box(0.95, 0.05, -0.5, 0.85, 1.0, 1.4, "plaster", ROSE, top="paving")      # Anbau mit Dachterrasse
    for z, d in ((0.17, 0.07), (-1.17, 0.07)):
        m.box(0.95, 1.05, z, 0.85, 0.2, d, "plaster", ROSE)
    m.box(1.34, 1.05, -0.5, 0.07, 0.2, 1.4, "plaster", ROSE)
    for a, b in ((0.62, 0.1), (1.32, 0.1), (0.62, -1.1), (1.32, -1.1)):
        m.beam((a, 1.05, b), (a, 1.62, b), 0.05)
    for side in (1, -1):
        m.face([(0.58, 1.66, 0.14), (1.36, 1.6, 0.14), (1.36, 1.6, -1.14), (0.58, 1.66, -1.14)], "cloth", player=True, outward=(0, side, 0))
    at = walls(-0.35, -0.35, 1.9, 1.7)
    openings(m, at, "F", (-0.6, 0, 0.6), 1.12, 0.42, 0.52)
    openings(m, at, "W", (-0.45, 0.45), 1.12, 0.42, 0.52)
    openings(m, at, "B", (-0.5, 0.5), 1.12, 0.42, 0.52)
    openings(m, at, "F", (-0.62,), 0.42, 0.42, 0.48)
    m.door(-0.2, 0.07, 0.51, 0.56, 0.84)
    openings(m, walls(0.95, -0.5, 0.85, 1.4), "F", (0.05,), 0.4, 0.4, 0.46)
    m.box(-0.35, 1.06, 0.6, 1.5, 0.05, 0.24, "ashlar", skip=())                 # Balkon
    for i in range(9):
        a = -1.07 + 1.44 * i / 8
        m.beam((a, 1.1, 0.7), (a, 1.3, 0.7), 0.022, 0.5)
    m.beam((-1.09, 1.31, 0.7), (0.39, 1.31, 0.7), 0.035, 0.6)
    m.banner(0.42, 1.8, 0.52, 0.22, 0.62)
    chimney_med(m, -0.85, 2.0, -0.7)
    for i in range(4):
        m.box(1.22, 0.05, 0.92 - 0.17 * i, 0.44, 0.1 * (i + 1), 0.17, "ashlar")
    pot(m, -1.2, 0.72, s=1.2)
    pot(m, 0.25, 0.72)
    pot(m, 0.7, 0.4, plant=False, s=1.3)
    cypress(m, -1.32, 1.15, 1.35)
    m.lathe(0.25, 0.05, 1.05, [(0.24, 0), (0.24, 0.2), (0.17, 0.2), (0.17, 0.08)], "ashlar", 1.0, 10, 2)


def chimney_med(m, x, y, z):
    m.box(x, y, z, 0.24, 0.42, 0.24, "plaster", CREAM)
    m.hip(x, y + 0.5, z, 0.24, 0.24, 0.13, "pantile", 0.05)


def med_tower(m, x, z, w, h, tint, y=0.05, bells=True):
    """Glockenturm mit Gesimsen und Bogenfenstern."""
    m.box(x, y, z, w * 1.08, 0.3, w * 1.08, "ashlar")
    m.box(x, y, z, w, h, w, "plaster", tint)
    for level in (0.36, 0.7):
        m.box(x, y + h * level, z, w * 1.07, 0.07, w * 1.07, "marble", skip=())
    at = walls(x, z, w, w)
    for side in "FBEW":
        openings(m, at, side, (-w * 0.21, w * 0.21) if bells else (0,), y + h * 0.75, w * 0.42, h * 0.18, "open")
        openings(m, at, side, (0,), y + h * 0.45, w * 0.36, h * 0.15)
    m.box(x, y + h, z, w * 1.12, 0.08, w * 1.12, "marble", skip=())


def med_temple(m):
    m.ground(4.6, 3.7)
    m.box(0, 0.05, 0, 4.2, 0.12, 3.2, "marble", 0.95, taper=0.03)
    # Kuppelbau auf Kreuzgrundriss
    m.box(0.35, 0.15, -0.2, 3.1, 1.35, 1.25, "plaster", CREAM)
    m.gable(0.35, 1.5, -0.2, 3.1, 1.25, 0.42, "pantile", 0.1, wall="plaster", wall_tint=CREAM)
    m.box(0.35, 0.15, -0.1, 1.35, 1.35, 2.7, "plaster", CREAM)
    m.place(0.35, 0, -0.1, -pi / 2)
    m.gable(0, 1.5, 0, 2.7, 1.35, 0.46, "pantile", 0.1, wall="plaster", wall_tint=CREAM)
    m.place()
    m.box(0.35, 1.5, -0.2, 1.24, 0.5, 1.24, "plaster", OCHRE)
    m.round(0.35, 2.0, -0.2, 0.62, 0.42, 0.62, "plaster", 16, CREAM)
    m.round(0.35, 2.4, -0.2, 0.68, 0.07, 0.68, "marble", 16, skip=())
    m.dome(0.35, 2.47, -0.2, 0.64, 0.62, "pantile", 1.05, 16, 4)
    m.round(0.35, 3.04, -0.2, 0.12, 0.2, 0.12, "marble", 8)
    m.dome(0.35, 3.24, -0.2, 0.14, 0.14, "metal", TURQUOISE, 8, 1)
    m.gold(0.35, 3.36, -0.2, 0.05, 0.22)
    for i in range(8):
        a = (i + 0.5) * tau / 8
        m.arched(0.35 + 0.622 * cos(a), 2.03, -0.2 + 0.622 * sin(a), 0.24, 0.34, "round", (sin(a), 0, -cos(a)))
    # Giebelfront mit Saeulenhalle
    for i in range(4):
        x = -0.27 + 0.413 * i
        m.box(x, 0.15, 1.48, 0.17, 0.06, 0.17, "marble")
        m.round(x, 0.21, 1.48, 0.07, 0.86, 0.058, "marble", 9)
        m.box(x, 1.07, 1.48, 0.18, 0.07, 0.18, "marble")
    m.box(0.35, 1.14, 1.4, 1.5, 0.12, 0.42, "marble", skip=())
    m.face([(-0.4, 1.26, 1.6), (1.1, 1.26, 1.6), (0.35, 1.6, 1.6)], "marble", outward=(0, 0, 1))
    for s in (-1, 1):
        m.face([(0.35, 1.66, 1.66), (0.35, 1.66, 1.2), (0.35 + s * 0.84, 1.24, 1.2), (0.35 + s * 0.84, 1.24, 1.66)], "pantile", outward=(s, 1, 0))
    m.picture((0.35, 1.29, 1.606), FRONT, 0.24, 0.24, "gold", [(0.5 + 0.5 * cos(-a * tau / 12), 0.5 + 0.5 * sin(-a * tau / 12)) for a in range(12)])
    m.door(0.35, 0.17, 1.258, 0.62, 0.86)
    for i in range(3):
        m.box(0.35, 0.05, 1.68 + 0.09 * (2 - i), 1.7, 0.035 * (i + 1), 0.09, "marble", skip=())
    at = walls(0.35, -0.2, 3.1, 1.25)
    for side in "FB":
        openings(m, at, side, (-1.25, -0.9, 0.9, 1.25), 0.66, 0.32, 0.56)
    m.lathe(1.9, 0.15, -0.2, [(0.5, 0), (0.5, 1.1)], "plaster", CREAM, 12, 3)     # Apsis
    m.dome(1.9, 1.25, -0.2, 0.56, 0.36, "pantile", 1.0, 12, 3)
    for a in (-0.7, 0, 0.7):
        m.arched(1.9 + 0.492 * cos(a), 0.6, -0.2 + 0.492 * sin(a), 0.26, 0.46, "round", (sin(a), 0, -cos(a)))
    med_tower(m, -1.55, 0.35, 0.82, 3.1, OCHRE)
    m.hip(-1.55, 3.3, 0.35, 0.82, 0.82, 0.62, "pantile", 0.08)
    m.gold(-1.55, 3.9, 0.35, 0.05, 0.24)
    m.banner(-1.55, 1.1, 0.79, 0.34, 0.78)
    for s in (-1, 1):
        m.banner(0.35 + s * 0.52, 1.02, 1.27, 0.2, 0.62)
    cypress(m, 1.5, 1.25, 1.4, 0.15)
    cypress(m, 2.0, 1.25, 1.15, 0.15)
    m.flag(-2.0, 0.1, 1.45, 1.5, 0.42, 0.3)


def med_barracks(m):
    m.ground(4.7, 4.4)
    m.box(0, 0.05, -1.35, 3.6, 1.55, 1.2, "plaster", OCHRE)
    m.box(0, 0.05, -1.35, 3.66, 0.3, 1.26, "ashlar")
    m.gable(0, 1.6, -1.35, 3.6, 1.2, 0.48, "pantile", 0.14, wall="plaster", stripe=True, wall_tint=OCHRE)
    openings(m, walls(0, -1.35, 3.6, 1.2), "F", (-1.45, -0.87, -0.29, 0.29, 0.87, 1.45), 1.16, 0.3, 0.36)
    openings(m, walls(0, -1.35, 3.6, 1.2), "B", (-1.4, -0.7, 0, 0.7, 1.4), 0.9, 0.34, 0.5)
    arcade(m, 0, 0.07, -0.36, 3.3, 0.86, 6, OCHRE, 0.38)
    m.door(0, 0.07, -0.742, 0.5, 0.74)
    for s in (-1, 1):
        m.box(s * 2.05, 0.05, 0.3, 0.26, 0.85, 2.9, "ashlar", SAND)
        m.battlements(s * 2.05, 0.9, 0.3, 0.26, 2.9, sides="E" if s > 0 else "W", tint=SAND)
        m.box(s * 1.25, 0.05, 1.75, 1.4, 0.85, 0.26, "ashlar", SAND)
        m.battlements(s * 1.25, 0.9, 1.75, 1.4, 0.26, sides="S", tint=SAND)
        # quadratische Ecktuerme mit Zeltdach
        m.box(s * 1.95, 0.05, 1.68, 0.84, 1.5, 0.84, "ashlar", SAND, taper=0.05)
        m.box(s * 1.95, 1.52, 1.68, 0.86, 0.09, 0.86, "marble", skip=())
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(s * 1.95 + a * 0.33, 1.61, 1.68 + b * 0.33, 0.13, 0.4, 0.13, "ashlar", SAND)
        m.hip(s * 1.95, 2.08, 1.68, 0.8, 0.8, 0.42, "pantile", 0.1)
        m.flag(s * 1.95, 2.45, 1.68, 0.7, 0.42, 0.28)
        m.arched(s * 1.95, 0.72, 2.082, 0.3, 0.46)
        m.box(s * 0.6, 0.05, 1.75, 0.4, 1.3, 0.42, "ashlar", SAND)
        m.banner(s * 0.6, 1.24, 1.965, 0.26, 0.78)
        m.box(s * 0.38, 0.07, 2.08, 0.05, 0.88, 0.4, "planks", skip=())
    m.box(0, 0.98, 1.75, 0.9, 0.37, 0.38, "ashlar", SAND, skip=())
    m.gable(0, 1.35, 1.75, 1.6, 0.42, 0.24, "pantile", 0.08, 0.05, wall="ashlar", wall_tint=SAND)
    for x, z in ((1.3, 0.35), (1.62, 0.8)):
        target(m, x, z)
    from textured_buildings import dummy
    dummy(m, -1.3, 0.7)
    dummy(m, -0.85, 0.95)
    for i, x in enumerate((-1.75, -1.5)):
        pot(m, x, 0.15 + 0.1 * i, s=1.3, plant=False)
    m.crate(0.95, 0.15, 0.3)


def target(m, x, z):
    m.beam((x - 0.14, 0.05, z - 0.12), (x, 0.72, z), 0.045)
    m.beam((x + 0.14, 0.05, z - 0.12), (x, 0.72, z), 0.045)
    m.picture((x, 0.24, z + 0.05), FRONT, 0.44, 0.44, "target", [(0.5 + 0.46 * cos(-a * tau / 16), 0.5 + 0.46 * sin(-a * tau / 16)) for a in range(16)])


def med_capitol(m):
    m.ground(6.2, 5.8)
    m.box(0, 0.05, -0.3, 5.6, 0.3, 4.6, "marble", 0.95, taper=0.08)
    base = 0.33
    # Palast mit Bogengang ueber zwei Geschosse
    m.box(0.2, base, -1.2, 4.3, 2.0, 1.7, "plaster", ROSE)
    m.box(0.2, base + 0.98, -1.2, 4.38, 0.08, 1.78, "marble", skip=())
    m.hip(0.2, base + 2.1, -1.2, 4.3, 1.7, 0.72, "pantile", 0.2, 2.6)
    at = walls(0.2, -1.2, 4.3, 1.7)
    openings(m, at, "F", (-1.4, -0.85, 0.85, 1.4, 1.92), base + 1.24, 0.42, 0.64)
    for side in "EB":
        openings(m, at, side, (-0.5, 0, 0.5) if side == "E" else (-1.5, -0.75, 0, 0.75, 1.5), base + 1.24, 0.42, 0.64)
        openings(m, at, side, (-0.5, 0.5), base + 0.34, 0.36, 0.5)
    arcade(m, 0.95, base, 0.05, 2.9, 0.9, 5, CREAM, 0.42)
    # Mittelbau mit Kuppel
    m.box(0.2, base, -0.75, 1.3, 2.5, 1.5, "plaster", CREAM)
    m.box(0.2, base + 2.5, -0.62, 1.42, 0.1, 1.36, "marble", skip=())
    m.round(0.2, base + 2.6, -0.8, 0.62, 0.42, 0.62, "plaster", 16, CREAM)
    m.round(0.2, base + 3.0, -0.8, 0.7, 0.07, 0.7, "marble", 16, skip=())
    m.dome(0.2, base + 3.07, -0.8, 0.66, 0.72, "pantile", 1.05, 16, 4)
    m.gold(0.2, base + 3.76, -0.8, 0.07, 0.24)
    m.flag(0.2, base + 3.85, -0.8, 0.8, 0.6, 0.38)
    for i in range(8):
        a = (i + 0.5) * tau / 8
        m.arched(0.2 + 0.622 * cos(a), base + 2.63, -0.8 + 0.622 * sin(a), 0.26, 0.36, "round", (sin(a), 0, -cos(a)))
    m.arched(0.2, base + 1.3, 0.008, 0.66, 0.95)
    m.box(0.2, base + 1.2, 0.12, 0.92, 0.06, 0.3, "marble", skip=())
    for i in range(7):
        m.beam((-0.2 + 0.133 * i, base + 1.26, 0.24), (-0.2 + 0.133 * i, base + 1.42, 0.24), 0.04, 1.6, "marble")
    m.beam((-0.24, base + 1.44, 0.24), (0.64, base + 1.44, 0.24), 0.05, 1.0, "marble")
    m.door(0.2, base, 0.3, 0.68, 0.94)
    m.box(0.2, base, 0.1, 0.92, 1.12, 0.38, "plaster", CREAM)
    for s in (-1, 1):
        m.banner(0.2 + s * 0.5, base + 2.35, 0.012, 0.24, 1.05)
    med_tower(m, -1.95, -1.0, 1.0, 4.1, OCHRE, base)
    m.battlements(-1.95, base + 4.18, -1.0, 1.14, 1.14, tint=CREAM)
    m.box(-1.95, base + 4.15, -1.0, 0.6, 0.42, 0.6, "plaster", CREAM)
    m.hip(-1.95, base + 4.64, -1.0, 0.6, 0.6, 0.45, "pantile", 0.1)
    m.gold(-1.95, base + 5.06, -1.0, 0.05, 0.2)
    m.banner(-1.95, base + 1.42, -0.49, 0.5, 1.2)
    # Vorhof mit Mauer, Tor und Brunnen
    for s in (-1, 1):
        m.box(s * 2.5, base - 0.05, 0.85, 0.22, 0.65, 2.0, "plaster", OCHRE)
        m.beam((s * 2.5, base + 0.62, -0.15), (s * 2.5, base + 0.62, 1.85), 0.28, 1.0, "pantile", 0.08)
        m.box(s * 1.65, base - 0.05, 1.8, 1.6, 0.65, 0.22, "plaster", OCHRE)
        m.beam((s * 0.85, base + 0.62, 1.8), (s * 2.5, base + 0.62, 1.8), 0.28, 1.0, "pantile", 0.08)
        m.box(s * 0.68, base - 0.05, 1.8, 0.36, 1.15, 0.36, "ashlar", SAND)
        m.hip(s * 0.68, base + 1.17, 1.8, 0.36, 0.36, 0.22, "pantile", 0.06)
        m.flag(s * 0.68, base + 1.35, 1.8, 0.95, 0.48, 0.3)
        m.banner(s * 0.68, base + 1.0, 1.99, 0.24, 0.72)
        cypress(m, s * 2.1, 1.35, 1.35, base)
        cypress(m, s * 1.6, 1.35, 1.1, base)
        pot(m, s * 1.05, 2.25, 0.07, 1.4)
    for i in range(3):
        m.box(0, 0.05, 2.02 + 0.13 * (2 - i), 1.05, 0.1 * (i + 1), 0.14, "marble", skip=())
    m.lathe(0.1, base, 1.0, [(0.46, 0), (0.46, 0.18), (0.38, 0.18), (0.38, 0.1)], "marble", 1.0, 14, 3)
    m.round(0.1, base + 0.02, 1.0, 0.38, 0.1, 0.38, "metal", 14, (0.2, 0.55, 0.75))
    m.round(0.1, base, 1.0, 0.07, 0.42, 0.05, "marble", 8)
    m.lathe(0.1, base + 0.4, 1.0, [(0.05, 0), (0.2, 0.08), (0.17, 0.09), (0, 0.05)], "marble", 1.0, 10, 1)


# --- Zentralasien ---
def yurt(m, x, z, r, h, y=0.07, door=True, crown=True):
    m.lathe(x, y, z, [(r, 0), (r, h)], "felt", 1.0, 16, max(3, round(5 * r)), start=h + 0.03)
    m.lathe(x, y + h - 0.03, z, [(r * 1.09, 0), (r * 0.62, r * 0.4), (r * 0.24, r * 0.58)], "felt", (1.0, 0.9, 0.74), 16, 3, start=0.95)
    top = y + h - 0.03 + r * 0.58
    m.lathe(x, top - 0.01, z, [(r * 0.3, -0.05), (r * 0.27, 0.05), (0, 0.13)], "cloth", 1.0, 12, 4, player=crown)
    for i in range(8):                                       # Spannseile
        a = (i + 0.5) * tau / 8
        m.beam((x + r * 1.09 * cos(a), y + h, z + r * 1.09 * sin(a)), (x + r * 0.62 * cos(a), y + h + r * 0.4, z + r * 0.62 * sin(a)), 0.028, 0.8)
    if door:
        m.box(x, y, z + r * 0.92, r * 0.72, h * 0.95, r * 0.2, "beam", (1.0, 0.45, 0.25))
        m.picture((x, y + 0.01, z + r * 1.02 + 0.006), FRONT, r * 0.62, h * 0.88, "yurt_door", crop=(0.06, 0.06, 0.94, 0.94))


def pole_banner(m, x, z, h, y=0.05):
    """Feldzeichen mit Rossschweifen und Tuch in Spielerfarbe."""
    m.beam((x, y, z), (x, y + h, z), 0.04)
    m.beam((x - 0.17, y + h - 0.12, z), (x + 0.17, y + h - 0.12, z), 0.035)
    m.gold(x, y + h - 0.02, z, 0.045, 0.16)
    for s in (-1, 0, 1):
        m.lathe(x + s * 0.13, y + h - 0.4, z + 0.03, [(0.0, 0), (0.05, 0.08), (0.025, 0.28)], "cloth", 1.0, 6, 1, player=True)


def iwan(m, x, y, z, w, h, deep=0.3, part="moorish"):
    """Hohes Tor mit Fliesenrahmen."""
    m.box(x, y, z, w, h, deep, "mosaic")
    m.box(x, y + h, z, w * 1.05, 0.08, deep * 1.15, "plaster", SAND, skip=())
    m.box(x, y, z + deep / 2, w * 0.82, h * 0.88, 0.02, "plaster", SAND)
    m.picture((x, y, z + deep / 2 + 0.018), FRONT, w * 0.74, h * 0.82, part, crop=(0.02, 0.02, 0.98, 1))


def minaret(m, x, z, h, r=0.2, y=0.05):
    m.lathe(x, y, z, [(r * 1.3, 0), (r * 1.2, 0.3), (r, 0.34), (r * 0.82, h * 0.78)], "brick", (1.0, 0.95, 0.62), 10, 2)
    m.lathe(x, y + h * 0.42, z, [(r * 0.97, 0), (r * 0.93, h * 0.14)], "mosaic", 1.0, 10, 2)
    m.lathe(x, y + h * 0.78, z, [(r * 0.82, 0), (r * 1.35, 0.12), (r * 1.35, 0.2), (0, 0.2)], "plaster", SAND, 10, 2)
    m.lathe(x, y + h * 0.78 + 0.2, z, [(r * 0.66, 0), (r * 0.66, h * 0.12)], "plaster", SAND, 10, 2)
    m.dome(x, y + h * 0.9 + 0.2, z, r * 0.8, r * 1.7, "glaze", TURQUOISE, 10, 2, True)
    m.gold(x, y + h * 0.9 + 0.18 + r * 1.7, z, 0.04, 0.2)


def steppe_house(m):
    m.box(0, 0, 0, 3.1, 0.07, 2.9, "paving", SAND, taper=0.05)
    # Lehmhaus hinten, davor die Wohnjurte
    m.box(0.55, 0.05, -0.72, 1.8, 1.05, 1.15, "plaster", CLAY, taper=0.05)
    for s, a, b, w, d in ((0, 0.55, -0.2, 1.74, 0.09), (0, 0.55, -1.24, 1.74, 0.09), (1, -0.3, -0.72, 0.09, 1.1), (1, 1.4, -0.72, 0.09, 1.1)):
        m.box(a, 1.08, b, w, 0.13, d, "plaster", CLAY)
    for i in range(6):
        m.beam((-0.15 + 0.28 * i, 0.98, -0.05), (-0.15 + 0.28 * i, 0.98, -0.3), 0.06)
    m.picture((1.05, 0.07, -0.14), FRONT, 0.5, 0.78, "plank_door", crop=(.08, .08, .92, 1), tint=1.05)
    m.picture((0.5, 0.45, -0.145), FRONT, 0.34, 0.34, "cabin", crop=(.1, .1, .9, .9))
    m.dome(0.95, 1.08, -0.75, 0.42, 0.4, "plaster", CLAY, 12, 2)
    m.box(0.1, 1.05, -0.95, 0.36, 0.62, 0.36, "plaster", CLAY)                  # Windfang
    m.picture((0.1, 1.27, -0.765), FRONT, 0.28, 0.32, "dark")
    m.box(0.1, 1.67, -0.95, 0.44, 0.06, 0.44, "plaster", CLAY, skip=())
    yurt(m, -0.6, 0.42, 0.78, 0.68)
    for side in (1, -1):                                     # Sonnensegel
        m.face([(0.42, 1.0, -0.12), (1.42, 1.0, -0.12), (1.36, 0.82, 0.62), (0.5, 0.82, 0.62)], "cloth", player=True, outward=(0, side, 0))
    for x in (0.5, 1.36):
        m.beam((x, 0.05, 0.6), (x, 0.84, 0.6), 0.045)
    pot(m, 0.65, 0.35, plant=False, s=1.3)
    pot(m, 0.95, 0.42, plant=False, s=1.1)
    for i in range(3):                                       # Teppich ueber der Stange
        m.beam((0.55 + 0.38 * i, 0.05, 1.15), (0.55 + 0.38 * i, 0.55, 1.15), 0.04)
    m.beam((0.5, 0.56, 1.15), (1.36, 0.56, 1.15), 0.04)
    for z in (1, -1):
        m.picture((0.93, 0.18, 1.15 + 0.03 * z), FRONT if z > 0 else BACK, 0.6, 0.4, "yurt_door")
    pole_banner(m, -1.38, 1.22, 1.5)


def steppe_temple(m):
    m.box(0, 0, 0, 4.6, 0.09, 3.7, "paving", SAND, taper=0.05)
    m.box(0, 0.07, -0.3, 3.7, 0.12, 2.5, "ashlar", SAND, taper=0.03)
    y = 0.17
    m.box(0, y, -0.4, 3.3, 1.3, 1.8, "brick", (1.0, 0.95, 0.62))
    m.box(0, y + 1.3, -0.4, 3.38, 0.16, 1.88, "mosaic", skip=())
    m.box(0, y + 1.45, -0.4, 3.2, 0.02, 1.7, "plaster", SAND)
    at = walls(0, -0.4, 3.3, 1.8)
    openings(m, at, "F", (-1.32, -0.86, 0.86, 1.32), y + 0.14, 0.42, 0.92, "moorish", crop=(0.04, 0.04, 0.96, 1))
    for side in "EWB":
        openings(m, at, side, (-0.5, 0.5), y + 0.2, 0.5, 0.9, "moorish", crop=(0.04, 0.04, 0.96, 1))
    iwan(m, 0, y, 0.55, 1.25, 1.95, 0.5)
    m.lathe(0, y + 1.44, -0.5, [(0.7, 0), (0.7, 0.5)], "mosaic", 1.0, 18, 5)
    m.lathe(0, y + 1.94, -0.5, [(0.77, 0), (0.77, 0.07), (0.6, 0.07)], "plaster", SAND, 18, 4)
    m.dome(0, y + 2.0, -0.5, 0.74, 1.3, "glaze", TURQUOISE, 18, 4, True)
    m.gold(0, y + 3.24, -0.5, 0.07, 0.36)
    for s in (-1, 1):
        m.lathe(s * 1.15, y + 1.44, -0.5, [(0.33, 0), (0.33, 0.22)], "mosaic", 1.0, 12, 2)
        m.dome(s * 1.15, y + 1.66, -0.5, 0.35, 0.56, "glaze", TURQUOISE, 12, 3, True)
        m.gold(s * 1.15, y + 2.18, -0.5, 0.04, 0.2)
        minaret(m, s * 1.95, 0.75, 3.5)
        m.banner(s * 0.74, y + 1.25, 0.52, 0.2, 0.8)
        pole_banner(m, s * 0.95, 1.5, 1.35)
    for i in range(3):
        m.box(0, 0.05, 1.0 + 0.1 * (2 - i), 1.4, 0.045 * (i + 1), 0.11, "ashlar", SAND, skip=())
    m.box(0, 0.08, 1.45, 1.1, 0.06, 0.5, "mosaic")            # Wasserbecken
    m.box(0, 0.08, 1.45, 0.92, 0.065, 0.34, "metal", (0.2, 0.55, 0.75))


def mud_tower(m, x, z, r, h, y=0.05, tint=CLAY, count=7):
    m.lathe(x, y, z, [(r * 1.18, 0), (r, h)], "plaster", tint, 12, 3)
    m.round(x, y + h - 0.05, z, r * 1.06, 0.12, r * 1.06, "plaster", 12, tint, skip=(), top="paving")
    for i in range(count):
        a = i * tau / count
        m.lathe(x + r * 0.95 * cos(a), y + h + 0.06, z + r * 0.95 * sin(a), [(0.1, 0), (0.09, 0.1), (0, 0.2)], "plaster", tint, 6, 1)
    for i in range(7):                                       # vorstehende Balkenkoepfe
        a = (i + 0.5) * tau / 7
        k = r * 1.03
        m.beam((x + k * 0.9 * cos(a), y + h * 0.72, z + k * 0.9 * sin(a)), (x + (k + 0.12) * cos(a), y + h * 0.72, z + (k + 0.12) * sin(a)), 0.05)


def mud_wall(m, x, z, w, d, h, y=0.05, tint=CLAY):
    m.box(x, y, z, w, h, d, "plaster", tint, taper=0.03)
    n = max(2, round(max(w, d) / 0.27))
    for i in range(n):
        k = -0.5 + (i + 0.5) / n
        m.lathe(x + (k * w if w > d else 0), y + h - 0.02, z + (k * d if d >= w else 0), [(0.09, 0), (0.085, 0.08), (0, 0.17)], "plaster", tint, 6, 1)


def steppe_barracks(m):
    m.box(0, 0, 0, 4.7, 0.07, 4.4, "paving", SAND, taper=0.05)
    mud_wall(m, 0, -1.95, 3.9, 0.28, 0.95)
    for s in (-1, 1):
        mud_wall(m, s * 2.0, -0.15, 0.28, 3.5, 0.95)
        mud_wall(m, s * 1.3, 1.7, 1.2, 0.28, 0.95)
        mud_tower(m, s * 1.95, 1.68, 0.4, 1.55)
        mud_tower(m, s * 1.95, -1.92, 0.4, 1.35)
        m.flag(s * 1.95, 1.6, 1.68, 1.0, 0.46, 0.3)
        m.box(s * 0.62, 0.05, 1.7, 0.34, 1.35, 0.46, "plaster", CLAY)
        m.banner(s * 0.62, 1.26, 1.935, 0.24, 0.74)
        pole_banner(m, s * 1.1, 2.05, 1.25)
    m.box(0, 1.05, 1.7, 1.58, 0.42, 0.46, "mosaic", skip=())
    m.box(0, 1.47, 1.7, 1.64, 0.07, 0.52, "plaster", SAND, skip=())
    m.beam((-0.45, 1.02, 1.92), (0.45, 1.02, 1.92), 0.08)
    # Heerlager im Hof
    yurt(m, 0.0, -0.95, 0.78, 0.66)
    yurt(m, -1.22, -0.9, 0.44, 0.5)
    yurt(m, 1.22, -0.9, 0.44, 0.5)
    target(m, 1.35, 0.35)
    target(m, 1.62, 0.8)
    m.beam((-1.6, 0.42, 0.55), (-0.8, 0.42, 0.55), 0.05)     # Speere und Schilde
    for x in (-1.58, -0.82):
        m.beam((x, 0.05, 0.55), (x, 0.5, 0.55), 0.055)
    for i in range(5):
        x = -1.5 + 0.15 * i
        m.beam((x, 0.06, 0.66), (x, 0.98, 0.48), 0.026, 1.3)
        m.gold(x, 0.96, 0.48, 0.03, 0.13, "dark")
    for x in (-1.4, -1.02):
        m.face([(x + 0.13 * cos(-a * tau / 10), 0.2 + 0.13 * sin(-a * tau / 10), 0.7) for a in range(10)], "cloth", player=True, outward=(0, 0, 1))
        m.gold(x, 0.17, 0.71, 0.035, 0.07)
    m.crate(-0.55, 0.95, 0.26)


def steppe_capitol(m):
    m.box(0, 0, 0, 6.2, 0.07, 5.8, "paving", SAND, taper=0.05)
    m.box(0, 0.05, -0.4, 5.3, 0.36, 4.4, "ashlar", SAND, taper=0.14)
    y = 0.4
    brick = (1.0, 0.95, 0.62)
    m.box(0, y, -1.15, 3.7, 1.75, 1.8, "brick", brick)
    m.box(0, y + 1.75, -1.15, 3.8, 0.18, 1.9, "mosaic", skip=())
    m.box(0, y + 1.92, -1.15, 3.6, 0.02, 1.7, "plaster", SAND)
    at = walls(0, -1.15, 3.7, 1.8)
    for side, offs in (("F", (-1.42, -0.95, 0.95, 1.42)), ("E", (-0.5, 0, 0.5)), ("W", (-0.5, 0, 0.5)), ("B", (-1.2, -0.4, 0.4, 1.2))):
        openings(m, at, side, offs, y + 0.05, 0.42, 0.8, "moorish", crop=(0.04, 0.04, 0.96, 1))
        openings(m, at, side, offs, y + 1.0, 0.38, 0.6)
    iwan(m, 0, y, -0.1, 1.6, 2.55, 0.6)
    for s in (-1, 1):
        minaret(m, s * 0.95, 0.05, 3.3, 0.15, y)
    m.lathe(0, y + 1.9, -1.2, [(0.92, 0), (0.92, 0.75)], "mosaic", 1.0, 20, 6)
    m.lathe(0, y + 2.65, -1.2, [(1.02, 0), (1.02, 0.09), (0.8, 0.09)], "plaster", SAND, 20, 6)
    m.dome(0, y + 2.72, -1.2, 0.98, 1.75, "glaze", TURQUOISE, 20, 6, True)
    m.gold(0, y + 4.4, -1.2, 0.09, 0.4)
    m.flag(0, y + 4.6, -1.2, 0.85, 0.62, 0.38)
    for s in (-1, 1):
        m.lathe(s * 1.4, y + 1.92, -1.2, [(0.4, 0), (0.4, 0.28)], "mosaic", 1.0, 12, 3)
        m.dome(s * 1.4, y + 2.2, -1.2, 0.42, 0.7, "glaze", GOLDEN, 12, 3, True)
        m.gold(s * 1.4, y + 2.86, -1.2, 0.05, 0.22)
        m.banner(s * 0.66, y + 2.3, 0.22, 0.24, 1.25)
        # Mauerring mit Rundtuermen
        mud_wall(m, s * 2.3, -0.4, 0.3, 3.7, 1.0, y, SAND)
        mud_wall(m, s * 1.5, 1.55, 1.5, 0.3, 1.0, y, SAND)
        for z in (-2.3, 1.55):
            mud_tower(m, s * 2.3, z, 0.46, 2.0, 0.1, SAND, 8)
            m.dome(s * 2.3, 2.15, z, 0.3, 0.5, "glaze", TURQUOISE, 12, 2, True)
            m.flag(s * 2.3, 2.55, z, 0.8, 0.46, 0.3)
        m.lathe(s * 2.3, 1.05, 1.55, [(0.53, 0), (0.515, 0.32)], "mosaic", 1.0, 12, 3)
        m.box(s * 0.66, y - 0.3, 1.55, 0.42, 1.75, 0.56, "brick", brick)
        m.box(s * 0.66, y + 1.45, 1.55, 0.48, 0.1, 0.62, "mosaic", skip=())
        m.banner(s * 0.66, y + 1.32, 1.84, 0.28, 0.95)
        pole_banner(m, s * 0.75, 2.45, 1.7)
    mud_wall(m, 0, -2.35, 4.2, 0.3, 1.0, y, SAND)
    m.box(0, y + 1.05, 1.55, 0.94, 0.45, 0.5, "mosaic", skip=())
    m.box(0, y + 1.49, 1.55, 0.88, 0.07, 0.56, "plaster", SAND)
    for i in range(3):
        m.box(0, 0.05, 1.86 + 0.14 * (2 - i), 0.95, 0.12 * (i + 1), 0.15, "ashlar", SAND, skip=())
    m.box(0, y, 0.85, 1.0, 0.09, 0.62, "mosaic")
    m.box(0, y, 0.85, 0.82, 0.095, 0.44, "metal", (0.2, 0.55, 0.75))


# --- Ostasien ---
def timber(m, x, y, z, w, h, d, bays, tint=RED, sides="FBEW", parts="pdp", wall=1.0):
    """Holzhalle: helle Felder zwischen roten Pfosten; parts: Papierfenster (p), Tor (d) oder Wand (w) je Feld."""
    m.box(x, y, z, w, h, d, "plaster", wall)
    t = 0.085
    for side, long in (("F", w), ("B", w), ("E", d), ("W", d)):
        if side not in sides:
            continue
        at, n = walls(x, z, w, d), bays if side in "FB" else max(1, round(bays * d / w))
        for b in (0.04, h - 0.05, h - 0.2):
            m.beam(at(side, -long / 2, y + b, 0.02), at(side, long / 2, y + b, 0.02), 0.07 if b < h - 0.1 else 0.09, tint)
        for i in range(n + 1):
            p = at(side, -long / 2 + long * i / n, y, 0.02)
            m.beam(p, (p[0], y + h, p[2]), t, tint)
        for i in range(n):
            kind = parts[min(i, n - 1 - i) % len(parts)] if side == "F" else "p" if side != "B" or i % 2 else "w"
            if side == "F" and n % 2 and i == n // 2 and "d" in parts:
                kind = "d"
            off = -long / 2 + long * (i + 0.5) / n
            if kind == "d":
                m.picture(at(side, off, y + 0.04, 0.012), SIDE[side], long / n * 0.96, h - 0.24, "red_door", crop=(.05, .06, .95, 1))
            elif kind == "p":
                m.picture(at(side, off, y + h * 0.26, 0.012), SIDE[side], long / n * 0.9, h * 0.74 - 0.24, "paper", crop=(.05, .05, .95, .95))


def lantern(m, x, y, z, s=1.0):
    """Laterne in Spielerfarbe."""
    m.beam((x, y + 0.2 * s, z), (x, y + 0.3 * s, z), 0.02)
    m.lathe(x, y, z, [(0.045 * s, 0), (0.095 * s, 0.05 * s), (0.095 * s, 0.13 * s), (0.045 * s, 0.18 * s)], "cloth", 1.0, 8, 2, player=True)
    m.gold(x, y - 0.07 * s, z, 0.02 * s, 0.07 * s)


def plum_tree(m, x, z, y=0.05, s=1.0, tint=(1.0, 0.34, 0.42)):
    m.beam((x, y, z), (x + 0.05 * s, y + 0.55 * s, z), 0.09 * s)
    for a, b, c, r in ((0.0, 0.62, 0.0, 0.26), (0.2, 0.76, 0.06, 0.2), (-0.15, 0.8, -0.05, 0.19)):
        m.lathe(x + a * s, y + (b - r * 0.6) * s, z + c * s, [(0.05 * s, 0), (r * s, r * 0.5 * s), (r * 0.8 * s, r * 1.2 * s), (0, r * 1.6 * s)], "plaster", tint, 8, 2)


def garden_wall(m, x, z, w, d, h=0.5, y=0.05, tint=GREY):
    m.box(x, y, z, w, h, d, "plaster", 1.0)
    along = w > d
    a = (x - w / 2, y + h + 0.03, z) if along else (x, y + h + 0.03, z - d / 2)
    b = (x + w / 2, y + h + 0.03, z) if along else (x, y + h + 0.03, z + d / 2)
    m.gable_cap(a, b, 0.17, 0.11, tint)


def gable_cap(self, a, b, half, high, tint):
    """Kleines Ziegeldach auf einer Mauer."""
    side = (0, 0, half) if abs(a[2] - b[2]) < 1e-6 else (half, 0, 0)
    for s in (-1, 1):
        low = lambda p: (p[0] + s * side[0], p[1], p[2] + s * side[2])
        top = lambda p: (p[0], p[1] + high, p[2])
        self.face([low(a), low(b), top(b), top(a)], "glaze", tint, outward=(s * side[0], 0.1, s * side[2]))
    for p, way in ((a, -1), (b, 1)):
        self.face([(p[0] - side[0], p[1], p[2] - side[2]), (p[0] + side[0], p[1], p[2] + side[2]), (p[0], p[1] + high, p[2])], "beam", outward=(way * (side[2] > 0), 0, way * (side[0] > 0)))


def steps(m, x, y, z, w, count, tint=1.0, cell="marble", rise=0.08):
    for i in range(count):
        m.box(x, 0.05, z + 0.11 * (count - 1 - i), w, y - 0.05 - rise * (count - 1 - i), 0.12, cell, tint, skip=())


def east_house(m):
    m.ground(3.1, 2.9)
    m.box(-0.1, 0.05, -0.45, 2.3, 0.2, 1.75, "ashlar", 0.95)
    timber(m, -0.1, 0.25, -0.55, 1.9, 0.95, 1.25, 3)
    for i in range(4):                                       # Vordach auf Pfosten
        x = -1.05 + 0.633 * i
        m.beam((x, 0.25, 0.33), (x, 1.2, 0.33), 0.075, RED)
    m.beam((-1.1, 1.17, 0.33), (0.9, 1.17, 0.33), 0.08, RED)
    m.swept_roof(-0.1, 1.2, -0.45, 1.9, 1.6, 0.78, tint=GREY, eave=0.28, ridge=1.15, lift=0.18)
    lantern(m, -0.74, 0.86, 0.36, 1.3)
    lantern(m, 0.54, 0.86, 0.36, 1.3)
    m.banner(-0.1, 1.14, 0.36, 0.42, 0.24)
    steps(m, -0.1, 0.25, 0.5, 0.7, 2, 0.95, "ashlar", 0.1)
    for s in (-1, 1):                                        # Hofmauer mit Tor
        garden_wall(m, s * 0.95, 1.3, 1.0, 0.12)
        garden_wall(m, s * 1.4, 0.75, 0.12, 1.1)
        m.box(s * 0.4, 0.05, 1.3, 0.12, 0.95, 0.12, "beam", RED)
        m.banner(s * 0.86, 0.6, 1.37, 0.3, 0.46)
        lantern(m, s * 0.24, 0.62, 1.42, 1.3)
    m.swept_roof(0, 0.98, 1.3, 0.92, 0.2, 0.26, tint=GREY, eave=0.14, ridge=0.6, lift=0.08, rows=2, cols=4)
    plum_tree(m, 1.02, 0.8, s=1.2)
    pot(m, -1.12, 0.95, s=1.4, plant=False)
    m.flag(1.42, 0.05, 1.3, 1.6, 0.4, 0.3)


def east_temple(m):
    m.ground(4.6, 3.7)
    m.box(0, 0.05, -0.3, 3.3, 0.3, 2.7, "marble", 0.95, taper=0.05)
    m.box(-0.35, 0.33, -0.4, 2.3, 0.14, 2.1, "marble")
    x, z, y = -0.35, -0.4, 0.47
    # Pagode mit vier Geschossen
    for k, (w, h) in enumerate(((1.5, 0.82), (1.2, 0.6), (0.95, 0.54), (0.72, 0.5))):
        timber(m, x, y, z, w, h, w, 3 if k < 2 else 1, parts="pdp" if k in (0,) else "p")
        last = k == 3
        m.swept_roof(x, y + h, z, w, w, 0.8 if last else 0.62, tint=JADE, eave=0.38 - 0.04 * k, lift=0.22, rows=4 if last else 3, open_top=0.0 if last else 0.38)
        for s in (-1, 1):
            lantern(m, x + s * (w / 2 + 0.2), y + h - 0.26, z + w / 2 + 0.2, 1.05 - 0.1 * k)
        y += h + (0.24 if not last else 0.78)
    m.beam((x, y - 0.06, z), (x, y + 0.62, z), 0.05, 1.0, "metal")
    for i in range(4):
        m.round(x, y + 0.06 + 0.12 * i, z, 0.13 - 0.022 * i, 0.04, 0.13 - 0.022 * i, "metal", 9, (1.0, 0.65, 0.12), skip=())
    m.gold(x, y + 0.56, z, 0.06, 0.24)
    steps(m, x, 0.47, 0.76, 0.8, 4)
    # Ehrentor vorn, Glockenpavillon rechts
    for s in (-1, 1):
        m.beam((x + s * 0.62, 0.05, 1.55), (x + s * 0.62, 1.22, 1.55), 0.12, RED)
        m.box(x + s * 0.62, 0.05, 1.55, 0.24, 0.16, 0.24, "marble")
        m.banner(x + s * 0.62, 0.92, 1.61, 0.2, 0.56)
    m.beam((x - 0.8, 1.02, 1.55), (x + 0.8, 1.02, 1.55), 0.1, RED)
    m.beam((x - 0.72, 1.2, 1.55), (x + 0.72, 1.2, 1.55), 0.08, RED)
    m.swept_roof(x, 1.26, 1.55, 1.5, 0.18, 0.28, tint=JADE, eave=0.16, ridge=1.1, lift=0.1, rows=2, cols=4)
    px, pz = 1.6, -0.45
    m.box(px, 0.05, pz, 1.05, 0.3, 1.05, "marble")
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((px + a * 0.4, 0.35, pz + b * 0.4), (px + a * 0.4, 1.2, pz + b * 0.4), 0.085, RED)
    m.box(px, 1.12, pz, 0.92, 0.09, 0.92, "beam", RED, skip=())
    m.swept_roof(px, 1.22, pz, 0.88, 0.88, 0.6, tint=JADE, eave=0.24, lift=0.16)
    m.gold(px, 1.8, pz, 0.06, 0.24)
    m.lathe(px, 0.62, pz, [(0.21, 0), (0.17, 0.12), (0.15, 0.32), (0.05, 0.42)], "metal", (0.75, 0.45, 0.14), 10, 2)
    m.beam((px, 1.0, pz), (px, 1.14, pz), 0.03)
    plum_tree(m, 1.75, 1.1, s=1.3)
    plum_tree(m, -1.9, 0.95, s=1.1)
    m.lathe(0.75, 0.35, 0.6, [(0.09, 0), (0.17, 0.12), (0.15, 0.2), (0.0, 0.2)], "metal", (0.75, 0.45, 0.14), 9, 1)


def east_barracks(m):
    m.ground(4.7, 4.4)
    m.box(0, 0.05, -1.3, 3.7, 0.2, 1.55, "ashlar", 0.95)
    timber(m, 0, 0.25, -1.35, 3.3, 0.95, 1.15, 7, parts="pwpd")
    m.swept_roof(0, 1.2, -1.35, 3.3, 1.15, 0.85, tint=GREY, eave=0.3, ridge=2.5, lift=0.2, cols=8)
    for s in (-1, 1):
        m.banner(s * 1.15, 1.16, -0.62, 0.3, 0.72)
        garden_wall(m, s * 2.05, 0.15, 0.24, 3.4, 0.85)
        garden_wall(m, s * 1.45, 1.75, 1.2, 0.24, 0.85)
        # offene Wachtuerme
        tx, tz = s * 1.95, 1.7
        m.box(tx, 0.05, tz, 0.84, 1.35, 0.84, "ashlar", 1.0, taper=0.07)
        m.box(tx, 1.38, tz, 0.9, 0.09, 0.9, "beam", RED, skip=())
        for a in (-1, 1):
            for b in (-1, 1):
                m.beam((tx + a * 0.35, 1.45, tz + b * 0.35), (tx + a * 0.35, 2.02, tz + b * 0.35), 0.07, RED)
            m.beam((tx - 0.38, 1.66, tz + a * 0.36), (tx + 0.38, 1.66, tz + a * 0.36), 0.05, RED)
            m.beam((tx + a * 0.36, 1.66, tz - 0.38), (tx + a * 0.36, 1.66, tz + 0.38), 0.05, RED)
        m.swept_roof(tx, 2.02, tz, 0.72, 0.72, 0.5, tint=GREY, eave=0.24, lift=0.14)
        m.flag(tx, 2.45, tz, 0.75, 0.44, 0.3)
        m.banner(tx, 1.3, tz + 0.37, 0.32, 0.8)
        lantern(m, s * 0.55, 0.95, 2.08, 1.4)
    # Torhaus
    for s in (-1, 1):
        m.box(s * 0.66, 0.05, 1.72, 0.44, 1.1, 0.6, "ashlar")
        m.box(s * 0.4, 0.07, 2.06, 0.05, 0.9, 0.4, "planks", (1.0, 0.3, 0.2), skip=())
    m.box(0, 1.1, 1.72, 1.76, 0.12, 0.7, "beam", RED, skip=())
    timber(m, 0, 1.22, 1.72, 1.5, 0.46, 0.5, 5, parts="p")
    m.swept_roof(0, 1.68, 1.72, 1.5, 0.5, 0.46, tint=GREY, eave=0.26, ridge=1.1, lift=0.16)
    m.banner(0, 1.66, 2.02, 0.5, 0.5)
    from textured_buildings import dummy
    dummy(m, -1.35, 0.55)
    dummy(m, -0.9, 0.8)
    target(m, 1.3, 0.35)
    target(m, 1.62, 0.8)
    m.beam((-0.5, 0.42, -0.2), (0.5, 0.42, -0.2), 0.05, RED)  # Waffenstaender
    for a in (-0.48, 0.48):
        m.beam((a, 0.05, -0.2), (a, 0.5, -0.2), 0.055, RED)
    for i in range(6):
        a = -0.4 + 0.16 * i
        m.beam((a, 0.06, -0.1), (a, 1.0, -0.26), 0.026, 1.3)
        m.gold(a, 0.98, -0.26, 0.035, 0.18, "dark")


def east_capitol(m):
    m.ground(6.2, 5.8)
    m.box(0, 0.05, -0.75, 5.2, 0.34, 3.6, "marble", 0.95, taper=0.05)
    m.box(0, 0.38, -0.95, 4.0, 0.3, 2.7, "marble", taper=0.04)
    y = 0.68
    for level, w, d, zc in ((0.39, 5.05, 3.45, -0.75), (0.68, 3.85, 2.55, -0.95)):   # Gelaender
        for s in (-1, 1):
            m.beam((s * w / 2, level + 0.2, zc - d / 2), (s * w / 2, level + 0.2, zc + d / 2), 0.05, 1.0, "marble")
            m.beam((s * 0.6, level + 0.2, zc + d / 2), (s * w / 2, level + 0.2, zc + d / 2), 0.05, 1.0, "marble")
            for i in range(5):
                k = 0.6 + (w / 2 - 0.6) * i / 4
                m.box(s * k, level, zc + d / 2, 0.08, 0.28, 0.08, "marble")
                m.box(s * w / 2, level, zc + d / 2 - d * i / 5, 0.08, 0.28, 0.08, "marble")
    # Thronhalle mit zwei Daechern
    timber(m, 0, y, -1.05, 3.0, 1.0, 1.7, 7, parts="ppdd")
    for i in range(8):
        a = -1.6 + 3.2 * i / 7
        m.beam((a, y, 0.12), (a, y + 1.0, 0.12), 0.1, RED)
    m.swept_roof(0, y + 1.0, -1.0, 3.2, 2.1, 1.0, tint=GOLDEN, eave=0.36, ridge=1.5, lift=0.26, rows=3, cols=10, open_top=0.42)
    timber(m, 0, y + 1.36, -1.0, 2.55, 0.62, 1.35, 7, parts="p")
    m.swept_roof(0, y + 1.98, -1.0, 2.55, 1.35, 1.0, tint=GOLDEN, eave=0.4, ridge=1.9, lift=0.28, cols=10)
    m.gold(0, y + 2.98, -1.0, 0.12, 0.36)
    m.banner(0, y + 1.96, -0.26, 0.62, 0.52)
    for s in (-1, 1):
        for a in (0.8, 1.35):
            m.banner(s * a, y + 0.95, 0.19, 0.24, 0.7)
        lantern(m, s * 0.46, y + 0.62, 0.2, 1.5)
    steps(m, 0, 0.38, 1.05, 1.1, 4)
    for i in range(4):
        m.box(0, 0.38, 0.4 + 0.11 * (3 - i), 1.1, 0.075 * (i + 1), 0.12, "marble", skip=())
    # Seitenpavillons
    for s in (-1, 1):
        px, pz = s * 2.35, 0.2
        m.box(px, 0.05, pz, 1.15, 0.45, 1.15, "marble")
        timber(m, px, 0.5, pz, 0.85, 0.75, 0.85, 3, parts="pd")
        m.swept_roof(px, 1.25, pz, 0.85, 0.85, 0.5, tint=GOLDEN, eave=0.26, lift=0.16, rows=3, open_top=0.4)
        timber(m, px, 1.45, pz, 0.6, 0.42, 0.6, 2, parts="p")
        m.swept_roof(px, 1.87, pz, 0.6, 0.6, 0.55, tint=GOLDEN, eave=0.26, lift=0.16)
        m.gold(px, 2.4, pz, 0.06, 0.24)
        m.flag(s * 2.9, 0.05, 2.55, 1.9, 0.55, 0.36)
        # Aussenmauer und Tor
        garden_wall(m, s * 1.85, 2.4, 1.9, 0.26, 0.75, tint=GOLDEN)
        garden_wall(m, s * 2.8, 1.65, 0.26, 1.7, 0.75, tint=GOLDEN)
        m.box(s * 0.7, 0.05, 2.35, 0.46, 1.05, 0.6, "plaster", RED)
        plum_tree(m, s * 1.6, 1.75, s=1.2)
        m.lathe(s * 0.85, 0.05, 1.55, [(0.13, 0), (0.2, 0.14), (0.18, 0.26), (0.0, 0.26)], "metal", (0.75, 0.45, 0.14), 9, 1)
    m.box(0, 1.02, 2.35, 1.86, 0.12, 0.7, "beam", RED, skip=())
    timber(m, 0, 1.14, 2.35, 1.55, 0.42, 0.48, 5, parts="p")
    m.swept_roof(0, 1.56, 2.35, 1.55, 0.48, 0.5, tint=GOLDEN, eave=0.26, ridge=1.15, lift=0.16)
    m.banner(0, 1.54, 2.64, 0.5, 0.46)


# --- Nordamerika ---
def log_box(m, x, y, z, w, h, d, tint=LOG, base=True):
    """Blockbau mit ueberstehenden Balkenenden an den Ecken."""
    if base:
        m.box(x, y, z, w * 1.02, 0.14, d * 1.02, "rubble")
        y, h = y + 0.13, h - 0.13
    m.box(x, y, z, w, h, d, "logs", tint)
    n = max(3, round(h / 0.19))
    k = h / n
    for i in range(n):
        for a in (-1, 1):
            for b in (-1, 1):
                if i % 2:
                    m.beam((x + a * (w / 2 - 0.05), y + k * (i + 0.5), z + b * (d / 2 - 0.03)), (x + a * (w / 2 + 0.1), y + k * (i + 0.5), z + b * (d / 2 - 0.03)), k * 0.85, 1.25)
                else:
                    m.beam((x + a * (w / 2 - 0.03), y + k * (i + 0.5), z + b * (d / 2 - 0.05)), (x + a * (w / 2 - 0.03), y + k * (i + 0.5), z + b * (d / 2 + 0.1)), k * 0.85, 1.25)


def stone_chimney(m, x, z, h, w=0.44):
    m.box(x, 0.05, z, w, h * 0.55, w * 1.1, "rubble", taper=0.02)
    m.box(x, 0.05 + h * 0.55, z, w * 0.72, h * 0.45, w * 0.76, "rubble")
    m.box(x, 0.05 + h, z, w * 0.84, 0.07, w * 0.9, "ashlar", skip=())
    m.picture((x, 0.121 + h, z), FRONT, w * 0.4, w * 0.4, "dark", up=(0, 0, -1))


def shutters(m, at, side, offs, y, w=0.4, h=0.42):
    """Fenster mit Laeden in Spielerfarbe."""
    for off in offs:
        m.picture(at(side, off, y, 0.02), SIDE[side], w, h, "cabin", crop=(.1, .1, .9, .9))
        n = {"F": (0, 0, 1), "B": (0, 0, -1), "E": (1, 0, 0), "W": (-1, 0, 0)}[side]
        for s in (-1, 1):
            a, b = at(side, off + s * w * 0.52, y, 0.024), at(side, off + s * w * 0.8, y, 0.024)
            m.face([a, b, (b[0], y + h, b[2]), (a[0], y + h, a[2])], "cloth", player=True, outward=n)


def palisade(m, x1, z1, x2, z2, h=0.95, y=0.03):
    n = max(2, round(hypot(x2 - x1, z2 - z1) / 0.17))
    for i in range(n):
        t = (i + 0.5) / n
        x, z = x1 + (x2 - x1) * t, z1 + (z2 - z1) * t
        k = h * (0.95 + 0.1 * ((i * 7) % 5) / 4)
        m.lathe(x, y, z, [(0.088, 0), (0.082, k), (0.0, k + 0.16)], "beam", (1.5, 1.3, 1.05) if i % 3 else (1.25, 1.1, 0.9), 6, 1)
    a = atan2(z2 - z1, x2 - x1)
    for s in (-1, 1):
        ox, oz = -sin(a) * 0.1 * s, cos(a) * 0.1 * s
        m.beam((x1 + ox, y + h * 0.7, z1 + oz), (x2 + ox, y + h * 0.7, z2 + oz), 0.06)


def pine(m, x, z, h=1.5, y=0.05):
    m.beam((x, y, z), (x, y + 0.3, z), 0.09)
    for i in range(3):
        r = 0.36 - 0.085 * i
        m.lathe(x, y + 0.2 + h * 0.24 * i, z, [(r, 0), (0, h * 0.42)], "thatch", (0.1, 0.27, 0.12), 8, 2)


def wood_pile(m, x, z, count=4, y=0.05):
    for i in range(3):
        for j in range(count - i):
            m.beam((x + 0.15 * j + 0.075 * i, y + 0.07 + 0.13 * i, z - 0.2), (x + 0.15 * j + 0.075 * i, y + 0.07 + 0.13 * i, z + 0.2), 0.125, 1.3)


def west_house(m):
    m.ground(3.1, 2.9, "paving")
    log_box(m, -0.1, 0.05, -0.4, 2.0, 1.1, 1.5)
    m.gable(-0.1, 1.15, -0.4, 2.0, 1.5, 0.95, "slate", 0.18, wall="planks", tint=SHINGLE)
    at = walls(-0.1, -0.4, 2.0, 1.5)
    m.picture((-0.1, 0.12, 0.37), FRONT, 0.52, 0.8, "plank_door", crop=(.06, .06, .94, 1))
    shutters(m, at, "F", (-0.66, 0.66), 0.48)
    shutters(m, at, "B", (-0.5, 0.5), 0.48)
    shutters(m, at, "W", (0,), 0.48)
    m.picture((-1.106, 1.3, -0.4), WEST, 0.34, 0.36, "cabin", crop=(.1, .1, .9, .9))
    stone_chimney(m, 1.1, -0.4, 2.3)
    # Veranda
    m.box(-0.1, 0.05, 0.62, 2.0, 0.12, 0.56, "planks", 1.05)
    for x in (-1.05, -0.45, 0.25, 0.85):
        m.beam((x, 0.1, 0.84), (x, 0.96, 0.84), 0.065)
    for a, b in ((-1.05, -0.45), (0.25, 0.85)):
        m.beam((a, 0.42, 0.84), (b, 0.42, 0.84), 0.045)
        for s in (0.25, 0.5, 0.75):
            m.beam((a + (b - a) * s, 0.14, 0.84), (a + (b - a) * s, 0.42, 0.84), 0.035)
    m.face([(-1.24, 1.2, 0.3), (1.04, 1.2, 0.3), (1.04, 0.92, 0.98), (-1.24, 0.92, 0.98)], "slate", SHINGLE, outward=(0, 1, 0.4))
    m.beam((-1.24, 0.92, 0.96), (1.04, 0.92, 0.96), 0.06)
    wood_pile(m, 1.0, 0.75)
    m.barrel(-1.32, 0.75)
    for i in range(5):                                       # Zaun
        m.beam((-1.45 + 0.24 * i, 0.05, 1.32), (-1.45 + 0.24 * i, 0.42, 1.32), 0.05)
    for y in (0.2, 0.34):
        m.beam((-1.47, y, 1.32), (-0.47, y, 1.32), 0.04)
    pine(m, 1.28, -1.05, 1.6)
    m.flag(1.36, 0.05, 1.22, 1.7, 0.42, 0.3)


def west_temple(m):
    m.ground(4.6, 3.7)
    white = (1.0, 0.98, 0.92)
    log_box(m, 0.3, 0.05, -0.45, 3.0, 1.45, 1.6)
    m.gable(0.3, 1.5, -0.45, 3.0, 1.6, 1.15, "slate", 0.18, wall="planks", tint=SHINGLE)
    at = walls(0.3, -0.45, 3.0, 1.6)
    for x in (-0.3, 0.45, 1.2):
        m.gothic(0.3 + x, 0.5, 0.375, 0.46, 0.84)
    for x in (-1.0, -0.3, 0.45, 1.1):
        m.gothic(0.3 - x, 0.5, -1.275, 0.46, 0.84, BACK)
    m.gothic(*at("E", 0, 0.7, 0.02), 0.6, 1.1, EAST)
    # Turm aus Balken mit offener Glockenstube
    x, z = -1.25, 0.1
    log_box(m, x, 0.05, z, 1.1, 2.3, 1.1)
    m.box(x, 2.35, z, 1.2, 0.1, 1.2, "beam", skip=())
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((x + a * 0.42, 2.42, z + b * 0.42), (x + a * 0.42, 3.05, z + b * 0.42), 0.1)
        m.beam((x - 0.42, 2.66, z + a * 0.42), (x + 0.42, 2.66, z + a * 0.42), 0.05)
        m.beam((x + a * 0.42, 2.66, z - 0.42), (x + a * 0.42, 2.66, z + 0.42), 0.05)
    m.lathe(x, 2.6, z, [(0.2, 0), (0.15, 0.12), (0.12, 0.26), (0.03, 0.34)], "metal", (1.0, 0.65, 0.12), 9, 1)
    m.beam((x, 2.92, z), (x, 3.05, z), 0.03)
    m.hip(x, 3.08, z, 0.94, 0.94, 1.5, "slate", 0.12, tint=SHINGLE)
    from textured_buildings import holy_cross
    holy_cross(m, x, 4.55, z, 0.42)
    m.door(x, 0.1, z + 0.67, 0.66, 0.92)
    m.box(x, 0.05, z + 0.55, 0.8, 1.05, 0.2, "planks")
    for s in (-1, 1):
        m.face([(x, 1.52, z + 0.84), (x, 1.52, z + 0.5), (x + s * 0.56, 1.06, z + 0.5), (x + s * 0.56, 1.06, z + 0.84)], "slate", SHINGLE, outward=(s, 1, 0))
    m.face([(x - 0.4, 1.1, z + 0.655), (x + 0.4, 1.1, z + 0.655), (x, 1.44, z + 0.655)], "planks", outward=(0, 0, 1))
    m.banner(x, 2.25, z + 0.62, 0.42, 0.62)
    for s in (-1, 1):
        m.box(x + s * 0.42, 0.05, z + 0.95, 0.14, 0.16, 0.34, "rubble")
    m.box(x, 0.05, z + 0.85, 0.7, 0.07, 0.3, "ashlar", skip=())
    stone_chimney(m, 2.0, -0.45, 2.5, 0.4)
    # Friedhof mit niedrigem Zaun
    for i in range(9):
        m.beam((0.35 + 0.22 * i, 0.05, 1.55), (0.35 + 0.22 * i, 0.4, 1.55), 0.05, white, "marble")
    for y in (0.18, 0.32):
        m.beam((0.32, y, 1.55), (2.13, y, 1.55), 0.035, white, "marble")
    for a in (0.7, 1.2, 1.7):
        m.box(a, 0.05, 1.05, 0.2, 0.3, 0.07, "ashlar", 0.95, taper=0.01)
    pine(m, 2.0, 0.75, 1.7)
    pine(m, -2.0, -1.2, 1.9)
    m.flag(-2.05, 0.05, 1.45, 1.7, 0.46, 0.32)


def blockhouse(m, x, z, w=0.86, y=0.05, h=0.95):
    """Wehrturm: das Obergeschoss steht ueber."""
    log_box(m, x, y, z, w, h, w)
    m.box(x, y + h, z, w * 1.32, 0.06, w * 1.32, "planks", skip=())
    log_box(m, x, y + h + 0.05, z, w * 1.24, 0.56, w * 1.24, base=False)
    at = walls(x, z, w * 1.24, w * 1.24)
    for side in "FBEW":
        for off in (-0.25, 0.25):
            m.picture(at(side, off, y + h + 0.24, 0.02), SIDE[side], 0.2, 0.15, "dark")
    m.hip(x, y + h + 0.68, z, w * 1.24, w * 1.24, 0.6, "slate", 0.14, tint=SHINGLE)


def west_barracks(m):
    m.ground(4.7, 4.4)
    log_box(m, 0, 0.05, -1.2, 3.0, 1.15, 1.2)
    m.gable(0, 1.2, -1.2, 3.0, 1.2, 0.8, "slate", 0.16, wall="planks", stripe=True, tint=SHINGLE)
    at = walls(0, -1.2, 3.0, 1.2)
    m.picture((0, 0.12, -0.58), FRONT, 0.56, 0.84, "plank_door", crop=(.06, .06, .94, 1))
    shutters(m, at, "F", (-1.05, 1.05), 0.5)
    stone_chimney(m, 1.62, -1.2, 2.2, 0.36)
    palisade(m, -2.0, -2.0, 2.0, -2.0)
    for s in (-1, 1):
        palisade(m, s * 2.05, -2.0, s * 2.05, 1.3)
        palisade(m, s * 1.4, 1.75, s * 0.8, 1.75)
        blockhouse(m, s * 1.8, 1.55, 0.8)
        m.flag(s * 1.8, 2.15, 1.55, 0.95, 0.46, 0.3)
        m.beam((s * 0.62, 0.05, 1.75), (s * 0.62, 1.55, 1.75), 0.17)
        m.banner(s * 0.62, 1.28, 1.86, 0.24, 0.72)
        m.box(s * 0.5, 0.07, 2.02, 0.06, 0.9, 0.44, "planks", skip=())
    m.beam((-0.85, 1.46, 1.75), (0.85, 1.46, 1.75), 0.15)
    m.box(0, 1.55, 1.75, 1.7, 0.05, 0.4, "slate", SHINGLE, skip=())
    target(m, 1.25, 0.25)
    target(m, 0.75, 0.0)
    from textured_buildings import dummy
    dummy(m, -1.3, 0.35)
    dummy(m, -0.85, 0.1)
    m.crate(-1.6, -0.2, 0.3)
    m.barrel(-1.3, -0.35)
    m.beam((-0.45, 0.32, 0.45), (0.45, 0.32, 0.45), 0.09)    # Anbindebalken
    for x in (-0.4, 0.4):
        m.beam((x, 0.05, 0.45), (x, 0.42, 0.45), 0.07)


def west_capitol(m):
    m.ground(6.2, 5.8)
    m.box(0, 0.05, -0.9, 4.6, 0.4, 2.9, "rubble", taper=0.06, top="planks")
    y = 0.45
    # Grosses Ratshaus: Steinsockel, Balkenwaende, zwei Giebel
    m.box(0, y, -1.1, 3.8, 0.35, 1.8, "rubble")
    log_box(m, 0, y + 0.33, -1.1, 3.7, 1.75, 1.7, base=False)
    m.gable(0, y + 2.08, -1.1, 3.7, 1.7, 1.25, "slate", 0.2, wall="planks", tint=SHINGLE)
    at = walls(0, -1.1, 3.7, 1.7)
    shutters(m, at, "F", (-1.4, 1.4), y + 1.25, 0.42, 0.46)
    shutters(m, at, "F", (-1.4, 1.4), y + 0.5, 0.42, 0.46)
    for side in "EWB":
        for level in (0.5, 1.25):
            shutters(m, at, side, (-0.45, 0.45), y + level, 0.42, 0.46)
    m.place(0, 0, -0.35, -pi / 2)
    log_box(m, 0, y, 0, 1.5, 2.1, 1.5)
    m.gable(0, y + 2.1, 0, 1.5, 1.5, 1.0, "slate", 0.18, wall="planks", tint=SHINGLE)
    m.place()
    front = 0.42
    m.door(0, y + 0.02, front, 0.8, 1.02)
    for s in (-1, 1):
        m.picture((s * 0.4, y + 1.3, front), FRONT, 0.44, 0.5, "cabin", crop=(.1, .1, .9, .9))
        m.banner(s * 0.59, y + 1.15, front + 0.01, 0.2, 0.8)
    m.picture((0, y + 2.25, front), FRONT, 0.42, 0.42, "cabin", crop=(.1, .1, .9, .9))
    # Mittelturm mit Aussichtsplattform
    m.box(0, y + 2.6, -1.1, 1.1, 1.35, 1.1, "logs")
    m.box(0, y + 3.95, -1.1, 1.36, 0.08, 1.36, "planks", skip=())
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((a * 0.56, y + 4.0, -1.1 + b * 0.56), (a * 0.56, y + 4.62, -1.1 + b * 0.56), 0.1)
        m.beam((-0.6, y + 4.25, -1.1 + a * 0.58), (0.6, y + 4.25, -1.1 + a * 0.58), 0.055)
        m.beam((a * 0.58, y + 4.25, -1.7), (a * 0.58, y + 4.25, -0.5), 0.055)
    m.hip(0, y + 4.65, -1.1, 1.2, 1.2, 0.85, "slate", 0.18, tint=SHINGLE)
    m.gold(0, y + 5.44, -1.1, 0.06, 0.2)
    m.flag(0, y + 5.5, -1.1, 0.95, 0.66, 0.4)
    m.banner(0, y + 3.85, -0.54, 0.62, 0.95)
    m.lathe(0, y + 4.2, -1.1, [(0.2, 0), (0.15, 0.12), (0.12, 0.26), (0.03, 0.34)], "metal", (1.0, 0.65, 0.12), 9, 1)
    for s in (-1, 1):
        stone_chimney(m, s * 1.98, -1.25, 3.9, 0.5)
        # Veranda zu beiden Seiten
        m.face([(s * 0.8, y + 1.2, -0.27), (s * 1.95, y + 1.2, -0.27), (s * 1.95, y + 0.98, 0.42), (s * 0.8, y + 0.98, 0.42)], "slate", SHINGLE, outward=(0, 1, 0.4))
        for x in (0.95, 1.4, 1.85):
            m.beam((s * x, y, 0.36), (s * x, y + 1.0, 0.36), 0.08)
        m.beam((s * 0.9, y + 0.36, 0.36), (s * 1.9, y + 0.36, 0.36), 0.05)
        # Palisade mit Wehrtuermen
        palisade(m, s * 2.8, -2.6, s * 2.8, 1.5, 1.05)
        palisade(m, s * 2.0, 2.35, s * 0.95, 2.35, 1.05)
        blockhouse(m, s * 2.5, 2.05, 0.9, h=1.15)
        m.flag(s * 2.5, 2.5, 2.05, 0.95, 0.5, 0.32)
        m.beam((s * 0.75, 0.05, 2.35), (s * 0.75, 1.75, 2.35), 0.2)
        m.banner(s * 0.75, 1.45, 2.47, 0.28, 0.85)
        pine(m, s * 2.35, -2.3, 1.9)
        m.box(s * 0.42, 0.05, 1.0, 0.1, 0.5, 0.9, "rubble")
    palisade(m, -2.8, -2.65, 2.8, -2.65, 1.05)
    m.beam((-1.0, 1.66, 2.35), (1.0, 1.66, 2.35), 0.17)
    m.box(0, 1.76, 2.35, 2.0, 0.05, 0.44, "slate", SHINGLE, skip=())
    for i in range(4):
        m.box(0, 0.05, 0.62 + 0.15 * (3 - i), 0.75, 0.1 * (i + 1), 0.16, "ashlar", skip=())
    wood_pile(m, 1.35, 1.3, 5)
    m.crate(-1.5, 1.2, 0.32)
    m.barrel(-1.15, 1.25)


from textured_buildings import Model  # noqa: E402
Model.gable_cap = gable_cap
DESIGNS = {}
for _region, _set in (("mediterranean", (med_house, med_temple, med_barracks, med_capitol)), ("central_asia", (steppe_house, steppe_temple, steppe_barracks, steppe_capitol)),
                      ("east_asia", (east_house, east_temple, east_barracks, east_capitol)), ("north_america", (west_house, west_temple, west_barracks, west_capitol))):
    for _name, _design in zip(("house", "temple", "barracks", "capitol"), _set):
        DESIGNS["%s/%s_06" % (_region, _name)] = _design
