"""Dampf-, Stahl- und Zukunftsschiffe (Epoche 8 bis 15) fuer tools/textured_ships.py. Alles selbst entworfen."""
from math import cos, pi, sin, tau

import textured_buildings as kit
from textured_ships import BRONZE, EAST, GOLD, IRON, WEST, Hull, boat, crow, deck_guns, mast, mix, ports, shrouds

NAVY, LIGHT, DARK = (0.56, 0.61, 0.66), (0.74, 0.78, 0.81), (0.3, 0.33, 0.37)
RED, BLACK, GLOW = (0.5, 0.17, 0.14), (0.12, 0.12, 0.13), (0.45, 1.0, 1.0)
PALE, SLATE = (0.8, 0.86, 0.91), (0.3, 0.36, 0.44)


def oval(m, x, y, z, rings, cell="steel", tint=1.0, sides=12, player=False, top=None):
    """Ovaler Koerper; rings: (halbe Breite, halbe Laenge, Hoehe, Versatz nach achtern)."""
    at = lambda r, i: (x + r[0] * cos(i * tau / sides), y + r[2], z + r[3] + r[1] * sin(i * tau / sides))
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            g = (i + 0.5) * tau / sides
            m.face([at(a, i), at(a, i + 1), at(b, i + 1), at(b, i)], "cloth" if player else cell, tint, outward=(cos(g), 0.05 if b[2] > a[2] else 1, sin(g)), player=player)
    if top:
        m.face([at(rings[-1], i) for i in range(sides)], top[0], top[1], outward=(0, 1, 0))


def funnel(m, z, y, h, w=0.24, d=0.34, rake=0.16, tint=NAVY, x=0.0):
    """Schornstein mit Band in Spielerfarbe und dunkler Kappe."""
    r = lambda k: (w * (1 - 0.1 * k), d * (1 - 0.1 * k), h * k, rake * k)
    oval(m, x, y, z, [r(0), r(0.5)], "plaster", tint)
    oval(m, x, y, z, [r(0.5), r(0.78)], player=True)
    oval(m, x, y, z, [r(0.78), r(1.0)], "plaster", BLACK, top=("plaster", (0.04, 0.04, 0.04)))
    m.pipe([(x, y, z - d - 0.02), (x, y + h * 0.95, z - d + rake)], 0.02, "plaster", tint, 4)


def block(m, y, z, w, h, d, tint=LIGHT, taper=0.0, glass=0.0, holes=False, x=0.0, roof=None, front=0.0):
    """Aufbau; glass: Hoehe des Fensterbands, front: Schraege vorn."""
    p = [(x - w / 2, y, z - d / 2), (x + w / 2, y, z - d / 2), (x + w / 2, y, z + d / 2), (x - w / 2, y, z + d / 2)]
    p += [(x - w / 2 + taper, y + h, z - d / 2 + front + taper), (x + w / 2 - taper, y + h, z - d / 2 + front + taper), (x + w / 2 - taper, y + h, z + d / 2 - taper), (x - w / 2 + taper, y + h, z + d / 2 - taper)]
    m.prism(p, 4, "steel", tint, top="grip")
    if roof is None:
        m.box(x, y + h, z + front / 2, w - 2 * taper + 0.08, 0.04, d - front - 2 * taper + 0.08, "plaster", mix(tint, (1, 1, 1), 0.25))
    if front or taper > 0.05:
        return y + h + 0.04
    for right, dx, dz, long in ((kit.BACK, 0, -d / 2 - 0.012, w), (kit.FRONT, 0, d / 2 + 0.012, w), (EAST, w / 2 + 0.012, 0, d), (WEST, -w / 2 - 0.012, 0, d)):
        if glass:
            n = max(1, round(long / (glass * 1.6)))
            for i in range(n):
                off = long * (-0.5 + (i + 0.5) / n)
                m.picture((x + dx + right[0] * off, y + h * 0.42, z + dz + right[2] * off), right, long / n, glass, "bridge", tint=mix(tint, (1, 1, 1), 0.4))
        if holes:
            n = max(1, round(long / 0.5))
            for i in range(n):
                off = long * (-0.5 + (i + 0.5) / n)
                m.picture((x + dx + right[0] * off, y + 0.06, z + dz + right[2] * off), right, 0.3, 0.15, "holes", tint=tint)
    return y + h + 0.04


def turret(m, z, y, s=1.0, barrels=2, aft=False, tint=NAVY, x=0.0, angle=None, raised=0.0, long=1.0):
    """Geschuetzturm mit Barbette; Rohre leicht angehoben."""
    m.place(x, y, z, (pi if aft else 0.0) if angle is None else angle)
    if raised:
        m.lathe(0, 0, 0, [(0.42 * s, 0), (0.42 * s, raised)], "steel", mix(tint, DARK, 0.3), 12, 2)
    b = raised
    m.lathe(0, b, 0, [(0.4 * s, 0), (0.4 * s, 0.08 * s)], "plaster", DARK, 12, 2)
    w, f, r, h = 0.42 * s, 0.5 * s, 0.52 * s, 0.32 * s
    base = [(-w * 0.72, b + 0.07 * s, -f), (w * 0.72, b + 0.07 * s, -f), (w, b + 0.07 * s, -f * 0.2), (w * 0.86, b + 0.07 * s, r), (-w * 0.86, b + 0.07 * s, r), (-w, b + 0.07 * s, -f * 0.2)]
    roof = [(p[0] * 0.9, b + (h * 0.8 if p[2] < -f * 0.5 else h) + 0.07 * s, p[2] * (0.72 if p[2] < 0 else 0.95)) for p in base]
    m.prism(base + roof, 6, "steel", tint)
    m.box(0, b + h + 0.05 * s, r * 0.55, w * 2.1, 0.09 * s, 0.13 * s, "plaster", mix(tint, DARK, 0.4))
    for i in range(barrels):
        o = (i - (barrels - 1) / 2) * 0.26 * s
        m.pipe([(o, b + 0.23 * s, -f * 0.75), (o, b + 0.26 * s, -f * 1.05)], 0.07 * s, "plaster", DARK, 6)
        m.pipe([(o, b + 0.25 * s, -f), (o, b + (0.33 + 0.08 * long) * s, -f - 0.95 * s * long)], [0.055 * s, 0.036 * s], "plaster", mix(tint, DARK, 0.45), 7)
    m.place()


def aa(m, x, y, z, s=1.0):
    """Leichtes Flakgeschuetz."""
    m.lathe(x, y, z, [(0.13 * s, 0), (0.13 * s, 0.05), (0.06 * s, 0.14)], "plaster", DARK, 8, 1)
    side = 1 if x > 0 else -1 if x < 0 else 0
    for o in (-0.035, 0.035):
        m.pipe([(x, y + 0.14, z + o), (x + side * 0.26 * s, y + 0.32 * s, z + o - (0.0 if side else 0.2))], 0.016, "plaster", BLACK, 4)


def railing(m, h, t0, t1, count=12, tall=0.13):
    for s in (-1, 1):
        pts = []
        for i in range(count + 1):
            p = h.point(t0 + (t1 - t0) * i / count, 1.0, s, -0.03)
            pts.append((p[0], p[1] + tall, p[2]))
            m.pipe([p, pts[-1]], 0.009, "plaster", LIGHT, 3)
        m.pipe(pts, 0.011, "plaster", LIGHT, 3)


def radar(m, y, z, w=0.5, h=0.24, x=0.0, turn=0.5):
    m.pipe([(x, y, z), (x, y + 0.12, z)], 0.03, "plaster", DARK, 5)
    right = (cos(turn), 0.0, sin(turn))
    for r in (right, tuple(-c for c in right)):
        m.picture((x, y + 0.1, z), r, w, h, "radar")


def dome(m, x, y, z, r, tint=PALE):
    m.lathe(x, y, z, [(r * 0.75, 0), (r, r * 0.5), (r * 0.94, r), (r * 0.6, r * 1.5), (0, r * 1.7)], "plaster", tint, 10, 2)


def lattice(m, y, z, h, w=0.22, x=0.0, tint=NAVY):
    """Dreibeinmast."""
    top = (x, y + h, z)
    for dx, dz in ((0, -0.05), (-w, 0.34), (w, 0.34)):
        m.pipe([(x + dx, y, z + dz), top], [0.045, 0.032], "plaster", tint, 5)
    m.pipe([top, (x, y + h * 1.4, z)], [0.03, 0.014], "plaster", tint, 4)
    m.pipe([(x - w * 1.7, y + h * 1.12, z), (x + w * 1.7, y + h * 1.12, z)], 0.014, "plaster", tint, 4)
    for s in (-1, 1):
        m.rope((x + s * w * 1.6, y + h * 1.12, z), (x + s * w, y + 0.1, z + 0.3), 0.008, (0.25, 0.25, 0.27))


