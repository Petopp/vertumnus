"""Gebaeude der Epoche 7 (Renaissance) fuer alle fuenf Bauregionen. Alles selbst entworfen.

Nur Wohnhaus, Stall, Schiessplatz und Belagerungswerkstatt haben im Spiel eine eigene Stufe 7.
Europa: Backstein mit Treppengiebeln. Mittelmeer: Loggien. Zentralasien: Ziegelbauten mit Fliesentoren.
Ostasien: Hallen mit Saeulengang. Nordamerika: weisse Kolonialhaeuser und rote Scheunen."""
from math import cos, pi, sin, tau

from textured_buildings import chimney, dummy
from textured_kits import (BRICK, TURNED, Europe, Frontier, Kit, Mediterranean, Oriental, Steppe, big_target, bow_rack, cart, crane, fence, forge, haystack, herbs,
                           horse, sacks, spread, stall, trough, well, wheel)
from textured_regions import (CLAY, CREAM, EAST, FRONT, GREY, JADE, OCHRE, RED, ROSE, SAND, SHINGLE, SIDE, TURQUOISE, arcade, cypress, garden_wall, iwan, lantern, openings,
                              pine, plum_tree, pole_banner, pot, stone_chimney, timber, walls, wood_pile, yurt)

WHITE, BARN = (1.0, 1.0, 0.96), (0.95, 0.3, 0.2)
BRONZE, IRON = (0.5, 0.29, 0.1), (0.3, 0.32, 0.36)
SASH = (0.2, 0.34, 0.68, 0.98)                               # Glasausschnitt des Rundbogenfensters
GRASS = (0.22, 0.42, 0.12)


def sash(m, at, side, offs, y, w=0.32, h=0.46, trim="marble", tint=1.0, shutters=False):
    """Hohes Glasfenster mit Sturz, Bank und auf Wunsch Laeden in Spielerfarbe."""
    for off in offs:
        m.picture(at(side, off, y, 0.02), SIDE[side], w, h, "round", crop=SASH, tint=tint)
        for b, over in ((-0.02, 0.05), (h + 0.02, 0.05)):
            m.beam(at(side, off - w / 2 - over, y + b, 0.02), at(side, off + w / 2 + over, y + b, 0.02), 0.06, 1.0, trim)
        for s in (-1, 1):
            m.beam(at(side, off + s * w / 2, y, 0.015), at(side, off + s * w / 2, y + h, 0.015), 0.045, 1.0, trim)
            if shutters:
                a, b = off + s * (w / 2 + 0.03), off + s * (w / 2 + 0.17)
                p, q = at(side, a, y, 0.02), at(side, b, y, 0.02)
                n = at(side, 0, 0, 1.0)
                o = at(side, 0, 0, 0.0)
                m.face([p, q, (q[0], q[1] + h, q[2]), (p[0], p[1] + h, p[2])], "cloth", player=True, outward=tuple(n[k] - o[k] for k in range(3)))


def tube(m, p, q, profile, cell="metal", tint=1.0, sides=10):
    """Liegendes Rohr von p nach q; profile: (Anteil der Laenge, Radius)."""
    d = [q[k] - p[k] for k in range(3)]
    size = sum(c * c for c in d) ** 0.5
    d = [c / size for c in d]
    a = [-d[2], 0.0, d[0]]
    n = (a[0] ** 2 + a[2] ** 2) ** 0.5 or 1.0
    a = [c / n for c in a]
    b = [a[1] * d[2] - a[2] * d[1], a[2] * d[0] - a[0] * d[2], a[0] * d[1] - a[1] * d[0]]
    rings = [[tuple(p[k] + d[k] * size * t + r * (a[k] * cos(i * tau / sides) + b[k] * sin(i * tau / sides)) for k in range(3)) for i in range(sides)] for t, r in profile]
    for (t, r), low, high in zip(profile, rings, rings[1:]):
        for i in range(sides):
            j, g = (i + 1) % sides, (i + 0.5) * tau / sides
            m.face([low[i], low[j], high[j], high[i]], cell, tint, outward=tuple(a[k] * cos(g) + b[k] * sin(g) for k in range(3)))
    for ring, s, color in ((rings[0], -1, tint), (rings[-1], 1, (0.06, 0.06, 0.06))):
        m.face(ring, cell if s < 0 else "plaster", color, outward=tuple(c * s for c in d))


