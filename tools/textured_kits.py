"""Uebrige Gebaeude der Epoche 6 fuer alle fuenf Bauregionen. Alles selbst entworfen.

Jede Region hat einen Baukasten (Halle, Turm, Mauer, Tor, Baum); die Entwuerfe darunter sagen, was ein
Gebaeude ausmacht. Der Eingang liegt bei +Z. Hafen: das Wasser liegt bei +Z."""
from math import cos, hypot, pi, sin, tau

from textured_buildings import buttress, chimney, dummy, framing, mul
from textured_regions import (BACK, CLAY, CREAM, EAST, FRONT, GOLDEN, GREY, JADE, OCHRE, RED, ROSE, SAND, SHINGLE, SIDE, TURQUOISE, WEST,
                              arcade, blockhouse, cypress, garden_wall, iwan, lantern, log_box, med_tower, minaret, mud_tower, mud_wall, openings, palisade, pine,
                              plum_tree, pole_banner, pot, shutters, stone_chimney, target, timber, walls, wood_pile, yurt)

BRICK = (1.0, 0.95, 0.62)
TURNED = -pi / 2                                             # Giebelseite (E) zeigt zur Kamera
GREEN, STRAW, WATER = (0.2, 0.46, 0.12), 1.0, (0.2, 0.55, 0.75)


def spread(long, step=0.62, door=None, gap=0.5):
    """Gleichmaessige Fensterabstaende; um die Tuer bleibt Platz."""
    n = max(1, int((long - 0.3) / step))
    offs = [(i - (n - 1) / 2) * step for i in range(n)]
    return [o for o in offs if door is None or abs(o - door) > gap]


# --- Zubehoer fuer alle Regionen ---
def disc(m, x, y, z, r, thick, cell="planks", tint=1.0, count=12, player=False):
    """Stehende Scheibe, Achse entlang Z."""
    ring = [(x + r * cos(i * tau / count), y + r * sin(i * tau / count)) for i in range(count)]
    for s in (-1, 1):
        m.face([(a, b, z + s * thick / 2) for a, b in ring], cell, tint, outward=(0, 0, s), player=player)
    for (a, b), (c, d) in zip(ring, ring[1:] + ring[:1]):
        m.face([(a, b, z - thick / 2), (c, d, z - thick / 2), (c, d, z + thick / 2), (a, b, z + thick / 2)], "beam", tint, outward=((a + c) / 2 - x, (b + d) / 2 - y, 0))


def wheel(m, x, y, z, r):
    disc(m, x, y, z, r, 0.06, "planks", 0.9, 10)
    disc(m, x, y, z, r * 0.3, 0.1, "beam", 0.8, 6)


def well(m, x, z, y=0.05):
    m.lathe(x, y, z, [(0.27, 0), (0.27, 0.26), (0.19, 0.26), (0.19, 0.1)], "rubble", 1.0, 10, 2)
    for s in (-1, 1):
        m.beam((x + s * 0.23, y, z), (x + s * 0.23, y + 0.72, z), 0.055)
    m.beam((x - 0.27, y + 0.58, z), (x + 0.27, y + 0.58, z), 0.05)
    for s in (-1, 1):
        m.face([(x - 0.36, y + 0.7, z + s * 0.27), (x + 0.36, y + 0.7, z + s * 0.27), (x + 0.36, y + 0.92, z), (x - 0.36, y + 0.92, z)], "planks", 1.1, outward=(0, 1, s))
        m.face([(x + s * 0.3, y + 0.7, z - 0.25), (x + s * 0.3, y + 0.7, z + 0.25), (x + s * 0.3, y + 0.9, z)], "planks", outward=(s, 0, 0))


def haystack(m, x, z, r=0.34, h=0.6, y=0.05):
    m.lathe(x, y, z, [(r * 0.9, 0), (r, h * 0.35), (r * 0.72, h * 0.72), (0, h)], "thatch", STRAW, 10, 2)


def sack(m, x, z, y=0.05, s=1.0, tint=(0.95, 0.8, 0.55)):
    m.lathe(x, y, z, [(0.09 * s, 0), (0.13 * s, 0.09 * s), (0.1 * s, 0.2 * s), (0.035 * s, 0.24 * s), (0.06 * s, 0.29 * s), (0, 0.29 * s)], "plaster", tint, 8, 1)


def sacks(m, x, z):
    for a, b, c in ((0, 0, 0.05), (0.25, 0.05, 0.05), (0.12, 0.22, 0.05), (0.13, 0.08, 0.26)):
        sack(m, x + a, z + b, c)


def cart(m, x, z, load="sacks", angle=0.0):
    m.place(x, 0, z, angle)
    m.box(0, 0.24, 0, 0.72, 0.06, 0.4, "planks", 1.1, skip=())
    for s in (-1, 1):
        m.box(0, 0.3, s * 0.19, 0.72, 0.13, 0.03, "planks", 1.1)
        wheel(m, -0.05, 0.2, s * 0.25, 0.2)
        m.beam((0.36, 0.27, s * 0.13), (0.8, 0.12, s * 0.13), 0.04)
    if load == "sacks":
        sack(m, -0.18, 0, 0.3)
        sack(m, 0.1, 0.03, 0.3)
    elif load == "hay":
        haystack(m, 0, 0, 0.3, 0.36, 0.3)
    m.place()


def horse(m, x, z, angle=0.0, tint=(1.0, 0.7, 0.45), s=0.95):
    m.place(x, 0, z, angle)
    y = 0.05
    m.box(0, y + 0.27 * s, 0, 0.5 * s, 0.2 * s, 0.17 * s, "beam", tint, 0.02, ())
    m.beam((0.2 * s, y + 0.4 * s, 0), (0.33 * s, y + 0.63 * s, 0), 0.12 * s, tint)
    m.beam((0.29 * s, y + 0.63 * s, 0), (0.48 * s, y + 0.53 * s, 0), 0.095 * s, tint)
    m.beam((0.15 * s, y + 0.49 * s, 0), (0.29 * s, y + 0.7 * s, 0), 0.05 * s, 0.35)
    m.beam((-0.24 * s, y + 0.43 * s, 0), (-0.33 * s, y + 0.18 * s, 0), 0.05 * s, 0.35)
    for a in (-0.2, 0.2):
        for b in (-0.055, 0.055):
            m.beam((a * s, y, b * s), (a * s, y + 0.3 * s, b * s), 0.052 * s, mul(tint, 0.8))
    m.place()


def fence(m, points, h=0.36, y=0.05, tint=1.1):
    for (x1, z1), (x2, z2) in zip(points, points[1:]):
        n = max(1, round(hypot(x2 - x1, z2 - z1) / 0.42))
        for i in range(n + 1):
            t = i / n
            m.beam((x1 + (x2 - x1) * t, y, z1 + (z2 - z1) * t), (x1 + (x2 - x1) * t, y + h, z1 + (z2 - z1) * t), 0.055, tint)
        for k in (0.45, 0.85):
            m.beam((x1, y + h * k, z1), (x2, y + h * k, z2), 0.04, tint)


def trough(m, x, z, y=0.05, fill="metal"):
    m.box(x, y, z, 0.56, 0.17, 0.24, "planks", 1.1)
    m.box(x, y, z, 0.48, 0.175, 0.16, fill, WATER if fill == "metal" else 1.0)


def stall(m, x, z, w=0.85, goods=0):
    """Marktstand mit Stoffdach in Spielerfarbe."""
    for a in (-1, 1):
        m.beam((x + a * w * 0.46, 0.05, z - 0.24), (x + a * w * 0.46, 0.86, z - 0.24), 0.05)
        m.beam((x + a * w * 0.46, 0.05, z + 0.24), (x + a * w * 0.46, 0.68, z + 0.24), 0.05)
    for side in (1, -1):
        m.face([(x - w * 0.55, 0.88, z - 0.3), (x + w * 0.55, 0.88, z - 0.3), (x + w * 0.55, 0.66, z + 0.36), (x - w * 0.55, 0.66, z + 0.36)], "cloth", player=True, outward=(0, side, 0.2 * side))
    m.box(x, 0.05, z + 0.14, w * 0.9, 0.3, 0.26, "planks", 1.1)
    colors = (((0.9, 0.25, 0.12), (0.95, 0.7, 0.15), GREEN), ((0.85, 0.36, 0.18), (0.95, 0.8, 0.55), (0.5, 0.3, 0.6)))[goods % 2]
    for i, color in enumerate(colors):
        m.lathe(x + (i - 1) * w * 0.27, 0.35, z + 0.17, [(0.09, 0), (0.1, 0.05), (0, 0.13)], "plaster", color, 7, 1)


def bow_rack(m, x, z):
    for a in (-0.42, 0.42):
        m.beam((x + a, 0.05, z), (x + a, 0.66, z), 0.055)
    m.beam((x - 0.46, 0.6, z), (x + 0.46, 0.6, z), 0.05)
    m.beam((x - 0.46, 0.22, z), (x + 0.46, 0.22, z), 0.05)
    for i in range(5):                                       # Boegen
        a = x - 0.32 + 0.16 * i
        arc = [(a + 0.075 * cos(-pi / 2 + pi * k / 4), 0.42 + 0.3 * sin(-pi / 2 + pi * k / 4), z + 0.06) for k in range(5)]
        for p, q in zip(arc, arc[1:]):
            m.beam(p, q, 0.026, 1.4)
        m.beam(arc[0], arc[-1], 0.01, 1.0, "marble")


def big_target(m, x, z, s=1.0):
    for a in (-0.2, 0.2):
        m.beam((x + a * s, 0.05, z + 0.1), (x + a * 0.4 * s, 0.98 * s, z - 0.04), 0.05)
    m.beam((x, 0.05, z - 0.36), (x, 0.95 * s, z - 0.05), 0.05)
    disc(m, x, 0.52 * s, z + 0.06, 0.34 * s, 0.1, "thatch", 1.0, 16)
    m.picture((x, 0.2 * s, z + 0.115), FRONT, 0.64 * s, 0.64 * s, "target", [(0.5 + 0.46 * cos(-a * tau / 16), 0.5 + 0.46 * sin(-a * tau / 16)) for a in range(16)])
    for a, b in ((0.05, 0.6), (-0.09, 0.5), (0.02, 0.42)):   # Pfeile
        m.beam((x + a * s, b * s, z + 0.11), (x + (a + 0.02) * s, (b + 0.05) * s, z + 0.34), 0.018, 1.5)