def steel_hull(m, beam, deck, look=NAVY, floor=("grip", (0.5, 0.52, 0.54)), under=RED, stripe=True, **more):
    more = {"entry": 0.46, "power": 0.85, "run": 0.4, "stern": 0.5, "bow_rise": 0.4, "stern_rise": 0.05, "rake": 0.55, "stern_rake": 0.25,
            "tumble": 0.0, "wall": 0.02, "flare": 0.22, "count": 20, **more}
    h = Hull(beam, deck, more.pop("draught", 0.55), **more)
    bands = [(0.14, "plaster", BLACK), (0.72, "steel", look)]
    bands += [(0.86, "cloth", "player"), (1.0, "steel", look)] if stripe else [(1.0, "steel", look)]
    h.build(m, bands, under=("plaster", under), deck=floor, cap=("plaster", mix(look, (1, 1, 1), 0.2)))
    return h


def anchors(m, h, t=0.1):
    for s in (-1, 1):
        x, y, z = h.point(t, 0.66, s, 0.03)
        m.pipe([(x, y + 0.08, z), (x, y - 0.14, z)], 0.025, "plaster", BLACK, 4)
        m.pipe([(x, y - 0.07, z - 0.08), (x, y - 0.15, z), (x, y - 0.07, z + 0.08)], 0.02, "plaster", BLACK, 4)
    y = h.floor(t + 0.03)
    for s in (-1, 1):
        m.lathe(s * 0.14, y, h.z(t + 0.05), [(0.07, 0), (0.05, 0.08), (0.07, 0.12), (0, 0.12)], "plaster", DARK, 7, 1)


# --- Epoche 8/9: Raddampfer mit Panzerkasematte ---
def gunboat(m):
    h = Hull(2.05, 0.72, 0.5, -4.4, 4.7, 0.42, 0.7, 0.36, 0.6, 0.35, 0.2, 0.35, 0.2, 0.05, 0.2)
    h.build(m, [(0.16, "plaster", (0.62, 0.24, 0.18)), (0.62, "steel", (0.24, 0.25, 0.28)), (0.74, "plaster", (0.9, 0.86, 0.74)), (0.86, "steel", (0.24, 0.25, 0.28)), (1.0, "cloth", "player")], under=("plaster", (0.5, 0.2, 0.15)))
    ports(m, h, 0.42, 0.18, 0.36, 4, 0.18)
    ports(m, h, 0.42, 0.68, 0.86, 4, 0.18)
    y = h.floor(0.5)
    for s in (-1, 1):                                        # Schaufelraeder
        x = s * 1.32
        m.pipe([(s * 0.98, 0.45, 0.1), (s * 1.6, 0.45, 0.1)], 0.09, "plaster", IRON, 8)
        for i in range(10):
            a = i * tau / 10
            c, d = 0.45 + 0.78 * sin(a), 0.1 + 0.78 * cos(a)
            m.pipe([(s * 1.05, 0.45, 0.1), (s * 1.05, c, d)], 0.02, "plaster", (0.62, 0.2, 0.14), 3)
            m.pipe([(s * 1.55, 0.45, 0.1), (s * 1.55, c, d)], 0.02, "plaster", (0.62, 0.2, 0.14), 3)
            m.pipe([(s * 1.05, c, d), (s * 1.55, c, d)], 0.055, "beam", 1.2, 4)
        arc = [(0.45 + 0.92 * sin(a * pi / 8), 0.1 + 0.92 * cos(a * pi / 8)) for a in range(9)]
        for (a, b), (c, d) in zip(arc, arc[1:]):             # Radkasten
            m.face([(s * 1.0, a, b), (s * 1.62, a, b), (s * 1.62, c, d), (s * 1.0, c, d)], "strake", 1.1, outward=(0, (a + c) / 2 - 0.45, (b + d) / 2 - 0.1))
        m.face([(s * 1.625, a, b) for a, b in arc], "gilt", 1.0, outward=(s, 0, 0))
        m.pipe([(s * 1.63, a, b) for a, b in arc], 0.045, "plaster", GOLD, 5)
        m.box(x, 1.32, 0.1, 0.6, 0.06, 0.9, "strake", 1.0)
    for z in (-0.55, 0.85):
        funnel(m, z, y, 1.75, 0.2, 0.22, 0.12, (0.72, 0.6, 0.42))
    top = block(m, y, -1.5, 1.15, 0.5, 0.75, (0.9, 0.84, 0.7), glass=0.2)
    m.pipe([(-1.35, top + 0.25, -1.45), (1.35, top + 0.25, -1.45)], 0.025, "beam")
    block(m, y, 3.0, 1.2, 0.42, 1.2, (0.9, 0.84, 0.7), holes=True)
    turret(m, -2.75, h.floor(0.2) - 0.04, 0.85, 1, tint=(0.36, 0.37, 0.4))
    deck_guns(m, h, (1.75, 2.2), 0.8)
    for z, k in ((-2.05, 1.0), (2.05, 0.9)):
        mast(m, z, y, 4.0 * k, 0.09)
        m.square_sail(y + 3.7 * k, z, 1.9 * k, 2.2 * k, 1.35 * k, 0.28, 0.45, stripe=(lambda i, j: i in (2, 3)) if z < 0 else None)
        m.pipe([(-1.0 * k, y + 2.1 * k, z), (1.0 * k, y + 2.1 * k, z)], 0.035)
        crow(m, y + 2.2 * k, z, 0.2)
        shrouds(m, h, z, y + 2.6 * k, 0.45, 2, 3)
        m.pennant(0, y + 4.05 * k, z, 0.6)
    m.pipe([(0, h.rail(0) - 0.05, -4.0), (0, h.rail(0) + 0.5, -5.3)], [0.07, 0.035])
    m.tri_sail((0, y + 3.2, -2.2), (0, h.rail(0) + 0.45, -5.2), (0.2, y + 0.7, -2.9), 0.2)
    m.ensign(4.55, h.floor(1), 1.1)


# --- Epoche 10 bis 12 ---
def good_hope(m):
    """Panzerkreuzer der Jahrhundertwende mit vier Schornsteinen."""
    h = steel_hull(m, 2.25, 0.78, (0.5, 0.54, 0.58), ("deck", 0.95), rake=-0.25, bow_rise=0.25, flare=0.05)
    y = h.floor(0.5)
    for s, right in ((-1, WEST), (1, EAST)):                 # Kasematten
        for t in (0.26, 0.34, 0.62, 0.7, 0.78):
            x, a, z = h.point(t, 0.55, s, 0.0)
            m.lathe(x - s * 0.05, a - 0.12, z, [(0.17, 0), (0.17, 0.26), (0, 0.3)], "steel", (0.5, 0.54, 0.58), 9, 1)
            m.pipe([(x + s * 0.08, a + 0.03, z), (x + s * 0.42, a + 0.06, z - 0.12)], [0.035, 0.025], "plaster", BLACK, 5)
    block(m, y, 0.35, 1.3, 0.34, 4.6, LIGHT, holes=True)
    for i in range(4):
        funnel(m, -0.95 + i * 0.85, y + 0.36, 1.35, 0.2, 0.24, 0.1, (0.72, 0.6, 0.36))
    top = block(m, y + 0.3, -1.95, 1.15, 0.45, 0.6, LIGHT, glass=0.2)
    block(m, y + 0.3, 2.75, 1.0, 0.35, 0.55, LIGHT, glass=0.18)
    turret(m, -3.05, h.floor(0.2), 0.95, 1, tint=NAVY)
    turret(m, 3.75, h.floor(0.87), 0.95, 1, True, NAVY)
    for z, k in ((-1.65, 1.0), (2.7, 0.95)):
        mast(m, z, top, 2.7 * k, 0.07)
        crow(m, top + 1.4 * k, z, 0.17)
        m.pipe([(-0.7, top + 2.1 * k, z), (0.7, top + 2.1 * k, z)], 0.02)
        m.pennant(0, top + 2.72 * k, z, 0.5, 0.2)
    m.rope((0, top + 2.6, -1.65), (0, top + 2.5, 2.7), 0.01, (0.2, 0.2, 0.2))
    for z in (0.0, 1.5):
        for s in (-1, 1):
            boat(m, s * 0.85, y + 0.2, z, 0.95)
    anchors(m, h)
    railing(m, h, 0.03, 0.2, 5)
    m.ensign(4.7, h.floor(1), 0.9)


