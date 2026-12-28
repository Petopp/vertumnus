"""Kampflaeufer der Zukunft fuer tools/textured_machines.py: Zweibeiner, Vierbeiner und Schweber mit Laufbewegung."""
from math import cos, pi, sin, tau

import textured_buildings as kit
from textured_machines import BLACK, BRONZE, EAST, GLOW, IRON, PALE, SLATE, WEST, mix

STEPS = 8


def leg(m, name, s, x, hip, knee, foot, z=0.0, thick=0.3, tint=PALE, phase=0.0, stride=0.42, bend=0.7, back=False, seconds=1.0, toes=True):
    """Bein aus Ober- und Unterschenkel; back: Knie nach hinten wie beim Vogel."""
    kz = z + (0.45 if back else -0.28) * (hip - knee) * 0.6
    m.node(name, (s * x, hip, z))
    m.pipe([(s * x - 0.05 * s, hip, z), (s * x, (hip + knee) / 2, (z + kz) / 2 + 0.04), (s * x, knee, kz)], [thick * 1.05, thick * 1.1, thick * 0.72], "steel", tint, 7)
    m.pipe([(s * x - thick * 1.1, hip, z), (s * x + thick * 1.1, hip, z)], thick * 0.72, "plaster", SLATE, 9)
    m.node(name + "u", (s * x, knee, kz), name)
    m.pipe([(s * x - thick * 0.85, knee, kz), (s * x + thick * 0.85, knee, kz)], thick * 0.62, "plaster", SLATE, 8)
    m.pipe([(s * x, knee, kz), (s * x, knee * 0.55, (kz + z) / 2 + (0.05 if back else 0.1)), (s * x, 0.22, z)], [thick * 0.62, thick * 0.8, thick * 0.5], "steel", tint, 7)
    if toes:
        m.slab([(s * x - thick, z - thick * 2.1), (s * x + thick, z - thick * 2.1), (s * x + thick * 0.9, z + thick * 1.4), (s * x - thick * 0.9, z + thick * 1.4)],
               [(s * x - thick * 0.6, z - thick * 0.9), (s * x + thick * 0.6, z - thick * 0.9), (s * x + thick * 0.55, z + thick * 0.8), (s * x - thick * 0.55, z + thick * 0.8)], "steel", mix(tint, SLATE, 0.5), 0.0, 0.3, ())
    else:
        m.pipe([(s * x, 0.28, z), (s * x, 0.0, z)], [thick * 0.5, thick * 0.15], "plaster", SLATE, 7)
    m.use()
    way = 1 if back else -1
    keys = [(seconds * i / STEPS, tau * i / STEPS + phase) for i in range(STEPS + 1)]
    m.turn_keys("walk", name, "x", [(t, stride * sin(a)) for t, a in keys])
    m.turn_keys("walk", name + "u", "x", [(t, way * bend * max(0.0, cos(a)) + (0.0 if back else 0.0)) for t, a in keys])
    m.length["walk"] = seconds


def head(m, y, z, s, tint, horns=False, eye=False):
    m.slab([(-0.3 * s, z - 0.5 * s), (0.3 * s, z - 0.5 * s), (0.36 * s, z + 0.35 * s), (-0.36 * s, z + 0.35 * s)], [(-0.2 * s, z - 0.25 * s), (0.2 * s, z - 0.25 * s), (0.26 * s, z + 0.25 * s), (-0.26 * s, z + 0.25 * s)], "steel", tint, y, y + 0.5 * s, ())
    if eye:
        m.picture((0, y + 0.02, z - 0.51 * s), kit.BACK, 0.42 * s, 0.42 * s, "core", up=(0, 0.92, 0.4))
    else:
        m.picture((0, y + 0.16 * s, z - 0.43 * s), kit.BACK, 0.46 * s, 0.16 * s, "glow", up=(0, 0.92, 0.45))
    if horns:
        for a in (-1, 1):
            m.pipe([(a * 0.25 * s, y + 0.35 * s, z), (a * 0.62 * s, y + 0.45 * s, z - 0.05), (a * 0.78 * s, y + 0.75 * s, z - 0.35 * s), (a * 0.66 * s, y + 0.95 * s, z - 0.6 * s)], [0.12 * s, 0.11 * s, 0.07 * s, 0.01], "plaster", BRONZE, 6)