def catapult(m, x, z, angle=0.0, s=1.0):
    m.place(x, 0.05, z, angle)
    for b in (-0.26, 0.26):
        m.beam((-0.62 * s, 0.2 * s, b * s), (0.62 * s, 0.2 * s, b * s), 0.1 * s, 1.15)
        m.beam((-0.05 * s, 0.2 * s, b * s), (0.08 * s, 0.8 * s, b * s), 0.08 * s, 1.15)
        m.beam((0.45 * s, 0.22 * s, b * s), (0.08 * s, 0.78 * s, b * s), 0.06 * s, 1.15)
        for a in (-0.44, 0.44):
            wheel(m, a * s, 0.16 * s, (b + (0.1 if b > 0 else -0.1)) * s, 0.17 * s)
    for a in (-0.55, 0.0, 0.55):
        m.beam((a * s, 0.2 * s, -0.28 * s), (a * s, 0.2 * s, 0.28 * s), 0.08 * s)
    m.beam((0.08 * s, 0.8 * s, -0.32 * s), (0.08 * s, 0.8 * s, 0.32 * s), 0.09 * s)
    m.beam((0.05 * s, 0.28 * s, 0), (-0.52 * s, 0.98 * s, 0), 0.075 * s, 1.3)
    m.lathe(-0.55 * s, 0.98 * s, 0, [(0.05 * s, 0), (0.14 * s, 0.08 * s), (0.1 * s, 0.08 * s), (0, 0.03 * s)], "beam", 1.0, 8, 1)
    m.lathe(-0.55 * s, 1.01 * s, 0, [(0.05 * s, 0), (0.1 * s, 0.07 * s), (0.07 * s, 0.14 * s), (0, 0.17 * s)], "rubble", 1.0, 7, 1)
    m.place()


def crane(m, x, z, h=1.7, reach=0.9, angle=0.0, y=0.05, load=True):
    m.place(x, 0, z, angle)
    m.beam((0, y, 0), (0, y + h, 0), 0.12, 1.1)
    m.box(0, y, 0, 0.4, 0.1, 0.4, "planks")
    tip = (reach, y + h * 1.06, 0)
    m.beam((-0.3, y + h * 0.82, 0), tip, 0.09, 1.1)
    m.beam((0, y + h * 0.45, 0), (reach * 0.55, y + h * 0.96, 0), 0.07, 1.1)
    m.beam(tip, (reach, y + h * 0.42, 0), 0.022, (1.4, 1.2, 0.9))
    if load:
        m.box(reach, y + h * 0.42 - 0.26, 0, 0.28, 0.26, 0.28, "planks", 1.15, skip=())
    m.place()


def stones(m, x, z, y=0.05):
    for a, b, c in ((0, 0, 0), (0.2, 0.02, 0), (0.1, 0.17, 0), (0.1, 0.07, 0.15)):
        m.lathe(x + a, y + c, z + b, [(0.05, 0), (0.105, 0.07), (0.08, 0.15), (0, 0.18)], "rubble", 1.0, 7, 1)


def forge(m, x, z):
    """Schmiedeofen mit Amboss."""
    m.box(x, 0.05, z, 0.5, 0.5, 0.45, "brick", 0.9)
    m.picture((x, 0.12, z + 0.228), FRONT, 0.3, 0.28, "dark")
    m.lathe(x, 0.1, z + 0.2, [(0.12, 0), (0.08, 0.08), (0, 0.14)], "plaster", (1.0, 0.32, 0.03), 7, 1)
    m.box(x, 0.55, z, 0.3, 0.75, 0.28, "brick", taper=0.03)
    m.beam((x + 0.55, 0.05, z + 0.3), (x + 0.55, 0.26, z + 0.3), 0.15)
    m.box(x + 0.55, 0.26, z + 0.3, 0.32, 0.1, 0.12, "metal", 0.5, skip=())


def boat(m, x, z, y=-0.24, angle=0.0, s=1.0, sail=True):
    m.place(x, y, z, angle)
    rows = [(-0.62, 0.12), (-0.4, 0.22), (0.15, 0.24), (0.5, 0.13), (0.75, 0.0)]
    top = [(a * s, w * s) for a, w in rows]
    for (a, w), (b, v) in zip(top, top[1:]):
        for q in (-1, 1):
            m.face([(a, 0.26 * s, q * w), (b, 0.26 * s, q * v), (b * 0.86, 0, q * v * 0.55), (a * 0.86, 0, q * w * 0.55)], "planks", 1.05, outward=(0.1, -0.2, q))
            m.beam((a, 0.27 * s, q * w), (b, 0.27 * s, q * v), 0.04 * s)
        m.face([(a, 0.15 * s, -w), (b, 0.15 * s, -v), (b, 0.15 * s, v), (a, 0.15 * s, w)], "planks", 0.75, outward=(0, 1, 0))
    m.face([(top[0][0], 0.26 * s, -top[0][1]), (top[0][0], 0.26 * s, top[0][1]), (top[0][0] * 0.86, 0, top[0][1] * 0.55), (top[0][0] * 0.86, 0, -top[0][1] * 0.55)], "planks", outward=(-1, 0, 0))
    if sail:
        m.beam((0.08 * s, 0.1 * s, 0), (0.08 * s, 1.3 * s, 0), 0.045 * s)
        m.beam((0.08 * s, 1.2 * s, -0.36 * s), (0.08 * s, 1.2 * s, 0.36 * s), 0.035 * s)
        for side in (1, -1):
            m.face([(0.12 * s, 1.18 * s, -0.34 * s), (0.12 * s, 1.18 * s, 0.34 * s), (0.2 * s, 0.75 * s, 0.36 * s), (0.2 * s, 0.75 * s, -0.36 * s)], "cloth", player=True, outward=(side, 0, 0))
            m.face([(0.2 * s, 0.75 * s, -0.36 * s), (0.2 * s, 0.75 * s, 0.36 * s), (0.12 * s, 0.4 * s, 0.32 * s), (0.12 * s, 0.4 * s, -0.32 * s)], "cloth", player=True, outward=(side, 0, 0))
    m.place()


def armillary(m, x, z, y=0.05, r=0.3):
    """Himmelskugel aus Metallringen."""
    gold = (1.0, 0.65, 0.12)
    m.lathe(x, y, z, [(0.2, 0), (0.18, 0.12), (0.07, 0.16), (0.05, 0.42), (0.1, 0.46)], "marble", 1.0, 9, 1)
    mid = y + 0.5 + r
    for a, b in (((1, 0, 0), (0, 1, 0)), ((0, 0, 1), (0, 1, 0)), ((0.9, 0.42, 0), (0, 0, 1))):
        ring = [tuple((x, mid, z)[k] + r * (a[k] * cos(i * tau / 12) + b[k] * sin(i * tau / 12)) for k in range(3)) for i in range(12)]
        for p, q in zip(ring, ring[1:] + ring[:1]):
            m.beam(p, q, 0.035, gold, "metal")
    m.gold(x, mid - 0.1, z, 0.09, 0.2)


def herbs(m, x, z, w=0.8, d=0.42, y=0.05):
    """Kraeuterbeet."""
    m.box(x, y, z, w, 0.12, d, "planks", 0.9)
    m.box(x, y, z, w * 0.92, 0.125, d * 0.86, "plaster", (0.24, 0.15, 0.09))
    colors = (GREEN, (0.35, 0.55, 0.2), (0.6, 0.35, 0.75), (0.95, 0.8, 0.2))
    n = max(2, int(w / 0.19))
    for i in range(n):
        for j in (-1, 1):
            m.lathe(x + (i - (n - 1) / 2) * w * 0.9 / n, y + 0.12, z + j * d * 0.21, [(0.05, 0), (0.075, 0.06), (0, 0.15)], "plaster", colors[(i + (j > 0) * 2) % 4], 6, 1)


def tent(m, x, z, w=0.9, d=0.8, h=0.75, y=0.05, player=False):
    for s in (-1, 1):
        for side in (1, -1):
            m.face([(x + s * w / 2, y, z - d / 2), (x + s * w / 2, y, z + d / 2), (x, y + h, z + d / 2), (x, y + h, z - d / 2)], "cloth", player=player, outward=(s * side, 0.3 * side, 0))
        m.beam((x + s * w / 2, y, z + d / 2), (x - s * 0.04, y + h * 1.08, z + d / 2), 0.035)
    m.face([(x - w / 2, y, z - d / 2), (x + w / 2, y, z - d / 2), (x, y + h, z - d / 2)], "cloth", player=player, outward=(0, 0, -1))
    m.face([(x - w * 0.42, y, z + d * 0.1), (x + w * 0.42, y, z + d * 0.1), (x, y + h * 0.84, z + d * 0.1)], "plaster", (0.3, 0.24, 0.18), outward=(0, 0, 1))