def dreadnought(m):
    h = steel_hull(m, 2.7, 0.75, (0.52, 0.56, 0.6), ("deck", 0.95), rake=-0.2, bow_rise=0.3, flare=0.06, stern=0.45, draught=0.65)
    y = h.floor(0.5)
    turret(m, -3.05, h.floor(0.2), 1.15, 2, tint=NAVY)
    for s in (-1, 1):
        turret(m, -0.55, y, 1.0, 2, tint=NAVY, x=s * 0.82, angle=-s * 0.35)
    turret(m, 1.75, y, 1.1, 2, True, NAVY)
    turret(m, 3.35, h.floor(0.84), 1.1, 2, True, NAVY)
    top = block(m, y, -1.75, 1.35, 0.5, 0.95, LIGHT, holes=True)
    top = block(m, top, -1.8, 1.0, 0.36, 0.6, LIGHT, glass=0.2)
    funnel(m, -0.85, y, 1.75, 0.26, 0.36, 0.05, (0.55, 0.58, 0.6))
    funnel(m, 0.65, y, 1.85, 0.3, 0.46, 0.05, (0.55, 0.58, 0.6))
    block(m, y, 0.65, 0.95, 0.42, 1.2, LIGHT, holes=True)
    lattice(m, y + 0.4, -0.25, 2.4, 0.3)
    m.lathe(0, y + 2.4, -0.25, [(0.16, 0), (0.24, 0.1), (0.24, 0.28), (0, 0.34)], "steel", LIGHT, 9, 1)
    lattice(m, y, 2.55, 1.5, 0.22)
    for s in (-1, 1):
        for z in (0.35, 1.05):
            boat(m, s * 0.95, y + 0.06, z, 0.85)
        for t in (0.3, 0.45, 0.6, 0.75):                     # Torpedonetzstangen
            a, b = h.point(t, 0.7, s, 0.02), h.point(t + 0.07, 0.25, s, 0.03)
            m.pipe([a, b], 0.018, "plaster", LIGHT, 4)
    anchors(m, h)
    railing(m, h, 0.03, 0.95, 18)
    m.ensign(4.7, h.floor(1), 0.9)


def destroyer(m, name):
    """Schlanke Zerstoerer: Dardo (ein Schornstein, Doppeltuerme) und Warrington (zwei Schornsteine, Tarnanstrich)."""
    dardo = name == "dardo"
    look = (0.68, 0.72, 0.74) if dardo else (0.44, 0.51, 0.59)
    h = steel_hull(m, 1.8 if dardo else 1.95, 0.6, look, ("grip", (0.55, 0.34, 0.27) if dardo else (0.36, 0.42, 0.5)), bow_rise=0.5, flare=0.3, stern=0.6)
    y = h.floor(0.5)
    fore = h.castle(m, 0.04, 0.34, 0.24, "steel", look, 0.0, trim=look, step=6, floor=("grip", (0.55, 0.34, 0.27) if dardo else (0.36, 0.42, 0.5)))
    turret(m, -3.0, fore, 0.72, 2 if dardo else 1, tint=look)
    top = block(m, fore, -1.95, 1.0, 0.34, 0.95, look, holes=True)
    if not dardo:
        turret(m, -2.35, fore, 0.68, 1, tint=look, raised=0.36)
        top = block(m, fore, -1.6, 0.95, 0.42, 0.8, look, holes=True)
    bridge = block(m, top, -1.75 if dardo else -1.5, 0.85, 0.36, 0.55, look, glass=0.2)
    m.lathe(0, bridge, -1.7 if dardo else -1.45, [(0.17, 0), (0.17, 0.2), (0.1, 0.27), (0, 0.27)], "steel", LIGHT, 8, 1)
    m.pipe([(-0.28, bridge + 0.2, -1.6), (0.28, bridge + 0.2, -1.6)], 0.045, "plaster", DARK, 6)
    lattice(m, bridge - 0.1, -1.2, 1.35, 0.18)
    if dardo:
        funnel(m, -0.45, y, 1.6, 0.3, 0.62, 0.3, look)
        block(m, y, 0.0, 0.85, 0.3, 2.2, look, holes=True)
    else:
        funnel(m, -0.55, y, 1.45, 0.22, 0.36, 0.2, look)
        funnel(m, 0.75, y, 1.35, 0.22, 0.36, 0.2, look)
        radar(m, bridge + 1.7, -1.2, 0.44, 0.2)
    for z in (0.95, 1.85) if dardo else (0.15, 1.55):        # Torpedorohre
        m.lathe(0, y, z, [(0.22, 0), (0.22, 0.12), (0, 0.12)], "plaster", DARK, 8, 1)
        for i in range(3):
            m.pipe([((i - 1) * 0.15, y + 0.2, z - 0.5), ((i - 1) * 0.15, y + 0.2, z + 0.5)], 0.07, "plaster", mix(look, DARK, 0.5), 7)
    block(m, y, 2.7, 0.85, 0.36, 0.85, look, holes=True)
    turret(m, 2.75, y + 0.38, 0.68, 2 if dardo else 1, True, look)
    turret(m, 3.8, h.floor(0.88), 0.72, 2 if dardo else 1, True, look)
    for s in (-1, 1):
        aa(m, s * 0.55, y + 0.02, 0.45, 1.1)
        aa(m, s * 0.55, y + 0.02, 2.05, 1.1)
        boat(m, s * 0.62, y + 0.02, -0.75, 0.75)
        for i in range(4):                                   # Wasserbomben
            m.pipe([(s * 0.3, h.floor(0.95) + 0.09, 4.3 + i * 0.13), (s * 0.55, h.floor(0.95) + 0.09, 4.3 + i * 0.13)], 0.06, "plaster", DARK, 6)
    if not dardo:                                            # Tarnflecken
        for s in (-1, 1):
            for a, b in ((0.16, 0.27), (0.42, 0.55), (0.7, 0.8)):
                m.face([h.point(a, 0.15, s, 0.008), h.point(b - 0.02, 0.15, s, 0.008), h.point(b + 0.04, 0.71, s, 0.008), h.point(a + 0.05, 0.71, s, 0.008)], "plaster", (0.26, 0.33, 0.42), outward=(s, 0, 0))
    anchors(m, h, 0.12)
    railing(m, h, 0.36, 0.97, 14)
    m.ensign(4.75, h.floor(1), 0.8, 0.65, 0.42)


def bismarck(m):
    look = (0.6, 0.64, 0.67)
    h = steel_hull(m, 2.75, 0.78, look, ("deck", 0.92), bow_rise=0.45, flare=0.3, draught=0.65, stern=0.42)
    y = h.floor(0.5)
    turret(m, -3.05, h.floor(0.2), 1.1, 2, tint=look, long=1.1)
    turret(m, -2.1, h.floor(0.29), 1.1, 2, tint=look, raised=0.36, long=1.1)
    turret(m, 2.4, y, 1.1, 2, True, look, raised=0.36, long=1.1)
    turret(m, 3.4, h.floor(0.84), 1.1, 2, True, look, long=1.1)
    deck = block(m, y, 0.15, 1.75, 0.34, 3.4, look, holes=True)
    top = block(m, deck, -0.95, 1.25, 0.42, 0.95, look, glass=0.2)
    top = block(m, top, -0.85, 0.85, 0.6, 0.6, look, holes=True)
    top = block(m, top, -0.88, 1.0, 0.3, 0.55, look, glass=0.18)
    m.lathe(0, top, -0.85, [(0.24, 0), (0.24, 0.16), (0.14, 0.26), (0, 0.26)], "steel", look, 9, 1)
    m.pipe([(-0.52, top + 0.14, -0.85), (0.52, top + 0.14, -0.85)], 0.055, "plaster", DARK, 6)
    radar(m, top + 0.25, -0.8, 0.46, 0.2)
    funnel(m, 0.25, deck, 1.35, 0.32, 0.52, 0.14, look)
    lattice(m, deck, 1.0, 1.9, 0.24)
    block(m, deck, 1.45, 0.95, 0.38, 0.6, look, glass=0.18)
    for s in (-1, 1):
        for z in (-0.95, 0.15, 1.25):
            turret(m, z, y, 0.55, 2, tint=look, x=s * 1.08, angle=-s * 1.1)
        for z in (-0.4, 0.7):
            aa(m, s * 0.72, deck, z, 1.2)
        boat(m, s * 0.62, deck + 0.02, 0.35, 0.8)
        for a in (0.2, 0.72):                                # Zebrastreifen
            for i in range(3):
                t = a + i * 0.045
                m.face([h.point(t, 0.15, s, 0.008), h.point(t + 0.022, 0.15, s, 0.008), h.point(t + 0.04, 0.71, s, 0.008), h.point(t + 0.018, 0.71, s, 0.008)], "plaster", BLACK if i % 2 else (0.95, 0.95, 0.93), outward=(s, 0, 0))
    anchors(m, h)
    railing(m, h, 0.03, 0.96, 18)
    m.ensign(4.72, h.floor(1), 0.9)


