"""Panzer fuer tools/textured_machines.py."""
from math import cos, pi, sin, tau

import textured_buildings as kit
from textured_machines import BLACK, EAST, GLOW, IRON, PALE, SLATE, WEST, mix
from textured_siege import axles, rails, tracks


def barrel(m, name, y, z, long, r, tint, brake=False, x=0.0, sleeve=0.45, parent="Turret", glow=False, back=0.45):
    m.node(name, (x, y, z), parent)
    m.pipe([(x, y, z + 0.1), (x, y, z - 0.25), (x, y, z - 0.26), (x, y, z - long * sleeve), (x, y, z - long * sleeve - 0.02), (x, y, z - long)], [r * 2.3, r * 2.0, r * 1.3, r * 1.25, r, r * 0.9], "plaster", mix(tint, IRON, 0.35), 9)
    if brake:
        m.pipe([(x, y, z - long + 0.05), (x, y, z - long - 0.28)], r * 1.7, "plaster", mix(tint, IRON, 0.55), 8)
    end = z - long - (0.28 if brake else 0.0)
    m.pipe([(x, y, end + 0.02), (x, y, end - 0.012)], r * 0.65, "plaster", GLOW if glow else (0.03, 0.03, 0.03), 8)
    m.recoil(name, back)
    m.use(parent)


def side_mark(m, y, z, w, h, x, lean=0.0):
    """Feld in Spielerfarbe auf beiden Turmseiten."""
    for s in (-1, 1):
        m.face([(s * x, y, z - w / 2), (s * x, y, z + w / 2), (s * (x - lean), y + h, z + w / 2), (s * (x - lean), y + h, z - w / 2)], "cloth", player=True, outward=(s, 0.2 if lean else 0, 0))


def hatch(m, x, y, z, r=0.24):
    m.lathe(x, y, z, [(r, 0), (r, 0.12), (0, 0.13)], "plaster", (0.4, 0.42, 0.36), 10, 1)
    m.picture((x, y + 0.135, z + r * 0.8), (1.0, 0.0, 0.0), r * 1.6, r * 1.6, "hatch", up=(0, 0, -1.0))


def exhaust(m, y, z, w, tint):
    m.picture((0, y, z), (1.0, 0.0, 0.0), w, 0.75, "grille", up=(0, 0, -1.0), tint=tint)


def a7v(m):
    """Fahrende Festung des Ersten Weltkriegs."""
    tint = (0.62, 0.62, 0.5)
    tracks(m, 0.92, 0.5, -2.9, 2.9, 0.85, 8, tint, 0.26)
    low = [(-0.8, -3.6), (0.8, -3.6), (1.45, -2.4), (1.45, 2.4), (0.8, 3.6), (-0.8, 3.6), (-1.45, 2.4), (-1.45, -2.4)]
    m.slab(low, [(x * 0.9, z * 0.97) for x, z in low], "steel", tint, 0.42, 1.75, ())
    m.slab([(x * 0.9, z * 0.97) for x, z in low], [(x * 0.72, z * 0.86) for x, z in low], "steel", tint, 1.75, 2.15, ())
    m.slab([(-0.7, -0.75), (0.7, -0.75), (0.7, 0.75), (-0.7, 0.75)], [(-0.6, -0.65), (0.6, -0.65), (0.6, 0.65), (-0.6, 0.65)], "steel", tint, 2.13, 2.65, ())
    m.box(0, 2.65, 0, 1.3, 0.05, 1.4, "plaster", (0.45, 0.46, 0.38))
    for z, right in ((-0.72, kit.BACK), (0.72, kit.FRONT)):
        m.picture((0, 2.32, z), right, 0.9, 0.2, "bridge", tint=0.6)
    for s, right in ((-1, WEST), (1, EAST)):
        for z in (-1.6, 1.6):                                # Maschinengewehre in Blenden
            m.lathe(s * 1.36, 1.0, z, [(0.26, 0), (0.26, 0.5)], "steel", tint, 9, 1)
            m.pipe([(s * 1.5, 1.25, z), (s * 2.05, 1.22, z - 0.1)], [0.08, 0.05], "plaster", IRON, 6)
        m.picture((s * 1.42, 0.75, 0), right, 0.8, 0.85, "door", tint=tint)
        m.face([(s * 1.45, 1.35, -1.2), (s * 1.45, 1.35, -0.55), (s * 1.4, 1.7, -0.55), (s * 1.4, 1.7, -1.2)], "cloth", player=True, outward=(s, 0.1, 0))
        m.face([(s * 1.45, 1.35, 0.55), (s * 1.45, 1.35, 1.2), (s * 1.4, 1.7, 1.2), (s * 1.4, 1.7, 0.55)], "cloth", player=True, outward=(s, 0.1, 0))
    m.lathe(0, 0.95, -3.4, [(0.34, 0), (0.34, 0.6), (0, 0.68)], "steel", mix(tint, IRON, 0.3), 10, 1)
    barrel(m, "Rohr", 1.28, -3.5, 1.15, 0.085, tint, parent="hull", back=0.3)
    m.pipe([(0.45, 2.65, 0.4), (0.45, 3.5, 0.45)], 0.03, "beam", 0.8, 4)
    m.sheet([[(0.45 + 0.04 * sin(i * 2), 3.45 - 0.2 * j, 0.5 + 0.17 * i) for i in range(5)] for j in range(3)], "cloth", 1.0, lambda i, j: True)