def cannon(m, x, z, angle=0.0, s=1.0, tint=BRONZE):
    m.place(x, 0, z, angle)
    for b in (-0.1, 0.1):
        m.beam((-0.55 * s, 0.1, b * s), (0.12 * s, 0.05 + 0.27 * s, b * s), 0.09 * s, 1.1)
        wheel(m, 0.02 * s, 0.05 + 0.23 * s, (b + (0.11 if b > 0 else -0.11)) * s, 0.23 * s)
    m.beam((0.02 * s, 0.05 + 0.23 * s, -0.24 * s), (0.02 * s, 0.05 + 0.23 * s, 0.24 * s), 0.07 * s)
    tube(m, (-0.36 * s, 0.05 + 0.3 * s, 0), (0.72 * s, 0.05 + 0.5 * s, 0), [(0, 0.06 * s), (0.02, 0.125 * s), (0.42, 0.105 * s), (0.44, 0.12 * s), (0.5, 0.095 * s), (0.9, 0.075 * s), (0.93, 0.1 * s), (1, 0.1 * s)], "plaster", tint)
    m.place()


def balls(m, x, z, r=0.09, y=0.05):
    for level in range(3):
        for i in range(3 - level):
            for j in range(3 - level):
                m.lathe(x + (i + level / 2) * 2 * r, y + level * r * 1.5, z + (j + level / 2) * 2 * r, [(r * 0.5, 0), (r, r), (r * 0.6, r * 1.8), (0, r * 2)], "plaster", IRON, 7, 1)


def furnace(m, x, z, cell="brick", tint=1.0, h=1.15):
    """Schmelzofen mit hohem Schlot, Glut und Gussrinne."""
    m.lathe(x, 0.05, z, [(0.62, 0), (0.6, h * 0.55), (0.34, h), (0.24, h + 0.15), (0.2, h + 1.0), (0.26, h + 1.02), (0.26, h + 1.1), (0.14, h + 1.1)], cell, tint, 12, 3)
    m.round(x, h + 1.0, z, 0.2, 0.1, 0.2, "plaster", 10, (0.05, 0.05, 0.05))
    for y, r in ((0.32, 0.625), (0.62, 0.61)):
        m.lathe(x, y, z, [(r, 0), (r, 0.06)], "metal", IRON, 12, 3)
    m.arched(x, 0.08, z + 0.625, 0.46, 0.46, "open")
    m.lathe(x, 0.08, z + 0.58, [(0.15, 0), (0.1, 0.12), (0, 0.24)], "plaster", (1.0, 0.36, 0.04), 7, 1)
    m.box(x, 0.05, z + 1.0, 0.18, 0.08, 0.8, "ashlar", 0.7)
    m.box(x, 0.06, z + 1.0, 0.1, 0.085, 0.76, "plaster", (1.0, 0.45, 0.05))


def coach(m, x, z, angle=0.0):
    """Kutsche in Spielerfarbe."""
    m.place(x, 0, z, angle)
    m.box(0, 0.24, 0, 0.62, 0.42, 0.36, "cloth", player=True, skip=())
    m.box(0, 0.66, 0, 0.7, 0.05, 0.42, "beam", 0.7, skip=())
    m.box(0, 0.2, 0, 0.98, 0.05, 0.3, "beam", 0.8, skip=())
    for s in (-1, 1):
        for a, r in ((-0.34, 0.2), (0.38, 0.16)):
            wheel(m, a, 0.05 + r, s * 0.23, r)
        m.picture((0, 0.42, s * 0.186), (s * 1.0, 0.0, 0.0), 0.3, 0.2, "round", crop=SASH)
        m.beam((0.45, 0.22, s * 0.08), (1.0, 0.24, s * 0.08), 0.03)
    m.place()


def vane(m, x, y, z):
    m.beam((x, y, z), (x, y + 0.42, z), 0.03, 1.0, "metal")
    m.beam((x - 0.2, y + 0.3, z), (x + 0.2, y + 0.3, z), 0.03, (1.0, 0.65, 0.12), "metal")
    m.gold(x, y + 0.38, z, 0.07, 0.14)