def transport_atomic(m):
    """Landungsschiff: offene Ladewanne mit Kisten, Lastwagen und Bugklappe."""
    look = (0.5, 0.56, 0.52)
    h = steel_hull(m, 2.9, 0.85, look, ("grip", (0.42, 0.45, 0.44)), entry=0.26, power=0.5, stern=0.8, bow_rise=0.35, flare=0.1, rake=0.35, tip=0.42, wall=0.24)
    y = h.floor(0.4)
    w = h.half(0)
    m.face([(-w * 0.9, 0.1, -4.72), (w * 0.9, 0.1, -4.72), (w, h.rail(0) + 0.05, -5.04), (-w, h.rail(0) + 0.05, -5.04)], "ribs", look, outward=(0, 0, -1))
    m.picture((0, h.rail(0) * 0.42, -5.0), kit.BACK, w * 1.5, 0.26, "warning")
    for x, z, c in ((-0.65, -3.0, (0.62, 0.66, 0.4)), (0.65, -3.0, (0.7, 0.42, 0.28)), (-0.65, -1.7, (0.36, 0.5, 0.6)), (0.65, -1.7, (0.62, 0.66, 0.4)), (-0.65, -0.4, (0.7, 0.42, 0.28))):
        m.box(x, y, z, 0.95, 0.5, 1.1, "ribs", c)
    m.box(-0.65, y + 0.5, -1.7, 0.95, 0.5, 1.1, "ribs", (0.75, 0.72, 0.62))
    for z in (-0.55,):                                       # Lastwagen
        m.box(0.65, y + 0.14, z, 0.6, 0.1, 1.2, "plaster", DARK)
        m.box(0.65, y + 0.24, z - 0.42, 0.56, 0.36, 0.32, "plaster", (0.42, 0.48, 0.32))
        m.picture((0.65, y + 0.4, z - 0.59), kit.BACK, 0.46, 0.16, "bridge")
        for s in (-1, 1):
            m.face([(0.65 + s * 0.3, y + 0.24, z - 0.2), (0.65 + s * 0.3, y + 0.24, z + 0.6), (0.65 + s * 0.16, y + 0.72, z + 0.6), (0.65 + s * 0.16, y + 0.72, z - 0.2)], "plaster", (0.5, 0.54, 0.36), outward=(s, 0.3, 0))
            for d in (-0.4, 0.15, 0.45):
                m.pipe([(0.65 + s * 0.2, y + 0.12, z + d), (0.65 + s * 0.32, y + 0.12, z + d)], 0.12, "plaster", BLACK, 8)
        m.face([(0.49, y + 0.72, z - 0.2), (0.81, y + 0.72, z - 0.2), (0.81, y + 0.72, z + 0.6), (0.49, y + 0.72, z + 0.6)], "plaster", (0.5, 0.54, 0.36), outward=(0, 1, 0))
    m.pipe([(0, y, 0.75), (0, y + 2.1, 0.75)], [0.09, 0.05], "plaster", (0.86, 0.68, 0.2), 6)
    for s in (-1, 1):
        m.pipe([(0, y + 0.35, 0.7), (s * 0.75, y + 1.75, -0.9)], [0.05, 0.03], "plaster", (0.86, 0.68, 0.2), 5)
        m.rope((0, y + 2.05, 0.75), (s * 0.75, y + 1.75, -0.9), 0.012, (0.2, 0.2, 0.2))
        m.rope((s * 0.75, y + 1.75, -0.9), (s * 0.75, y + 0.9, -0.9), 0.012, (0.2, 0.2, 0.2))
    top = block(m, y, 2.7, 2.2, 0.55, 1.9, LIGHT, holes=True)
    top = block(m, top, 2.4, 1.8, 0.42, 1.0, LIGHT, holes=True)
    top = block(m, top, 2.25, 2.0, 0.36, 0.7, LIGHT, glass=0.22)
    funnel(m, 3.1, y + 0.6, 1.2, 0.26, 0.34, 0.12, LIGHT)
    lattice(m, top, 2.3, 0.75, 0.16, tint=LIGHT)
    radar(m, top, 2.0, 0.45, 0.18)
    for s in (-1, 1):
        aa(m, s * 0.95, y + 0.6, 3.5, 1.2)
        boat(m, s * 1.02, y + 0.62, 2.75, 0.85)
    anchors(m, h, 0.12)
    m.ensign(4.65, h.floor(1), 1.0)


def trawler(m):
    h = steel_hull(m, 2.9, 0.75, (0.2, 0.36, 0.5), ("deck", 0.85), entry=0.42, power=0.62, stern=0.72, bow_rise=0.75, wall=0.26, flare=0.2)
    m_y = h.floor(0.5)
    h.ledge(m, 0.02, 0.98, 0.99, 0.09, "plaster", (0.95, 0.95, 0.9))
    white = (0.97, 0.97, 0.94)
    top = block(m, m_y, -1.35, 1.75, 0.62, 1.7, white, holes=True)
    top = block(m, top, -1.5, 1.5, 0.6, 1.15, white, glass=0.3)
    funnel(m, -0.45, m_y + 0.6, 1.0, 0.18, 0.22, 0.05, white)
    mast(m, -1.3, top, 1.25, 0.05)
    radar(m, top + 0.65, -1.35, 0.55, 0.12)
    dome(m, 0.45, top, -1.3, 0.14)
    yellow = (0.94, 0.68, 0.18)
    for s in (-1, 1):                                        # Heckgalgen
        m.pipe([(s * 0.95, h.floor(0.9), 3.7), (s * 0.75, m_y + 2.0, 3.75)], 0.075, "plaster", yellow, 6)
        m.pipe([(s * 0.75, m_y + 1.95, 3.75), (s * 0.4, m_y + 1.3, 0.2)], 0.035, "plaster", yellow, 5)
        m.pipe([(s * 0.95, m_y, 0.2), (s * 1.95, m_y + 1.75, 0.4)], 0.05, "plaster", yellow, 5)  # Ausleger
        m.rope((s * 1.95, m_y + 1.75, 0.4), (0, top + 1.0, -1.3), 0.012, (0.2, 0.2, 0.2))
        m.rope((s * 1.95, m_y + 1.75, 0.4), (s * 1.95, 0.6, 0.45), 0.012, (0.2, 0.2, 0.2))
    m.pipe([(-0.8, m_y + 1.98, 3.75), (0.8, m_y + 1.98, 3.75)], 0.08, "plaster", yellow, 6)
    m.sheet([[(-0.6 + 0.3 * i, m_y + 1.95 - 0.36 * j, 3.78 + 0.1 * sin(j * 0.8) + 0.05 * (i % 2)) for i in range(5)] for j in range(4)], "net")
    m.pipe([(-0.65, m_y + 0.32, 2.7), (0.65, m_y + 0.32, 2.7)], 0.32, "net", 1.1, 10)
    m.plate(0, m_y + 0.015, 1.4, 0.8, 0.8, "grating")
    for x, z in ((-0.85, 1.0), (-0.85, 1.45), (0.85, 1.05), (0.85, 1.5)):
        m.box(x, m_y, z, 0.42, 0.24, 0.36, "plaster", (0.92, 0.42, 0.2) if x < 0 else (0.3, 0.6, 0.7))
        m.box(x, m_y + 0.2, z, 0.34, 0.06, 0.28, "net", (0.75, 0.95, 1.0))
    for s in (-1, 1):
        for t in (0.35, 0.55, 0.75):
            x, y, z = h.point(t, 0.72, s, 0.07)
            m.lathe(x, y - 0.12, z, [(0.05, 0), (0.12, 0.08), (0.12, 0.18), (0.05, 0.26)], "plaster", (0.95, 0.5, 0.2), 7, 1)
    anchors(m, h, 0.14)
    m.ensign(4.7, h.floor(1), 0.9)


# --- Flugzeugtraeger: Deck genau auf y = 0,9 und Bahn auf der Mittelachse ---
def flight_deck(m, outline, tint, edge):
    n = len(outline)
    m.prism([(x, y, z) for y in (0.72, 0.89) for x, z in outline], n, "steel", edge, (), top="grip")
    m.face([(x, 0.892, z) for x, z in outline], "grip", tint, outward=(0, 1, 0))


def stripe(m, x, z, w, d, tint=(0.93, 0.92, 0.86), y=0.897, player=False):
    m.face([(x - w / 2, y, z - d / 2), (x + w / 2, y, z - d / 2), (x + w / 2, y, z + d / 2), (x - w / 2, y, z + d / 2)], "cloth" if player else "plaster", tint, outward=(0, 1, 0), player=player)


