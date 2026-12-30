"""Drohnen und Stoersender fuer tools/textured_machines.py. Vorn ist -Z. Alles selbst entworfen."""
from math import cos, sin, tau

import textured_buildings as kit
from textured_aircraft import disc
from textured_machines import BLACK, EAST, GLOW, IRON, PALE, SLATE, WEST, mix

RED = (0.8, 0.26, 0.18)


def arms(m, places, y, r, tint, blades=2, ring=False, root=(0.45, 0.6)):
    """Ausleger mit Motor und Luftschraube; ring: Schutzring um die Schraube."""
    for n, (x, z) in enumerate(places, 1):
        s, t = (1 if x > 0 else -1), (1 if z > 0 else -1)
        m.pipe([(s * root[0], y - 0.05, t * root[1]), (x, y + 0.1, z)], [0.15, 0.1], "steel", tint, 7)
        m.lathe(x, y - 0.08, z, [(0.12, 0), (0.21, 0.08), (0.21, 0.34), (0.1, 0.42)], "plaster", IRON, 10, 1)
        m.pipe([(x, y - 0.1, z), (x, y - 0.14, z)], 0.07, "plaster", GLOW, 6)
        if ring:
            hoop = [(x + r * 1.1 * cos(i * tau / 16), y + 0.4, z + r * 1.1 * sin(i * tau / 16)) for i in range(17)]
            m.pipe(hoop, 0.07, "plaster", tint, 5)
            m.pipe([(x - r * 1.1, y + 0.2, z), (x + r * 1.1, y + 0.2, z)], 0.035, "plaster", SLATE, 4)
        m.rotor("%02d" % n, x, y + 0.42, z, r, blades, 900, "ccw" if s * t > 0 else "cw", BLACK, 0.17)


def scout(m):
    """Aufklaerungsdrohne: vier Schrauben, Kamera unter dem Bug."""
    t = PALE
    m.oval([(-1.05, 0.95, 0.12, 0.1), (-0.8, 0.98, 0.42, 0.24), (0.1, 1.0, 0.56, 0.32), (0.85, 1.02, 0.4, 0.22), (1.15, 1.04, 0.14, 0.1)], "skin", t, 12)
    m.glass(-0.75, 0.05, 1.12, 0.26, 0.2, 1.0, 1, SLATE)
    m.box(0, 1.24, 0.4, 0.5, 0.12, 0.66, "cloth", player=True, skip=())
    arms(m, [(s * 1.55, z) for s in (-1, 1) for z in (-1.3, 1.35)], 1.0, 0.92, mix(t, SLATE, 0.45))
    m.pipe([(0, 0.78, -0.55), (0, 0.55, -0.55)], 0.1, "plaster", SLATE, 8)
    m.lathe(0, 0.2, -0.55, [(0, 0), (0.2, 0.08), (0.26, 0.24), (0.17, 0.42)], "plaster", BLACK, 12, 1)
    disc(m, 0, 0.42, -0.83, 0.13, "glow")
    m.pipe([(0, 1.2, 0.95), (0, 1.75, 1.05)], 0.025, "plaster", IRON, 4)
    for s in (-1, 1):
        m.pipe([(s * 0.35, 0.8, 0.0), (s * 0.7, 0.08, 0.0)], 0.045, "plaster", IRON, 5)
        m.pipe([(s * 0.7, 0.06, -0.75), (s * 0.7, 0.06, 0.8)], 0.055, "plaster", IRON, 5)


def interceptor(m):
    """Abfangdrohne: schlanker Rumpf, vier Schrauben in Ringen, zwei Netz- und Geschossrohre."""
    t = (0.42, 0.5, 0.6)
    m.oval([(-2.0, 0.92, 0.05, 0.05), (-1.4, 0.95, 0.3, 0.2), (-0.3, 1.0, 0.5, 0.34), (0.9, 1.02, 0.42, 0.28), (1.6, 1.05, 0.18, 0.15)], "steel", t, 10)
    m.glass(-1.25, -0.2, 1.08, 0.24, 0.26, 1.0, 1, SLATE)
    arms(m, [(s * 1.6, z) for s in (-1, 1) for z in (-0.95, 1.15)], 0.98, 0.82, t, 3, True)
    m.fin(0, (1.2, 0.6, 1.5), (2.0, 1.25, 1.7), 0.09, "steel", t, (0.3, 0.95))
    for s in (-1, 1):
        m.pipe([(s * 0.36, 0.6, -1.5), (s * 0.36, 0.6, 0.35)], [0.12, 0.15], "plaster", IRON, 9)
        m.pipe([(s * 0.36, 0.6, -1.49), (s * 0.36, 0.6, -1.54)], 0.085, "plaster", RED, 8)
        m.pipe([(s * 0.36, 0.66, -0.3), (s * 0.3, 0.85, -0.3)], 0.08, "steel", t, 5)
        m.face([(s * 0.5, 0.95, -0.35), (s * 0.44, 0.95, 0.85), (s * 0.4, 1.17, 0.85), (s * 0.45, 1.2, -0.35)], "cloth", player=True, outward=(s, 0.3, 0))
        m.pipe([(s * 0.3, 0.75, 0.55), (s * 0.55, 0.06, 0.7)], 0.05, "plaster", IRON, 5)
        m.pipe([(s * 0.55, 0.05, 0.3), (s * 0.55, 0.05, 1.1)], 0.05, "plaster", IRON, 5)
    m.lathe(0, 0.42, -1.0, [(0, 0), (0.13, 0.05), (0.17, 0.17), (0.1, 0.3)], "plaster", BLACK, 10, 1)
    disc(m, 0, 0.58, -1.19, 0.08, "glow")