# --- Baukaesten der Regionen ---
class Kit:
    fence_tint = 1.1
    paving = 1.0
    shed_roof, shed_tint = "tiles", 1.0

    def ground(self, m, w, d):
        m.box(0, 0, 0, w, 0.07, d, "paving", self.paving, taper=0.05)

    def shed(self, m, x, z, w, h, d, angle=0.0, bays=2, y=0.05):
        """Offener Unterstand mit Rueckwand und Pultdach."""
        m.place(x, 0, z, angle)
        m.box(0, y, -d / 2 + 0.04, w, h, 0.07, "planks", self.fence_tint)
        for s in (-1, 1):
            m.box(s * (w / 2 - 0.03), y, -d * 0.2, 0.06, h * 0.85, d * 0.6, "planks", self.fence_tint)
        for i in range(bays + 1):
            a = -w / 2 + 0.05 + (w - 0.1) * i / bays
            m.beam((a, y, d / 2 - 0.05), (a, y + h * 0.82, d / 2 - 0.05), 0.075)
        roof = [(-w / 2 - 0.1, y + h * 1.08, -d / 2 - 0.08), (w / 2 + 0.1, y + h * 1.08, -d / 2 - 0.08), (w / 2 + 0.1, y + h * 0.78, d / 2 + 0.12), (-w / 2 - 0.1, y + h * 0.78, d / 2 + 0.12)]
        m.face(roof, self.shed_roof, self.shed_tint, outward=(0, 1, 0.3))
        m.face([(p[0], p[1] - 0.05, p[2]) for p in roof], "planks", 0.6, outward=(0, -1, -0.3))
        m.beam((roof[3][0], roof[3][1] - 0.02, roof[3][2]), (roof[2][0], roof[2][1] - 0.02, roof[2][2]), 0.07)
        for s in (0, 1):
            a, b = roof[s], roof[3 - s]
            m.beam((a[0], a[1] - 0.02, a[2]), (b[0], b[1] - 0.02, b[2]), 0.06)
        m.place()

    def enclose(self, m, w, d, zc, h, gap=0.55):
        """Mauerring mit Ecktuermen und Tor nach vorn."""
        front, back = zc + d / 2, zc - d / 2
        self.wall(m, 0, back, w, 0.28, h, "N")
        for s in (-1, 1):
            self.wall(m, s * w / 2, zc, 0.28, d, h, "E" if s > 0 else "W")
            long = w / 2 - gap
            self.wall(m, s * (gap + long / 2), front, long, 0.28, h, "S")

    def trees(self, m, spots, s=1.0):
        for x, z in spots:
            self.tree(m, x, z, s)


class Europe(Kit):
    def hall(self, m, x, z, w, h, d, roof=0.9, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False):
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        cell = "thatch" if thatch else "slate" if grand else "tiles"
        if grand:
            m.box(0, y, 0, w * 1.02, 0.2, d + 0.06, "ashlar", 0.9)
            m.box(0, y, 0, w, h, d, "ashlar")
            m.gable(0, y + h, 0, w, d, roof, cell, 0.13, wall="ashlar", stripe=stripe)
            for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
                for off in spread(long, 0.62, door if q == side else None, 0.55):
                    m.gothic(*at(q, off, y + h * 0.28, 0.012), 0.46, h * 0.6, SIDE[q])
        elif h > 1.25:
            low = h * 0.52
            m.box(0, y, 0, w, low, d, "rubble")
            m.box(0, y + low, 0, w + 0.14, h - low, d + 0.14, "plaster", skip=())
            framing(m, 0, y + low, 0, w + 0.14, h - low, d + 0.14, fields=max(3, round(w / 0.52)))
            m.gable(0, y + h, 0, w + 0.14, d + 0.14, roof, cell, 0.14, wall="plaster", stripe=stripe)
            for q, long in (("F", w), ("E", d), ("W", d)):
                for off in spread(long, 0.75, door if q == side else None, 0.6):
                    m.picture(at(q, off, y + low * 0.35, 0.012), SIDE[q], 0.46, low * 0.5, "lattice")
        else:
            m.box(0, y, 0, w * 1.02, 0.16, d * 1.02, "rubble")
            m.box(0, y, 0, w, h, d, "plaster")
            framing(m, 0, y + 0.13, 0, w, h - 0.13, d, fields=max(3, round(w / 0.5)))
            m.gable(0, y + h, 0, w, d, roof, cell, 0.13, wall="plaster", stripe=stripe)
        if door is not None:
            tall = min(0.92, h * 0.86) if grand or h <= 1.25 else h * 0.5
            m.door(*at(side, door, y + 0.02, 0.05), tall * 0.72, tall, SIDE[side])
        m.place()

    def tower(self, m, x, z, w, h, battle=False, flag=True, y=0.05):
        m.box(x, y, z, w * 1.12, 0.24, w * 1.12, "ashlar", 0.88, taper=0.03)
        m.box(x, y, z, w, h, w, "ashlar")
        m.box(x, y + h * 0.62, z, w * 1.07, 0.07, w * 1.07, "ashlar", 1.08, skip=())
        at = walls(x, z, w, w)
        for q in "FBEW":
            m.gothic(*at(q, 0, y + h * 0.68, 0.01), w * 0.42, h * 0.24, SIDE[q])
        if battle:
            m.box(x, y + h, z, w * 1.16, 0.1, w * 1.16, "ashlar", 1.05, skip=())
            m.battlements(x, y + h + 0.1, z, w * 1.16, w * 1.16)
        else:
            m.hip(x, y + h + 0.07, z, w, w, w * 1.35, "slate", 0.1)
            m.gold(x, y + h + w * 1.35, z, 0.05, 0.2)
        if flag:
            m.flag(x, y + h + (0.1 if battle else w * 1.35), z, 0.95, 0.46, 0.3)

    def corner(self, m, x, z, h, r=0.42):
        m.round(x, 0.05, z, r * 1.15, 0.2, r * 1.05, "ashlar", 14, 0.9)
        m.round(x, 0.05, z, r, h, r * 0.95, "ashlar", 14)
        m.round(x, h - 0.05, z, r * 0.95, 0.12, r * 1.14, "ashlar", 14)
        m.round_battlements(x, h + 0.07, z, r * 1.14)
        m.picture((x, h * 0.4, z + r * 1.0), FRONT, 0.26, 0.54, "slit", crop=(.3, .02, .7, .98))

    def wall(self, m, x, z, w, d, h, sides="S"):
        m.box(x, 0.05, z, w, h, d, "ashlar")
        m.battlements(x, 0.05 + h, z, w, d, sides=sides)

    def gate(self, m, z, h=1.5):
        for s in (-1, 1):
            m.box(s * 0.58, 0.05, z, 0.42, h, 0.52, "ashlar")
            m.battlements(s * 0.58, 0.05 + h, z, 0.46, 0.56)
            m.banner(s * 0.58, h * 0.94, z + 0.275, 0.26, h * 0.55)
            m.box(s * 0.36, 0.07, z + 0.4, 0.05, 0.9, 0.36, "planks", skip=())
        m.box(0, 1.0, z, 0.8, h - 1.02, 0.4, "ashlar", skip=())
        m.battlements(0, h - 0.02, z, 0.8, 0.4, sides="S")

    def tree(self, m, x, z, s=1.0):
        m.beam((x, 0.05, z), (x, 0.05 + 0.5 * s, z), 0.1 * s)
        for a, b, c, r in ((0, 0.66, 0, 0.3), (0.17, 0.86, 0.05, 0.22), (-0.14, 0.92, -0.04, 0.2)):
            m.lathe(x + a * s, 0.05 + (b - r * 0.7) * s, z + c * s, [(0.08 * s, 0), (r * s, r * 0.55 * s), (r * 0.8 * s, r * 1.2 * s), (0, r * 1.6 * s)], "thatch", (0.17, 0.4, 0.1), 8, 2)

    def sign(self, m, x, z, y=1.15, w=0.3):
        m.banner(x, y, z, w, 0.6)

    def big_wall(self, m, long, d, h):
        m.box(0, 0, 0, long, 0.4, d, "rubble")
        m.box(0, 0, 0, long, h, d * 0.86, "ashlar")
        m.box(0, h, 0, long, 0.12, d, "ashlar", 1.06, skip=(), top="paving")
        for i in range(4):
            for s in (-1, 1):
                m.box(-long / 2 + long * (i + 0.5) / 4, h + 0.12, s * (d / 2 - 0.09), long / 4 * 0.58, 0.36, 0.18, "ashlar", 1.04)
        for s, right in ((1, FRONT), (-1, BACK)):
            m.picture((-0.7 * s, h * 0.42, s * d * 0.436), right, 0.34, 0.72, "slit", crop=(.3, .02, .7, .98))
            m.banner(0.35 * s, h * 0.93, s * d * 0.44, 0.44, 1.2, right)

    def gate_tower(self, m, w, h):
        m.box(0, 0, 0, w, 0.4, w, "rubble", taper=0.03)
        m.box(0, 0, 0, w * 0.9, h, w * 0.9, "ashlar")
        m.box(0, h, 0, w, 0.14, w, "ashlar", 1.06, skip=(), top="paving")
        m.battlements(0, h + 0.14, 0, w, w, size=0.26, tall=0.26, thick=0.16)
        m.hip(0, h + 0.55, 0, w * 0.6, w * 0.6, 1.1, "slate", 0.08)
        m.box(0, h + 0.1, 0, w * 0.58, 0.4, w * 0.58, "ashlar")

    lintel = ("ashlar", 1.0)