def round_fence(m, x, z, r, tint=1.1, count=12):
    """Reitplatz; vorn bleibt eine Luecke."""
    m.lathe(x, 0.05, z, [(r, 0), (0, 0.02)], "plaster", (0.95, 0.72, 0.42), 16, 4)
    fence(m, [(x + r * sin(a), z + r * cos(a)) for a in (pi * (0.14 + 1.72 * i / count) for i in range(count + 1))], 0.34, tint=tint)


def butt(m, x, z, w):
    """Erdwall als Kugelfang."""
    for s, y in ((1, 0.0), (-1, 0.0)):
        m.face([(x - w / 2, 0.05, z + s * 0.42), (x + w / 2, 0.05, z + s * 0.42), (x + w / 2 - 0.12, 0.8, z + s * 0.1), (x - w / 2 + 0.12, 0.8, z + s * 0.1)], "thatch", GRASS, outward=(0, 0.4, s))
        m.face([(x + s * w / 2, 0.05, z - 0.42), (x + s * w / 2, 0.05, z + 0.42), (x + s * (w / 2 - 0.12), 0.8, z + 0.1), (x + s * (w / 2 - 0.12), 0.8, z - 0.1)], "thatch", GRASS, outward=(s, 0.3, 0))
    m.face([(x - w / 2 + 0.12, 0.8, z - 0.1), (x + w / 2 - 0.12, 0.8, z - 0.1), (x + w / 2 - 0.12, 0.8, z + 0.1), (x - w / 2 + 0.12, 0.8, z + 0.1)], "thatch", GRASS, outward=(0, 1, 0))


# --- Bauweisen der Renaissance ---
class Europe7(Europe):
    shed_roof = "slate"

    def hall(self, m, x, z, w, h, d, roof=0.9, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False, gate=False):
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        m.box(0, y, 0, w + 0.08, 0.2, d + 0.08, "ashlar")
        m.box(0, y, 0, w, h, d, "brick")
        for b in ((h * 0.52, h) if h > 1.5 else (h,)):
            m.box(0, y + b - 0.07, 0, w + 0.1, 0.09, d + 0.1, "ashlar", 1.05, skip=())
        for a in (-1, 1):                                    # Eckquader
            for b in (-1, 1):
                for i in range(int(h / 0.26)):
                    k = 0.26 if i % 2 else 0.18
                    m.box(a * (w / 2 - k / 2 + 0.025), y + 0.2 + 0.26 * i, b * (d / 2 - k / 2 + 0.025), k, 0.2, k, "ashlar", 1.05, skip=())
        m.gable(0, y + h, 0, w, d, roof, "slate", 0.1, wall="brick", stripe=stripe)
        n = 5
        for s in (-1, 1):                                    # Treppengiebel
            for i in range(n):
                wide = d * (1 - i / n) + 0.1
                m.box(s * (w / 2 + 0.03), y + h + roof * i / n, 0, 0.22, roof / n + 0.1, wide, "brick", skip=())
                m.box(s * (w / 2 + 0.03), y + h + roof * (i + 1) / n + 0.1, 0, 0.27, 0.05, wide + 0.04, "ashlar", 1.08, skip=())
            sash(m, walls(0, 0, w + 0.28, d), "E" if s > 0 else "W", (0,), y + h + roof * 0.2, 0.28, roof * 0.36)
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            for low, tall in (((0.17, 0.29), (0.6, 0.28)) if h > 1.5 else ((0.34, 0.44),)):
                sash(m, at, q, spread(long, 0.52, door if q == side and low < 0.5 else None, 0.5 if not gate else 0.62), y + h * low, 0.28, h * tall)
        if door is not None:
            tall = min(0.92, h * (0.48 if h > 1.5 else 0.82))
            m.door(*at(side, door, y + 0.02, 0.05), tall * (1.0 if gate else 0.72), tall, SIDE[side])
        m.place()

    def house(self, m):
        m.ground(3.1, 2.9)
        self.hall(m, -0.5, -0.2, 2.0, 1.95, 1.5, 0.95, side="E", angle=TURNED)
        self.hall(m, 0.95, -0.35, 1.05, 1.1, 1.5, 0.75, stripe=True)
        chimney(m, 0.75, 1.75, -0.75, 0.75)
        m.awning(0.95, 1.02, 0.42, 0.9, 0.36, 0.14)
        m.banner(-0.5, 1.98, 0.93, 0.2, 0.52)
        self.tree(m, 1.25, 1.05, 0.8)
        herbs(m, 0.45, 1.2, 0.7, 0.28)
        m.barrel(-1.35, 0.95)
        m.flag(-1.4, 0.05, 1.25, 1.6, 0.4, 0.3)