def arm_gun(m, name, s, x, y, tint, long=1.7, r=0.12, glow=False, twin=False, z=0.0):
    m.node(name, (s * x, y, z))
    m.pipe([(s * (x - 0.25), y, z), (s * (x + 0.1), y, z)], 0.3, "plaster", SLATE, 9)
    m.box(s * (x + 0.1), y - 0.34, z - 0.15, 0.5, 0.62, 1.2, "steel", tint, 0.06, skip=())
    for o in ((-0.13, 0.13) if twin else (0,)):
        m.pipe([(s * (x + 0.1), y + o, z - 0.6), (s * (x + 0.1), y + o, z - 0.6 - long * 0.4), (s * (x + 0.1), y + o, z - 0.6 - long * 0.41), (s * (x + 0.1), y + o, z - 0.6 - long)], [r * 1.5, r * 1.5, r, r], "plaster", mix(tint, IRON, 0.6), 8)
        m.pipe([(s * (x + 0.1), y + o, z - 0.58 - long), (s * (x + 0.1), y + o, z - 0.62 - long)], r * 0.7, "plaster", GLOW if glow else (0.04, 0.04, 0.04), 8)
    m.use()
    t = 0.0 if s < 0 else 0.3                                # links und rechts feuern abwechselnd
    m.move_keys("action", name, [(0, (0, 0, 0)), (max(0.01, t), (0, 0, 0)), (t + 0.06, (0, 0, 0.35)), (t + 0.35, (0, 0, 0)), (1.0, (0, 0, 0))])


def fist(m, name, s, x, y, tint, swing=1.1, hammer=False, blade=False, late=0.0):
    m.node(name, (s * x, y, 0))
    m.pipe([(s * (x - 0.3), y, 0), (s * (x + 0.25), y, 0)], 0.34, "plaster", SLATE, 9)
    m.pipe([(s * (x + 0.1), y, 0), (s * (x + 0.25), y - 0.85, -0.05), (s * (x + 0.18), y - 1.45, -0.65)], [0.27, 0.24, 0.3], "steel", tint, 7)
    c = (s * (x + 0.18), y - 1.6, -0.9)
    if blade:                                                # Leuchtklinge
        m.pipe([(c[0], c[1] + 0.15, c[2]), (c[0], c[1] + 0.2, c[2] - 0.25)], 0.13, "plaster", SLATE, 7)
        m.pipe([(c[0], c[1] + 0.2, c[2] - 0.25), (c[0], c[1] + 0.55, c[2] - 1.9)], [0.085, 0.015], "plaster", GLOW, 5)
    elif hammer:
        m.box(c[0], c[1] - 0.25, c[2], 0.75, 0.75, 0.85, "steel", mix(tint, IRON, 0.4), 0.08, skip=())
        m.box(c[0], c[1] - 0.1, c[2] - 0.44, 0.5, 0.45, 0.08, "plaster", GLOW, skip=())
    else:
        for i in range(3):
            a = (i - 1) * 0.5
            m.pipe([c, (c[0] + 0.22 * sin(a), c[1] + 0.1, c[2] - 0.35), (c[0] + 0.12 * sin(a), c[1] + 0.05, c[2] - 0.7)], [0.12, 0.1, 0.02], "plaster", IRON, 5)
    m.use()
    m.turn_keys("walk", name, "x", [(i / STEPS, 0.25 * s * sin(tau * i / STEPS)) for i in range(STEPS + 1)])
    m.turn_keys("action", name, "x", [(0, 0), (0.08 + late, swing), (0.25 + late, 0.2), (0.6, -0.35), (1.0, 0)])


def torso(m, y, h, w, d, tint, mark=True, lean=0.0, cell="steel"):
    low = [(-w * 0.62, -d * 0.7), (w * 0.62, -d * 0.7), (w * 0.72, d * 0.6), (-w * 0.72, d * 0.6)]
    mid = [(-w, -d - lean), (w, -d - lean), (w * 0.95, d * 0.9), (-w * 0.95, d * 0.9)]
    top = [(-w * 0.62, -d * 0.45 - lean), (w * 0.62, -d * 0.45 - lean), (w * 0.62, d * 0.55), (-w * 0.62, d * 0.55)]
    m.slab(low, mid, cell, tint, y, y + h * 0.6, ())
    m.slab(mid, top, cell, tint, y + h * 0.6, y + h, ())
    m.picture((0, y + h * 0.22, d * 0.78 + 0.02), kit.FRONT, w, h * 0.4, "grille", up=(0, 1, 0.3))
    if mark:
        for s in (-1, 1):
            m.face([(s * w * 0.2, y + h * 0.62, -d * 0.98 - lean - 0.01), (s * w * 0.88, y + h * 0.62, -d * 0.98 - lean - 0.01), (s * w * 0.6, y + h * 0.94, -d * 0.55 - lean - 0.012), (s * w * 0.16, y + h * 0.94, -d * 0.55 - lean - 0.012)], "cloth", player=True, outward=(0, 0.5, -1))
            m.face([(s * w * 0.985, y + h * 0.63, -d * 0.55 - lean), (s * w * 0.97, y + h * 0.63, d * 0.5), (s * w * 0.66, y + h * 0.95, d * 0.3), (s * w * 0.66, y + h * 0.95, -d * 0.3 - lean)], "cloth", player=True, outward=(s, 0.8, 0))