def enterprise(m):
    look = NAVY
    h = steel_hull(m, 2.35, 0.7, look, ("grip", DARK), z0=-4.85, z1=4.9, bow_rise=0.0, stern_rise=0.0, draught=0.6, flare=0.15, rake=0.6, stripe=False)
    outline = [(-0.62, -5.0), (0.62, -5.0), (1.2, -4.2), (1.42, -3.0), (1.62, -0.6), (1.62, 2.9), (1.32, 5.0), (-1.32, 5.0), (-1.55, 3.4), (-1.55, -2.2), (-1.2, -4.2)]
    flight_deck(m, outline, (0.42, 0.47, 0.54), look)
    for i in range(16):
        stripe(m, 0, -4.4 + i * 0.58, 0.07, 0.34)
    for x in (-0.72, 0.72):
        stripe(m, x, 0.1, 0.045, 8.9)
    for z in (-4.62, 4.62):
        for i in range(5):
            stripe(m, (i - 2) * 0.24, z, 0.1, 0.42)
    for i in range(6):
        stripe(m, 0, 2.4 + i * 0.28, 1.36, 0.02, (0.16, 0.17, 0.18))
    stripe(m, 0, -3.55, 1.3, 0.3, 1.0, 0.896, True)
    stripe(m, 0, 4.15, 1.3, 0.2, 1.0, 0.896, True)
    for x, z in ((-1.13, -1.0), (-1.13, 2.4), (1.13, -2.4)):
        m.plate(x, 0.898, z, 0.72, 0.9, "lift")
    x = 1.36                                                 # Insel an Steuerbord
    top = block(m, 0.89, 0.85, 0.46, 0.5, 2.0, look, holes=True, x=x)
    top = block(m, top, 0.25, 0.46, 0.34, 0.7, look, glass=0.18, x=x)
    funnel(m, 1.2, 1.4, 0.85, 0.2, 0.42, 0.08, look, x=x)
    lattice(m, top, 0.4, 0.95, 0.15, x=x)
    radar(m, top, 0.05, 0.44, 0.24, x=x)
    dome(m, x, 1.42, 1.72, 0.12, LIGHT)
    for s in (-1, 1):
        for z in (-3.0, -2.0, 0.3 if s < 0 else 3.4, 3.7 if s < 0 else 4.1):
            t = h.t(z)
            m.box(s * 1.58 if abs(z) < 3.2 else s * 1.4, 0.6, z, 0.36, 0.08, 0.55, "plaster", look)
            aa(m, s * (1.62 if abs(z) < 3.2 else 1.44), 0.68, z, 0.9)
        for i in range(6):                                   # Hallentore
            p = h.point(0.24 + 0.1 * i, 0.55, s, 0.02)
            m.picture((p[0], 0.24, p[2]), WEST if s < 0 else EAST, 0.62, 0.34, "holes", tint=(0.6, 0.64, 0.68))
    anchors(m, h, 0.12)
    m.ensign(1.95, 1.4, 0.95, 0.6, 0.38, x)


def nexus(m):
    h = steel_hull(m, 1.9, 0.72, PALE, ("grip", DARK), under=SLATE, z0=-4.9, z1=4.9, bow_rise=0.0, stern_rise=0.0, draught=0.7, flare=0.0, rake=-0.9, tumble=0.2, stripe=False, power=1.0, entry=0.6)
    for s in (-1, 1):                                        # Ausleger-Ruempfe
        m.pipe([(s * 1.42, -0.02, -2.6), (s * 1.42, 0.0, -1.4), (s * 1.42, 0.0, 3.6), (s * 1.42, 0.05, 4.7)], [0.03, 0.3, 0.32, 0.16], "steel", SLATE, 8)
        for z in (-1.0, 1.2, 3.2):
            m.box(s * 1.42, 0.2, z, 0.2, 0.55, 0.9, "steel", PALE)
        m.pipe([(s * 1.02, 0.42, -3.2), (s * 1.02, 0.42, 4.4)], 0.03, "plaster", GLOW, 4)
    outline = [(-0.28, -5.0), (0.28, -5.0), (1.3, -3.5), (1.78, -1.6), (1.78, 3.4), (1.3, 5.0), (-1.3, 5.0), (-1.78, 3.4), (-1.78, -1.6), (-1.3, -3.5)]
    flight_deck(m, outline, (0.34, 0.39, 0.46), PALE)
    ring = [(x * 1.005, 0.86, z * 1.0) for x, z in outline]
    for a, b in zip(ring[1:5], ring[2:6]):
        m.pipe([a, b], 0.025, "plaster", GLOW, 4)
    for a, b in zip(ring[6:9], ring[7:10]):
        m.pipe([a, b], 0.025, "plaster", GLOW, 4)
    for x in (-0.6, 0.6):                                    # Magnetbahn
        stripe(m, x, -0.1, 0.05, 8.2, GLOW)
    for i in range(9):
        z = -3.9 + i * 0.95
        for s in (-1, 1):
            m.face([(0, 0.897, z - 0.16), (s * 0.2, 0.897, z + 0.06), (s * 0.2, 0.897, z + 0.2), (0, 0.897, z - 0.02)], "plaster", (0.93, 0.95, 0.96), outward=(0, 1, 0))
    stripe(m, 0, -3.35, 1.1, 0.25, 1.0, 0.896, True)
    stripe(m, 0, 4.45, 1.9, 0.3, 1.0, 0.896, True)
    for x, z in ((-1.2, -0.6), (-1.2, 1.4), (-1.2, 3.0), (1.2, 3.2)):
        m.plate(x, 0.898, z, 0.72, 0.85, "helipad" if z > 2 else "lift")
    x = 1.38
    block(m, 0.89, 0.9, 0.62, 0.62, 2.1, PALE, 0.09, x=x, front=0.6, roof=False)
    block(m, 1.49, 1.0, 0.44, 0.42, 1.05, SLATE, 0.05, x=x, front=0.32, roof=False)
    for s, right in ((-1, WEST), (1, EAST)):
        m.picture((x + s * 0.245, 1.6, 1.12), right, 0.72, 0.13, "glow")
    m.pipe([(x, 1.9, 1.15), (x, 2.75, 1.25)], [0.05, 0.015], "plaster", PALE, 5)
    dome(m, x, 1.5, 1.72, 0.17)
    dome(m, x, 1.9, 0.95, 0.11, GLOW)
    m.ensign(2.0, 1.45, 0.9, 0.6, 0.38, x)


# --- U-Boote ---
def fin(m, x, y, z, w, d, h, tint, back=0.0, front=0.0):
    """Schmale Flosse mit schraeger Vorderkante."""
    m.prism([(x - w / 2, y, z), (x + w / 2, y, z), (x + w / 2, y, z + d), (x - w / 2, y, z + d),
             (x - w / 3, y + h, z + front), (x + w / 3, y + h, z + front), (x + w / 3, y + h, z + d - back), (x - w / 3, y + h, z + d - back)], 4, "steel", tint, ())


def planes(m, y, z, reach, d, tint, inner=0.0):
    for s in (-1, 1):
        m.prism([(s * a, y + b, z + c) for b in (-0.035, 0.035) for a, c in ((inner, 0), (reach, d * 0.35), (reach, d * 0.9), (inner, d))], 4, "steel", tint, ())


def propeller(m, y, z, r, tint=BRONZE):
    m.pipe([(0, y, z - 0.12), (0, y, z + 0.08)], [0.09, 0.03], "plaster", tint, 6)
    for i in range(5):
        a = i * tau / 5
        m.face([(0, y, z), (r * cos(a), y + r * sin(a), z - 0.05), (r * cos(a + 0.5), y + r * sin(a + 0.5), z + 0.05)], "plaster", tint, outward=(0, 0, 1))
        m.face([(0, y, z), (r * cos(a), y + r * sin(a), z - 0.05), (r * cos(a + 0.5), y + r * sin(a + 0.5), z + 0.05)], "plaster", tint, outward=(0, 0, -1))


def tower(m, y, z, w, d, h, tint, rake=0.1):
    """Turm mit Band in Spielerfarbe."""
    oval(m, 0, y, z, [(w, d, 0, 0), (w * 0.95, d * 0.97, h * 0.6, rake * 0.6)], "steel", tint)
    oval(m, 0, y, z, [(w * 0.95, d * 0.97, h * 0.6, rake * 0.6), (w * 0.93, d * 0.95, h * 0.8, rake * 0.8)], player=True)
    oval(m, 0, y, z, [(w * 0.93, d * 0.95, h * 0.8, rake * 0.8), (w * 0.9, d * 0.92, h, rake)], "steel", tint, top=("grip", DARK))


def u_boat(m):
    look = (0.5, 0.55, 0.58)
    m.pipe([(0, -0.25, -4.7), (0, -0.28, -4.0), (0, -0.3, -2.6), (0, -0.3, 1.6), (0, -0.28, 3.4), (0, -0.2, 4.7)], [0.05, 0.38, 0.56, 0.58, 0.42, 0.06], "steel", mix(look, DARK, 0.45), 12)
    for s in (-1, 1):                                        # Satteltanks
        m.pipe([(s * 0.42, -0.3, -2.0), (s * 0.5, -0.3, -1.0), (s * 0.5, -0.3, 1.2), (s * 0.42, -0.3, 2.2)], [0.08, 0.34, 0.34, 0.08], "steel", mix(look, DARK, 0.3), 9)
    h = Hull(0.72, 0.36, 0.25, -5.0, 4.9, 0.4, 0.8, 0.45, 0.12, 0.3, 0.0, 0.3, 0.2, 0.0, 0.02, tip=0.06)
    h.build(m, [(1.0, "steel", look)], under=("steel", mix(look, DARK, 0.4)), deck=("deck", 0.62), cap=("plaster", look))
    y = 0.36
    tower(m, y, -0.35, 0.33, 0.6, 0.72, look)
    oval(m, 0, y, 0.65, [(0.3, 0.45, 0, 0), (0.3, 0.45, 0.36, 0)], "steel", look, top=("grip", DARK))
    aa(m, 0, y + 0.36, 0.75, 1.3)
    m.pipe([(0, 1.0, -0.4), (0, 1.75, -0.4)], 0.028, "plaster", DARK, 5)
    m.pipe([(0.1, 1.0, -0.2), (0.1, 1.5, -0.2)], 0.022, "plaster", DARK, 5)
    m.lathe(0, h.floor(0.33), -1.85, [(0.15, 0), (0.15, 0.1), (0.07, 0.2)], "plaster", DARK, 8, 1)
    m.pipe([(0, 0.6, -1.65), (0, 0.72, -2.75)], [0.06, 0.035], "plaster", DARK, 6)
    m.rope((0, h.rail(0), -4.9), (0, 1.05, -0.8), 0.012, (0.2, 0.2, 0.22))
    m.rope((0, h.rail(1), 4.8), (0, 1.05, 0.2), 0.012, (0.2, 0.2, 0.22))
    planes(m, -0.3, 4.0, 0.75, 0.55, look)
    planes(m, -0.25, -4.1, 0.6, 0.45, look)
    fin(m, 0, -0.75, 4.25, 0.07, 0.6, 0.85, look)
    m.ensign(0.95, y + 0.36, 0.8, 0.5, 0.32)


