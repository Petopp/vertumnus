"""Belagerungswaffen und Geschuetze fuer tools/textured_machines.py."""
from math import cos, pi, sin, tau

import textured_buildings as kit
from textured_machines import BLACK, BRONZE, EAST, GLOW, IRON, PALE, SLATE, WEST, mix

WOOD, DARKWOOD, OLIVE, SAND = 1.0, 0.75, (0.5, 0.54, 0.36), (0.72, 0.65, 0.47)


def axles(m, spots, make, seconds=1.4):
    """Radpaare: spots (z, y), make(x, y, z) baut ein Rad."""
    for i, (z, y, half) in enumerate(spots):
        m.node("Achse%d" % i, (0, y, z))
        for s in (-1, 1):
            make(s * half, y, z)
        m.pipe([(-half, y, z), (half, y, z)], 0.07, "beam" if seconds > 1.2 else "plaster", 0.8 if seconds > 1.2 else IRON, 6)
        m.roll("Achse%d" % i, seconds)
    m.use()


def pennon(m, x, y, z, tall=0.9, w=0.6, h=0.36):
    m.pipe([(x, y, z), (x, y + tall, z)], 0.03, "beam", 0.8, 5)
    rows = [[(x + 0.05 * sin(i * 1.8), y + tall - 0.04 - h * j / 2 - 0.03 * i, z + 0.03 + w * i / 4) for i in range(5)] for j in range(3)]
    m.sheet(rows, "cloth", 1.0, lambda i, j: True)


def frame(m, w, z0, z1, y, thick=0.2, cross=(0.0, 0.5, 1.0)):
    for s in (-1, 1):
        m.beam((s * w, y, z0), (s * w, y, z1), thick, WOOD)
    for t in cross:
        m.beam((-w - 0.12, y, z0 + (z1 - z0) * t), (w + 0.12, y, z0 + (z1 - z0) * t), thick * 0.85, 0.9)


def onager(m, big):
    """Steinschleuder und Katapult mit Wurfarm und Seilbuendel."""
    k = 1.0 if not big else 1.15
    frame(m, 0.85 * k, -2.0, 2.1, 0.75, 0.24)
    axles(m, [(-1.45, 0.62, 1.2 * k), (1.5, 0.62, 1.2 * k)], (lambda x, y, z: m.spoked(x, y, z, 0.62)) if big else (lambda x, y, z: m.solid_wheel(x, y, z, 0.62)))
    for s in (-1, 1):                                        # Boecke mit Prallbalken
        m.beam((s * 0.85 * k, 0.8, -0.75), (s * 0.85 * k, 2.45 * k, -0.35), 0.2, WOOD)
        m.beam((s * 0.85 * k, 0.8, 0.75), (s * 0.85 * k, 2.3 * k, -0.25), 0.16, 0.9)
        m.beam((s * 0.85 * k, 0.8, -1.8), (s * 0.85 * k, 1.9 * k, -0.45), 0.14, 0.9)
        m.pipe([(s * 0.98 * k, 0.85, 0.3), (s * 1.2 * k, 0.85, 0.3)], 0.24, "plaster", IRON, 8)
    m.beam((-1.0 * k, 2.4 * k, -0.35), (1.0 * k, 2.4 * k, -0.35), 0.26, WOOD)
    m.box(0, 2.18 * k, -0.18, 1.1, 0.42, 0.2, "cloth", player=True)
    m.pipe([(-0.95 * k, 0.85, 0.3), (0.95 * k, 0.85, 0.3)], 0.2, "canvas", (0.8, 0.68, 0.45), 8)
    m.pipe([(-0.95 * k, 0.95, 1.9), (0.95 * k, 0.95, 1.9)], 0.11, "beam", 1.1, 8)      # Winde
    for s in (-1, 1):
        for a in (0.0, pi / 2):
            m.beam((s * 1.05 * k, 0.95 + 0.42 * cos(a), 1.9 + 0.42 * sin(a)), (s * 1.05 * k, 0.95 - 0.42 * cos(a), 1.9 - 0.42 * sin(a)), 0.07, 0.8)
    m.node("Arm", (0, 0.85, 0.3))
    end = (0, 1.55 * k, 2.75 * k)
    m.pipe([(0, 0.85, 0.3), end], [0.15, 0.1], "beam", 1.15, 7)
    m.lathe(end[0], end[1] - 0.06, end[2] + 0.18, [(0.12, 0), (0.36, 0.14), (0.4, 0.26), (0.3, 0.2), (0, 0.12)], "beam", 0.8, 9, 2)
    m.lathe(end[0], end[1] + 0.02, end[2] + 0.18, [(0.12, 0), (0.29, 0.16), (0.24, 0.36), (0, 0.46)], "plaster", (0.55, 0.53, 0.5), 8, 1)
    m.turn_keys("action", "Arm", "x", [(0, 0), (0.1, -1.05), (0.22, -0.95), (0.7, -0.1), (1.0, 0)])
    m.use()
    if big:
        for s in (-1, 1):
            m.box(s * 0.6, 0.85, -1.4, 0.4, 0.3, 0.5, "beam", 1.2)
        for i, (x, z) in enumerate(((-0.35, -1.5), (0.05, -1.35), (0.4, -1.55), (0.1, -1.7))):
            m.lathe(x, 0.84, z, [(0.12, 0), (0.24, 0.14), (0.17, 0.32), (0, 0.38)], "plaster", (0.56, 0.54, 0.5), 7, 1)
    pennon(m, 0.95 * k, 2.4 * k, -0.35, 0.8)