def pads(m, y, x, r, tint, spikes=0):
    """Schulterpanzer."""
    for s in (-1, 1):
        m.lathe(s * x, y, 0, [(r, 0), (r * 1.02, r * 0.35), (r * 0.7, r * 0.75), (0, r * 0.92)], "steel", tint, 10, 1)
        for i in range(spikes):
            a = (i - (spikes - 1) / 2) * 0.7
            m.pipe([(s * x, y + r * 0.6, r * 0.5 * a), (s * (x + r * 0.9), y + r * 1.5, r * 0.8 * a)], [0.1, 0.01], "plaster", IRON, 5)


def hip(m, y, w, tint):
    m.box(0, y - 0.25, 0, w * 2, 0.5, 0.7, "plaster", SLATE, 0.06, skip=())
    m.pipe([(0, y, 0), (0, y + 0.5, 0)], 0.32, "plaster", IRON, 9)


def hover_walker(m, two):
    """Kanonenlaeufer mit Doppelrohren."""
    tint = (0.62, 0.66, 0.6) if not two else (0.66, 0.68, 0.74)
    for s in (-1, 1):
        leg(m, "Bein%d" % (s > 0), s, 0.72, 2.1, 1.2, 0, 0, 0.32, tint, pi * (s > 0), back=True)
    hip(m, 2.1, 0.6, tint)
    torso(m, 2.45, 1.35, 1.05, 0.85, tint, lean=0.15)
    head(m, 3.55, -0.45, 0.95, mix(tint, SLATE, 0.3))
    for s in (-1, 1):
        arm_gun(m, "Arm%d" % (s > 0), s, 1.35, 3.15, tint, 2.0 if two else 1.6, 0.13, two, True)
    if two:
        for s in (-1, 1):
            m.box(s * 0.55, 3.75, 0.45, 0.55, 0.5, 0.9, "steel", tint, skip=())
            m.picture((s * 0.55, 3.8, -0.012), kit.BACK, 0.48, 0.4, "cells")


def assault_walker(m, two):
    """Vierbeiner mit einem grossen Auge."""
    tint = (0.72, 0.6, 0.46) if not two else (0.84, 0.76, 0.62)
    for i, (s, z) in enumerate(((-1, -0.95), (1, -0.95), (-1, 0.95), (1, 0.95))):
        leg(m, "Bein%d" % i, s, 1.05, 1.9, 1.15, 0, z, 0.27, tint, 0.0 if s * z > 0 else pi, 0.34, 0.6, back=z > 0)
    m.slab([(-0.8, -1.4), (0.8, -1.4), (1.05, 0), (0.8, 1.4), (-0.8, 1.4), (-1.05, 0)], [(-0.9, -1.55), (0.9, -1.55), (1.2, 0), (0.9, 1.55), (-0.9, 1.55), (-1.2, 0)], "steel", mix(tint, SLATE, 0.4), 1.6, 2.1, ())
    m.lathe(0, 2.1, 0, [(1.25, 0), (1.3, 0.35), (1.0, 0.95), (0.5, 1.3), (0, 1.38)], "steel", tint, 14, 3)
    m.lathe(0, 2.14, 0, [(1.31, 0), (1.34, 0.24)], "cloth", 1.0, 14, 3, player=True)
    m.pipe([(0, 2.75, -0.8), (0, 2.75, -1.35)], [0.55, 0.48], "plaster", SLATE, 12)
    m.picture((0, 2.35, -1.37), kit.BACK, 0.82, 0.82, "core", [(0.5 + 0.5 * cos(i * tau / 12), 0.5 - 0.5 * sin(i * tau / 12)) for i in range(12)])
    m.node("Arm", (0, 3.3, 0.1))
    m.lathe(0, 3.3, 0.1, [(0.4, 0), (0.36, 0.2)], "plaster", SLATE, 10, 1)
    for x in ((-0.28, 0.28) if two else (0,)):
        m.pipe([(x, 3.65, 0.6), (x, 3.65, -0.5), (x, 3.65, -0.52), (x, 3.65, -2.0)], [0.26, 0.26, 0.15, 0.13], "plaster", mix(tint, IRON, 0.5), 9)
        m.pipe([(x, 3.65, -1.98), (x, 3.65, -2.02)], 0.09, "plaster", GLOW, 8)
    m.recoil("Arm", 0.4)
    m.use()