def nuclear(m, name):
    """Nautilus (Jagd-U-Boot), Trident (Raketen), Jagd- und Raketen-U-Boot der Zukunft."""
    late = name in ("hunter_submarine", "missile_submarine")
    missile = name in ("trident", "missile_submarine")
    look = (0.3, 0.33, 0.37) if not late else (0.36, 0.44, 0.53)
    r = {"nautilus": 0.68, "trident": 0.8, "hunter_submarine": 0.72, "missile_submarine": 0.86}[name]
    c = -r * 0.45
    shape = [(-4.95, 0.12), (-4.8, 0.45), (-4.4, 0.78), (-3.7, 0.97), (-2.8, 1.0), (1.8, 1.0), (3.2, 0.78), (4.2, 0.42), (4.75, 0.12)]
    if late:
        shape = [(-4.95, 0.06), (-4.3, 0.5), (-3.3, 0.86), (-2.0, 1.0), (1.4, 1.0), (3.0, 0.72), (4.2, 0.36), (4.75, 0.14)]
    m.pipe([(0, c, z) for z, _ in shape], [r * k for _, k in shape], "steel", look, 16)
    y = c + r
    if missile:                                              # Raketenruecken mit Luken
        n = 8 if not late else 6
        m.prism([(x, a, z) for a, w, z0, z1 in ((y - 0.25, 0.62, -0.7, 3.0), (y + 0.16, 0.46, -0.45, 2.5)) for x, z in ((-w, z0), (w, z0), (w, z1), (-w, z1))], 4, "steel", look, (0,))
        for i in range(n):
            for s in (-1, 1):
                z = -0.2 + i * 2.55 / (n - 1)
                m.lathe(s * 0.22, y + 0.15, z, [(0.15, 0), (0.15, 0.035), (0, 0.045)], "plaster", GLOW if late and i % 2 else (0.62, 0.65, 0.68), 9, 1)
    at = {"nautilus": -1.2, "trident": -2.2, "hunter_submarine": -0.9, "missile_submarine": -1.75}[name]
    if not late:
        tower(m, y - 0.12, at, 0.21, 0.62, 0.95, look, 0.06)
        planes(m, y + 0.42, at - 0.28, 0.85, 0.5, look, 0.1)
        for i, tall in enumerate((0.6, 0.42, 0.5)):
            m.pipe([(0, y + 0.8, at - 0.25 + i * 0.24), (0, y + 0.8 + tall, at - 0.25 + i * 0.24)], 0.03, "plaster", (0.55, 0.58, 0.6), 5)
        m.box(0, y - 0.02, -3.0, 0.34, 0.035, 1.0, "grip", DARK)
    else:
        fin(m, 0, y - 0.12, at - 0.75, 0.4, 1.7, 0.72, look, 0.18, 0.75)
        for s, right in ((-1, WEST), (1, EAST)):
            m.picture((s * 0.19, y + 0.14, at + 0.25), right, 0.85, 0.12, "glow")
            m.pipe([(s * r * 0.99, c + 0.12, -2.6), (s * r * 1.0, c + 0.12, 1.4)], 0.025, "plaster", GLOW, 4)
            m.face([(s * 0.165, y + 0.36, at + 0.05), (s * 0.165, y + 0.36, at + 0.75), (s * 0.145, y + 0.55, at + 0.72), (s * 0.145, y + 0.55, at + 0.2)], "cloth", player=True, outward=(s, 0.1, 0))
        m.picture((0, y - 0.02, -2.7), (1, 0, 0), 0.42, 0.9, "canopy", up=(0, 0.12, -1))
        m.pipe([(0, y + 0.55, at + 0.4), (0, y + 0.95, at + 0.45)], 0.025, "plaster", PALE, 5)
    for k, z in ((0.55, -0.0), (0.55, 1.2)) if name == "nautilus" else ():
        m.lathe(0, y - 0.01, z, [(0.13, 0), (0.13, 0.03), (0, 0.04)], "plaster", (0.55, 0.58, 0.6), 9, 1)
    if name == "hunter_submarine":                                 # Hammerbug
        m.prism([(x, c + a, z) for a, k in ((-0.12, 1.0), (0.14, 0.85)) for x, z in ((-1.25 * k, -4.45), (-0.5 * k, -4.95), (0.5 * k, -4.95), (1.25 * k, -4.45), (1.15 * k, -3.95), (-1.15 * k, -3.95))], 6, "steel", mix(look, PALE, 0.3), ())
        for s in (-1, 1):
            m.lathe(s * 1.12, c - 0.1, -4.2, [(0.13, 0), (0.17, 0.12), (0.1, 0.27), (0, 0.29)], "plaster", GLOW, 8, 1)
    ring = 4.0
    planes(m, c, ring - 0.1, 1.05, 0.7, look)
    fin(m, 0, c, ring - 0.1, 0.09, 0.75, 0.95, look, 0.0, 0.3)
    fin(m, 0, c - 0.75, ring - 0.05, 0.09, 0.7, 0.75, look)
    stripe_y = c + 0.88
    m.face([(0.055, c + 0.5, ring + 0.18), (0.055, c + 0.5, ring + 0.62), (0.04, stripe_y, ring + 0.62), (0.04, stripe_y, ring + 0.26)], "cloth", player=True, outward=(1, 0, 0))
    m.face([(-0.055, c + 0.5, ring + 0.18), (-0.055, c + 0.5, ring + 0.62), (-0.04, stripe_y, ring + 0.62), (-0.04, stripe_y, ring + 0.26)], "cloth", player=True, outward=(-1, 0, 0))
    if late:
        m.pipe([(0, c, 4.55), (0, c, 5.0)], [0.34, 0.26], "steel", DARK, 10)
        m.picture((0, c - 0.22, 5.005), kit.FRONT, 0.44, 0.44, "core")
    else:
        propeller(m, c, 4.9, 0.42)


# --- Zukunft, Epoche 13 bis 15 ---
def stealth(m, beam, deck, tint=PALE, **more):
    """Glatter Rumpf mit einfallenden Waenden, Leuchtlinie und Band in Spielerfarbe."""
    h = steel_hull(m, beam, deck, tint, ("grip", (0.36, 0.41, 0.48)), under=SLATE, **{"rake": -0.7, "tumble": 0.24, "flare": 0.0, "bow_rise": 0.05, "entry": 0.62, "power": 0.95, "stern": 0.7, "tip": 0.04, "draught": 0.6, **more})
    for s in (-1, 1):
        m.pipe([h.point(0.06 + 0.9 * i / 10, 0.44, s, 0.012) for i in range(11)], 0.022, "plaster", GLOW, 4)
    return h


def railgun(m, z, y, s=1.0, aft=False, x=0.0, twin=False, tint=PALE):
    m.place(x, y, z, pi if aft else 0.0)
    m.lathe(0, 0, 0, [(0.44 * s, 0), (0.4 * s, 0.09 * s)], "plaster", DARK, 12, 2)
    low = [(-0.2, -0.62), (0.2, -0.62), (0.42, 0.05), (0.32, 0.55), (-0.32, 0.55), (-0.42, 0.05)]
    m.prism([(a * k * s, h * s, b * k * s) for h, k in ((0.08, 1.0), (0.36, 0.62)) for a, b in low], 6, "steel", tint)
    for o in ((-0.13, 0.13) if twin else (0.0,)):
        for d in (-0.045, 0.045):
            m.pipe([((o + d) * s, 0.24 * s, -0.4 * s), ((o + d) * s, 0.36 * s, -1.6 * s)], 0.026 * s, "plaster", DARK, 4)
        m.pipe([(o * s, 0.25 * s, -0.5 * s), (o * s, 0.35 * s, -1.5 * s)], 0.018 * s, "plaster", GLOW, 4)
    m.place()