def ram(m, heavy):
    """Rammbock: einfacher Karren mit Weidengeflecht oder gedecktes Haus."""
    long = 2.7 if heavy else 2.4
    frame(m, 1.0, -long, long, 0.7, 0.26, (0, 0.33, 0.67, 1))
    axles(m, [(z, 0.58, 1.32) for z in ((-long + 0.7, 0, long - 0.7) if heavy else (-1.6, 1.6))], lambda x, y, z: m.solid_wheel(x, y, z, 0.58, 0.24))
    top, eave = (3.2, 2.0) if heavy else (2.7, 1.9)
    for z in [-long + 0.15 + i * (2 * long - 0.3) / 3 for i in range(4)]:
        for s in (-1, 1):
            m.beam((s * 1.0, 0.75, z), (s * 1.0, eave, z), 0.16, WOOD)
            m.beam((s * 1.12, eave, z), (0, top, z), 0.15, WOOD)
    for s in (-1, 1):
        roof = [(s * 1.42, eave - 0.3, -long - 0.15), (0, top + 0.08, -long - 0.15), (0, top + 0.08, long + 0.15), (s * 1.42, eave - 0.3, long + 0.15)]
        m.face(roof, "strake" if heavy else "canvas", 0.95 if heavy else (0.72, 0.5, 0.32), outward=(s, 1, 0))
        m.face(roof, "strake", 0.45, outward=(-s, -1, 0))
        m.face([(s * 1.36, eave - 0.16, -0.7), (s * 0.3, top - 0.13, -0.7), (s * 0.3, top - 0.13, 0.7), (s * 1.36, eave - 0.16, 0.7)], "cloth", player=True, outward=(s, 1, 0))
        if heavy:
            m.face([(s * 1.16, 0.9, -long), (s * 1.16, eave - 0.1, -long), (s * 1.16, eave - 0.1, long), (s * 1.16, 0.9, long)], "strake", 0.85, outward=(s, 0, 0))
            for z in (-1.8, -0.6, 0.6, 1.8):
                m.pipe([(s * 1.19, 0.9, z), (s * 1.19, eave - 0.1, z)], 0.05, "plaster", IRON, 4)
    m.beam((0, top, -long), (0, top, long), 0.16, WOOD)
    m.node("Bock", (0, 1.45, 0))
    for z in (-1.4, 1.4):
        m.rope((0, top - 0.1, z), (0, 1.55, z), 0.05, (0.7, 0.58, 0.4))
    m.pipe([(0, 1.45, 2.4), (0, 1.45, -long - 0.4)], 0.24, "beam", 1.15, 9)
    if heavy:                                                # Widderkopf aus Bronze
        m.pipe([(0, 1.45, -long - 0.3), (0, 1.47, -long - 0.75), (0, 1.36, -long - 1.15), (0, 1.3, -long - 1.3)], [0.33, 0.36, 0.22, 0.1], "plaster", BRONZE, 9)
        for s in (-1, 1):
            m.pipe([(s * 0.22, 1.66, -long - 0.6), (s * 0.5, 1.72, -long - 0.45), (s * 0.62, 1.45, -long - 0.4), (s * 0.5, 1.22, -long - 0.6), (s * 0.44, 1.32, -long - 0.8)], [0.11, 0.1, 0.09, 0.07, 0.04], "plaster", mix(BRONZE, (0.9, 0.8, 0.5), 0.3), 6)
    else:
        m.pipe([(0, 1.45, -long - 0.25), (0, 1.45, -long - 0.6), (0, 1.45, -long - 0.95)], [0.31, 0.31, 0.06], "plaster", IRON, 8)
    m.move_keys("action", "Bock", [(0, (0, 0, 0)), (0.1, (0, 0.06, -0.55)), (0.55, (0, 0.05, 0.6)), (0.85, (0, 0.03, 0.35)), (1.0, (0, 0, 0))])
    m.use()


def ballista(m):
    frame(m, 0.5, -1.3, 1.9, 0.85, 0.2, (0, 1))
    axles(m, [(0.0, 0.8, 1.05)], lambda x, y, z: m.spoked(x, y, z, 0.8))
    m.beam((0, 0.85, 1.8), (0, 0.15, 3.0), 0.18, WOOD)
    for s in (-1, 1):
        m.beam((s * 0.45, 0.9, -0.4), (0, 1.55, -0.3), 0.14, WOOD)
        m.beam((s * 0.45, 0.9, 0.9), (0, 1.5, 0.1), 0.12, WOOD)
    m.node("Turret", (0, 1.6, 0))
    m.beam((0, 1.55, -2.0), (0, 1.75, 2.5), 0.26, WOOD)
    for s in (-1, 1):                                        # Spannrahmen und Bogenarme
        m.box(s * 0.62, 1.2, -1.35, 0.1, 1.0, 0.3, "beam", 0.9, skip=())
        m.box(s * 0.28, 1.2, -1.35, 0.1, 1.0, 0.3, "beam", 0.9, skip=())
        m.pipe([(s * 0.45, 1.12, -1.35), (s * 0.45, 2.3, -1.35)], 0.13, "canvas", (0.82, 0.7, 0.48), 8)
        m.pipe([(s * 0.45, 1.68, -1.35), (s * 1.2, 1.72, -0.85), (s * 1.75, 1.76, -0.35)], [0.1, 0.08, 0.05], "beam", 1.1, 6)
        m.pipe([(s * 1.75, 1.76, -0.35), (0, 1.88, 1.5)], 0.022, "plaster", (0.85, 0.78, 0.6), 4)
        m.pipe([(s * 0.15, 1.8, 2.3), (s * 0.55, 1.8, 2.3)], 0.05, "beam", 0.8, 5)
    for y in (1.12, 2.2):
        m.box(0, y, -1.35, 1.5, 0.12, 0.38, "beam", 1.05, skip=())
    m.box(0, 2.32, -1.35, 1.3, 0.1, 0.3, "cloth", player=True)
    m.node("Bolzen", (0, 1.9, 0), "Turret")
    m.pipe([(0, 1.9, 1.5), (0, 1.76, -1.9)], 0.05, "beam", 1.3, 6)
    m.pipe([(0, 1.77, -1.85), (0, 1.75, -2.25)], [0.11, 0.01], "plaster", IRON, 5)
    m.move_keys("action", "Bolzen", [(0, (0, 0, 0)), (0.05, (0, 0, -1.4)), (0.12, (0, 0, -1.4)), (0.5, (0, 0, -0.1)), (1.0, (0, 0, 0))])
    m.use()