class Mediterranean7(Mediterranean):
    def hall(self, m, x, z, w, h, d, roof=0.5, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False, gate=False):
        m.place(x, 0, z, angle)
        at, tint = walls(0, 0, w, d), ROSE if h > 1.5 else CREAM
        m.box(0, y, 0, w + 0.08, 0.24, d + 0.08, "marble")
        m.box(0, y, 0, w, h, d, "plaster", tint)
        for b in ((h * 0.52, h) if h > 1.5 else (h,)):
            m.box(0, y + b - (0.06 if b < h else 0.17), 0, w + 0.1, 0.1, d + 0.1, "marble", skip=())
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):    # Pilaster
            for s in (-1, 1):
                a = s * (long / 2 - 0.06)
                m.beam(at(q, a, y, 0.01), at(q, a, y + h, 0.01), 0.12, 1.0, "marble")
            for low, tall in (((0.17, 0.28), (0.6, 0.3)) if h > 1.5 else ((0.32, 0.5),)):
                openings(m, at, q, spread(long, 0.52, door if q == side and low < 0.5 else None, 0.5 if not gate else 0.62), y + h * low, 0.36, h * tall)
        roof = min(roof, d * 0.34)
        if side == "E" or stripe:
            m.gable(0, y + h, 0, w, d, roof, "pantile", 0.15, wall="plaster", stripe=stripe, wall_tint=tint)
        else:
            m.hip(0, y + h + 0.05, 0, w, d, roof, "pantile", 0.18, max(0.3, w - d))
        if door is not None:
            tall = min(0.92, h * (0.48 if h > 1.5 else 0.8))
            m.door(*at(side, door, y + 0.02, 0.05), tall * (1.0 if gate else 0.72), tall, SIDE[side])
        m.place()

    def house(self, m):
        m.ground(3.1, 2.9)
        self.hall(m, -0.2, -0.45, 2.3, 1.85, 1.4, 0.5)
        arcade(m, -0.2, 0.05, 0.62, 2.3, 0.86, 3, CREAM, 0.38)
        m.box(0.62, 1.95, -0.5, 0.85, 0.75, 0.85, "plaster", OCHRE)                      # Dachlaube
        openings(m, walls(0.62, -0.5, 0.85, 0.85), "F", (-0.2, 0.2), 2.28, 0.34, 0.38, "open")
        openings(m, walls(0.62, -0.5, 0.85, 0.85), "E", (-0.2, 0.2), 2.28, 0.34, 0.38, "open")
        m.hip(0.62, 2.72, -0.5, 0.85, 0.85, 0.34, "pantile", 0.13)
        m.banner(-0.75, 1.82, 0.28, 0.3, 0.55)
        m.banner(0.35, 1.82, 0.28, 0.3, 0.55)
        for i, x in enumerate((-1.3, -0.55, 0.15, 0.9)):
            pot(m, x, 0.98, s=1.0 + 0.15 * (i % 2))
        m.lathe(1.2, 0.05, 0.75, [(0.26, 0), (0.26, 0.16), (0.2, 0.16), (0.2, 0.08)], "marble", 1.0, 10, 2)
        m.round(1.2, 0.06, 0.75, 0.2, 0.08, 0.2, "metal", 10, (0.2, 0.55, 0.75))
        m.round(1.2, 0.05, 0.75, 0.05, 0.36, 0.03, "marble", 7)
        cypress(m, 1.32, -0.2, 1.7)
        cypress(m, -1.38, 0.55, 1.4)
        m.flag(1.36, 0.05, 1.25, 1.6, -0.4, 0.3)