def kamikaze(m):
    """Kamikazedrohne: Deltafluegel mit Schubschraube und rotem Gefechtskopf."""
    t = (0.7, 0.68, 0.56)
    m.oval([(-2.35, 0.7, 0.04, 0.04), (-2.1, 0.7, 0.22, 0.22), (-1.65, 0.7, 0.32, 0.32)], "plaster", RED, 12)
    m.oval([(-1.65, 0.7, 0.33, 0.33), (0.9, 0.72, 0.4, 0.38), (1.8, 0.72, 0.25, 0.25)], "camo", t, 12, ends=False)
    m.pipe([(0, 0.7, -1.68), (0, 0.7, -1.6)], 0.35, "plaster", BLACK, 12)
    m.wing((0.2, 0.68, -1.1, 1.65), (2.3, 0.72, 1.15, 1.75), 0.2, "camo", t, band=(0.62, 0.88))
    for s in (-1, 1):
        m.fin(s * 2.25, (0.35, 0.95, 1.75), (1.55, 1.35, 1.85), 0.09, "camo", t)
    m.pipe([(0, 0.72, 1.7), (0, 0.72, 2.05)], [0.24, 0.17], "plaster", IRON, 9)
    m.propeller("01", 0, 0.72, 2.12, 0.78, 2, 1200, spinner=0)
    disc(m, 0, 1.02, -1.2, 0.09, "glow")
    m.pipe([(0, 1.05, 0.5), (0, 1.4, 0.65)], 0.03, "plaster", IRON, 4)