def trebuchet(m):
    frame(m, 1.05, -2.3, 2.6, 0.55, 0.26, (0, 0.3, 0.7, 1))
    axles(m, [(-1.8, 0.5, 1.4), (2.0, 0.5, 1.4)], lambda x, y, z: m.solid_wheel(x, y, z, 0.5, 0.24))
    top = 4.6
    for s in (-1, 1):
        m.beam((s * 1.05, 0.6, -1.7), (s * 0.7, top, -0.1), 0.24, WOOD)
        m.beam((s * 1.05, 0.6, 1.7), (s * 0.7, top, 0.1), 0.24, WOOD)
        m.beam((s * 0.95, 1.9, -1.15), (s * 0.95, 1.9, 1.15), 0.14, 0.9)
        m.beam((s * 0.86, 3.0, -0.7), (s * 0.86, 3.0, 0.7), 0.13, 0.9)
        m.beam((s * 1.7, 0.6, 0.0), (s * 0.8, 3.2, 0.0), 0.15, 0.9)
        m.beam((s * 1.0, 0.55, 0), (s * 1.8, 0.55, 0), 0.2, 0.9)
    m.pipe([(-0.95, top, 0), (0.95, top, 0)], 0.15, "plaster", IRON, 8)
    m.pipe([(-1.0, 0.95, 2.35), (1.0, 0.95, 2.35)], 0.15, "beam", 1.1, 8)
    for s in (-1, 1):
        for i in range(3):
            a = i * pi / 3
            m.beam((s * 1.12, 0.95 + 0.55 * cos(a), 2.35 + 0.55 * sin(a)), (s * 1.12, 0.95 - 0.55 * cos(a), 2.35 - 0.55 * sin(a)), 0.07, 0.8)
    pennon(m, 0.7, top + 0.1, 0, 0.9, 0.8, 0.45)
    m.node("Arm", (0, top, 0))
    tip = (0, 1.15, 3.9)
    m.pipe([(0, 5.35, -1.35), (0, top, 0), tip], [0.24, 0.2, 0.09], "beam", 1.12, 8)
    m.node("Gewicht", (0, 5.35, -1.35), "Arm")
    m.beam((-0.42, 5.35, -1.35), (-0.42, 4.2, -1.35), 0.12, 0.9)
    m.beam((0.42, 5.35, -1.35), (0.42, 4.2, -1.35), 0.12, 0.9)
    m.pipe([(-0.5, 5.35, -1.35), (0.5, 5.35, -1.35)], 0.09, "plaster", IRON, 6)
    m.box(0, 2.95, -1.35, 1.15, 1.3, 1.25, "strake", 0.95, skip=())
    m.box(0, 4.2, -1.35, 0.95, 0.12, 1.05, "plaster", (0.45, 0.43, 0.4))
    for s in (-1, 1):
        m.box(0, 3.1, -1.35 + s * 0.635, 0.75, 0.85, 0.03, "cloth", player=True, skip=())
    m.node("Schlinge", tip, "Arm")
    for s in (-1, 1):
        m.rope(tip, (s * 0.18, 0.55, 2.6), 0.035, (0.72, 0.6, 0.42))
    m.lathe(0, 0.35, 2.45, [(0.15, 0), (0.33, 0.18), (0.24, 0.42), (0, 0.54)], "plaster", (0.55, 0.53, 0.5), 8, 1)
    m.turn_keys("action", "Arm", "x", [(0, 0), (0.16, -1.9), (0.28, -2.05), (0.8, -0.15), (1.0, 0)])
    m.turn_keys("action", "Gewicht", "x", [(0, 0), (0.16, 1.9), (0.28, 2.05), (0.8, 0.15), (1.0, 0)])
    m.turn_keys("action", "Schlinge", "x", [(0, 0), (0.1, 0.6), (0.18, -1.6), (0.3, -0.9), (0.8, 0), (1.0, 0)])
    m.use()