def amphibious_walker(m, two):
    """Schneller Laeufer mit Leuchtklingen."""
    tint = (0.5, 0.58, 0.68) if not two else (0.6, 0.7, 0.84)
    for s in (-1, 1):
        leg(m, "Bein%d" % (s > 0), s, 0.5, 2.3, 1.25, 0, 0, 0.22, tint, pi * (s > 0), 0.6, 0.95, seconds=0.8)
    hip(m, 2.3, 0.42, tint)
    torso(m, 2.6, 1.3, 0.8, 0.55, tint)
    head(m, 3.95, -0.05, 0.75, tint)
    pads(m, 3.45, 1.02, 0.42, tint, 0)
    for s in (-1, 1):
        fist(m, "Arm%d" % (s > 0), s, 1.0, 3.45, tint, 1.3, blade=True, late=0.0 if s < 0 else 0.2)
    if two:
        for s in (-1, 1):                                    # Rueckenfluegel
            m.face([(s * 0.3, 3.6, 0.5), (s * 1.7, 4.7, 1.3), (s * 1.5, 3.9, 1.35), (s * 0.4, 2.9, 0.6)], "steel", tint, outward=(0, 0, 1))
            m.face([(s * 0.3, 3.6, 0.5), (s * 1.7, 4.7, 1.3), (s * 1.5, 3.9, 1.35), (s * 0.4, 2.9, 0.6)], "steel", tint, outward=(0, 0, -1))
            m.pipe([(s * 0.3, 3.62, 0.5), (s * 1.7, 4.72, 1.3)], 0.045, "plaster", GLOW, 4)


def tank_hunter_walker(m, two):
    """Schwerer Rammer mit Hoernern und Hammerfaeusten."""
    tint = (0.62, 0.42, 0.34) if not two else (0.56, 0.36, 0.2)
    for s in (-1, 1):
        leg(m, "Bein%d" % (s > 0), s, 0.75, 1.9, 1.1, 0, 0, 0.36, tint, pi * (s > 0), 0.4, 0.6, back=True, seconds=1.1)
    hip(m, 1.95, 0.6, tint)
    torso(m, 2.25, 1.5, 1.25, 0.95, tint, lean=0.2)
    head(m, 3.25, -0.95, 1.15, mix(tint, IRON, 0.4), horns=True)
    pads(m, 3.35, 1.5, 0.6, tint, 3 if two else 0)
    for s in (-1, 1):
        fist(m, "Arm%d" % (s > 0), s, 1.5, 3.3, tint, 1.2, hammer=True, late=0.0 if s < 0 else 0.15)
    for s in (-1, 1):
        m.pipe([(s * 0.5, 3.5, 0.75), (s * 0.55, 4.3, 1.0)], [0.17, 0.14], "plaster", IRON, 8)


def heavy_battle_walker(m):
    """Riese mit Blitzspulen auf den Schultern."""
    tint = (0.72, 0.69, 0.56)
    for s in (-1, 1):
        leg(m, "Bein%d" % (s > 0), s, 0.82, 2.6, 1.45, 0, 0, 0.4, tint, pi * (s > 0), 0.4, 0.65, seconds=1.2)
    hip(m, 2.6, 0.68, tint)
    torso(m, 2.95, 1.75, 1.35, 0.95, tint)
    head(m, 4.65, -0.15, 1.05, tint)
    pads(m, 4.0, 1.7, 0.62, tint)
    for s in (-1, 1):
        for i in range(3):
            m.lathe(s * 1.7, 4.5 + i * 0.28, 0, [(0.3 - i * 0.05, 0), (0.3 - i * 0.05, 0.12)], "plaster", BRONZE, 10, 1)
        m.pipe([(s * 1.7, 4.4, 0), (s * 1.7, 5.4, 0)], 0.1, "plaster", IRON, 6)
        m.lathe(s * 1.7, 5.35, 0, [(0.1, 0), (0.24, 0.14), (0.2, 0.36), (0, 0.46)], "plaster", GLOW, 9, 1)
        fist(m, "Arm%d" % (s > 0), s, 1.7, 3.95, tint, 1.25, late=0.0 if s < 0 else 0.15)
    m.lathe(0, 3.4, -0.95, [(0.1, 0), (0.3, 0.1), (0.3, 0.45), (0.1, 0.55)], "plaster", GLOW, 9, 1)