class Mediterranean(Kit):
    shed_roof = "pantile"

    def hall(self, m, x, z, w, h, d, roof=0.5, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False):
        roof = min(roof, d * 0.36)
        m.place(x, 0, z, angle)
        at, tint = walls(0, 0, w, d), CREAM if grand else OCHRE if h > 1.0 else ROSE
        m.box(0, y, 0, w + 0.05, 0.22, d + 0.05, "marble" if grand else "ashlar")
        m.box(0, y, 0, w, h, d, "plaster", tint)
        if h > 1.25:
            m.box(0, y + h * 0.52, 0, w + 0.07, 0.06, d + 0.07, "marble", skip=())
        if stripe or side == "E":
            m.gable(0, y + h, 0, w, d, roof, "pantile", 0.13, wall="plaster", stripe=stripe, wall_tint=tint)
        else:
            m.hip(0, y + h + 0.07, 0, w, d, roof, "pantile", 0.16, max(0.3, w - d))
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            levels = ((0.16, 0.32), (0.62, 0.3)) if h > 1.25 else ((0.4, 0.46),)
            for low, tall in levels:
                offs = spread(long, 0.58, door if q == side and low < 0.5 else None, 0.55)
                openings(m, at, q, offs, y + h * low, 0.38, h * tall)
        if door is not None:
            tall = min(0.92, h * (0.5 if h > 1.5 else 0.82))
            m.door(*at(side, door, y + 0.02, 0.03), tall * 0.72, tall, SIDE[side])
        m.place()

    def tower(self, m, x, z, w, h, battle=False, flag=True, y=0.05):
        med_tower(m, x, z, w, h, SAND if battle else OCHRE, y)
        if battle:
            m.box(x, y + h + 0.07, z, w * 1.06, 0.03, w * 1.06, "paving", SAND)
            m.battlements(x, y + h + 0.08, z, w * 1.12, w * 1.12, tint=SAND)
        else:
            m.hip(x, y + h + 0.16, z, w, w, w * 0.6, "pantile", 0.1)
        if flag:
            m.flag(x, y + h + (0.1 if battle else 0.1 + w * 0.6), z, 0.95, 0.46, 0.3)

    def corner(self, m, x, z, h, r=0.42):
        m.box(x, 0.05, z, r * 2, h, r * 2, "ashlar", SAND, taper=0.05)
        m.box(x, h, z, r * 2, 0.09, r * 2, "marble", skip=())
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(x + a * r * 0.78, h + 0.09, z + b * r * 0.78, 0.13, 0.4, 0.13, "ashlar", SAND)
        m.hip(x, h + 0.56, z, r * 1.9, r * 1.9, 0.42, "pantile", 0.1)
        m.arched(x, h * 0.45, z + r * 0.965, 0.3, 0.46)

    def wall(self, m, x, z, w, d, h, sides="S"):
        m.box(x, 0.05, z, w, h, d, "ashlar", SAND)
        m.battlements(x, 0.05 + h, z, w, d, sides=sides, tint=SAND)

    def gate(self, m, z, h=1.4):
        for s in (-1, 1):
            m.box(s * 0.58, 0.05, z, 0.42, h, 0.46, "ashlar", SAND)
            m.banner(s * 0.58, h * 0.94, z + 0.245, 0.26, h * 0.55)
            m.box(s * 0.36, 0.07, z + 0.38, 0.05, 0.9, 0.36, "planks", skip=())
        m.box(0, 1.0, z, 0.8, h - 0.95, 0.4, "ashlar", SAND, skip=())
        m.gable(0, h + 0.05, z, 1.6, 0.46, 0.26, "pantile", 0.08, 0.05, wall="ashlar", wall_tint=SAND)

    def tree(self, m, x, z, s=1.0):
        cypress(m, x, z, 1.4 * s)

    def sign(self, m, x, z, y=1.15, w=0.3):
        m.banner(x, y, z, w, 0.6)

    def big_wall(self, m, long, d, h):
        m.box(0, 0, 0, long, 0.5, d, "ashlar", SAND)
        m.box(0, 0.5, 0, long, h - 0.5, d * 0.82, "plaster", OCHRE)
        m.box(0, h * 0.8, 0, long, 0.1, d * 0.9, "marble", skip=())
        m.box(0, h, 0, long, 0.12, d, "ashlar", SAND, skip=(), top="paving")
        for i in range(3):
            for s in (-1, 1):
                m.box(-long / 2 + long * (i + 0.5) / 3, h + 0.12, s * (d / 2 - 0.09), long / 3 * 0.55, 0.3, 0.18, "ashlar", SAND)
                m.hip(-long / 2 + long * (i + 0.5) / 3, h + 0.46, s * (d / 2 - 0.09), long / 3 * 0.55, 0.18, 0.12, "pantile", 0.0)
        for s, right in ((1, FRONT), (-1, BACK)):
            m.arched(-0.65 * s, 0.7, s * d * 0.416, 0.5, 0.85, "round", right)
            m.banner(0.35 * s, h * 0.93, s * d * 0.45, 0.44, 1.2, right)

    def gate_tower(self, m, w, h):
        m.box(0, 0, 0, w, 0.5, w, "ashlar", SAND, taper=0.03)
        m.box(0, 0, 0, w * 0.88, h, w * 0.88, "plaster", OCHRE)
        m.box(0, h * 0.62, 0, w * 0.96, 0.1, w * 0.96, "marble", skip=())
        m.box(0, h, 0, w, 0.12, w, "marble", skip=())
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(a * w * 0.38, h + 0.12, b * w * 0.38, 0.24, 0.55, 0.24, "ashlar", SAND)
        m.hip(0, h + 0.74, 0, w * 0.88, w * 0.88, 0.6, "pantile", w * 0.05)
        openings(m, walls(0, 0, w * 0.88, w * 0.88), "F", (0,), h * 0.7, 0.55, 0.8)
        openings(m, walls(0, 0, w * 0.88, w * 0.88), "B", (0,), h * 0.7, 0.55, 0.8)

    lintel = ("ashlar", SAND)


class Steppe(Kit):
    paving, shed_roof, shed_tint = SAND, "thatch", (1.0, 0.85, 0.6)

    def hall(self, m, x, z, w, h, d, roof=0.5, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False):
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        cell, tint = ("brick", BRICK) if grand else ("plaster", CLAY)
        m.box(0, y, 0, w + 0.05, 0.16, d + 0.05, "ashlar", SAND)
        m.box(0, y, 0, w, h, d, cell, tint, top="plaster")
        if grand:
            m.box(0, y + h, 0, w + 0.08, 0.16, d + 0.08, "mosaic", skip=())
            m.box(0, y + h + 0.15, 0, w - 0.08, 0.02, d - 0.08, "plaster", SAND)
        else:
            for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
                a, b = at(q, -long / 2, y + h, -0.05), at(q, long / 2, y + h, -0.05)
                m.beam((a[0], a[1] + 0.05, a[2]), (b[0], b[1] + 0.05, b[2]), 0.13, tint, "plaster")
                for off in spread(long, 0.32):
                    m.beam(at(q, off, y + h * 0.86, -0.02), at(q, off, y + h * 0.86, 0.11), 0.055)
        top, r = y + h + (0.15 if grand else 0.0), min(0.42, d * 0.32)
        for off in spread(w - 0.5, 1.15) if roof else ():
            if grand:
                m.lathe(off, top, 0, [(r, 0), (r, 0.18)], "mosaic", 1.0, 12, 3)
                m.dome(off, top + 0.18, 0, r * 1.05, r * 1.6, "glaze", TURQUOISE, 12, 3, True)
                m.gold(off, top + 0.14 + r * 1.6, 0, 0.045, 0.2)
            else:
                m.dome(off, top - 0.02, 0, r, r * 0.95, "plaster", tint, 12, 2)
        if stripe:
            for sgn in (1, -1):
                m.face([(-0.28, top + 0.06, -d / 2 - 0.02), (0.28, top + 0.06, -d / 2 - 0.02), (0.28, top + 0.06, d / 2 + 0.02), (-0.28, top + 0.06, d / 2 + 0.02)], "cloth", player=True, outward=(0, sgn, 0))
            m.face([(-0.28, top + 0.06, d / 2 + 0.02), (0.28, top + 0.06, d / 2 + 0.02), (0.28, top - 0.4, d / 2 + 0.05), (-0.28, top - 0.4, d / 2 + 0.05)], "cloth", player=True, outward=(0, 0, 1))
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            for off in spread(long, 0.62, door if q == side else None, 0.55):
                if grand:
                    m.picture(at(q, off, y + 0.12, 0.012), SIDE[q], 0.46, h * 0.82, "moorish", crop=(0.04, 0.04, 0.96, 1))
                else:
                    openings(m, at, q, (off,), y + h * 0.36, 0.3, 0.38)
        if door is not None:
            tall = min(0.95, h * 0.84)
            m.picture(at(side, door, y + 0.02, 0.03), SIDE[side], tall * 0.7, tall, "moorish", crop=(0.02, 0.02, 0.98, 1))
        m.place()

    def tower(self, m, x, z, w, h, battle=False, flag=True, y=0.05):
        mud_tower(m, x, z, w * 0.56, h, y, SAND)
        m.lathe(x, y + h * 0.5, z, [(w * 0.625, 0), (w * 0.6, h * 0.14)], "mosaic", 1.0, 12, 3)
        m.arched(x, y + h * 0.72, z + w * 0.6, 0.3, 0.4)
        if not battle:
            m.lathe(x, y + h, z, [(w * 0.36, 0), (w * 0.36, 0.25)], "plaster", SAND, 12, 2)
            m.dome(x, y + h + 0.25, z, w * 0.38, w * 0.62, "glaze", TURQUOISE, 12, 2, True)
        if flag:
            m.flag(x, y + h + (0.05 if battle else 0.2 + w * 0.62), z, 0.95, 0.46, 0.3)

    def corner(self, m, x, z, h, r=0.42):
        mud_tower(m, x, z, r, h)

    def wall(self, m, x, z, w, d, h, sides="S"):
        mud_wall(m, x, z, w, d, h)

    def gate(self, m, z, h=1.4):
        for s in (-1, 1):
            m.box(s * 0.58, 0.05, z, 0.42, h, 0.5, "brick", BRICK)
            m.banner(s * 0.58, h * 0.94, z + 0.265, 0.26, h * 0.55)
        m.box(0, 1.0, z, 0.8, h - 0.98, 0.42, "mosaic", skip=())
        m.box(0, h + 0.03, z, 1.66, 0.12, 0.58, "mosaic", skip=())
        m.box(0, h + 0.14, z, 1.6, 0.03, 0.52, "plaster", SAND)

    def tree(self, m, x, z, s=1.0):
        pole_banner(m, x, z, 1.35 * s)

    def sign(self, m, x, z, y=1.15, w=0.3):
        m.banner(x, y, z, w, 0.6)

    def big_wall(self, m, long, d, h):
        m.box(0, 0, 0, long, 0.45, d, "ashlar", SAND)
        for s in (-1, 1):
            m.face([(-long / 2, 0.4, s * d * 0.48), (long / 2, 0.4, s * d * 0.48), (long / 2, h, s * d * 0.38), (-long / 2, h, s * d * 0.38)], "plaster", CLAY, outward=(0, 0, s))
            m.face([(s * long / 2, 0.4, -d * 0.48), (s * long / 2, 0.4, d * 0.48), (s * long / 2, h, d * 0.38), (s * long / 2, h, -d * 0.38)], "plaster", CLAY, outward=(s, 0, 0))
            for i in range(4):
                a = -long / 2 + long * (i + 0.5) / 4
                m.lathe(a, h + 0.08, s * d * 0.36, [(0.2, 0), (0.19, 0.2), (0, 0.42)], "plaster", CLAY, 7, 1)
                m.beam((a, h * 0.78, s * d * 0.36), (a, h * 0.78, s * d * 0.52), 0.1)
        m.box(0, h, 0, long, 0.1, d * 0.84, "plaster", CLAY, skip=())
        for s, right in ((1, FRONT), (-1, BACK)):
            m.banner(0, h * 0.72, s * d * 0.45, 0.44, 1.1, right)

    def gate_tower(self, m, w, h):
        m.lathe(0, 0, 0, [(w * 0.5, 0), (w * 0.43, h)], "plaster", CLAY, 14, 5)
        m.lathe(0, h * 0.58, 0, [(w * 0.468, 0), (w * 0.452, 0.42)], "mosaic", 1.0, 14, 5)
        m.round(0, h, 0, w * 0.48, 0.16, w * 0.48, "plaster", 14, CLAY, skip=(), top="paving")
        for i in range(9):
            a = i * tau / 9
            m.lathe(w * 0.42 * cos(a), h + 0.16, w * 0.42 * sin(a), [(0.17, 0), (0.16, 0.16), (0, 0.36)], "plaster", CLAY, 6, 1)
        m.dome(0, h + 0.14, 0, w * 0.27, 0.85, "glaze", TURQUOISE, 12, 3, True)

    lintel = ("mosaic", 1.0)