def cannon(m, long, r, metal, wheel, high=0.0, spokes=10, siege=False, tint=1.0):
    """Vorderlader auf Raederlafette."""
    y = wheel + 0.18
    axles(m, [(0.1, wheel, 0.95)], lambda x, y, z: m.spoked(x, y, z, wheel, tint, spokes))
    for s in (-1, 1):                                        # Lafettenwangen
        side = [(s * 0.42, y - 0.18, -0.75), (s * 0.42, y + 0.22, -0.7), (s * 0.4, y + 0.2, 0.7), (s * 0.24, 0.42, 3.0), (s * 0.24, 0.02, 3.1), (s * 0.24, 0.02, 2.75), (s * 0.4, y - 0.35, 0.6)]
        for shift, way in ((-0.07, -1), (0.07, 1)):
            m.face([(a + shift, b, c) for a, b, c in side], "strake", tint, along=(0, 0.35, -1), outward=(way, 0, 0))
        for a, b in zip(side, side[1:] + side[:1]):
            m.face([(a[0] - 0.07, *a[1:]), (a[0] + 0.07, *a[1:]), (b[0] + 0.07, *b[1:]), (b[0] - 0.07, *b[1:])], "beam", tint, outward=(0, (a[1] + b[1]) / 2 - y * 0.8 + 0.01, (a[2] + b[2]) / 2 - 0.8))
        m.pipe([(s * 0.52, y + 0.24, -0.35), (s * 0.52, y + 0.24, 0.35)], 0.05, "plaster", IRON, 4)
    for z, w in ((0.6, 0.4), (1.7, 0.3), (2.8, 0.24)):
        m.beam((-w, max(0.2, y - 0.1 - (z - 0.6) * 0.38), z), (w, max(0.2, y - 0.1 - (z - 0.6) * 0.38), z), 0.15, 0.85)
    m.node("Rohr", (0, y + 0.3, 0))
    e = 0.1 + high
    at = lambda t: (0, y + 0.32 + t * sin(e), -t * cos(e))
    back, front = -1.0, long
    m.pipe([at(back - 0.22), at(back - 0.05), at(back), at(-0.1), at(front * 0.55), at(front - 0.2), at(front - 0.1), at(front)], [r * 0.45, r * 0.6, r * 1.25, r * 1.2, r * 0.98, r * 0.82, r * 1.1, r * 1.05], "plaster", metal, 12)
    m.pipe([at(front - 0.05), at(front + 0.012)], r * 0.66, "plaster", (0.03, 0.03, 0.03), 10)
    for t, w in ((back + 0.12, 1.34), (0.25, 1.26), (front * 0.55, 1.1), (front * 0.8, 1.0)):
        m.pipe([at(t), at(t + 0.09)], r * w, "plaster", mix(metal, (1, 0.95, 0.8), 0.25), 12)
    m.pipe([at(front * 0.62), at(front * 0.72)], r * 1.0, "cloth", 1.0, 12, True)
    m.pipe([(-0.5, y + 0.3, 0), (0.5, y + 0.3, 0)], r * 0.45, "plaster", metal, 7)
    m.recoil("Rohr", 0.4)
    m.use()
    if siege:
        for x, z in ((-0.55, 1.6), (-0.8, 1.8), (-0.62, 2.0), (-0.68, 1.78)):
            m.lathe(x, 0.0 if x != -0.68 else 0.22, z, [(0.08, 0), (0.15, 0.12), (0.09, 0.26), (0, 0.29)], "plaster", (0.2, 0.2, 0.21), 7, 1)
        m.keg(0.75, 0, 2.0, 0.24, 0.55)
    pennon(m, 0.35, y + 0.1, 0.9, 1.0, 0.6, 0.34)


def bombard(m):
    """Kurzer, dicker Moerser auf Blockwagen."""
    axles(m, [(-0.9, 0.5, 1.05), (1.0, 0.5, 1.05)], lambda x, y, z: m.solid_wheel(x, y, z, 0.5, 0.22))
    m.box(0, 0.55, 0.05, 1.5, 0.4, 3.0, "strake", 1.0, top="deck", skip=())
    for z in (-1.1, 0.0, 1.1):
        m.pipe([(-0.78, 0.55, z), (-0.78, 0.97, z), (0.78, 0.97, z), (0.78, 0.55, z)], 0.05, "plaster", IRON, 4)
    for s in (-1, 1):
        m.slab([(s * 0.62 - 0.1, -0.75), (s * 0.62 + 0.1, -0.75), (s * 0.62 + 0.1, 0.95), (s * 0.62 - 0.1, 0.95)], [(s * 0.62 - 0.1, -0.25), (s * 0.62 + 0.1, -0.25), (s * 0.62 + 0.1, 0.4), (s * 0.62 - 0.1, 0.4)], "strake", 0.9, 0.95, 1.65)
    m.node("Rohr", (0, 1.45, 0.05))
    d = (0, sin(0.95), -cos(0.95))
    at = lambda t: (0, 1.35 + d[1] * t, 0.1 + d[2] * t)
    m.pipe([at(-0.65), at(-0.45), at(0.1), at(0.35), at(1.15), at(1.25), at(1.5)], [0.25, 0.42, 0.45, 0.55, 0.58, 0.68, 0.66], "plaster", (0.3, 0.31, 0.33), 14)
    m.pipe([at(1.4), at(1.512)], 0.45, "plaster", (0.03, 0.03, 0.03), 12)
    m.pipe([at(0.65), at(0.95)], 0.595, "cloth", 1.0, 14, True)
    m.pipe([(-0.78, 1.45, 0.05), (0.78, 1.45, 0.05)], 0.16, "plaster", IRON, 8)
    m.move_keys("action", "Rohr", [(0, (0, 0, 0)), (0.06, (0, -0.16, 0.12)), (0.4, (0, 0, 0)), (1, (0, 0, 0))])
    m.use()
    for x, z in ((-0.35, 1.2), (0.0, 1.25), (0.35, 1.2)):
        m.lathe(x, 0.95, z, [(0.08, 0), (0.18, 0.14), (0.11, 0.31), (0, 0.35)], "plaster", (0.2, 0.2, 0.21), 7, 1)