class Steppe7(Steppe):
    def hall(self, m, x, z, w, h, d, roof=0.5, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False, gate=False):
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        m.box(0, y, 0, w + 0.06, 0.18, d + 0.06, "ashlar", SAND)
        m.box(0, y, 0, w, h, d, "brick", BRICK)
        m.box(0, y + h - 0.12, 0, w + 0.05, 0.16, d + 0.05, "mosaic", skip=())
        m.box(0, y + h + 0.03, 0, w - 0.06, 0.03, d - 0.06, "plaster", SAND)
        top, r = y + h + 0.05, min(0.5, d * 0.34)
        for off in spread(w - 0.4, 1.2):
            m.lathe(off, top, 0, [(r, 0), (r, 0.2)], "mosaic", 1.0, 12, 3)
            m.dome(off, top + 0.2, 0, r * 1.05, r * 1.5, "glaze", TURQUOISE, 12, 3, True)
            m.gold(off, top + 0.16 + r * 1.5, 0, 0.045, 0.2)
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            for off in spread(long, 0.56, door if q == side else None, 0.62):
                m.picture(at(q, off, y + 0.2, 0.012), SIDE[q], 0.42, h * 0.62, "moorish", crop=(0.04, 0.04, 0.96, 1))
        if stripe:
            for s in (-1, 1):
                p = at("F", s * (w / 2 - 0.2), y + h - 0.12, 0.03)
                m.banner(*p, 0.28, h * 0.62)
        if door is not None:
            if side == "F":
                iwan(m, door, y, d / 2 + 0.06, 0.95, h + 0.32, 0.3)
            else:
                m.picture(at(side, door, y + 0.02, 0.03), EAST, 0.7, h * 0.86, "moorish", crop=(0.02, 0.02, 0.98, 1))
        m.place()

    def house(self, m):
        m.box(0, 0, 0, 3.1, 0.07, 2.9, "paving", SAND, taper=0.05)
        self.hall(m, 0.25, -0.6, 2.3, 1.15, 1.35, stripe=True)
        m.box(-1.0, 0.05, 0.55, 0.12, 0.6, 1.1, "brick", BRICK)
        m.box(-0.65, 0.05, 1.1, 0.8, 0.6, 0.12, "brick", BRICK)
        for a, b, w, d in ((-1.0, 0.55, 0.16, 1.14), (-0.65, 1.1, 0.84, 0.16)):
            m.box(a, 0.62, b, w, 0.08, d, "mosaic", skip=())
        yurt(m, 0.95, 0.72, 0.52, 0.5)
        pot(m, -0.55, 0.45, s=1.3)
        pot(m, -0.25, 0.8, plant=False, s=1.3)
        pole_banner(m, -1.35, 1.2, 1.5)