class Oriental(Kit):
    shed_roof, shed_tint = "glaze", GREY

    def hall(self, m, x, z, w, h, d, roof=0.8, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False):
        m.place(x, 0, z, angle)
        tint = JADE if grand else GREY
        m.box(0, y, 0, w + 0.3, 0.13, d + 0.3, "marble" if grand else "ashlar", 0.95)
        y += 0.13
        tall = h if h <= 1.25 else h * 0.56
        n = max(3, round(w / 0.55) // 2 * 2 + 1)
        turned = side == "E"
        timber(m, 0, y, 0, w, tall, d, n, parts="wp" if turned else "pwd", sides="FBEW")
        if turned:                                           # Tor an der Schmalseite
            m.picture((w / 2 + 0.045, y + 0.04, 0), EAST, min(0.8, d * 0.5), tall * 0.84, "red_door", crop=(.05, .06, .95, 1))
        eave = 0.24
        if h > 1.25:
            m.swept_roof(0, y + tall, 0, w, d, 0.6, tint=tint, eave=eave, ridge=max(0.0, w - d), lift=0.17, rows=3, cols=8, open_top=0.42)
            k = 0.74
            top = y + tall + 0.24
            timber(m, 0, top, 0, w * k, h - tall - 0.16, d * k, max(3, n - 2), parts="p")
            m.swept_roof(0, top + h - tall - 0.16, 0, w * k, d * k, roof * 0.85, tint=tint, eave=eave, ridge=max(0.3, (w - d) * 0.9), lift=0.18, cols=8)
        else:
            m.swept_roof(0, y + tall, 0, w, d, min(roof, d * 0.6), tint=tint, eave=eave, ridge=max(0.3, w - d * 0.7), lift=0.17, cols=8)
        if stripe:
            for s in (-1, 1):
                m.banner(s * w * 0.29, y + tall - 0.05, d / 2 + 0.05, 0.3, tall * 0.75)
        m.place()

    def tower(self, m, x, z, w, h, battle=False, flag=True, y=0.05):
        low = h * 0.62
        m.box(x, y, z, w, low, w, "ashlar", taper=w * 0.07)
        m.box(x, y + low, z, w * 1.04, 0.09, w * 1.04, "beam", RED, skip=())
        timber(m, x, y + low + 0.08, z, w * 0.8, h * 0.38, w * 0.8, 3 if w > 0.9 else 1, parts="p")
        m.swept_roof(x, y + h + 0.08, z, w * 0.8, w * 0.8, w * 0.7, tint=GREY if battle else JADE, eave=0.26, lift=0.16)
        m.gold(x, y + h + w * 0.7, z, 0.05, 0.2)
        if flag:
            m.flag(x, y + h + w * 0.7, z, 0.95, 0.46, 0.3)

    def corner(self, m, x, z, h, r=0.42):
        self.tower(m, x, z, r * 2, h * 1.12, True, False)

    def wall(self, m, x, z, w, d, h, sides="S"):
        garden_wall(m, x, z, w, d, h)

    def gate(self, m, z, h=1.4):
        for s in (-1, 1):
            m.box(s * 0.6, 0.05, z, 0.4, 1.0, 0.5, "ashlar")
            m.box(s * 0.38, 0.07, z + 0.36, 0.05, 0.86, 0.36, "planks", (1.0, 0.3, 0.2), skip=())
            lantern(m, s * 0.6, 0.74, z + 0.34, 1.3)
        m.box(0, 1.02, z, 1.64, 0.1, 0.6, "beam", RED, skip=())
        timber(m, 0, 1.12, z, 1.4, h - 1.0, 0.44, 5, parts="p")
        m.swept_roof(0, 1.12 + h - 1.0, z, 1.4, 0.44, 0.42, tint=GREY, eave=0.24, ridge=1.05, lift=0.15)
        m.banner(0, 1.1 + h - 1.0, z + 0.27, 0.46, 0.44)

    def tree(self, m, x, z, s=1.0):
        plum_tree(m, x, z, s=1.15 * s)

    def sign(self, m, x, z, y=1.15, w=0.3):
        m.banner(x, y, z, w, 0.6)
        lantern(m, x + w * 1.1, y - 0.3, z + 0.08, 1.3)

    def big_wall(self, m, long, d, h):
        stone = (0.72, 0.78, 0.84)
        m.box(0, 0, 0, long, 0.42, d, "ashlar", 0.95)
        m.box(0, 0, 0, long, h, d * 0.86, "ashlar", stone)
        m.box(0, h, 0, long, 0.1, d, "beam", RED, skip=(), top="paving")
        for s in (-1, 1):
            for i in range(4):
                m.box(-long / 2 + long * (i + 0.5) / 4, h + 0.1, s * (d / 2 - 0.1), long / 4 * 0.6, 0.2, 0.17, "ashlar", stone)
            y, z = h + 0.28, s * (d / 2 - 0.1)
            for q in (-1, 1):
                m.face([(-long / 2, y, z + q * 0.18), (long / 2, y, z + q * 0.18), (long / 2, y + 0.16, z), (-long / 2, y + 0.16, z)], "glaze", GREY, outward=(0, 0.1, q))
            for q in (-1, 1):
                m.face([(q * long / 2, y, z - 0.18), (q * long / 2, y, z + 0.18), (q * long / 2, y + 0.16, z)], "beam", outward=(q, 0, 0))
        for s, right in ((1, FRONT), (-1, BACK)):
            m.banner(0, h * 0.94, s * d * 0.44, 0.44, 1.15, right)

    def gate_tower(self, m, w, h):
        low = h * 0.7
        m.box(0, 0, 0, w, low, w, "ashlar", (0.72, 0.78, 0.84), taper=w * 0.05)
        m.box(0, low, 0, w * 0.98, 0.12, w * 0.98, "beam", RED, skip=())
        timber(m, 0, low + 0.12, 0, w * 0.74, h - low, w * 0.74, 3, parts="p")
        m.swept_roof(0, h + 0.12, 0, w * 0.74, w * 0.74, 0.95, tint=GREY, eave=w * 0.13, lift=0.18)
        m.gold(0, h + 1.02, 0, 0.09, 0.3)

    lintel = ("beam", RED)


class Frontier(Kit):
    shed_roof, shed_tint = "slate", SHINGLE

    def hall(self, m, x, z, w, h, d, roof=0.9, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False):
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        log_box(m, 0, y, 0, w, h, d)
        m.gable(0, y + h, 0, w, d, roof, "slate", 0.16, wall="planks", stripe=stripe, tint=SHINGLE)
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            for low in ((0.2, 0.62) if h > 1.35 else (0.42,)):
                offs = spread(long, 0.92, door if q == side and low < 0.5 else None, 0.62)
                if grand:
                    for off in offs:
                        m.gothic(*at(q, off, y + h * low, 0.02), 0.42, h * (0.34 if h > 1.35 else 0.5), SIDE[q])
                else:
                    shutters(m, at, q, offs, y + h * low, 0.34, 0.36)
        if door is not None:
            tall = min(0.9, h * 0.8)
            m.picture(at(side, door, y + 0.03, 0.03), SIDE[side], tall * 0.66, tall, "plank_door", crop=(.06, .06, .94, 1))
        m.place()

    def tower(self, m, x, z, w, h, battle=False, flag=True, y=0.05):
        if battle:
            blockhouse(m, x, z, w * 0.86, y, h * 0.7)
            top = y + h * 0.7 + 1.2
        else:
            log_box(m, x, y, z, w, h * 0.72, w)
            m.box(x, y + h * 0.72, z, w * 1.12, 0.08, w * 1.12, "planks", skip=())
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((x + a * w * 0.42, y + h * 0.72, z + b * w * 0.42), (x + a * w * 0.42, y + h, z + b * w * 0.42), 0.09)
                m.beam((x - w * 0.42, y + h * 0.72 + 0.26, z + a * w * 0.44), (x + w * 0.42, y + h * 0.72 + 0.26, z + a * w * 0.44), 0.05)
                m.beam((x + a * w * 0.44, y + h * 0.72 + 0.26, z - w * 0.42), (x + a * w * 0.44, y + h * 0.72 + 0.26, z + w * 0.42), 0.05)
            m.hip(x, y + h + 0.05, z, w * 0.95, w * 0.95, w * 0.75, "slate", 0.13, tint=SHINGLE)
            top = y + h + w * 0.75
        if flag:
            m.flag(x, top, z, 0.95, 0.46, 0.3)

    def corner(self, m, x, z, h, r=0.42):
        blockhouse(m, x, z, r * 1.75, h=h * 0.72)

    def wall(self, m, x, z, w, d, h, sides="S"):
        if w > d:
            palisade(m, x - w / 2, z, x + w / 2, z, h)
        else:
            palisade(m, x, z - d / 2, x, z + d / 2, h)

    def gate(self, m, z, h=1.4):
        for s in (-1, 1):
            m.beam((s * 0.6, 0.05, z), (s * 0.6, h + 0.2, z), 0.18)
            m.banner(s * 0.6, h * 0.92, z + 0.11, 0.25, h * 0.55)
            m.box(s * 0.46, 0.07, z + 0.28, 0.06, 0.9, 0.42, "planks", skip=())
        m.beam((-0.84, h + 0.05, z), (0.84, h + 0.05, z), 0.15)
        m.box(0, h + 0.14, z, 1.7, 0.05, 0.4, "slate", SHINGLE, skip=())

    def tree(self, m, x, z, s=1.0):
        pine(m, x, z, 1.6 * s)

    def sign(self, m, x, z, y=1.15, w=0.3):
        m.banner(x, y, z, w, 0.6)

    def big_wall(self, m, long, d, h):
        m.box(0, 0, 0, long, 0.45, d, "rubble")
        n = 9
        for s in (-1, 1):
            for i in range(n):
                a = -long / 2 + long * (i + 0.5) / n
                m.lathe(a, 0.3, s * d * 0.33, [(long / n * 0.54, 0), (long / n * 0.52, h - 0.3 + 0.1 * (i % 3)), (0, h + 0.12 + 0.1 * (i % 3))], "beam", (1.5, 1.3, 1.05) if i % 2 else (1.25, 1.1, 0.9), 5, 1)
            m.beam((-long / 2, h * 0.7, s * d * 0.47), (long / 2, h * 0.7, s * d * 0.47), 0.12)
        m.box(0, h - 0.5, 0, long, 0.08, d * 0.5, "planks", skip=())
        for s, right in ((1, FRONT), (-1, BACK)):
            m.banner(0, h * 0.95, s * d * 0.535, 0.44, 1.1, right)

    def gate_tower(self, m, w, h):
        log_box(m, 0, 0, 0, w * 0.82, h * 0.68, w * 0.82)
        m.box(0, h * 0.68, 0, w, 0.1, w, "planks", skip=())
        log_box(m, 0, h * 0.68 + 0.1, 0, w * 0.88, h * 0.32, w * 0.88, base=False)
        at = walls(0, 0, w * 0.88, w * 0.88)
        for q in "FBEW":
            for off in (-0.4, 0.4):
                m.picture(at(q, off, h * 0.82, 0.02), SIDE[q], 0.3, 0.2, "dark")
        m.hip(0, h + 0.18, 0, w * 0.86, w * 0.86, 0.9, "slate", w * 0.07, tint=SHINGLE)

    lintel = ("beam", 1.1)


# --- Entwuerfe ---
def settlement(k, m):
    """Kleines Dorf: Vorratshaus, zwei Huetten, Brunnen und Marktstand."""
    k.ground(m, 4.6, 4.4)
    k.hall(m, -0.35, -1.15, 2.5, 1.15, 1.35, 0.95, stripe=True)
    if isinstance(k, Steppe):
        yurt(m, -1.42, 0.85, 0.62, 0.58)
        yurt(m, 1.5, -0.55, 0.55, 0.55)
    else:
        k.hall(m, -1.45, 0.75, 1.25, 0.82, 0.98, 0.65, side="E", angle=TURNED)
        k.hall(m, 1.6, -0.75, 1.3, 0.82, 0.98, 0.65, side="E", angle=TURNED)
    stall(m, 1.35, 1.0)
    well(m, 0.1, 0.85)
    cart(m, 0.35, 1.7, angle=0.3)
    sacks(m, -0.55, -0.1)
    m.crate(0.45, -0.15, 0.27)
    m.barrel(0.78, -0.12)
    fence(m, [(-2.1, 1.95), (-0.75, 1.95)], tint=k.fence_tint)
    k.tree(m, 2.0, 1.75, 0.85)
    m.flag(-2.05, 0.05, 1.95, 1.7, 0.46, 0.32)


def town_center(k, m):
    """Rathaus mit Turm am Marktplatz."""
    k.ground(m, 5.6, 5.4)
    k.hall(m, -0.45, -1.35, 3.1, 1.75, 1.6, 1.0, stripe=True)
    k.tower(m, 1.7, -1.2, 1.0, 3.0)
    k.hall(m, -2.0, 0.55, 1.7, 1.0, 1.05, 0.7, side="E", angle=TURNED)
    stall(m, 1.1, 0.75, 0.95)
    stall(m, 2.15, 0.75, 0.95, 1)
    stall(m, 1.65, 1.9, 0.95, 1)
    m.lathe(0, 0.05, 0.95, [(0.52, 0), (0.52, 0.2), (0.43, 0.2), (0.43, 0.1)], "ashlar", 1.0, 14, 3)
    m.round(0, 0.06, 0.95, 0.43, 0.1, 0.43, "metal", 14, WATER)
    m.round(0, 0.05, 0.95, 0.08, 0.55, 0.06, "marble", 8)
    m.gold(0, 0.58, 0.95, 0.09, 0.24)
    cart(m, -0.35, 2.05, angle=-0.2)
    sacks(m, 0.55, 2.15)
    m.crate(-0.95, 0.05, 0.3)
    m.barrel(-1.15, 1.75)
    for s in (-1, 1):
        m.flag(s * 2.4, 0.05, 2.35, 1.9, 0.38, 0.3)
    k.tree(m, -2.2, 1.85, 0.9)


def farm(k, m):
    """Scheune mit Tor im Giebel, Heu und Wagen; im Spiel steht davor der Acker."""
    k.ground(m, 3.3, 3.1)
    k.hall(m, -0.3, -0.45, 1.9, 1.15, 1.5, 0.95, side="E", angle=TURNED, thatch=True)
    k.shed(m, 1.0, -0.55, 0.9, 0.85, 1.2, bays=1)
    haystack(m, 1.0, -0.6, 0.36, 0.6)
    haystack(m, 1.15, 0.7, 0.3, 0.5)
    cart(m, 0.45, 1.15, "hay", 0.15)
    sacks(m, -1.35, 0.75)
    trough(m, -0.75, 1.2)
    fence(m, [(-1.5, 1.42), (-0.2, 1.42)], tint=k.fence_tint)
    m.flag(1.45, 0.05, 1.35, 1.5, -0.4, 0.3)
    if not isinstance(k, Oriental):
        m.banner(-0.3, 1.5, 0.545, 0.34, 0.3)


def granary(k, m):
    """Speicher: zwei runde Silos und ein Lagerhaus."""
    k.ground(m, 3.9, 3.3)
    k.hall(m, -0.6, -0.6, 2.1, 1.1, 1.35, 0.85, stripe=True)
    for x, z, h in ((1.15, -0.75, 1.55), (1.25, 0.45, 1.25)):
        m.lathe(x, 0.05, z, [(0.54, 0), (0.54, 0.16)], "rubble", 1.0, 14, 4)
        if isinstance(k, Steppe):
            m.lathe(x, 0.2, z, [(0.5, 0), (0.46, h)], "plaster", CLAY, 14, 3)
            m.dome(x, 0.18 + h, z, 0.5, 0.5, "plaster", CLAY, 14, 3)
        else:
            wall = {"Europe": ("planks", 1.0), "Mediterranean": ("plaster", OCHRE), "Oriental": ("plaster", 1.0), "Frontier": ("planks", 1.1)}[type(k).__name__]
            m.lathe(x, 0.2, z, [(0.48, 0), (0.48, h)], *wall, 14, 4)
            roof = {"Europe": ("thatch", 1.0), "Mediterranean": ("pantile", 1.0), "Oriental": ("glaze", GREY), "Frontier": ("slate", SHINGLE)}[type(k).__name__]
            m.lathe(x, 0.16 + h, z, [(0.62, 0), (0.32, 0.3), (0, 0.62)], *roof, 14, 3)
        m.lathe(x, 0.2 + h * 0.62, z, [(0.5, 0), (0.495, 0.2)], "cloth", 1.0, 14, 5, player=True)
        m.picture((x, 0.24, z + 0.51), FRONT, 0.3, 0.42, "plank_door", crop=(.08, .08, .92, 1))
    cart(m, -1.0, 1.05, angle=0.1)
    sacks(m, 0.05, 0.5)
    sacks(m, 0.35, 1.05)
    m.lathe(-0.35, 0.05, 1.25, [(0.32, 0), (0, 0.26)], "thatch", (1.0, 0.85, 0.35), 10, 2)
    m.flag(-1.8, 0.05, 1.45, 1.6, 0.42, 0.3)


def university(k, m):
    """Hof mit Hauptbau, Seitenfluegeln, Sternwarte und Himmelskugel."""
    k.ground(m, 5.0, 4.5)
    k.hall(m, 0, -1.35, 3.0, 1.55, 1.35, 0.95, grand=True)
    k.hall(m, -1.75, 0.35, 1.9, 1.05, 1.05, 0.7, door=None, side="E", angle=TURNED, grand=True)
    if isinstance(k, Oriental):
        k.tower(m, 1.75, 0.0, 1.05, 2.5)
    else:
        m.round(1.75, 0.05, 0.0, 0.66, 0.25, 0.62, "ashlar", 14, k.paving)
        cell = {"Europe": ("ashlar", 1.0), "Mediterranean": ("plaster", CREAM), "Steppe": ("brick", BRICK), "Frontier": ("planks", 1.1)}[type(k).__name__]
        m.lathe(1.75, 0.05, 0.0, [(0.58, 0), (0.55, 2.0)], *cell, 14, 4)
        m.lathe(1.75, 2.02, 0.0, [(0.55, 0), (0.66, 0.07), (0.66, 0.15), (0.58, 0.15)], "marble", 1.0, 14, 4)
        m.dome(1.75, 2.17, 0.0, 0.6, 0.62, "metal", (0.25, 0.7, 0.58), 14, 4)
        m.beam((1.75, 2.4, 0.2), (1.95, 2.95, 0.75), 0.15, (1.0, 0.65, 0.12), "metal")    # Fernrohr
        for h in (0.55, 1.25):
            m.arched(1.75, h, 0.568, 0.34, 0.5)
        k.sign(m, 1.75, 0.57, 1.98, 0.3)
    armillary(m, 0.05, 0.55)
    for x, z in ((-0.75, 1.55), (0.75, 1.55)):
        m.box(x, 0.05, z, 0.62, 0.16, 0.2, "ashlar", skip=(0,))
        m.box(x - 0.1, 0.21, z, 0.2, 0.05, 0.15, "cloth", player=True)
        m.box(x + 0.12, 0.21, z, 0.18, 0.07, 0.14, "planks", (1.0, 0.3, 0.2))
    herbs(m, -0.45, 0.4 + 0.75, 0.6, 0.3)
    k.trees(m, [(-2.1, 1.8), (2.05, 1.5)], 0.95)
    for s in (-1, 1):
        k.sign(m, s * 0.62, -0.6, 1.35, 0.28)
    m.flag(1.3, 0.05, 2.0, 1.7, 0.42, 0.3)


def hospital(k, m):
    """Pflegehaus mit Kraeutergarten, Zelten und Brunnen."""
    k.ground(m, 4.8, 4.3)
    k.hall(m, -0.4, -1.15, 3.1, 1.5, 1.4, 0.95, grand=True, stripe=True)
    k.hall(m, 1.7, -0.6, 1.7, 0.95, 1.0, 0.65, side="E", angle=TURNED)
    for i, z in enumerate((0.45, 1.05, 1.65)):
        herbs(m, -1.55, z, 1.2, 0.4)
    tent(m, 0.05, 1.35, 0.95, 0.85, 0.8)
    tent(m, 1.2, 1.35, 0.95, 0.85, 0.8)
    well(m, -0.62, 1.55)
    for x in (0.7, ):                                        # Trage
        m.box(x, 0.22, 0.45, 0.72, 0.05, 0.28, "cloth", 1.0, skip=())
        for b in (-0.14, 0.14):
            m.beam((x - 0.5, 0.24, 0.45 + b), (x + 0.5, 0.24, 0.45 + b), 0.035)
        for a in (-0.3, 0.3):
            m.beam((x + a, 0.05, 0.45), (x + a, 0.24, 0.45), 0.05)
    pot(m, -2.15, 0.1, s=1.1)
    k.tree(m, 2.05, 0.95, 0.85)
    m.flag(2.15, 0.05, 1.9, 1.7, -0.44, 0.3)
    m.flag(-2.2, 0.05, 1.95, 1.7, 0.44, 0.3)


def stable(k, m):
    """Langer Stall mit offenen Boxen und Koppel."""
    k.ground(m, 4.7, 4.3)
    k.hall(m, -1.3, -1.1, 1.6, 1.15, 1.5, 0.9, stripe=False)
    k.shed(m, 0.95, -1.2, 2.5, 1.1, 1.2, bays=4)
    for i in range(3):                                       # Boxentueren
        x = 0.05 + 0.6 * i
        m.box(x, 0.05, -0.68, 0.5, 0.42, 0.05, "planks", 1.15)
        horse(m, x, -1.05, TURNED, ((1.0, 0.7, 0.45), (0.45, 0.32, 0.25), (2.0, 1.9, 1.7))[i])
    haystack(m, 1.85, -1.15, 0.27, 0.55)
    fence(m, [(-0.6, 1.85), (2.1, 1.85), (2.1, -0.1), (-0.6, -0.1), (-0.6, 0.85)], tint=k.fence_tint)
    horse(m, 0.35, 0.65, 0.5, (0.8, 0.5, 0.3), 1.05)
    horse(m, 1.45, 1.15, 2.6, (0.5, 0.35, 0.28), 1.05)
    trough(m, 1.35, 0.2)
    trough(m, -1.3, 0.05, fill="thatch")
    cart(m, -1.55, 1.0, "hay", -0.1)
    k.sign(m, -1.75, -0.28, 1.12, 0.3)
    k.sign(m, -0.75, -0.28, 1.12, 0.3)
    m.flag(-2.1, 0.05, 1.85, 1.7, 0.46, 0.32)
    k.tree(m, -1.2, 1.75, 0.75)


def archery_range(k, m):
    """Schuetzenhaus und Schiessbahn mit Zielscheiben."""
    k.ground(m, 4.9, 4.6)
    k.hall(m, -1.35, -1.1, 1.7, 1.15, 1.6, 0.9, stripe=True)
    k.wall(m, 1.0, -1.95, 2.6, 0.24, 0.85, "S")
    for i, x in enumerate((0.15, 1.0, 1.85)):
        big_target(m, x, -1.45, 1.05)
        m.beam((x - 0.42, 0.09, -0.9), (x - 0.42, 0.09, 1.2), 0.05, 1.2)
    m.beam((2.27, 0.09, -0.9), (2.27, 0.09, 1.2), 0.05, 1.2)
    m.beam((-0.3, 0.09, 1.2), (2.3, 0.09, 1.2), 0.06, (3, 2.8, 2.4))
    k.shed(m, 1.0, 1.7, 2.3, 0.9, 0.7, bays=3)
    bow_rack(m, -1.0, 0.6)
    dummy(m, -1.9, 0.45)
    big_target(m, -1.75, 1.35, 0.85)
    m.barrel(-0.55, 1.1)
    for i in range(4):
        m.beam((-0.55 + 0.03 * (i - 1.5), 0.2, 1.1), (-0.55 + 0.07 * (i - 1.5), 0.62, 1.1 + 0.03 * i), 0.02, 1.5)
    m.flag(2.25, 0.05, -1.55, 1.7, -0.42, 0.3)
    m.flag(-2.25, 0.05, 2.05, 1.7, 0.42, 0.3)


def siege_factory(k, m):
    """Werkhof mit offener Halle, Schmiede, Kran und Katapulten."""
    k.ground(m, 5.6, 5.1)
    k.hall(m, -1.45, -1.35, 2.1, 1.45, 1.8, 1.0, stripe=True)
    k.shed(m, 1.25, -1.5, 2.6, 1.45, 1.4, bays=2)
    catapult(m, 1.25, -1.3, 0.0, 0.95)
    forge(m, -2.2, 0.35)
    catapult(m, 0.35, 0.95, -0.35, 1.25)
    crane(m, 1.75, 0.35, 1.7, 0.85, -0.5)
    wood_pile(m, -1.6, 1.75, 5)
    wood_pile(m, 1.45, 1.95, 5)
    stones(m, -0.55, 1.75)
    stones(m, 0.95, -0.25)
    wheel(m, -0.5, 0.33, -0.36, 0.28)
    m.crate(2.3, 1.4, 0.34)
    m.crate(-0.75, 0.2, 0.3)
    k.sign(m, -2.2, -0.35, 1.35, 0.34)
    k.sign(m, -0.72, -0.35, 1.35, 0.34)
    m.flag(-2.55, 0.05, 2.25, 1.8, 0.5, 0.34)
    m.flag(2.55, 0.05, 2.25, 1.8, -0.5, 0.34)


def fortress(k, m):
    """Starke Burg: Mauerring, vier Ecktuerme, Wohnturm im Hof."""
    k.ground(m, 5.6, 5.4)
    k.enclose(m, 4.2, 3.9, 0, 1.25)
    for a in (-1, 1):
        k.corner(m, a * 2.1, 1.95, 1.95, 0.52)
        k.corner(m, a * 2.1, -1.95, 2.15, 0.52)
        m.flag(a * 2.1, 2.25 if not isinstance(k, (Europe, Steppe)) else 1.95, 1.95, 1.35, 0.5, 0.34)
    k.gate(m, 1.97, 1.7)
    k.hall(m, 0.45, -0.95, 1.9, 1.5, 1.2, 0.8, stripe=True)
    k.tower(m, -0.95, -0.85, 1.15, 3.1, True)
    k.sign(m, -0.95, -0.14 if isinstance(k, Steppe) else -0.22, 1.7, 0.42)
    catapult(m, 1.2, 0.75, -0.6, 0.75)
    m.crate(-1.45, 0.6, 0.3)
    m.barrel(-1.15, 0.65)
    stones(m, -1.3, 1.1)
    dummy(m, 0.45, 0.55)


def tower(k, m):
    """Wehrturm; im Spiel hoeher als breit."""
    w = 2.0
    if isinstance(k, Europe):
        m.box(0, 0, 0, w, 0.3, w, "rubble", taper=0.05)
        m.box(0, 0, 0, w * 0.84, 3.5, w * 0.84, "ashlar")
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(a * w * 0.4, 0, b * w * 0.4, 0.3, 2.6, 0.3, "ashlar", 0.95, taper=0.04)
        m.box(0, 3.5, 0, w * 0.98, 0.14, w * 0.98, "ashlar", 1.06, skip=(), top="paving")
        m.battlements(0, 3.64, 0, w * 0.98, w * 0.98, size=0.24, tall=0.24, thick=0.15)
        m.box(0, 3.6, 0, w * 0.55, 0.55, w * 0.55, "plaster")
        m.hip(0, 4.2, 0, w * 0.55, w * 0.55, 1.05, "slate", 0.13)
        top = 5.2
        edge = w * 0.42
    elif isinstance(k, Mediterranean):
        med_tower(m, 0, 0, w * 0.86, 3.6, SAND, 0, True)
        m.box(0, 0, 0, w, 0.45, w, "ashlar", SAND, taper=0.04)
        m.battlements(0, 3.68, 0, w * 0.96, w * 0.96, size=0.24, tall=0.24, thick=0.15, tint=SAND)
        m.box(0, 3.6, 0, w * 0.5, 0.6, w * 0.5, "plaster", OCHRE)
        m.hip(0, 4.27, 0, w * 0.5, w * 0.5, 0.45, "pantile", 0.15)
        top = 4.7
        edge = w * 0.43
    elif isinstance(k, Steppe):
        mud_tower(m, 0, 0, w * 0.42, 3.4, 0, CLAY, 9)
        m.lathe(0, 2.45, 0, [(w * 0.448, 0), (w * 0.435, 0.5)], "mosaic", 1.0, 14, 4)
        m.lathe(0, 3.4, 0, [(w * 0.26, 0), (w * 0.26, 0.45)], "plaster", SAND, 12, 2)
        m.dome(0, 3.85, 0, w * 0.28, 0.9, "glaze", TURQUOISE, 12, 3, True)
        m.round(0, 0, 0, w * 0.5, 0.25, w * 0.48, "ashlar", 14, SAND)
        top = 4.7
        edge = w * 0.44
    elif isinstance(k, Oriental):
        m.box(0, 0, 0, w, 2.3, w, "ashlar", (0.72, 0.78, 0.84), taper=0.14)
        m.box(0, 2.3, 0, w * 0.92, 0.1, w * 0.92, "beam", RED, skip=())
        timber(m, 0, 2.4, 0, w * 0.68, 0.7, w * 0.68, 3, parts="p")
        m.swept_roof(0, 3.1, 0, w * 0.68, w * 0.68, 0.55, tint=GREY, eave=0.28, lift=0.17, rows=3, open_top=0.4)
        timber(m, 0, 3.33, 0, w * 0.5, 0.5, w * 0.5, 1, parts="p")
        m.swept_roof(0, 3.83, 0, w * 0.5, w * 0.5, 0.75, tint=GREY, eave=0.28, lift=0.17)
        m.gold(0, 4.55, 0, 0.07, 0.24)
        top = 4.6
        edge = w * 0.46
    else:
        k.gate_tower(m, w * 0.98, 3.3)
        top = 4.3
        edge = w * 0.42
    m.flag(0, top, 0, 0.8, 0.62, 0.38)
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(0, 2.05, q * edge, 0.5, 1.15, right)
    m.picture((0, 0.02, 1.005 if isinstance(k, Steppe) else edge + 0.03), FRONT, 0.5, 0.75, "plank_door", crop=(.08, .08, .92, 1))
    if isinstance(k, Europe):
        for q in "FBEW":
            m.gothic(*walls(0, 0, w * 0.84, w * 0.84)(q, 0, 2.5, 0.012), 0.5, 0.85, SIDE[q])
    # auf Spielhoehe bringen: der Turm soll die Hauptstadt nicht ueberragen
    m.parts = {name: [((p[0], p[1] * 0.78, p[2]), *rest) for p, *rest in part] for name, part in m.parts.items()}


BARRIER = 2.2                                                # Entwurfsmass gegenueber Spielmass bei Mauer und Tor


def wall(k, m):
    k.big_wall(m, 1.06 * BARRIER, 0.42 * BARRIER, 1.14 * BARRIER)
    m.shrink, m.quarter = 1 / BARRIER, True


def gate(k, m):
    """Torturm, Gegenpfosten und Sturz; das Torblatt ist ein eigenes Modell."""
    k.gate_tower(m, 0.9 * BARRIER, 1.42 * BARRIER)
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(0, 1.0 * BARRIER, q * 0.44 * BARRIER, 0.5, 1.2, right)
    cell, tint = k.lintel
    x = -1.95 * BARRIER
    m.box(x, 0, 0, 0.17 * BARRIER, 1.5 * BARRIER, 0.4 * BARRIER, cell, tint, skip=(0,))
    m.box((x - 0.4 * BARRIER) / 2, 1.42 * BARRIER, 0, 1.6 * BARRIER, 0.17 * BARRIER, 0.36 * BARRIER, cell, tint, skip=())
    top, mid = 1.59 * BARRIER, (x - 0.4 * BARRIER) / 2
    if isinstance(k, Oriental):
        m.swept_roof(mid - 0.05, top, 0, 1.55 * BARRIER, 0.3 * BARRIER, 0.45, tint=GREY, eave=0.2, ridge=1.3 * BARRIER, lift=0.12, rows=2)
    elif isinstance(k, Frontier):
        m.gable(mid, top, 0, 1.6 * BARRIER, 0.4 * BARRIER, 0.35, "slate", 0.1, tint=SHINGLE, wall="planks")
    elif isinstance(k, Mediterranean):
        m.gable(mid, top, 0, 1.6 * BARRIER, 0.4 * BARRIER, 0.3, "pantile", 0.08, wall="ashlar", wall_tint=SAND)
    elif isinstance(k, Steppe):
        for i in range(7):
            m.lathe(mid + (i - 3) * 0.5, top, 0, [(0.17, 0), (0.16, 0.16), (0, 0.36)], "plaster", CLAY, 6, 1)
    else:
        m.battlements(mid, top, 0, 1.6 * BARRIER, 0.36 * BARRIER, size=0.26, tall=0.24, thick=0.16)
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(mid, 1.56 * BARRIER, q * 0.18 * BARRIER, 0.6, 0.42, right)
    m.shrink, m.quarter, m.centered = 1 / BARRIER, True, False


def gate_leaf(k, m):
    """Zwei Torfluegel aus Bohlen mit Eisenbaendern; Ursprung wie beim Turm."""
    low, high, tall, t = -1.865 * BARRIER, -0.45 * BARRIER, 0.84 * BARRIER, 0.075 * BARRIER
    red = isinstance(k, Oriental)
    mid, w = (low + high) / 2, high - low
    m.box(mid, 0, 0, w, tall, t * 0.7, "planks", (1.0, 0.3, 0.2) if red else 1.1, skip=(0,))
    m.box(mid, 0, 0, 0.07, tall, t, "beam", 0.7)
    for h in (0.12, 0.45, 0.78):
        m.box(mid, tall * h, 0, w, 0.12, t, "metal", (1.0, 0.65, 0.12) if red else 0.45, skip=())
    for q, right in ((1, FRONT), (-1, BACK)):
        for s in (-1, 1):
            m.picture((mid + s * 0.2, tall * 0.55, q * (t * 0.5 + 0.004)), right, 0.16, 0.16, "gold", [(0.5 + 0.5 * cos(-a * tau / 10), 0.5 + 0.5 * sin(-a * tau / 10)) for a in range(10)])
            x = mid + s * w * 0.27
            m.face([(x - 0.24, tall * 0.98, q * (t * 0.5 + 0.004)), (x + 0.24, tall * 0.98, q * (t * 0.5 + 0.004)), (x + 0.24, tall * 0.62, q * (t * 0.5 + 0.004)), (x, tall * 0.5, q * (t * 0.5 + 0.004)), (x - 0.24, tall * 0.62, q * (t * 0.5 + 0.004))],
                   "cloth", player=True, outward=(0, 0, q))
    m.shrink, m.quarter, m.centered = 1 / BARRIER, True, False


def dock(k, m):
    """Hafen: Lagerhaus am Ufer, zwei Stege, Kran, Fischerboot dazwischen."""
    w, d = 4.6, 4.6
    top = 0.27
    for x, z, a, b in ((0, -1.45, w, 1.7), (-1.72, 0.85, 1.15, 2.9), (1.72, 0.85, 1.15, 2.9)):
        m.box(x, top - 0.14, z, a, 0.14, b, "planks", 1.05, skip=())
    for x, zs in ((-2.2, (-2.2, -0.8, 0.7, 2.2)), (2.2, (-2.2, -0.8, 0.7, 2.2)), (-1.24, (-0.6, 0.8, 2.2)), (1.24, (-0.6, 0.8, 2.2)), (0, (-0.68,))):
        for z in zs:
            m.beam((x, -0.5, z), (x, top + 0.2, z), 0.15, 0.9)
            m.lathe(x, top + 0.2, z, [(0.1, 0), (0, 0.08)], "beam", 0.8, 6, 1)
    k.hall(m, -0.95, -1.5, 2.2, 1.1, 1.25, 0.85, y=top, stripe=True)
    crane(m, 1.55, -0.95, 1.6, 0.95, -2.2, top)
    boat(m, 0.05, 0.85, angle=TURNED, s=1.15)
    m.barrel(1.0, -1.75, y=top)
    m.barrel(1.28, -1.62, y=top)
    m.crate(1.9, -1.8, 0.34, top)
    m.crate(-1.9, 0.35, 0.3, top)
    m.crate(-1.55, 0.3, 0.24, top)
    m.barrel(1.95, 0.5, y=top)
    for i in range(4):                                       # Netze zum Trocknen
        m.beam((-2.05, top, 1.0 + 0.32 * i), (-2.05, top + 0.55, 1.0 + 0.32 * i), 0.04)
    m.beam((-2.05, top + 0.55, 0.95), (-2.05, top + 0.55, 2.0), 0.035)
    for i in range(6):
        m.beam((-2.05, top + 0.5, 1.0 + 0.17 * i), (-1.8, top + 0.02, 1.05 + 0.17 * i), 0.018, (1.8, 1.6, 1.2))
    m.lathe(1.72, top, 1.95, [(0.13, 0), (0.1, 0.5), (0.17, 0.55), (0.17, 0.62), (0, 0.62)], "planks", 1.0, 8, 1)    # Leuchtfeuer
    m.lathe(1.72, top + 0.62, 1.95, [(0.12, 0), (0.09, 0.12), (0, 0.3)], "plaster", (1.0, 0.42, 0.05), 7, 1)
    m.flag(-1.72, top, 2.1, 1.6, 0.46, 0.32)
    m.flag(1.95, top, 1.2, 1.6, -0.46, 0.32)


KITS = {"": Europe(), "mediterranean/": Mediterranean(), "central_asia/": Steppe(), "east_asia/": Oriental(), "north_america/": Frontier()}
TYPES = {"settlement_06": settlement, "town_center_06": town_center, "farm_06": farm, "granary_06": granary, "university_06": university, "hospital_06": hospital,
         "stable_06": stable, "archery_range_06": archery_range, "siege_factory_06": siege_factory, "fortress_06": fortress, "tower_06": tower, "wall_06": wall,
         "gate_06": gate, "gate_leaf_06": gate_leaf, "dock_06": dock}
DESIGNS = {region + name: (lambda m, k=kit, f=design: f(k, m)) for region, kit in KITS.items() for name, design in TYPES.items()}