def trench_mortar(m):
    """Grabenmoerser des Ersten Weltkriegs auf Raedern."""
    axles(m, [(0.1, 0.5, 0.85)], lambda x, y, z: m.spoked(x, y, z, 0.5, (0.62, 0.62, 0.45), 8), 1.1)
    m.box(0, 0.32, 0.1, 1.15, 0.22, 1.7, "steel", OLIVE, skip=(), top="grip")
    for s in (-1, 1):
        m.beam((s * 0.35, 0.42, 0.8), (s * 0.22, 0.08, 2.1), 0.12, OLIVE, "steel")
        m.slab([(s * 0.42 - 0.06, -0.5), (s * 0.42 + 0.06, -0.5), (s * 0.42 + 0.06, 0.6), (s * 0.42 - 0.06, 0.6)], [(s * 0.42 - 0.06, -0.15), (s * 0.42 + 0.06, -0.15), (s * 0.42 + 0.06, 0.25), (s * 0.42 - 0.06, 0.25)], "steel", OLIVE, 0.5, 1.1)
    m.node("Rohr", (0, 0.95, 0.05))
    d = (0, sin(1.0), -cos(1.0))
    at = lambda t: (0, 0.85 + d[1] * t, 0.12 + d[2] * t)
    m.pipe([at(-0.35), at(-0.2), at(0.3), at(0.32), at(1.25), at(1.3)], [0.2, 0.3, 0.3, 0.24, 0.24, 0.28], "plaster", (0.4, 0.43, 0.32), 12)
    m.pipe([at(1.2), at(1.312)], 0.18, "plaster", (0.03, 0.03, 0.03), 10)
    m.pipe([at(0.6), at(0.85)], 0.25, "cloth", 1.0, 12, True)
    m.move_keys("action", "Rohr", [(0, (0, 0, 0)), (0.05, (0, -0.2, 0.1)), (0.3, (0, 0, 0)), (1, (0, 0, 0))])
    m.use()
    for i in range(3):
        m.pipe([(-0.3 + i * 0.3, 0.55, 0.75), (-0.3 + i * 0.3, 1.0, 0.8), (-0.3 + i * 0.3, 1.1, 0.81)], [0.1, 0.1, 0.02], "plaster", (0.55, 0.5, 0.3), 7)


def field_gun(m, long, r, tint, shield=True, split=False, wheel=0.72, spoked=True, brake=False, high=0.12, camo=False, wide=1.15):
    """Geschuetz des 20. Jahrhunderts mit Schutzschild und Spreizlafette."""
    skin = "camo" if camo else "steel"
    axles(m, [(0.0, wheel, wide)], (lambda x, y, z: m.spoked(x, y, z, wheel, (0.6, 0.6, 0.44), 12)) if spoked else (lambda x, y, z: m.tyre(x, y, z, wheel, 0.34, tint=tint)), 1.1)
    y = wheel + 0.3
    m.box(0, wheel - 0.14, 0, 1.0, 0.36, 0.8, skin, tint, skip=())
    for s in (-1, 1) if split else (0,):
        a, b = (s * 0.35, wheel, 0.3), (s * 1.0, 0.14, 3.4)
        m.beam(a, b, 0.22 if split else 0.4, tint, skin)
        m.box(b[0], 0.0, b[2] + 0.02, 0.42, 0.42, 0.1, "steel", IRON, skip=())
        if split:
            m.pipe([(s * 0.78, 0.55, 2.2), (s * 0.78, 0.9, 2.3)], 0.03, "plaster", IRON, 4)
    if shield:
        for s in (-1, 1):
            for way in (-1, 1):
                m.face([(s * 0.22, y - 0.35, -0.62), (s * 1.0, y - 0.3, -0.45), (s * 1.0, y + 0.6, -0.33), (s * 0.7, y + 0.95, -0.36), (s * 0.22, y + 0.95, -0.44)], skin, tint, outward=(0, 0, way))
            m.face([(s * 0.45, y + 0.35, -0.55), (s * 0.95, y + 0.4, -0.42), (s * 0.95, y + 0.58, -0.39), (s * 0.45, y + 0.57, -0.52)], "cloth", player=True, outward=(0, 0.1, -1))
    m.node("Rohr", (0, y, 0))
    at = lambda t, up=0.0: (0, y + 0.1 + up * cos(high) + t * sin(high), -t * cos(high) + up * sin(high))
    m.pipe([at(-0.95), at(-0.35)], r * 1.9, "steel", mix(tint, (0.2, 0.2, 0.2), 0.45), 8)
    m.pipe([at(-0.4), at(0.6), at(0.65), at(long)], [r * 1.5, r * 1.4, r * 1.05, r * 0.8], "plaster", mix(tint, (0.25, 0.25, 0.25), 0.3), 10)
    if brake:
        m.pipe([at(long - 0.1), at(long + 0.4)], r * 1.35, "plaster", mix(tint, (0.2, 0.2, 0.2), 0.5), 8)
        m.pipe([at(long + 0.38), at(long + 0.412)], r * 0.8, "plaster", (0.03, 0.03, 0.03), 8)
    else:
        m.pipe([at(long - 0.05), at(long + 0.012)], r * 0.6, "plaster", (0.03, 0.03, 0.03), 8)
    m.pipe([at(-0.2, r * 2.1), at(long * 0.45, r * 1.9)], r * 0.6, "plaster", tint, 7)
    m.pipe([at(long * 0.6), at(long * 0.7)], r * 1.02, "cloth", 1.0, 10, True)
    m.recoil("Rohr", 0.6)
    m.use()
    m.pipe([(-0.45, y + 0.25, 0.1), (-0.75, y + 0.35, 0.3)], 0.03, "plaster", IRON, 4)
    m.pipe([(-0.75, y + 0.35 + 0.17 * cos(i * tau / 8), 0.3 + 0.17 * sin(i * tau / 8)) for i in range(9)], 0.025, "plaster", IRON, 4)
    m.box(0.95, 0, 1.3, 0.42, 0.3, 0.7, "beam", 1.1, skip=())