def hover(m, y, r, tint):
    """Schwebering mit Leuchtkranz."""
    m.lathe(0, y, 0, [(r * 0.5, 0), (r, 0.18), (r * 0.92, 0.42), (r * 0.4, 0.55)], "steel", tint, 14, 3)
    m.lathe(0, y + 0.16, 0, [(r * 1.01, 0), (r * 1.01, 0.09)], "plaster", GLOW, 14, 3)
    m.lathe(0, y - 0.35, 0, [(r * 0.25, 0), (r * 0.5, 0.36)], "plaster", mix(GLOW, SLATE, 0.3), 12, 1)


def sway(m, name="Rumpf"):
    m.move_keys("walk", name, [(i / 4, (0, 0.1 * sin(tau * i / 4), 0)) for i in range(5)])


def repair_walker(m):
    """Schwebender Helfer: heilt und repariert, vier Greifarme."""
    tint = (0.8, 0.74, 0.6)
    hover(m, 0.45, 1.2, tint)
    m.lathe(0, 0.95, 0, [(0.5, 0), (0.62, 0.5), (0.85, 1.1), (0.7, 1.7), (0.35, 1.95)], "steel", tint, 12, 2)
    m.lathe(0, 1.95, 0, [(0.87, 0), (0.86, 0.24)], "cloth", 1.0, 12, 2, player=True)
    head(m, 2.9, -0.05, 0.95, tint)
    for way in (-1, 1):                                      # Sonnenkranz
        for i in range(9):
            a = pi * (i + 0.5) / 9
            m.face([(0.62 * cos(a - 0.13), 3.05 + 0.62 * sin(a - 0.13), 0.3), (0.62 * cos(a + 0.13), 3.05 + 0.62 * sin(a + 0.13), 0.3), (1.25 * cos(a), 3.05 + 1.25 * sin(a), 0.36)], "plaster", (0.95, 0.72, 0.28), outward=(0, 0, way))
    for i, s in enumerate((-1, 1)):
        m.node("Arm%d" % i, (s * 0.85, 2.0, 0))
        for lift in (0.0, -0.6):
            m.pipe([(s * 0.8, 2.0 + lift, 0), (s * 1.45, 2.15 + lift, -0.35), (s * 1.25, 1.75 + lift, -1.25)], [0.14, 0.14, 0.09], "steel", tint, 6)
            m.lathe(s * 1.25, 1.66 + lift, -1.3, [(0.06, 0), (0.16, 0.1), (0.06, 0.24)], "plaster", GLOW, 7, 1)
        m.turn_keys("action", "Arm%d" % i, "x", [(0, 0), (0.25, 0.35), (0.5, 0), (0.75, -0.2), (1.0, 0)])
        m.use()