def spire(m, y, z, h, w=0.55, tint=PALE):
    """Integrierter Mast mit Radarflaechen."""
    m.box(0, y, z, w, h, w, "steel", tint, taper=w * 0.28)
    for right, dx, dz in ((kit.BACK, 0, -1), (kit.FRONT, 0, 1), (EAST, 1, 0), (WEST, -1, 0)):
        lean = (-dx * w * 0.28 / h, 1.0, -dz * w * 0.28 / h)
        m.picture((dx * (w * 0.44 + 0.012), y + h * 0.2, dz * (w * 0.44 + 0.012) + z), right, w * 0.52, h * 0.42, "radar", up=lean)
    m.pipe([(0, y + h, z), (0, y + h + 0.6, z)], [0.04, 0.012], "plaster", tint, 5)
    m.pipe([(-0.3, y + h + 0.25, z), (0.3, y + h + 0.25, z)], 0.015, "plaster", tint, 4)


def glass_front(m, x, y, z, w, h, lean):
    """Durchgehendes Fensterband an der schraegen Front."""
    m.picture((x, y, z), kit.BACK, w, h, "canopy", up=(0, 1.0, lean))


def capital_ship(m):
    """Schlachtschiff der Zukunft: Trimaran mit drei Magnetgeschuetzen und Raketenschacht."""
    h = stealth(m, 2.35, 0.85, draught=0.7)
    for s in (-1, 1):
        m.pipe([(s * 1.55, 0.0, -1.2), (s * 1.55, 0.02, 0.0), (s * 1.55, 0.02, 3.2), (s * 1.55, 0.06, 4.4)], [0.03, 0.28, 0.3, 0.12], "steel", SLATE, 8)
        for z in (0.5, 2.6):
            m.prism([(s * a, b, z + c) for b in (0.3, 0.55) for a, c in ((0.8, -0.45), (1.6, -0.25), (1.6, 0.35), (0.8, 0.55))], 4, "steel", PALE, ())
        m.pipe([(s * 1.55, 0.32, 0.0), (s * 1.55, 0.32, 3.2)], 0.03, "plaster", GLOW, 4)
    y = h.floor(0.5)
    railgun(m, -2.75, h.floor(0.23), 1.15, twin=True)
    railgun(m, -1.35, y, 1.15, twin=True)
    railgun(m, 3.55, h.floor(0.85), 1.1, True, twin=True)
    block(m, y, 0.95, 1.45, 0.75, 2.6, PALE, 0.16, front=0.75, roof=False)
    block(m, y + 0.75, 0.95, 0.95, 0.5, 1.4, SLATE, 0.1, front=0.4, roof=False)
    glass_front(m, 0, y + 0.88, -0.08, 0.66, 0.24, 0.75)
    spire(m, y + 1.23, 1.15, 0.95, 0.6)
    m.plate(0, y + 0.76, 1.95, 0.7, 0.42, "cells")
    m.plate(0, h.floor(0.72) + 0.012, 2.6, 0.9, 0.62, "cells")
    for s, right in ((-1, WEST), (1, EAST)):
        m.picture((s * 0.44, y + 0.9, 1.1), right, 0.9, 0.12, "glow")
        dome(m, s * 0.42, y + 0.74, 1.75, 0.15)
    m.ensign(4.7, h.floor(1), 0.8)


def missile_frigate(m):
    """Fregatte: schlank, ein Magnetgeschuetz, Raketen und Hubschrauberdeck."""
    h = stealth(m, 1.95, 0.72)
    y = h.floor(0.5)
    railgun(m, -2.4, h.floor(0.26), 1.0)
    m.plate(0, y + 0.012, -1.35, 0.75, 0.75, "cells")
    block(m, y, 0.55, 1.2, 0.7, 2.5, PALE, 0.13, front=0.7, roof=False)
    glass_front(m, 0, y + 0.32, -0.44, 0.75, 0.26, 0.98)
    spire(m, y + 0.7, 0.35, 0.95, 0.52)
    oval(m, 0, y + 0.68, 1.2, [(0.2, 0.3, 0, 0), (0.15, 0.24, 0.3, 0.05)], player=True, top=("plaster", GLOW))
    m.plate(0, h.floor(0.8) + 0.012, 3.1, 1.15, 1.15, "helipad")
    for s in (-1, 1):
        aa(m, s * 0.45, y + 0.7, 1.55, 0.9)
    m.ensign(4.65, h.floor(1), 0.75, 0.6, 0.38)


def air_defense_cruiser(m):
    """Flugabwehrkreuzer: Werferbatterien und grosse Radarkuppel."""
    h = stealth(m, 2.15, 0.75, (0.66, 0.74, 0.8))
    y = h.floor(0.5)
    for z, back in ((-2.7, False), (-1.6, False), (2.45, True), (3.45, True)):
        at = h.floor(h.t(z))
        m.lathe(0, at, z, [(0.36, 0), (0.3, 0.16), (0, 0.16)], "plaster", DARK, 10, 2)
        w = -1 if not back else 1
        for s in (-1, 1):                                    # schraege Startbehaelter
            a, b = (s * 0.27, at + 0.3, z - w * 0.36), (s * 0.27, at + 0.66, z + w * 0.36)
            m.beam(a, b, 0.3, (0.72, 0.8, 0.86), "steel", 0.3)
            d = kit.unit(kit.sub(b, a))
            up = (0.0, d[2] * w, -d[1] * w)
            c = tuple(b[k] + d[k] * 0.012 - up[k] * 0.12 for k in range(3))
            m.picture(c, kit.BACK if w < 0 else kit.FRONT, 0.26, 0.24, "cells", up=up)
    block(m, y, 0.35, 1.25, 0.6, 2.0, (0.66, 0.74, 0.8), 0.12, front=0.5, roof=False)
    glass_front(m, 0, y + 0.26, -0.44, 0.8, 0.24, 0.8)
    m.lathe(0, y + 0.6, 0.55, [(0.36, 0), (0.3, 0.3)], "steel", PALE, 12, 2)
    m.lathe(0, y + 0.9, 0.55, [(0.36, 0), (0.55, 0.25), (0.56, 0.5), (0.38, 0.8), (0, 0.95)], "plaster", PALE, 14, 3)
    m.lathe(0, y + 1.22, 0.55, [(0.575, 0), (0.575, 0.07)], "plaster", GLOW, 14, 3)
    for s in (-1, 1):
        m.pipe([(s * 0.42, y + 0.6, 1.15), (s * 0.42, y + 1.35, 1.15)], [0.03, 0.012], "plaster", PALE, 4)
        aa(m, s * 0.75, y, -0.75, 1.0)
        aa(m, s * 0.75, y, 1.5, 1.0)
    m.ensign(4.65, h.floor(1), 0.75, 0.6, 0.38)


def heavy_transport_ship(m):
    """Transporter der Zukunft: breites Doppelrumpfschiff mit Containern, Landeplatz und Heckrampe."""
    tint = (0.72, 0.76, 0.76)
    for s in (-1, 1):
        m.pipe([(s * 1.05, -0.1, -4.95), (s * 1.05, -0.12, -3.6), (s * 1.05, -0.12, 3.6), (s * 1.05, -0.05, 4.8)], [0.04, 0.4, 0.44, 0.24], "steel", SLATE, 9)
        for z in (-2.6, 0.2, 3.0):
            m.box(s * 1.05, 0.15, z, 0.3, 0.4, 1.7, "steel", tint)
        m.pipe([(s * 1.05, 0.14, -4.1), (s * 1.05, 0.33, -2.0), (s * 1.05, 0.33, 4.0)], 0.03, "plaster", GLOW, 4)
    outline = [(-0.75, -4.5), (0.75, -4.5), (1.6, -3.2), (1.7, 4.2), (1.45, 4.9), (-1.45, 4.9), (-1.7, 4.2), (-1.6, -3.2)]
    m.prism([(x, y, z) for y in (0.45, 0.8) for x, z in outline], 8, "steel", tint, (), top="grip")
    for a, b in zip(outline, outline[1:]):
        if a[0] == b[0] * 1.0 or abs(a[1] - b[1]) > 1.0:
            m.pipe([(a[0], 0.62, a[1]), (b[0], 0.62, b[1])], 0.06, "cloth", 1.0, 4, True)
    m.face([(x * 0.94, 0.806, z * 0.97) for x, z in outline], "grip", (0.42, 0.47, 0.5), outward=(0, 1, 0))
    colors = ((0.9, 0.55, 0.24), (0.36, 0.56, 0.7), (0.86, 0.86, 0.82), (0.48, 0.62, 0.44))
    for i, z in enumerate((-1.75, -0.65, 0.45)):
        for j, x in enumerate((-0.98, 0.0, 0.98)):
            m.box(x, 0.8, z, 0.9, 0.48, 1.0, "ribs", colors[(i + j * 2) % 4])
            if (i + j) % 3 != 1:
                m.box(x, 1.28, z, 0.9, 0.48, 1.0, "ribs", colors[(i * 3 + j + 1) % 4])
    block(m, 0.8, -3.1, 1.9, 0.62, 1.4, PALE, 0.14, front=0.55, roof=False)
    glass_front(m, 0, 1.0, -3.58, 1.25, 0.3, 0.98)
    spire(m, 1.42, -2.95, 0.7, 0.45)
    dome(m, 0.55, 1.42, -2.75, 0.15)
    m.plate(0, 0.812, 2.7, 2.1, 2.1, "helipad")
    for s in (-1, 1):
        aa(m, s * 1.4, 0.8, 1.35, 1.0)
        aa(m, s * 1.4, 0.8, 4.1, 1.0)
    m.face([(-1.1, 0.78, 4.85), (1.1, 0.78, 4.85), (1.1, 0.12, 5.05), (-1.1, 0.12, 5.05)], "ribs", (0.5, 0.54, 0.58), outward=(0, 0.3, 1))
    m.picture((0, 0.3, 5.06), kit.FRONT, 2.0, 0.16, "warning")
    m.ensign(4.55, 0.8, 0.85, x=-1.3)