def rails(m, z0, z1, y, s=1.0, tint=PALE, lift=0.0, x=0.0):
    """Magnetkanone: zwei Schienen mit Leuchtkern."""
    for d in (-0.13, 0.13):
        m.slab([(x + (d - 0.05) * s, z0), (x + (d + 0.05) * s, z0), (x + (d + 0.05) * s, z1), (x + (d - 0.05) * s, z1)], [(x + (d - 0.05) * s, z0 + 0.3), (x + (d + 0.05) * s, z0 + 0.3), (x + (d + 0.05) * s, z1), (x + (d - 0.05) * s, z1)], "steel", tint, y - 0.17 * s, y + 0.17 * s, ())
    m.pipe([(x, y, z0 + 0.35), (x, y, z1)], 0.055 * s, "plaster", GLOW, 6)
    n = max(2, round((z1 - z0) / 0.7))
    for i in range(1, n):
        z = z0 + (z1 - z0) * i / n
        m.box(x, y - 0.22 * s, z, 0.46 * s, 0.44 * s, 0.16 * s, "plaster", SLATE, skip=())


def hover_gun(m, name):
    """Thor (Epoche 13) schwebt auf Kissen, Hercules (Epoche 14) steht auf vier Beinen."""
    thor = name == "thor"
    tint = (0.62, 0.7, 0.62) if thor else (0.68, 0.72, 0.82)
    if thor:
        for s in (-1, 1):
            m.slab([(s * 0.75, -1.5), (s * 1.35, -1.2), (s * 1.35, 1.7), (s * 0.75, 1.9)], [(s * 0.8, -1.2), (s * 1.25, -1.0), (s * 1.25, 1.5), (s * 0.8, 1.6)], "steel", tint, 0.35, 0.85, ())
            m.face([(s * 0.78, 0.34, -1.4), (s * 1.32, 0.34, -1.15), (s * 1.32, 0.34, 1.65), (s * 0.78, 0.34, 1.8)], "plaster", GLOW, outward=(0, -1, 0))
            m.pipe([(s * 1.37, 0.5, -1.1), (s * 1.37, 0.5, 1.6)], 0.045, "plaster", GLOW, 5)
            m.box(s * 1.02, 0.05, 0.2, 0.36, 0.3, 2.0, "plaster", mix(GLOW, SLATE, 0.6), skip=())
    else:
        for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
            m.node("Bein%d" % i, (sx * 0.6, 1.0, sz * 0.5))
            m.pipe([(sx * 0.6, 1.0, sz * 0.5), (sx * 1.35, 1.35, sz * 1.1), (sx * 1.75, 0.12, sz * 1.6)], [0.17, 0.19, 0.07], "steel", tint, 7)
            m.lathe(sx * 1.75, 0, sz * 1.6, [(0.28, 0), (0.26, 0.1), (0.1, 0.18)], "plaster", SLATE, 8, 1)
            swing = 0.28 if (sx * sz > 0) else -0.28
            m.turn_keys("walk", "Bein%d" % i, "y", [(0, swing), (0.25, 0), (0.5, -swing), (0.75, 0), (1.0, swing)])
        m.length["walk"] = 1.0
        m.use()
    m.slab([(-0.65, -1.3), (0.65, -1.3), (0.8, 1.2), (-0.8, 1.2)], [(-0.45, -0.9), (0.45, -0.9), (0.6, 1.0), (-0.6, 1.0)], "steel", tint, 0.65, 1.15, ())
    m.node("Turret", (0, 1.2, 0.2))
    m.lathe(0, 1.13, 0.2, [(0.55, 0), (0.5, 0.12)], "plaster", SLATE, 12, 2)
    m.slab([(-0.5, -0.8), (0.5, -0.8), (0.7, 0.3), (0.5, 1.3), (-0.5, 1.3), (-0.7, 0.3)], [(-0.28, -0.4), (0.28, -0.4), (0.42, 0.3), (0.35, 1.1), (-0.35, 1.1), (-0.42, 0.3)], "steel", tint, 1.22, 1.85, ())
    for s in (-1, 1):
        m.face([(s * 0.66, 1.4, 0.05), (s * 0.66, 1.4, 0.55), (s * 0.52, 1.68, 0.5), (s * 0.52, 1.68, 0.1)], "cloth", player=True, outward=(s, 0.4, 0))
    m.picture((0, 1.4, 1.36 - 0.05), kit.FRONT, 0.6, 0.35, "grille", up=(0, 1, -0.3))
    m.node("Rohr", (0, 1.55, 0), "Turret")
    if thor:
        rails(m, -4.2, -0.3, 1.55, 1.2, tint)
    else:
        rails(m, -4.4, -0.3, 1.55, 1.0, tint, x=-0.24)
        rails(m, -4.4, -0.3, 1.55, 1.0, tint, x=0.24)
    m.recoil("Rohr", 0.35)
    m.use("Turret")
    m.box(0, 1.85, 0.5, 0.3, 0.14, 0.4, "plaster", SLATE, skip=())
    m.picture((0, 1.87, 0.29), kit.BACK, 0.24, 0.1, "glow")
    m.use()