def mark_v(m):
    """Rautenpanzer: Ketten laufen rund um den Rumpf."""
    tint = (0.55, 0.52, 0.38)
    loop = [(-2.0, 0.05), (-3.7, 1.15), (-3.9, 1.5), (-3.6, 1.9), (-2.6, 2.3), (0.6, 2.3), (3.2, 1.5), (3.75, 1.05), (3.7, 0.75), (2.9, 0.05)]
    for s in (-1, 1):
        m.track(s, s * 1.12, 0.52, loop, [(-3.45, 1.52, 0.3, "sprocket"), (3.3, 0.95, 0.32, "sprocket")], tint)
        inner = [(s * 1.41, 0.05 + (y - 0.05) * 0.86 + 0.14, z * 0.9) for z, y in loop]
        m.face(inner, "steel", tint, outward=(s, 0, 0))
        m.slab([(s * 1.4, -1.3), (s * 2.0, -0.9), (s * 2.0, 0.5), (s * 1.4, 0.9)], [(s * 1.4, -1.2), (s * 1.9, -0.8), (s * 1.9, 0.4), (s * 1.4, 0.8)], "steel", tint, 0.75, 1.75, ())
        m.face([(s * 2.01, 0.9, -0.5), (s * 2.01, 0.9, 0.4), (s * 1.93, 1.5, 0.35), (s * 1.93, 1.5, -0.5)], "cloth", player=True, outward=(s, 0.1, 0))
        m.pipe([(s * 1.8, 1.25, -0.8), (s * 1.95, 1.25, -1.1), (s * 2.0, 1.27, -2.1)], [0.16, 0.1, 0.07], "plaster", IRON, 8)
        for i in range(9):                                   # Nietreihen
            m.box(s * 1.42, 1.75, -2.3 + i * 0.5, 0.05, 0.06, 0.06, "plaster", mix(tint, IRON, 0.3), skip=())
    m.slab([(-0.86, -2.7), (0.86, -2.7), (0.86, 3.1), (-0.86, 3.1)], [(-0.86, -2.4), (0.86, -2.4), (0.86, 2.4), (-0.86, 2.4)], "steel", tint, 0.45, 2.0, ())
    m.slab([(-0.72, -2.3), (0.72, -2.3), (0.72, -1.2), (-0.72, -1.2)], [(-0.68, -2.1), (0.68, -2.1), (0.68, -1.25), (-0.68, -1.25)], "steel", tint, 2.0, 2.65, ())
    m.picture((0, 2.2, -2.27), kit.BACK, 0.9, 0.2, "bridge", tint=0.6)
    m.slab([(-0.5, 0.9), (0.5, 0.9), (0.5, 1.7), (-0.5, 1.7)], [(-0.45, 1.0), (0.45, 1.0), (0.45, 1.6), (-0.45, 1.6)], "steel", tint, 2.0, 2.5, ())
    m.beam((-1.4, 2.42, 0.2), (1.4, 2.42, 0.2), 0.22, 1.0)    # Balken zum Freikommen
    m.pipe([(0.2, 2.0, 0.6), (0.2, 2.55, 0.5), (0.2, 2.6, 2.3)], 0.1, "plaster", (0.35, 0.22, 0.16), 7)
    m.clips["walk"] = {}