def survey_ship(m):
    """Suchschiff: Bohrgeruest mittschiffs, Hubschrauberdeck vorn, viele Antennen."""
    h = steel_hull(m, 2.7, 0.8, (0.85, 0.36, 0.12), ("grip", (0.45, 0.6, 0.5)), entry=0.4, power=0.6, stern=0.85, bow_rise=0.6, wall=0.2, flare=0.2)
    y = h.floor(0.5)
    white = (0.96, 0.97, 0.98)
    top = block(m, y, 2.7, 2.0, 0.65, 1.9, white, holes=True)
    top = block(m, top, 2.6, 1.7, 0.55, 1.3, white, glass=0.28)
    funnel(m, 3.35, top - 0.3, 0.75, 0.17, 0.2, 0.05, white, x=0.4)
    mast(m, 2.4, top, 1.1, 0.05)
    radar(m, top + 0.6, 2.35, 0.6, 0.14)
    for x in (-0.5, 0.5):
        dome(m, x, top, 2.9, 0.18)
    lattice(m, y, 0.2, 2.6, 0.75, tint=(0.95, 0.72, 0.15))
    m.box(0, y + 2.6, 0.2, 0.5, 0.12, 0.5, "plaster", (0.95, 0.72, 0.15), skip=())
    m.plate(0, h.floor(0.2) + 0.03, -2.7, 1.5, 1.5, "helipad")
    m.pipe([(0.85, y, -0.9), (0.85, y + 0.9, -0.9), (0.2, y + 1.5, -1.6)], [0.09, 0.08, 0.04], "plaster", (0.95, 0.72, 0.15), 6)
    railing(m, h, 0.12, 0.92, 14)
    anchors(m, h, 0.14)
    m.ensign(4.6, h.floor(1), 0.8)


def oil_tanker(m):
    """Oeltanker: langes flaches Deck mit Rohren und Luken, Aufbau ganz hinten."""
    h = steel_hull(m, 2.5, 0.62, (0.14, 0.16, 0.2), ("grip", (0.5, 0.2, 0.16)), entry=0.3, power=0.5, stern=0.9, bow_rise=0.35, wall=0.1, flare=0.08)
    y = h.floor(0.5)
    white = (0.95, 0.95, 0.92)
    top = block(m, y, 3.6, 1.95, 0.5, 1.5, white, holes=True)
    top = block(m, top, 3.45, 1.7, 0.42, 1.05, white, holes=True)
    top = block(m, top, 3.35, 1.95, 0.34, 0.75, white, glass=0.22)
    funnel(m, 4.1, y + 0.9, 0.75, 0.2, 0.22, 0.05, (0.2, 0.22, 0.26))
    mast(m, 3.3, top, 0.7, 0.04)
    radar(m, top + 0.4, 3.25, 0.5, 0.11)
    for x, tint in ((-0.16, (0.8, 0.5, 0.15)), (0.0, (0.75, 0.78, 0.8)), (0.16, (0.8, 0.5, 0.15))):
        m.pipe([(x, y + 0.16, 2.7), (x, y + 0.16, -3.1)], 0.055, "plaster", tint, 6)
    for z in (-2.4, -1.2, 0.0, 1.2, 2.2):
        m.box(0, y, z, 0.6, 0.1, 0.1, "steel", (0.6, 0.62, 0.65), skip=())
        for s in (-1, 1):
            m.box(s * 0.68, y, z + 0.4, 0.55, 0.1, 0.55, "steel", (0.62, 0.28, 0.22), skip=())
    m.pipe([(-0.95, y + 0.24, 0.0), (0.95, y + 0.24, 0.0)], 0.06, "plaster", (0.75, 0.78, 0.8), 6)
    for s in (-1, 1):
        m.pipe([(s * 0.5, y, -0.35), (s * 0.5, y + 0.85, -0.35), (s * 0.95, y + 1.15, -0.35)], [0.06, 0.05, 0.03], "plaster", (0.95, 0.72, 0.15), 6)
    mast(m, -3.6, h.floor(0.1), 0.6, 0.04)
    railing(m, h, 0.08, 0.95, 18)
    anchors(m, h, 0.12)
    m.ensign(4.7, h.floor(1), 0.75)


def digital_fisher(m):
    """Fischereikatamaran mit Glaskanzel, Netztrommel und Kran."""
    for s in (-1, 1):
        m.pipe([(s * 0.95, 0.22, -4.95), (s * 0.95, 0.05, -3.6), (s * 0.95, -0.02, -1.0), (s * 0.95, 0.0, 4.6)], [0.04, 0.38, 0.52, 0.42], "steel", (0.9, 0.94, 0.96), 10)
        m.pipe([(s * 1.38, 0.32, -3.0), (s * 1.48, 0.3, -1.0), (s * 1.4, 0.3, 4.3)], 0.05, "cloth", 1.0, 5, True)
    m.prism([(x, y, z) for y in (0.32, 0.6) for x, z in ((-0.95, -3.1), (0.95, -3.1), (1.4, -1.6), (1.4, 4.4), (-1.4, 4.4), (-1.4, -1.6))], 6, "steel", (0.9, 0.94, 0.96), (), top="grip")
    m.face([(-1.3, 0.606, -1.5), (1.3, 0.606, -1.5), (1.3, 0.606, 4.3), (-1.3, 0.606, 4.3)], "grip", (0.42, 0.5, 0.56), outward=(0, 1, 0))
    block(m, 0.6, -1.1, 1.9, 0.85, 2.4, (0.95, 0.97, 0.98), 0.2, front=0.9, roof=False)
    glass_front(m, 0, 0.85, -1.98, 1.35, 0.5, 1.2)
    for s, right in ((-1, WEST), (1, EAST)):
        m.picture((s * 0.86, 0.98, -0.6), right, 1.0, 0.13, "glow", up=(-s * 0.24, 1, 0))
        m.pipe([(s * 1.15, 0.6, 3.9), (s * 0.95, 2.0, 4.1)], 0.07, "plaster", (1.0, 0.56, 0.16), 6)
    m.pipe([(-1.0, 1.98, 4.1), (1.0, 1.98, 4.1)], 0.07, "plaster", (1.0, 0.56, 0.16), 6)
    m.sheet([[(-0.75 + 0.3 * i, 1.95 - 0.34 * j, 4.12 + 0.08 * sin(j)) for i in range(6)] for j in range(4)], "net")
    m.pipe([(-0.7, 0.95, 2.7), (0.7, 0.95, 2.7)], 0.34, "net", 1.1, 10)
    m.pipe([(1.0, 0.6, 0.9), (1.0, 1.55, 0.9), (0.45, 2.0, 1.9)], [0.1, 0.08, 0.04], "plaster", (1.0, 0.56, 0.16), 6)
    m.rope((0.45, 2.0, 1.9), (0.45, 1.1, 1.9), 0.012, (0.2, 0.2, 0.2))
    for x in (-0.95, -0.45):
        m.box(x, 0.6, 1.25, 0.42, 0.26, 0.6, "plaster", (0.3, 0.68, 0.76))
        m.box(x, 0.8, 1.25, 0.34, 0.08, 0.5, "net", (0.75, 0.95, 1.0))
    dome(m, 0, 1.45, -0.75, 0.24)
    mast(m, -0.2, 1.4, 1.0, 0.04)
    radar(m, 2.2, -0.2, 0.55, 0.13)
    m.ensign(4.3, 0.6, 0.9, x=-1.25)


STEEL = {"gunboat_cruiser": gunboat, "good_hope": good_hope, "dreadnought": dreadnought, "dardo_cruiser": lambda m: destroyer(m, "dardo"),
         "frigate_world_war": lambda m: destroyer(m, "warrington"), "bismarck": bismarck, "transport_atomic": transport_atomic, "fishing_boat_trawler": trawler,
         "enterprise_carrier": enterprise, "supercarrier": nexus, "u_boat": u_boat, "capital_ship": capital_ship, "missile_frigate": missile_frigate,
         "air_defense_cruiser": air_defense_cruiser, "heavy_transport_ship": heavy_transport_ship, "fishing_boat_digital": digital_fisher,
         "survey_ship": survey_ship, "oil_tanker": oil_tanker}
STEEL.update({n: (lambda m, n=n: nuclear(m, n)) for n in ("nautilus", "trident", "hunter_submarine", "missile_submarine")})