def jammer(m):
    """Stoersender: gelaendegaengiger Wagen mit Mast, Antennenfeldern und Generator."""
    t = (0.52, 0.58, 0.46)
    for z in (-1.9, 0.75, 1.95):
        for s in (-1, 1):
            m.tyre(s * 1.05, 0.52, z, 0.52, 0.38, tint=t)
        m.pipe([(-0.95, 0.52, z), (0.95, 0.52, z)], 0.09, "plaster", IRON, 6)
    m.slab([(-0.85, -2.85), (0.85, -2.85), (0.95, 2.7), (-0.95, 2.7)], [(-1.2, -2.7), (1.2, -2.7), (1.25, 2.8), (-1.25, 2.8)], "steel", t, 0.62, 1.15, (), "grip")
    m.slab([(-1.1, -2.65), (1.1, -2.65), (1.15, -1.15), (-1.15, -1.15)], [(-0.95, -2.2), (0.95, -2.2), (1.0, -1.25), (-1.0, -1.25)], "steel", t, 1.15, 2.05, ())
    m.picture((0, 1.4, -2.55), kit.BACK, 1.7, 0.5, "canopy", up=(0, 0.9, 0.45))
    for s, side in ((-1, WEST), (1, EAST)):
        m.picture((s * 1.13, 1.3, -1.75), side, 0.7, 0.55, "door", tint=t)
        m.picture((s * 0.8, 0.8, -2.83), kit.BACK, 0.26, 0.2, "glow")
    m.slab([(-1.1, -0.9), (1.1, -0.9), (1.1, 1.5), (-1.1, 1.5)], [(-1.05, -0.85), (1.05, -0.85), (1.05, 1.45), (-1.05, 1.45)], "steel", mix(t, SLATE, 0.25), 1.15, 2.2, ())
    for s, side in ((-1, WEST), (1, EAST)):
        m.face([(s * 1.11, 1.72, -0.7), (s * 1.11, 1.72, 1.3), (s * 1.08, 2.08, 1.3), (s * 1.08, 2.08, -0.7)], "cloth", player=True, outward=(s, 0, 0))
        m.picture((s * 1.115, 1.25, 0.3), side, 1.3, 0.4, "grille")
    m.box(0, 1.15, 2.15, 1.7, 0.7, 0.95, "steel", (0.75, 0.62, 0.25), skip=())          # Generator
    m.picture((0, 1.25, 2.64), kit.FRONT, 1.2, 0.5, "grille")
    m.pipe([(0.6, 1.8, 2.2), (0.6, 2.35, 2.2)], 0.07, "plaster", BLACK, 6)
    m.pipe([(0, 2.15, 0.2), (0, 3.7, 0.2)], [0.17, 0.12], "plaster", SLATE, 8)
    m.node("orbital_ccw_22_1", (0, 3.55, 0.2))
    m.lathe(0, 3.45, 0.2, [(0.24, 0), (0.24, 0.24)], "plaster", IRON, 10, 1)
    for i in range(3):                                                                  # drei Antennenfelder rundum
        a = i * tau / 3
        c, s = cos(a), sin(a)
        out, side = (c, 0.0, s), (-s, 0.0, c)
        mid = (c * 0.55, 3.62, 0.2 + s * 0.55)
        m.pipe([(0, 3.6, 0.2), mid], 0.07, "plaster", SLATE, 5)
        for way in (1, -1):
            pts = [tuple(mid[k] + out[k] * 0.04 * way + side[k] * u * 0.55 + (v * 0.62 if k == 1 else 0) for k in range(3)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            m.face(pts, "plaster", PALE if way > 0 else SLATE, outward=tuple(x * way for x in out))
        for v in (-0.36, 0.0, 0.36):
            m.pipe([tuple(mid[k] + out[k] * 0.07 + side[k] * u + (v if k == 1 else 0) for k in range(3)) for u in (-0.42, 0.42)], 0.045, "plaster", GLOW, 5)
    m.pipe([(0, 3.6, 0.2), (0, 4.9, 0.2)], 0.035, "plaster", IRON, 5)
    m.use()
    for s in (-1, 1):
        for z in (-0.6, 1.25):
            m.pipe([(s * 0.85, 2.15, z), (s * 0.95, 3.5, z)], 0.03, "plaster", BLACK, 4)


def attack(m):
    """Angriffsdrohne: sechs Schrauben, gepanzerter Rumpf, zwei Raketenbehaelter und Zieloptik."""
    t = (0.44, 0.49, 0.4)
    m.oval([(-1.75, 1.05, 0.1, 0.08), (-1.45, 1.05, 0.4, 0.24), (-0.4, 1.12, 0.66, 0.4), (0.7, 1.12, 0.62, 0.38), (1.45, 1.1, 0.3, 0.2)], "camo", t, 12)
    m.glass(-1.2, -0.45, 1.24, 0.3, 0.24, 1.0, 1, SLATE)
    m.box(0, 1.44, 0.45, 0.62, 0.14, 0.9, "cloth", player=True, skip=())
    arms(m, [(s * x, z) for s in (-1, 1) for x, z in ((1.75, -1.45), (2.3, 0.15), (1.75, 1.75))], 1.18, 0.8, mix(t, SLATE, 0.4), 3, root=(0.5, 0.4))
    for s in (-1, 1):                                                                   # Behaelter mit je vier Raketen
        m.pipe([(s * 0.45, 0.95, -0.1), (s * 0.95, 0.72, -0.1)], 0.1, "steel", t, 6)
        m.box(s * 0.98, 0.38, -0.1, 0.52, 0.46, 1.35, "steel", mix(t, SLATE, 0.3), skip=())
        for dx in (-0.12, 0.12):
            for y in (0.5, 0.72):
                m.pipe([(s * 0.98 + dx, y, -0.76), (s * 0.98 + dx, y, -0.9)], [0.095, 0.095], "plaster", BLACK, 8)
                m.pipe([(s * 0.98 + dx, y, -0.88), (s * 0.98 + dx, y, -1.04)], [0.07, 0.015], "plaster", RED, 8)
        m.pipe([(s * 0.35, 0.8, 0.5), (s * 0.62, 0.06, 0.62)], 0.055, "plaster", IRON, 5)
        m.pipe([(s * 0.62, 0.06, -0.6), (s * 0.62, 0.06, 1.2)], 0.06, "plaster", IRON, 5)
    m.lathe(0, 0.42, -1.05, [(0, 0), (0.18, 0.07), (0.24, 0.22), (0.15, 0.42)], "plaster", BLACK, 12, 1)
    disc(m, 0, 0.63, -1.3, 0.12, "glow")
    m.pipe([(0.2, 1.4, 1.05), (0.2, 2.0, 1.15)], 0.025, "plaster", IRON, 4)


# Platz jeder Drohne im Schwarm; die Mitte steht zuletzt, so bleibt am Ende eine uebrig
FLOCK = [(-1.9, 0.75, 0.9), (1.85, 0.2, 1.0), (-1.75, 0.15, -1.15), (1.95, 0.8, -0.95), (0.1, 0.5, 2.1), (-0.1, 0.3, -2.1), (0.0, 1.05, 0.0)]


def swarm(m):
    """Drohnenschwarm: sieben kleine Drohnen als eigene Knoten swarm_1 bis swarm_7; das Spiel blendet Verluste aus."""
    for n, (x, y, z) in enumerate(FLOCK, 1):
        m.node("swarm_%d" % n, (x, y, z))
        t = (0.24, 0.27, 0.32)
        body(m, x, y, z, t)
        m.box(x, y + 0.33, z + 0.05, 0.2, 0.05, 0.36, "cloth", player=True, skip=())
        m.pipe([(x, y + 0.1, z - 0.32), (x, y + 0.1, z - 0.42)], [0.08, 0.05], "plaster", RED, 6)
        for s in (-1, 1):
            for q in (-1, 1):
                a, b = x + s * 0.52, z + q * 0.46
                m.pipe([(x + s * 0.1, y + 0.22, z + q * 0.12), (a, y + 0.27, b)], [0.05, 0.04], "plaster", IRON, 4)
                m.pipe([(a, y + 0.2, b), (a, y + 0.34, b)], 0.06, "plaster", SLATE, 6)
                for way in (1, -1):                                                     # stehendes Schraubenblatt
                    d = 0.785 * n + s * q
                    c, e = cos(d), sin(d)
                    m.face([(a + c * u - e * v, y + 0.35, b + e * u + c * v) for u, v in ((-0.36, -0.045), (0.36, -0.045), (0.36, 0.045), (-0.36, 0.045))], "plaster", PALE, outward=(0, way, 0))
    m.use()


def transport(m):
    """Transportdrohne: acht Schrauben an vier Auslegern, breiter Rumpf, unten ein Greifer. Die Ladung haengt das Spiel darunter."""
    t = (0.9, 0.76, 0.3)
    m.oval([(-1.5, 1.5, 0.12, 0.1), (-1.2, 1.5, 0.5, 0.28), (-0.2, 1.55, 0.78, 0.4), (0.8, 1.55, 0.72, 0.38), (1.45, 1.52, 0.35, 0.22)], "skin", t, 12)
    m.glass(-1.0, -0.4, 1.68, 0.32, 0.2, 1.0, 1, SLATE)
    m.box(0, 1.88, 0.4, 0.85, 0.14, 1.0, "cloth", player=True, skip=())
    arms(m, [(s * x, z) for s in (-1, 1) for x, z in ((1.6, -1.6), (2.35, -0.55), (2.35, 0.75), (1.6, 1.8))], 1.6, 0.68, SLATE, 2, root=(0.5, 0.4))
    for s in (-1, 1):                                                                   # Greifer und Kufen
        m.pipe([(s * 0.45, 1.25, -0.45), (s * 0.7, 0.95, -0.45), (s * 0.62, 0.75, -0.45)], 0.07, "steel", IRON, 6)
        m.pipe([(s * 0.45, 1.25, 0.55), (s * 0.7, 0.95, 0.55), (s * 0.62, 0.75, 0.55)], 0.07, "steel", IRON, 6)
        m.pipe([(s * 0.6, 1.3, 0.0), (s * 1.05, 0.06, 0.0)], 0.06, "plaster", IRON, 5)
        m.pipe([(s * 1.05, 0.06, -1.1), (s * 1.05, 0.06, 1.2)], 0.07, "plaster", IRON, 5)
    disc(m, 0, 1.4, -1.45, 0.11, "glow")
    m.pipe([(0, 1.85, 1.1), (0, 2.4, 1.2)], 0.03, "plaster", IRON, 4)


def body(m, x, y, z, t):
    m.box(x, y + 0.1, z, 0.32, 0.23, 0.72, "steel", t, skip=())


DESIGNS = {"transport_drone": transport, "attack_drone": attack, "swarm_drone": swarm, "scout_drone": scout, "interceptor_drone": interceptor, "kamikaze_drone": kamikaze, "jammer": jammer}