def halftrack(m):
    """Halbkettenfahrzeug mit Vierlingsflak."""
    tint = (0.46, 0.5, 0.34)
    axles(m, [(-2.2, 0.52, 0.95)], lambda x, y, z: m.tyre(x, y, z, 0.52, 0.3, tint=tint), 0.9)
    tracks(m, 0.98, 0.42, 0.1, 2.85, 0.85, 4, tint, 0.24)
    m.slab([(-0.55, -3.1), (0.55, -3.1), (0.8, -1.3), (-0.8, -1.3)], [(-0.5, -3.0), (0.5, -3.0), (0.75, -1.3), (-0.75, -1.3)], "steel", tint, 0.6, 1.35, ())
    m.picture((0, 0.72, -3.09), kit.BACK, 0.9, 0.55, "grille", tint=tint)
    m.box(0, 0.45, -3.2, 1.7, 0.18, 0.14, "plaster", IRON, skip=())
    for s in (-1, 1):
        m.slab([(s * 0.98 - 0.24, -2.95), (s * 0.98 + 0.24, -2.95), (s * 0.98 + 0.24, -1.3), (s * 0.98 - 0.24, -1.3)], [(s * 0.98 - 0.24, -2.6), (s * 0.98 + 0.24, -2.6), (s * 0.98 + 0.24, -1.6), (s * 0.98 - 0.24, -1.6)], "steel", tint, 0.95, 1.15, ())
        m.lathe(s * 0.62, 1.1, -3.05, [(0.12, 0), (0.12, 0.2), (0, 0.24)], "plaster", (0.9, 0.88, 0.7), 8, 1)
    m.slab([(-0.95, -1.4), (0.95, -1.4), (1.2, -0.2), (1.2, 2.9), (-1.2, 2.9), (-1.2, -0.2)], [(-0.95, -1.15), (0.95, -1.15), (1.25, -0.2), (1.25, 2.95), (-1.25, 2.95), (-1.25, -0.2)], "steel", tint, 0.75, 1.65, (1,), "grip")
    m.box(0, 0.95, 1.1, 2.3, 0.1, 3.4, "deck", 0.85)
    m.picture((0, 1.3, -1.28), kit.BACK, 1.6, 0.3, "bridge", tint=0.8)
    for s in (-1, 1):
        m.face([(s * 1.24, 1.0, 0.3), (s * 1.25, 1.0, 1.6), (s * 1.265, 1.45, 1.6), (s * 1.255, 1.45, 0.3)], "cloth", player=True, outward=(s, 0, 0))
        m.face([(s * 1.2, 1.0, -0.2), (s * 1.2, 1.0, 2.9), (s * 1.25, 1.66, 2.95), (s * 1.25, 1.66, -0.2)], "steel", mix(tint, IRON, 0.4), outward=(-s, 0, 0))
    m.node("Turret", (0, 1.05, 1.3))
    m.lathe(0, 1.04, 1.3, [(0.6, 0), (0.55, 0.2), (0.25, 0.3), (0.25, 0.8)], "plaster", IRON, 10, 1)
    for s in (-1, 1):
        for way in (-1, 1):
            m.face([(s * 0.12, 1.5, 0.9), (s * 0.85, 1.55, 1.1), (s * 0.8, 2.4, 1.05), (s * 0.12, 2.45, 0.85)], "steel", tint, outward=(0, 0, way))
    m.node("Rohr", (0, 1.95, 1.2), "Turret")
    for x in (-0.42, -0.24, 0.24, 0.42):
        m.pipe([(x, 1.85, 1.6), (x, 2.0, 1.0), (x, 2.55, -0.6)], [0.1, 0.07, 0.045], "plaster", IRON, 6)
    m.move_keys("action", "Rohr", [(i / 8, (0, -0.04 * (i % 2), 0.12 * (i % 2))) for i in range(9)])
    m.use()