def tracks(m, x, w, z0, z1, h, n, tint, r=None, low=0.0, both=(-1, 1)):
    """Kettenlaufwerk mit n Laufrollen."""
    r = r or min((z1 - z0) / (n + 1.6) * 0.48, h * 0.42)
    loop = [(z0 + 0.35, low), (z0, h * 0.5), (z0 + 0.18, h * 0.92), (z0 + 0.5, h), (z1 - 0.5, h), (z1 - 0.15, h * 0.92), (z1, h * 0.55), (z1 - 0.4, low)]
    e = h * 0.33
    rolls = [(z0 + 0.42, h * 0.6, e, "sprocket"), (z1 - 0.42, h * 0.62, e, "sprocket")]
    a, b = z0 + 0.42 + e + r * 0.6, z1 - 0.42 - e - r * 0.6
    rolls += [(a + (b - a) * i / (n - 1), low + r + 0.08, r, "road") for i in range(n)]
    for s in both:
        m.track(s, s * x, w, loop, rolls, tint)


def paladin(m):
    """Selbstfahrgeschuetz auf Ketten mit Magnethaubitze."""
    tint = (0.64, 0.69, 0.6)
    tracks(m, 1.15, 0.5, -2.5, 2.7, 1.0, 5, tint)
    m.slab([(-0.95, -2.6), (0.95, -2.6), (0.95, 2.6), (-0.95, 2.6)], [(-1.4, -1.6), (1.4, -1.6), (1.4, 2.65), (-1.4, 2.65)], "steel", tint, 0.5, 1.25, (), "grip")
    m.node("Turret", (0, 1.3, 0.9))
    m.slab([(-0.95, -0.7), (0.95, -0.7), (1.2, 0.2), (1.1, 2.3), (-1.1, 2.3), (-1.2, 0.2)], [(-0.55, -0.2), (0.55, -0.2), (0.85, 0.4), (0.85, 2.1), (-0.85, 2.1), (-0.85, 0.4)], "steel", tint, 1.3, 2.3, ())
    for s, right in ((-1, WEST), (1, EAST)):
        m.face([(s * 1.14, 1.5, 0.6), (s * 1.09, 1.5, 1.9), (s * 0.93, 2.08, 1.85), (s * 0.95, 2.08, 0.65)], "cloth", player=True, outward=(s, 0.3, 0))
    m.node("Rohr", (0, 1.85, 0.2), "Turret")
    at = lambda t: (0, 1.8 + t * sin(0.3), 0.3 - t * cos(0.3))
    m.pipe([at(0.0), at(1.0), at(1.05), at(4.6)], [0.36, 0.32, 0.22, 0.18], "steel", mix(tint, SLATE, 0.5), 10)
    for t in (1.6, 2.5, 3.4, 4.3):
        m.pipe([at(t), at(t + 0.22)], 0.3, "plaster", SLATE, 10)
        m.pipe([at(t + 0.22), at(t + 0.3)], 0.25, "plaster", GLOW, 10)
    m.pipe([at(4.55), at(4.62)], 0.12, "plaster", (0.03, 0.03, 0.03), 8)
    m.move_keys("action", "Rohr", [(0, (0, 0, 0)), (0.06, (0, -0.2, 0.7)), (0.5, (0, 0, 0)), (1, (0, 0, 0))])
    m.use("Turret")
    m.lathe(0.5, 2.3, 1.5, [(0.26, 0), (0.22, 0.14), (0, 0.16)], "plaster", SLATE, 8, 1)
    m.pipe([(-0.6, 2.3, 1.9), (-0.6, 3.5, 2.05)], [0.03, 0.01], "plaster", BLACK, 4)
    m.use()