def demolition_walker(m):
    """Kleine Sprengdrohne auf sechs Beinen mit offenem Kern."""
    tint = (0.72, 0.34, 0.28)
    for i in range(6):
        s, z = -1 if i < 3 else 1, (-0.8, 0.0, 0.8)[i % 3]
        m.node("Bein%d" % i, (s * 0.6, 0.95, z * 0.8))
        m.pipe([(s * 0.6, 0.95, z * 0.8), (s * 1.3, 1.35, z * 1.3), (s * 1.75, 0.0, z * 1.8)], [0.13, 0.12, 0.03], "steel", mix(tint, SLATE, 0.5), 6)
        a = 0.35 if (i + i // 3) % 2 else -0.35
        m.turn_keys("walk", "Bein%d" % i, "y", [(0, a), (0.15, 0), (0.3, -a), (0.45, 0), (0.6, a)])
        m.use()
    m.length["walk"] = 0.6
    m.lathe(0, 0.65, 0, [(0.45, 0), (0.9, 0.3), (0.95, 0.45)], "steel", tint, 12, 2)
    m.lathe(0, 1.1, 0, [(0.62, 0), (0.6, 0.35), (0.36, 0.62), (0, 0.72)], "plaster", (1.0, 0.7, 0.3), 12, 2)
    m.lathe(0, 1.0, 0, [(0.97, 0), (0.97, 0.18)], "cloth", 1.0, 12, 2, player=True)
    for i in range(6):
        a = i * tau / 6
        m.pipe([(0.92 * cos(a), 1.1, 0.92 * sin(a)), (0.62 * cos(a), 1.85, 0.62 * sin(a)), (0.2 * cos(a), 2.0, 0.2 * sin(a))], [0.1, 0.07, 0.03], "plaster", IRON, 5)
    m.picture((0, 0.88, -0.98), kit.BACK, 0.5, 0.2, "glow")


def antimatter_walker(m):
    """Schwebende Sturmkugel mit Raketenkranz gegen Flugzeuge."""
    tint = (0.6, 0.66, 0.78)
    hover(m, 0.4, 0.95, tint)
    m.lathe(0, 0.9, 0, [(0.36, 0), (0.4, 0.5)], "plaster", SLATE, 10, 1)
    m.lathe(0, 1.35, 0, [(0.5, 0), (0.92, 0.45), (0.98, 0.8), (0.8, 1.3), (0.4, 1.6), (0, 1.66)], "steel", tint, 14, 2)
    m.lathe(0, 1.98, 0, [(1.0, 0), (1.0, 0.22)], "cloth", 1.0, 14, 2, player=True)
    m.picture((0, 2.2, -0.97), kit.BACK, 0.7, 0.3, "glow", up=(0, 0.95, 0.25))
    m.node("Arm", (0, 2.4, 0))
    for i in range(6):
        a = (i + 0.5) * tau / 6
        x, z = 0.95 * cos(a), 0.95 * sin(a)
        m.pipe([(x, 1.9, z), (x * 1.2, 2.9, z * 1.2)], 0.2, "steel", mix(tint, SLATE, 0.4), 8)
        m.pipe([(x * 1.2, 2.88, z * 1.2), (x * 1.27, 3.25, z * 1.27)], [0.14, 0.01], "plaster", (0.95, 0.45, 0.25), 7)
    m.use()
    m.move_keys("action", "Arm", [(0, (0, 0, 0)), (0.08, (0, -0.2, 0)), (0.5, (0, 0, 0)), (1, (0, 0, 0))])


def time_walker(m):
    """Dunkler Schweber mit Umhang aus Panzerplatten und Torring."""
    tint = (0.3, 0.27, 0.38)
    for i in range(10):                                      # Plattenmantel
        a, b = i * tau / 10, (i + 1) * tau / 10
        low = lambda t: (1.15 * sin(t), 0.35 + 0.12 * (i % 2), 1.15 * cos(t))
        high = lambda t: (0.55 * sin(t), 2.3, 0.45 * cos(t))
        m.face([low(a), low(b), high(b), high(a)], "cloth" if i in (0, 9) else "steel", tint, outward=(sin((a + b) / 2), 0.2, cos((a + b) / 2)), player=i in (0, 9))
        m.pipe([low(a), high(a)], 0.045, "plaster", IRON, 4)
    m.lathe(0, 0.2, 0, [(0.3, 0), (0.95, 0.35)], "plaster", (0.75, 0.45, 1.0), 12, 1)
    torso(m, 2.2, 1.2, 0.9, 0.55, tint)
    head(m, 3.45, -0.05, 0.9, tint)
    pads(m, 3.05, 1.12, 0.45, tint, 3)
    for s in (-1, 1):
        fist(m, "Arm%d" % (s > 0), s, 1.1, 3.1, tint, 0.9, late=0.0 if s < 0 else 0.15)
    ring = [(1.15 * cos(i * tau / 16), 3.5 + 1.15 * sin(i * tau / 16), 0.75) for i in range(17)]
    m.node("Ring", (0, 3.5, 0.75))
    m.pipe(ring, 0.1, "plaster", IRON, 6)
    for i in range(8):
        a = i * tau / 8
        m.pipe([(1.0 * cos(a), 3.5 + 1.0 * sin(a), 0.72), (1.32 * cos(a), 3.5 + 1.32 * sin(a), 0.72)], 0.07, "plaster", (0.8, 0.5, 1.0), 5)
    m.use()
    for clip in ("walk", "action"):
        m.turn_keys(clip, "Ring", "z", [(i / 4, tau * i / 4 / 8 * 2) for i in range(5)])


def cloaked_walker(m):
    """Krabbenlaeufer fuer Land und Wasser mit Scheren und Dreizack."""
    tint = (0.32, 0.56, 0.62)
    for i in range(6):
        s, z = -1 if i < 3 else 1, (-0.7, 0.2, 1.1)[i % 3]
        m.node("Bein%d" % i, (s * 0.95, 1.3, z))
        m.pipe([(s * 0.95, 1.3, z), (s * 1.75, 1.75, z * 1.2), (s * 2.2, 0.0, z * 1.5)], [0.18, 0.17, 0.04], "steel", tint, 6)
        a = 0.28 if (i + i // 3) % 2 else -0.28
        m.turn_keys("walk", "Bein%d" % i, "y", [(0, a), (0.2, 0), (0.4, -a), (0.6, 0), (0.8, a)])
        m.use()
    m.length["walk"] = 0.8
    low = [(-0.6, -1.3), (0.6, -1.3), (1.3, -0.4), (1.2, 1.0), (0.6, 1.7), (-0.6, 1.7), (-1.2, 1.0), (-1.3, -0.4)]
    m.slab([(x * 0.7, z * 0.8) for x, z in low], low, "steel", mix(tint, SLATE, 0.4), 0.9, 1.35, ())
    m.slab(low, [(x * 0.6, z * 0.65) for x, z in low], "steel", tint, 1.35, 2.15, ())
    for s in (-1, 1):
        m.face([(s * 1.2, 1.46, -0.3), (s * 1.13, 1.46, 0.9), (s * 0.82, 1.98, 0.65), (s * 0.88, 1.98, -0.25)], "cloth", player=True, outward=(s, 0.8, 0))
        m.pipe([(s * 0.3, 1.9, -0.95), (s * 0.34, 2.45, -1.15)], 0.07, "plaster", SLATE, 6)
        m.lathe(s * 0.34, 2.4, -1.15, [(0.06, 0), (0.16, 0.1), (0.12, 0.26), (0, 0.32)], "plaster", GLOW, 8, 1)
        m.node("Arm%d" % (s > 0), (s * 0.95, 1.4, -0.9))     # Scheren
        m.pipe([(s * 0.95, 1.4, -0.9), (s * 1.5, 1.6, -1.6), (s * 1.15, 1.35, -2.2)], [0.18, 0.2, 0.22], "steel", tint, 7)
        for o in (-1, 1):
            m.pipe([(s * 1.15 + o * 0.12, 1.35, -2.2), (s * 1.15 + o * 0.36, 1.38, -2.65), (s * 1.15 + o * 0.08, 1.38, -3.15)], [0.18, 0.17, 0.02], "steel", mix(tint, PALE, 0.4), 6)
        m.turn_keys("action", "Arm%d" % (s > 0), "y", [(0, 0), (0.12, 0.45 * s), (0.35, -0.15 * s), (1.0, 0)])
        m.use()
    m.pipe([(0, 2.1, 0.6), (0, 3.4, 0.5)], 0.08, "plaster", BRONZE, 6)
    for x in (-0.35, 0.0, 0.35):
        m.pipe([(0, 3.3, 0.5), (x, 3.5, 0.5), (x, 4.1, 0.45)], [0.07, 0.07, 0.01], "plaster", BRONZE, 5)


DESIGNS = {"hover_walker": lambda m: hover_walker(m, False), "hover_walker_ii": lambda m: hover_walker(m, True), "assault_walker": lambda m: assault_walker(m, False), "assault_walker_ii": lambda m: assault_walker(m, True),
           "amphibious_walker": lambda m: amphibious_walker(m, False), "amphibious_walker_ii": lambda m: amphibious_walker(m, True), "tank_hunter_walker": lambda m: tank_hunter_walker(m, False), "tank_hunter_walker_ii": lambda m: tank_hunter_walker(m, True),
           "heavy_battle_walker": heavy_battle_walker, "repair_walker": repair_walker, "demolition_walker": demolition_walker, "antimatter_walker": antimatter_walker, "time_walker": time_walker, "cloaked_walker": cloaked_walker}