def battle_tank(m, name):
    """Kampfpanzer des 20. Jahrhunderts."""
    look = {"panzer": ("camo", (0.72, 0.66, 0.46)), "sherman": ("steel", (0.46, 0.5, 0.32)), "leopard": ("camo", (0.45, 0.52, 0.36)), "m1": ("camo", (0.78, 0.69, 0.5))}
    skin, tint = look[name]
    if name == "panzer":
        tracks(m, 1.18, 0.62, -2.9, 2.9, 1.05, 8, tint, 0.32)
        m.slab([(-0.9, -2.7), (0.9, -2.7), (0.9, 2.9), (-0.9, 2.9)], [(-0.9, -2.9), (0.9, -2.9), (0.9, 2.9), (-0.9, 2.9)], skin, tint, 0.35, 1.05, ())
        m.slab([(-1.48, -2.1), (1.48, -2.1), (1.48, 2.8), (-1.48, 2.8)], [(-1.48, -1.95), (1.48, -1.95), (1.48, 2.75), (-1.48, 2.75)], skin, tint, 1.08, 1.6, ())
        m.picture((0.6, 1.22, -2.08), kit.BACK, 0.5, 0.16, "bridge", tint=0.5)
        m.pipe([(-0.6, 1.3, -2.0), (-0.6, 1.3, -2.4)], [0.12, 0.04], "plaster", IRON, 7)
        m.node("Turret", (0, 1.62, 0.0))
        low = [(-0.75, -1.05), (0.75, -1.05), (1.02, -0.4), (1.02, 0.9), (0.7, 1.45), (-0.7, 1.45), (-1.02, 0.9), (-1.02, -0.4)]
        m.slab(low, [(x * 0.95, z * 0.95) for x, z in low], skin, tint, 1.62, 2.35, ())
        m.box(0, 1.72, -1.1, 1.35, 0.56, 0.3, "steel", mix(tint, IRON, 0.2), skip=())
        m.lathe(-0.45, 2.35, 0.55, [(0.33, 0), (0.33, 0.26), (0, 0.28)], skin, tint, 10, 1)
        hatch(m, 0.42, 2.35, 0.4)
        m.box(0, 1.75, 1.6, 1.0, 0.45, 0.36, "steel", tint, skip=())
        side_mark(m, 1.8, 0.25, 0.7, 0.4, 1.03)
        barrel(m, "Rohr", 2.0, -1.2, 3.0, 0.1, tint, True)
        m.use()
        for s in (-1, 1):
            m.pipe([(s * 0.5, 0.9, 2.95), (s * 0.5, 1.75, 2.98)], 0.14, "plaster", IRON, 8)
        exhaust(m, 1.605, 2.6, 1.6, tint)
    elif name == "sherman":
        tracks(m, 1.02, 0.5, -2.6, 2.6, 1.0, 6, tint, 0.27)
        m.slab([(-0.8, -2.4), (0.8, -2.4), (0.8, 2.5), (-0.8, 2.5)], [(-0.8, -2.75), (0.8, -2.75), (0.8, 2.6), (-0.8, 2.6)], skin, tint, 0.4, 0.95, ())
        m.slab([(-1.25, -2.65), (1.25, -2.65), (1.25, 2.6), (-1.25, 2.6)], [(-1.15, -1.45), (1.15, -1.45), (1.15, 2.45), (-1.15, 2.45)], skin, tint, 0.98, 1.85, ())
        m.pipe([(0.5, 1.35, -2.1), (0.5, 1.35, -2.65)], [0.14, 0.04], "plaster", IRON, 7)
        for x in (-0.5, 0.5):
            hatch(m, x, 1.85, -1.1, 0.2)
        m.node("Turret", (0, 1.87, 0.1))
        rows = [(1.0, 0.0), (1.08, 0.2), (1.0, 0.5), (0.8, 0.72), (0, 0.8)]
        m.lathe(0, 1.87, 0.1, rows, "steel", tint, 14, 3)
        m.box(0, 1.98, 1.1, 1.1, 0.5, 0.6, "steel", tint, skip=())
        m.box(0, 1.95, -0.92, 0.95, 0.5, 0.3, "steel", mix(tint, IRON, 0.2), skip=())
        hatch(m, 0.35, 2.62, 0.35, 0.28)
        m.pipe([(0.35, 2.7, 0.0), (0.35, 3.0, -0.05), (0.35, 3.02, -0.7)], [0.05, 0.06, 0.03], "plaster", IRON, 5)
        side_mark(m, 2.1, 1.1, 0.45, 0.3, 0.56)
        for s in (-1, 1):
            m.face([(s * 1.255, 1.1, 0.6), (s * 1.255, 1.1, 1.9), (s * 1.19, 1.6, 1.9), (s * 1.19, 1.6, 0.6)], "cloth", player=True, outward=(s, 0.1, 0))
        barrel(m, "Rohr", 2.25, -1.05, 2.1, 0.09, tint)
        m.use()
        exhaust(m, 1.855, 2.3, 1.4, tint)
    else:
        leo = name == "leopard"
        w = 1.72 if leo else 1.78
        tracks(m, w - 0.36, 0.6, -3.35, 3.3, 1.0, 7, tint, 0.33)
        m.slab([(-1.0, -3.1), (1.0, -3.1), (1.0, 3.3), (-1.0, 3.3)], [(-1.0, -3.6), (1.0, -3.6), (1.0, 3.4), (-1.0, 3.4)], skin, tint, 0.45, 0.95, ())
        m.slab([(-w, -3.6), (w, -3.6), (w, 3.4), (-w, 3.4)], [(-w, -2.2), (w, -2.2), (w, 3.35), (-w, 3.35)], skin, tint, 0.95, 1.4, ())
        for s in (-1, 1):                                    # Kettenschuerzen
            m.box(s * (w + 0.03), 0.62, -0.4, 0.07, 0.5, 5.4, skin, tint, skip=())
            m.face([(s * (w + 0.075), 0.7, -2.6), (s * (w + 0.075), 0.7, -1.5), (s * (w + 0.075), 1.05, -1.5), (s * (w + 0.075), 1.05, -2.6)], "cloth", player=True, outward=(s, 0, 0))
        m.node("Turret", (0, 1.42, -0.1))
        if leo:                                              # Keilturm
            low = [(-0.35, -2.1), (0.35, -2.1), (1.4, -0.9), (1.35, 1.9), (-1.35, 1.9), (-1.4, -0.9)]
            high = [(-0.35, -1.2), (0.35, -1.2), (1.15, -0.6), (1.15, 1.9), (-1.15, 1.9), (-1.15, -0.6)]
        else:                                                # breiter, flacher Turm
            low = [(-0.9, -1.85), (0.9, -1.85), (1.5, -1.1), (1.4, 2.1), (-1.4, 2.1), (-1.5, -1.1)]
            high = [(-0.8, -1.35), (0.8, -1.35), (1.2, -0.8), (1.15, 2.1), (-1.15, 2.1), (-1.2, -0.8)]
        m.slab(low, high, skin, tint, 1.45, 2.15, ())
        m.box(0, 1.6, 2.2, 2.2, 0.42, 0.5, "grip", mix(tint, IRON, 0.5), skip=())
        hatch(m, 0.5, 2.15, 0.4, 0.3)
        hatch(m, -0.5, 2.15, 0.45, 0.26)
        m.box(-0.55, 2.15, -0.6, 0.36, 0.34, 0.42, "steel", mix(tint, IRON, 0.3), skip=())
        m.picture((-0.55, 2.22, -0.822), kit.BACK, 0.26, 0.2, "bridge")
        m.pipe([(0.5, 2.3, 0.3), (0.5, 2.52, 0.1), (0.5, 2.54, -0.7)], [0.05, 0.06, 0.03], "plaster", IRON, 5)
        for x in (-0.9, 0.9):
            m.pipe([(x, 2.15, 1.8), (x, 3.3, 1.95)], [0.025, 0.01], "plaster", BLACK, 4)
        for s in (-1, 1):                                    # Nebelwerfer
            for i in range(3):
                m.pipe([(s * 1.3, 1.85, 0.2 + i * 0.2), (s * 1.62, 2.05, 0.1 + i * 0.2)], 0.07, "plaster", IRON, 6)
        side_mark(m, 1.6, 1.25, 0.95, 0.42, 1.41 if leo else 1.42, 0.1)
        barrel(m, "Rohr", 1.8, -1.7, 3.7 if leo else 3.3, 0.115, tint, back=0.6)
        m.use()
        exhaust(m, 1.405, 3.2, 2.2, tint)
        for x in (-1.2, 1.2):
            m.picture((x, 1.0, 3.41), kit.FRONT, 0.6, 0.3, "grille", tint=tint)