class Oriental7(Oriental):
    def hall(self, m, x, z, w, h, d, roof=0.8, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False, gate=False):
        """Halle hinter einem offenen Saeulengang, Marmorsockel und gruene Dachziegel."""
        porch = 0.34 if side == "F" else 0.0
        Oriental.hall(self, m, x, z - porch / 2, w, h, d - porch, roof, door, side, angle, stripe, True, y)
        if not porch or angle:
            return
        m.box(x, y, z + d / 2 - 0.02, w + 0.3, 0.13, porch + 0.34, "marble")
        front, tall = z + d / 2 + 0.06, min(h, 1.25) * (1.0 if h <= 1.25 else 0.56 * h / 1.25)
        n = max(3, round(w / 0.55) // 2 * 2 + 1)
        for i in range(n + 1):
            a = x - w / 2 + w * i / n
            m.lathe(a, y + 0.13, front, [(0.075, 0), (0.05, 0.05), (0.045, tall * 0.86)], "beam", RED, 8, 1)
        m.beam((x - w / 2 - 0.1, y + 0.11 + tall * 0.88, front), (x + w / 2 + 0.1, y + 0.11 + tall * 0.88, front), 0.09, RED)
        m.face([(x - w / 2 - 0.2, y + 0.3 + tall, front - 0.34), (x + w / 2 + 0.2, y + 0.3 + tall, front - 0.34), (x + w / 2 + 0.26, y + 0.08 + tall * 0.94, front + 0.22), (x - w / 2 - 0.26, y + 0.08 + tall * 0.94, front + 0.22)], "glaze", JADE, outward=(0, 1, 0.4))
        for s in (-1, 1):
            lantern(m, x + s * w * 0.32, y + tall * 0.62, front, 1.2)

    def house(self, m):
        m.ground(3.1, 2.9)
        self.hall(m, -0.15, -0.5, 1.95, 1.75, 1.35, 0.75)
        Oriental.hall(self, m, 1.1, 0.55, 0.85, 0.72, 0.75, 0.5, side="F")
        garden_wall(m, -1.42, 0.55, 0.12, 1.5, 0.45)
        garden_wall(m, -0.95, 1.28, 0.9, 0.12, 0.45)
        plum_tree(m, -1.0, 0.85, s=1.1)
        m.lathe(-0.3, 0.05, 0.9, [(0.27, 0), (0.27, 0.09), (0.2, 0.09)], "rubble", 1.0, 10, 2)
        m.round(-0.3, 0.06, 0.9, 0.21, 0.05, 0.21, "metal", 10, (0.2, 0.55, 0.65))
        for s in (-1, 1):
            m.banner(-0.15 + s * 0.68, 1.0, 0.0, 0.26, 0.55)
        m.flag(1.38, 0.05, 1.25, 1.6, -0.4, 0.3)


class Frontier7(Frontier):
    fence_tint = 1.1

    def hall(self, m, x, z, w, h, d, roof=0.9, door=0.0, side="F", angle=0.0, stripe=False, grand=False, y=0.05, thatch=False, gate=False):
        """grand: weisses Kolonialhaus; sonst rote Scheune mit weissen Leisten."""
        m.place(x, 0, z, angle)
        at = walls(0, 0, w, d)
        cell, tint = ("plaster", WHITE) if grand else ("planks", BARN)
        m.box(0, y, 0, w + 0.05, 0.16, d + 0.05, "brick" if grand else "rubble")
        m.box(0, y, 0, w, h, d, cell, tint)
        m.gable(0, y + h, 0, w, d, roof, "slate", 0.15, wall=cell, wall_tint=tint, stripe=stripe, tint=SHINGLE if grand else GREY)
        for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
            if grand:                                        # Stuelpschalung
                for i in range(1, int((h - 0.1) / 0.13)):
                    m.beam(at(q, -long / 2, y + 0.13 + 0.13 * i, -0.005), at(q, long / 2, y + 0.13 + 0.13 * i, -0.005), 0.022, (0.62, 0.62, 0.6), "plaster")
            for s in (-1, 1):
                m.beam(at(q, s * (long / 2 - 0.02), y, 0.005), at(q, s * (long / 2 - 0.02), y + h, 0.005), 0.085, WHITE, "marble")
            m.beam(at(q, -long / 2, y + h - 0.04, 0.005), at(q, long / 2, y + h - 0.04, 0.005), 0.085, WHITE, "marble")
            for low, tall in (((0.17, 0.27), (0.62, 0.25)) if h > 1.5 else ((0.36, 0.38),)):
                sash(m, at, q, spread(long, 0.62, door if q == side and low < 0.5 else None, 0.55 if not gate else 0.72), y + h * low, 0.26, h * tall, shutters=grand)
        if not grand:                                        # Heuluke im Giebel
            for s, q in ((1, "E"), (-1, "W")):
                m.picture(at(q, 0, y + h + 0.05, 0.02), SIDE[q], 0.42, roof * 0.42, "plank_door", crop=(.08, .08, .92, 1))
        if door is not None:
            tall = min(0.92, h * (0.48 if h > 1.5 else 0.8))
            wide = tall * (1.05 if gate else 0.62)
            p = at(side, door, y + 0.03, 0.03)
            if gate:
                for s in (-1, 1):
                    m.picture(at(side, door + s * wide / 4, y + 0.03, 0.03), SIDE[side], wide / 2, tall, "plank_door", crop=(.08, .08, .92, 1))
            else:
                m.picture(p, SIDE[side], wide, tall, "plank_door", crop=(.08, .08, .92, 1))
            for s in (-1, 1):
                m.beam(at(side, door + s * wide / 2, y, 0.03), at(side, door + s * wide / 2, y + tall + 0.05, 0.03), 0.075, WHITE, "marble")
            m.beam(at(side, door - wide / 2 - 0.05, y + tall + 0.06, 0.03), at(side, door + wide / 2 + 0.05, y + tall + 0.06, 0.03), 0.09, WHITE, "marble")
        m.place()

    def house(self, m):
        m.ground(3.1, 2.9)
        self.hall(m, -0.05, -0.45, 2.3, 1.7, 1.4, 0.85, grand=True)
        for s in (-1, 1):
            chimney(m, -0.05 + s * 0.85, 2.15, -0.6, 0.85)
        m.box(-0.05, 0.05, 0.55, 1.1, 0.12, 0.62, "planks", 1.05)                        # Vorbau mit weissen Saeulen
        for a in (-0.45, 0.45):
            m.round(-0.05 + a, 0.15, 0.76, 0.055, 0.82, 0.045, "marble", 8)
        m.gable(-0.05, 0.98, 0.52, 1.05, 0.62, 0.22, "slate", 0.08, wall="plaster", tint=SHINGLE)
        m.beam((-0.62, 0.95, 0.76), (0.52, 0.95, 0.76), 0.08, WHITE, "marble")
        for a, b in ((-1.45, -0.5), (0.4, 1.45)):            # Lattenzaun
            n = int((b - a) / 0.13)
            for i in range(n + 1):
                m.beam((a + (b - a) * i / n, 0.05, 1.25), (a + (b - a) * i / n, 0.36, 1.25), 0.05, WHITE, "marble")
            m.beam((a, 0.25, 1.23), (b, 0.25, 1.23), 0.03, WHITE, "marble")
        pine(m, 1.3, 0.55, 1.5)
        herbs(m, -1.0, 0.75, 0.6, 0.3)
        m.flag(-1.4, 0.05, 1.05, 1.7, 0.42, 0.3)


# --- Gebaeude ---
def house(k, m):
    k.house(m)


def stable(k, m):
    """Gestuet: Stallgebaeude mit grossem Tor, Boxenfluegel, Reitplatz und Kutsche."""
    k.ground(m, 4.7, 4.3)
    k.hall(m, -1.05, -1.2, 2.2, 1.25, 1.45, 0.85, stripe=True, gate=True)
    k.shed(m, 1.25, -1.25, 1.95, 1.1, 1.2, bays=3)
    for i in range(3):
        x = 0.63 + 0.62 * i
        m.box(x, 0.05, -0.72, 0.52, 0.42, 0.05, "planks", 1.15)
        horse(m, x, -1.1, TURNED, ((1.0, 0.7, 0.45), (2.0, 1.9, 1.7), (0.45, 0.32, 0.25))[i])
    round_fence(m, 1.0, 0.85, 1.05, k.fence_tint)
    horse(m, 0.75, 0.7, 0.4, (0.8, 0.5, 0.3), 1.05)
    horse(m, 1.35, 1.15, 2.9, (0.5, 0.35, 0.28), 1.05)
    coach(m, -1.35, 0.75, 0.25)
    trough(m, -0.35, 0.05)
    haystack(m, -2.0, 0.0, 0.26, 0.5)
    haystack(m, -1.75, 1.7, 0.3, 0.5)
    k.tree(m, -0.6, 1.75, 0.8)
    m.flag(-2.2, 0.05, 1.95, 1.7, 0.46, 0.32)
    m.flag(2.2, 0.05, -0.35, 1.7, -0.42, 0.3)


def archery_range(k, m):
    """Schuetzengilde: zweigeschossiges Gildehaus, Schiessbahn mit Erdwall und ueberdachtem Stand."""
    k.ground(m, 4.9, 4.6)
    k.hall(m, -1.45, -1.05, 1.5, 1.8, 1.55, 0.8, stripe=True)
    butt(m, 0.95, -1.75, 2.6)
    for i, x in enumerate((0.1, 0.95, 1.8)):
        big_target(m, x, -1.2, 1.0)
        m.beam((x - 0.42, 0.09, -0.75), (x - 0.42, 0.09, 1.1), 0.05, 1.2)
    m.beam((2.22, 0.09, -0.75), (2.22, 0.09, 1.1), 0.05, 1.2)
    for i in range(4):                                       # offener Schuetzenstand
        for z in (1.2, 1.95):
            m.beam((-0.2 + 2.3 * i / 3, 0.05, z), (-0.2 + 2.3 * i / 3, 0.95, z), 0.075)
    for z in (1.2, 1.95):
        m.beam((-0.25, 0.95, z), (2.15, 0.95, z), 0.07)
    m.gable(0.95, 0.96, 1.575, 2.4, 0.75, 0.32, k.shed_roof, 0.1, tint=k.shed_tint, wall="planks")
    for i in range(3):                                       # Schiessluken: Tische mit Armbruesten
        x = 0.1 + 0.85 * i
        m.box(x, 0.05, 1.25, 0.5, 0.32, 0.16, "planks", 1.1)
        m.beam((x, 0.41, 1.36), (x, 0.41, 1.1), 0.045, 1.3)
        m.beam((x - 0.15, 0.41, 1.14), (x + 0.15, 0.41, 1.14), 0.03, 0.6)
    bow_rack(m, -1.55, 0.4)
    dummy(m, -1.95, 1.05)
    big_target(m, -1.2, 1.35, 0.8)
    m.barrel(-0.65, 0.35)
    for x in (-2.25, 2.25):
        m.flag(x, 0.05, 2.05, 1.8, -0.46 if x > 0 else 0.46, 0.32)
    k.tree(m, -0.62, 1.85, 0.8)


def siege_factory(k, m):
    """Geschuetzgiesserei: Halle, Schmelzofen, Kran, Kanonen und Kugeln."""
    k.ground(m, 5.6, 5.1)
    k.hall(m, -1.5, -1.3, 2.2, 1.25, 1.8, 0.95, stripe=True, gate=True)
    cell = {"Europe7": ("brick", 1.0), "Mediterranean7": ("ashlar", SAND), "Steppe7": ("plaster", CLAY), "Oriental7": ("ashlar", 1.0), "Frontier7": ("rubble", 1.0)}[type(k).__name__]
    furnace(m, 0.55, -1.35, *cell)
    k.shed(m, 1.95, -1.6, 1.3, 1.3, 1.3, bays=1)
    cannon(m, 1.85, -1.5, TURNED, 0.9)
    cannon(m, -0.95, 0.95, TURNED + 0.35, 1.35)
    cannon(m, 0.65, 1.05, TURNED - 0.2, 1.35)
    crane(m, 1.55, 0.35, 1.7, 0.8, -0.6, load=False)
    tube(m, (1.75, 0.95, 0.8), (2.6, 0.95, 0.8), [(0, 0.06), (0.03, 0.13), (0.5, 0.1), (0.92, 0.08), (1, 0.1)], "plaster", BRONZE)      # Rohr am Kran
    balls(m, -0.25, 1.75)
    balls(m, -2.2, 0.35)
    balls(m, 1.6, 1.65)
    for i in range(3):                                       # fertige Rohre
        tube(m, (-2.35, 0.17, 1.15 + 0.27 * i), (-1.5, 0.17, 1.15 + 0.27 * i), [(0, 0.06), (0.03, 0.125), (0.5, 0.1), (0.92, 0.08), (1, 0.1)], "plaster", BRONZE if i % 2 else IRON)
    wood_pile(m, 2.05, 1.95, 4)
    m.crate(2.4, 1.15, 0.32)
    m.barrel(-0.25, -0.3)
    m.barrel(0.0, -0.22)
    m.flag(-2.55, 0.05, 2.25, 1.8, 0.5, 0.34)
    m.flag(2.55, 0.05, 2.3, 1.8, -0.5, 0.34)


KITS = {"": Europe7(), "mediterranean/": Mediterranean7(), "central_asia/": Steppe7(), "east_asia/": Oriental7(), "north_america/": Frontier7()}
TYPES = {"house_07": house, "stable_07": stable, "archery_range_07": archery_range, "siege_factory_07": siege_factory}
DESIGNS = {region + name: (lambda m, k=kit, f=design: f(k, m)) for region, kit in KITS.items() for name, design in TYPES.items()}