def colossus(m):
    """Schwere Artillerie der Zukunft: sechs Beine tragen einen Drillingswerfer."""
    tint = (0.74, 0.68, 0.56)
    for i in range(6):
        s, z = -1 if i < 3 else 1, (-1.5, 0.0, 1.5)[i % 3]
        m.node("Bein%d" % i, (s * 0.9, 1.3, z))
        m.pipe([(s * 0.9, 1.3, z), (s * 1.6, 1.8, z * 1.15), (s * 2.05, 0.15, z * 1.35)], [0.22, 0.24, 0.09], "steel", tint, 7)
        m.lathe(s * 2.05, 0, z * 1.35, [(0.36, 0), (0.33, 0.14), (0.12, 0.24)], "plaster", SLATE, 8, 1)
        a = 0.24 if (i + i // 3) % 2 else -0.24
        m.turn_keys("walk", "Bein%d" % i, "y", [(0, a), (0.35, 0), (0.7, -a), (1.05, 0), (1.4, a)])
    m.length["walk"] = 1.4
    m.use()
    m.slab([(-0.9, -2.0), (0.9, -2.0), (1.1, 0), (0.9, 2.2), (-0.9, 2.2), (-1.1, 0)], [(-0.7, -1.8), (0.7, -1.8), (0.95, 0), (0.7, 2.0), (-0.7, 2.0), (-0.95, 0)], "steel", tint, 1.0, 1.65, (), "grip")
    m.node("Turret", (0, 1.7, 0.3))
    m.lathe(0, 1.65, 0.3, [(0.85, 0), (0.8, 0.2)], "plaster", SLATE, 14, 2)
    for s in (-1, 1):
        m.slab([(s * 0.95 - 0.14, -0.4), (s * 0.95 + 0.14, -0.4), (s * 0.95 + 0.14, 1.2), (s * 0.95 - 0.14, 1.2)], [(s * 0.95 - 0.12, 0.0), (s * 0.95 + 0.12, 0.0), (s * 0.95 + 0.12, 0.8), (s * 0.95 - 0.12, 0.8)], "steel", tint, 1.75, 2.9, ())
        m.face([(s * 1.1, 1.9, -0.2), (s * 1.1, 1.9, 1.05), (s * 1.09, 2.45, 0.9), (s * 1.09, 2.45, 0.0)], "cloth", player=True, outward=(s, 0, 0))
    m.node("Rohr", (0, 2.6, 0.4), "Turret")
    for x in (-0.48, 0.0, 0.48):
        at = lambda t: (x, 2.5 + t * sin(0.55), 0.6 - t * cos(0.55))
        m.pipe([at(-0.7), at(0.4), at(0.45), at(3.3), at(3.35), at(3.7)], [0.24, 0.24, 0.19, 0.17, 0.23, 0.23], "plaster", mix(tint, SLATE, 0.55), 9)
        m.pipe([at(3.6), at(3.71)], 0.15, "plaster", GLOW, 8)
    m.move_keys("action", "Rohr", [(0, (0, 0, 0)), (0.06, (0, -0.25, 0.45)), (0.5, (0, 0, 0)), (1, (0, 0, 0))])
    m.use()
    m.picture((0, 1.08, 2.24), kit.FRONT, 1.1, 0.45, "grille")
    m.picture((0, 1.25, -2.0), kit.BACK, 0.9, 0.22, "glow", up=(0, 1, 0.2))


def anti_aircraft_tank(m):
    """Flugabwehrraketen auf Radfahrgestell mit Radar."""
    tint = (0.6, 0.66, 0.7)
    axles(m, [(z, 0.5, 1.1) for z in (-1.9, -0.6, 0.9, 2.1)], lambda x, y, z: m.tyre(x, y, z, 0.5, 0.36, tint=tint), 0.9)
    m.slab([(-0.85, -2.9), (0.85, -2.9), (0.95, 2.8), (-0.95, 2.8)], [(-1.2, -2.2), (1.2, -2.2), (1.25, 2.9), (-1.25, 2.9)], "steel", tint, 0.55, 1.25, (), "grip")
    m.slab([(-1.1, -2.35), (1.1, -2.35), (1.1, -1.0), (-1.1, -1.0)], [(-0.85, -1.85), (0.85, -1.85), (0.9, -1.1), (-0.9, -1.1)], "steel", tint, 1.25, 1.9, ())
    m.picture((0, 1.36, -2.27), kit.BACK, 1.6, 0.42, "canopy", up=(0, 0.8, 0.6))
    for s in (-1, 1):
        m.face([(s * 1.26, 0.85, -0.7), (s * 1.28, 0.85, 2.6), (s * 1.26, 1.15, 2.6), (s * 1.24, 1.15, -0.7)], "cloth", player=True, outward=(s, 0, 0))
    m.node("Turret", (0, 1.3, 0.9))
    m.lathe(0, 1.25, 0.9, [(0.7, 0), (0.6, 0.25), (0.35, 0.4), (0.35, 0.8)], "steel", mix(tint, SLATE, 0.4), 12, 2)
    e = 0.5
    for s in (-1, 1):
        for up in (0.0, 0.46):
            at = lambda t: (s * 0.72, 2.0 + up * cos(e) + t * sin(e), 0.9 + up * sin(e) - t * cos(e))
            m.beam(at(-1.0), at(1.4), 0.4, tint, "steel", 0.42)
            m.pipe([at(1.35), at(1.75)], [0.13, 0.01], "plaster", (0.9, 0.4, 0.25), 8)
            m.pipe([at(-1.08), at(-1.0)], 0.14, "plaster", BLACK, 8)
    m.beam((-0.75, 2.2, 0.9), (0.75, 2.2, 0.9), 0.24, SLATE, "steel")
    m.node("orbital_ccw_40_1", (0, 2.75, 1.2), "Turret")
    m.pipe([(0, 2.2, 1.2), (0, 2.85, 1.2)], 0.06, "plaster", SLATE, 6)
    for way in (1, -1):
        m.picture((0, 2.75, 1.2 + way * 0.03), (float(way), 0, 0), 1.3, 0.6, "radar")
    m.use()


DESIGNS = {
    "stone_thrower": lambda m: onager(m, False), "catapult": lambda m: onager(m, True), "ram": lambda m: ram(m, False), "heavy_ram": lambda m: ram(m, True),
    "ballista": ballista, "trebuchet": trebuchet, "bombard": bombard, "trench_mortar": trench_mortar,
    "culverin_cannon": lambda m: cannon(m, 2.6, 0.17, (0.5, 0.33, 0.15), 0.78), "bronze_cannon": lambda m: cannon(m, 1.9, 0.2, (0.62, 0.42, 0.17), 0.8, 0.02, 12),
    "basilisk_cannon": lambda m: cannon(m, 3.1, 0.27, (0.29, 0.3, 0.32), 0.85, 0.0, 10, True), "serpentine_cannon": lambda m: cannon(m, 3.3, 0.21, (0.3, 0.31, 0.33), 0.92, 0.05, 12, True, 0.85),
    "57mm_at_gun": lambda m: field_gun(m, 3.0, 0.11, OLIVE, split=True, wheel=0.55, spoked=False, brake=True, high=0.03, wide=1.05),
    "howitzer_cannon": lambda m: field_gun(m, 2.6, 0.2, (0.46, 0.5, 0.4), split=True, wheel=0.72, spoked=False, brake=True, high=0.5, wide=1.25),
    "artillery": lambda m: field_gun(m, 1.9, 0.13, (0.5, 0.55, 0.5), wheel=0.85, high=0.18),
    "120mm_at_gun": lambda m: field_gun(m, 4.1, 0.15, (0.62, 0.64, 0.46), split=True, wheel=0.55, spoked=False, brake=True, high=0.02, camo=True, wide=1.3),
    "pulse_at_gun": lambda m: hover_gun(m, "thor"), "plasma_at_gun": lambda m: hover_gun(m, "hercules"), "siege_howitzer": paladin, "heavy_artillery": colossus, "anti_aircraft_tank": anti_aircraft_tank,
}