def laser_tank(m):
    """Laserpanzer der Epoche 13: flach, vier Kettenkoerper."""
    tint = (0.58, 0.64, 0.7)
    for z in (-1.75, 1.75):
        tracks(m, 1.45, 0.6, z - 1.35, z + 1.35, 1.0, 3, tint, 0.24)
        for s in (-1, 1):
            m.slab([(s * 1.45 - 0.4, z - 1.2), (s * 1.45 + 0.4, z - 1.2), (s * 1.45 + 0.4, z + 1.2), (s * 1.45 - 0.4, z + 1.2)], [(s * 1.45 - 0.35, z - 0.8), (s * 1.45 + 0.3, z - 0.8), (s * 1.45 + 0.3, z + 0.8), (s * 1.45 - 0.35, z + 0.8)], "steel", tint, 0.85, 1.3, ())
            m.face([(s * 1.865, 0.92, z - 0.7), (s * 1.865, 0.92, z + 0.7), (s * 1.79, 1.2, z + 0.55), (s * 1.79, 1.2, z - 0.55)], "cloth", player=True, outward=(s, 0.2, 0))
    low = [(-0.4, -3.2), (0.4, -3.2), (1.1, -1.6), (1.0, 2.9), (-1.0, 2.9), (-1.1, -1.6)]
    m.slab(low, [(x * 0.75, z * 0.85) for x, z in low], "steel", tint, 0.6, 1.4, (), "grip")
    for s in (-1, 1):
        m.pipe([(s * 0.35, 0.85, -3.2), (s * 1.08, 0.85, -1.6)], 0.04, "plaster", GLOW, 5)
    m.node("Turret", (0, 1.45, 0.3))
    low = [(-0.4, -1.3), (0.4, -1.3), (0.95, -0.2), (0.8, 1.6), (-0.8, 1.6), (-0.95, -0.2)]
    m.slab(low, [(x * 0.6, z * 0.7) for x, z in low], "steel", mix(tint, PALE, 0.4), 1.42, 2.1, ())
    m.picture((0, 1.78, -1.02), kit.BACK, 0.55, 0.18, "glow", up=(0, 0.85, 0.45))
    m.node("Rohr", (0, 1.75, -0.7), "Turret")
    m.pipe([(0, 1.75, -0.6), (0, 1.75, -1.4), (0, 1.75, -1.42), (0, 1.75, -4.2)], [0.26, 0.24, 0.13, 0.11], "steel", mix(tint, SLATE, 0.5), 8)
    for z in (-2.0, -2.8, -3.6):
        m.pipe([(0, 1.75, z), (0, 1.75, z - 0.14)], 0.2, "plaster", GLOW, 8)
    m.pipe([(0, 1.75, -4.15), (0, 1.75, -4.35)], [0.2, 0.16], "plaster", SLATE, 8)
    m.pipe([(0, 1.75, -4.33), (0, 1.75, -4.37)], 0.1, "plaster", GLOW, 8)
    m.recoil("Rohr", 0.25)
    m.use("Turret")
    side_mark(m, 1.55, 0.6, 0.8, 0.3, 0.91, 0.14)
    hatch(m, 0, 2.1, 0.5, 0.26)
    m.use()
    m.picture((0, 0.8, 2.86), kit.FRONT, 1.2, 0.45, "grille", up=(0, 0.9, -0.35))


def heavy_laser_tank(m):
    """Schwerer Schwebepanzer der Epoche 14 mit Zwillingskanone."""
    tint = (0.7, 0.72, 0.8)
    low = [(-0.7, -3.6), (0.7, -3.6), (1.9, -1.9), (2.1, 2.2), (1.4, 3.4), (-1.4, 3.4), (-2.1, 2.2), (-1.9, -1.9)]
    m.slab([(x * 0.8, z * 0.85) for x, z in low], low, "steel", SLATE, 0.35, 0.8, ())
    m.slab(low, [(x * 0.72, z * 0.82) for x, z in low], "steel", tint, 0.8, 1.6, (), "grip")
    ring = [(x * 1.01, 0.8, z * 1.005) for x, z in low]
    for a, b in zip(ring, ring[1:] + ring[:1]):
        m.pipe([a, b], 0.045, "plaster", GLOW, 4)
    for x, z in ((-1.1, -1.7), (1.1, -1.7), (-1.2, 1.7), (1.2, 1.7)):
        m.lathe(x, 0.05, z, [(0.35, 0), (0.55, 0.2), (0.55, 0.45)], "plaster", mix(GLOW, SLATE, 0.45), 10, 1)
    for s in (-1, 1):
        m.face([(s * 1.99, 0.95, -0.9), (s * 2.05, 0.95, 1.6), (s * 1.6, 1.5, 1.4), (s * 1.57, 1.5, -0.8)], "cloth", player=True, outward=(s, 0.8, 0))
    m.node("Turret", (0, 1.65, 0.4))
    m.lathe(0, 1.6, 0.4, [(1.0, 0), (0.95, 0.14)], "plaster", SLATE, 14, 2)
    low = [(-0.7, -1.5), (0.7, -1.5), (1.3, -0.2), (1.1, 2.0), (-1.1, 2.0), (-1.3, -0.2)]
    m.slab(low, [(x * 0.62, z * 0.68) for x, z in low], "steel", tint, 1.72, 2.55, ())
    side_mark(m, 1.9, 0.9, 1.0, 0.4, 1.18, 0.21)
    m.node("Rohr", (0, 2.1, -0.8), "Turret")
    for x in (-0.36, 0.36):
        rails(m, -4.3, -0.7, 2.1, 1.05, tint, x=x)
    m.recoil("Rohr", 0.35)
    m.use("Turret")
    m.lathe(0, 2.55, 0.7, [(0.3, 0), (0.34, 0.2), (0.24, 0.42), (0, 0.5)], "plaster", GLOW, 10, 1)
    m.pipe([(-0.5, 2.5, 1.2), (-0.5, 3.6, 1.35)], [0.035, 0.01], "plaster", PALE, 4)
    m.use()
    m.picture((0, 0.95, 3.42), kit.FRONT, 1.9, 0.45, "glow", up=(0, 0.75, -0.55))


DESIGNS = {"a7v": a7v, "mkv": mark_v, "halftrack": halftrack, "laser_tank": laser_tank, "heavy_laser_tank": heavy_laser_tank,
           **{n: (lambda m, n=n: battle_tank(m, n)) for n in ("panzer", "sherman", "leopard", "m1")}}
