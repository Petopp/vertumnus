"""Flugzeuge und Hubschrauber fuer tools/textured_machines.py. Vorn ist -Z, Masse frei, write() bringt sie auf Laenge 10."""
from math import cos, pi, sin, tau

import textured_buildings as kit
from textured_machines import BLACK, EAST, GLOW, IRON, PALE, SLATE, WEST, mix

DISC = [(0.5 + 0.5 * cos(i * tau / 12), 0.5 - 0.5 * sin(i * tau / 12)) for i in range(12)]


def disc(m, x, y, z, r, part, front=True, tint=1.0):
    m.picture((x, y - r, z), kit.BACK if front else kit.FRONT, 2 * r, 2 * r, part, DISC, tint=tint)


def tail(m, z, y, span, chord, high, tint, cell="skin", x0=0.12, band=(0.35, 0.95), sweep=0.35, fy=0.1):
    """Klassisches Leitwerk, Seitenruder mit Feld in Spielerfarbe."""
    m.wing((x0, y, z - chord, z), (span, y, z - chord + sweep, z), 0.1, cell, tint)
    m.fin(0, (y + fy - 0.1, z - chord * 1.15, z + 0.1), (y + high, z - chord * 0.4, z + 0.12), 0.1, cell, tint, band)


def nacelle(m, name, x, y, z, long, r, tint, blade=1.0, blades=3, rpm=375, way="ccw", cell="skin"):
    """Motorgondel mit Luftschraube."""
    at = lambda t: (x, y, z + t)
    m.pipe([at(0), at(long * 0.12), at(long * 0.55), at(long)], [r * 0.85, r, r * 0.95, r * 0.15], cell, tint, 10)
    disc(m, x, y, z - 0.012, r * 0.8, "fan")
    m.propeller(name, x, y, z - 0.12, blade, blades, rpm, way=way, spinner=r * 0.4)


def jet(m, x, y, z0, z1, r, tint, part="fan", square=False, cell="skin"):
    """Strahltriebwerk mit Einlauf und Duese."""
    at = lambda z: (x, y, z)
    m.pipe([at(z0), at(z0 + (z1 - z0) * 0.3), at(z1 - (z1 - z0) * 0.12), at(z1)], [r, r * 1.06, r * 0.95, r * 0.7], cell, tint, 10)
    disc(m, x, y, z0 - 0.012, r * 0.88, part)
    m.pipe([at(z1 - 0.02), at(z1 + r * 0.35)], [r * 0.72, r * 0.6], "plaster", IRON, 10)
    disc(m, x, y, z1 + r * 0.35 + 0.012, r * 0.52, "core", False, (1.0, 0.75, 0.5) if part == "fan" else 1.0)


def crosses(m, y, x, z, r, tint=(0.95, 0.95, 0.92)):
    """Neutrale Raute in Spielerfarbe auf den Tragflaechen."""
    for s in (-1, 1):
        for q, h, mine in ((r, y, False), (r * 0.68, y + 0.012, True)):
            m.face([(s * x + a * q * 1.15, h, z + b * q) for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1))], "cloth" if mine else "plaster", tint, outward=(0, 1, 0), player=mine)


def gear(m, x, y, z, r=0.28, legs=None):
    for s in (-1, 1):
        m.pipe([(s * (legs or x * 0.6), y + 0.75, z), (s * x, y, z)], 0.045, "plaster", IRON, 4)
        m.tyre(s * x, y, z, r, 0.13, sides=10)


def biplane(m, name):
    """Doppel- und Dreidecker aus Holz und Leinwand."""
    three = name == "fokker"
    tint = (0.85, 0.72, 0.5) if three else (0.6, 0.6, 0.4)
    m.oval([(-2.35, 0.55, 0.42, 0.42), (-2.0, 0.55, 0.5, 0.5), (-1.2, 0.55, 0.46, 0.52), (0.2, 0.55, 0.4, 0.48), (2.6, 0.6, 0.12, 0.22)], "canvas", tint, 10)
    disc(m, 0, 0.55, -2.365, 0.36, "fan", tint=(0.9, 0.8, 0.6))
    m.propeller("1", 0, 0.55, -2.5, 1.2, 2, 375, (0.5, 0.32, 0.18), 0.14, hub=(0.4, 0.4, 0.4))
    m.lathe(0, 0.85, -0.05, [(0.26, 0), (0.28, 0.2)], "plaster", (0.35, 0.22, 0.14), 9, 1)
    m.lathe(0, 0.95, 0.0, [(0.13, 0), (0.17, 0.14), (0.12, 0.3), (0, 0.33)], "plaster", (0.45, 0.32, 0.22), 7, 1)
    for x in (-0.14, 0.14):
        m.pipe([(x, 1.06, -0.4), (x, 1.06, -1.3)], 0.04, "plaster", IRON, 5)
    levels = [(0.25, 2.6), (0.95, 2.9), (1.75, 3.3)] if three else [(0.2, 3.4), (1.7, 3.4)]
    for i, (y, span) in enumerate(levels):
        top = i == len(levels) - 1
        shift = -0.25 if top else 0.0 if not three else -0.1
        m.wing((0.0 if top else 0.3, y, -1.55 + shift, -0.35 + shift), (span, y + 0.08, -1.5 + shift, -0.45 + shift), 0.12, "canvas", tint, band=(0.72, 0.96) if top else None)
    for s in (-1, 1):
        for x in (2.2,) if three else (1.5, 2.9):
            for z in (-1.4, -0.7):
                m.pipe([(s * x, levels[0][0], z), (s * x, levels[-1][0], z - 0.2)], 0.035, "beam", 1.1, 4)
            if not three:
                m.rope((s * x, 0.25, -1.1), (s * (x - 1.3), 1.65, -1.2), 0.01, (0.3, 0.3, 0.3))
                m.rope((s * x, 1.65, -1.1), (s * (x - 1.3), 0.3, -1.2), 0.01, (0.3, 0.3, 0.3))
        m.pipe([(s * 0.3, 0.95, -1.3), (s * 0.5, levels[-1][0], -1.4)], 0.03, "beam", 1.1, 4)
    m.wing((0.05, 0.72, 1.95, 2.65), (1.15, 0.72, 2.1, 2.7), 0.06, "canvas", tint)
    m.fin(0, (0.7, 2.1, 2.7), (1.45, 2.35, 2.95), 0.07, "canvas", tint, (0.15, 0.95))
    gear(m, 0.75, -0.35, -1.35, 0.33, 0.3)
    m.pipe([(-0.75, -0.35, -1.35), (0.75, -0.35, -1.35)], 0.04, "beam", 0.8, 5)


def fighter(m, name):
    """Jagdflugzeuge des Zweiten Weltkriegs."""
    spec = {"me109": dict(tint=(0.56, 0.6, 0.58), span=3.5, chord=1.25, tipc=0.7, long=3.1, blades=3, glass=0.5, y=0),
            "spitfire": dict(tint=(0.5, 0.52, 0.38), span=3.8, chord=1.5, tipc=0.35, long=3.0, blades=4, glass=0.55, y=0, round=True),
            "p51": dict(tint=(0.82, 0.84, 0.86), span=3.8, chord=1.5, tipc=0.75, long=3.2, blades=4, glass=0.62, y=0, scoop=True),
            "typhoon": dict(tint=(0.46, 0.5, 0.44), span=4.1, chord=1.6, tipc=0.7, long=3.2, blades=4, glass=0.6, y=0, chin=True, rockets=True),
            "corsair": dict(tint=(0.24, 0.34, 0.5), span=4.1, chord=1.45, tipc=0.85, long=3.3, blades=3, glass=0.6, y=0, gull=True, radial=True)}[name]
    t, L = spec["tint"], spec["long"]
    r = 0.56 if spec.get("radial") else 0.44
    m.oval([(-L, 0.5, r * 0.72, r * 0.78), (-L + 0.35, 0.5, r, r * 1.05), (-L * 0.3, 0.5, 0.5, 0.6), (0.7, 0.55, 0.45, 0.56), (L * 0.72, 0.65, 0.2, 0.3), (L, 0.7, 0.05, 0.16)], "skin", t, 14)
    if spec.get("radial"):
        disc(m, 0, 0.5, -L - 0.012, 0.4, "fan")
        m.pipe([(0, 0.5, -L + 0.9), (0, 0.5, -L + 1.05)], 0.585, "cloth", 1.0, 14, True)
    m.propeller("1", 0, 0.5, -L - 0.12, 1.25 if not spec.get("gull") else 1.45, spec["blades"], 375, spinner=0.26 if not spec.get("radial") else 0.15, hub=mix(t, PALE, 0.5))
    m.glass(-0.75, 1.0, 0.92, 0.32, 0.5, 1.0, 2, mix(t, IRON, 0.3))
    z = -1.25
    if spec.get("gull"):                                     # Knickfluegel
        m.wing((0.3, 0.45, z, z + 1.5), (1.25, 0.1, z, z + 1.5), 0.2, "skin", t)
        m.wing((1.18, 0.1, z, z + 1.5), (spec["span"], 0.6, z + 0.25, z + 1.15), 0.18, "skin", t, band=(0.72, 0.92))
        crosses(m, 0.46, 2.4, z + 0.75, 0.36)
    elif spec.get("round"):                                  # elliptischer Grundriss
        m.wing((0.3, 0.2, z, z + 1.55), (2.3, 0.34, z + 0.1, z + 1.42), 0.18, "skin", t)
        m.wing((2.3, 0.34, z + 0.1, z + 1.42), (3.3, 0.42, z + 0.3, z + 1.1), 0.13, "skin", t)
        m.wing((3.3, 0.42, z + 0.3, z + 1.1), (3.85, 0.46, z + 0.55, z + 0.85), 0.09, "cloth", 1.0)
        crosses(m, 0.42, 1.95, z + 0.75, 0.42)
    else:
        m.wing((0.3, 0.2, z, z + spec["chord"]), (spec["span"], 0.48, z + 0.3, z + 0.3 + spec["tipc"]), 0.18, "skin", t, band=(0.78, 0.96))
        crosses(m, 0.44, 1.9, z + 0.72, 0.4)
    m.pipe([(0, 0.6, 1.7), (0, 0.62, 2.05)], [0.36, 0.3], "cloth", 1.0, 12, True)   # Rumpfband
    tail(m, L - 0.05, 0.75, 1.25, 0.75, 0.95, t)
    if spec.get("scoop"):
        m.box(0, -0.18, 0.1, 0.4, 0.35, 1.3, "skin", t, 0.05, skip=())
    if spec.get("chin"):
        m.pipe([(0, 0.12, -L + 0.05), (0, 0.1, -L + 0.6), (0, 0.15, -L + 1.4)], [0.27, 0.33, 0.1], "skin", t, 10)
        disc(m, 0, 0.12, -L + 0.038, 0.23, "fan")
    if spec.get("rockets"):
        for s in (-1, 1):
            for i in range(4):
                x = s * (1.4 + i * 0.32)
                m.pipe([(x, 0.08, z - 0.5), (x, 0.08, z - 0.3), (x, 0.08, z + 0.7)], [0.02, 0.09, 0.06], "plaster", (0.35, 0.36, 0.34), 6)
    for s in (-1, 1):
        for x in (1.3, 1.6):
            m.pipe([(s * x, 0.28, z + 0.1), (s * x, 0.28, z - 0.35)], 0.035, "plaster", BLACK, 5)


def me262(m):
    t = (0.55, 0.6, 0.55)
    m.oval([(-3.4, 0.5, 0.06, 0.06), (-2.8, 0.52, 0.3, 0.32), (-1.2, 0.5, 0.5, 0.55), (0.8, 0.5, 0.46, 0.52), (2.6, 0.62, 0.18, 0.26), (3.3, 0.68, 0.04, 0.12)], "skin", t)
    m.glass(-0.9, 0.95, 0.88, 0.32, 0.45, 1.0, 2, mix(t, IRON, 0.3))
    m.wing((0.3, 0.28, -0.9, 0.75), (3.9, 0.5, 0.25, 0.95), 0.18, "skin", t, band=(0.78, 0.96))
    crosses(m, 0.5, 2.75, 0.4, 0.33)
    for s in (-1, 1):
        jet(m, s * 1.55, 0.12, -1.5, 1.2, 0.33, mix(t, SLATE, 0.2))
    m.pipe([(0, 0.6, 1.7), (0, 0.62, 2.0)], [0.36, 0.3], "cloth", 1.0, 12, True)
    m.wing((0.05, 1.05, 2.3, 3.0), (1.35, 1.1, 2.7, 3.2), 0.1, "skin", t)
    m.fin(0, (0.75, 2.1, 3.25), (1.75, 2.75, 3.4), 0.1, "skin", t, (0.4, 0.95))


def bomber(m, name):
    """Mehrmotorige Bomber mit Luftschrauben."""
    spec = {"gotha": dict(t=(0.6, 0.62, 0.52), span=5.6, L=3.0, engines=(1.35,), cell="canvas"),
            "he111": dict(t=(0.46, 0.52, 0.42), span=5.4, L=3.9, engines=(1.5,), cell="skin"),
            "b17": dict(t=(0.48, 0.5, 0.36), span=6.4, L=4.6, engines=(1.6, 3.1), cell="skin"),
            "b29": dict(t=(0.82, 0.84, 0.87), span=6.8, L=4.8, engines=(1.6, 3.2), cell="skin")}[name]
    t, L, span = spec["t"], spec["L"], spec["span"]
    if name == "gotha":
        m.oval([(-L, 0.45, 0.22, 0.25), (-L + 0.5, 0.45, 0.42, 0.42), (-0.4, 0.45, 0.45, 0.5), (L + 0.3, 0.6, 0.14, 0.24)], "canvas", t, 8)
        m.lathe(0, 0.8, -L + 0.55, [(0.3, 0), (0.32, 0.16)], "plaster", (0.3, 0.24, 0.18), 9, 1)
        m.pipe([(0.1, 1.05, -L + 0.5), (0.1, 1.15, -L - 0.25)], 0.04, "plaster", IRON, 5)
        for z in (-1.35, 1.0):
            m.lathe(0, 0.85, z, [(0.13, 0), (0.17, 0.14), (0.12, 0.3), (0, 0.33)], "plaster", (0.45, 0.32, 0.22), 7, 1)
        m.wing((0.35, 0.05, -0.8, 0.5), (span * 0.92, 0.2, -0.65, 0.45), 0.13, "canvas", t)
        m.wing((0.0, 1.75, -0.95, 0.4), (span, 1.85, -0.8, 0.3), 0.13, "canvas", t, band=(0.8, 0.96))
        crosses(m, 1.9, 3.6, -0.25, 0.42)
        for s in (-1, 1):
            for x in (1.35, 3.0, 4.6):
                for z in (-0.6, 0.25):
                    m.pipe([(s * x, 0.12, z), (s * x, 1.8, z - 0.1)], 0.04, "beam", 1.1, 4)
                if x > 2:
                    m.rope((s * x, 0.15, -0.2), (s * (x - 1.6), 1.78, -0.2), 0.012, (0.3, 0.3, 0.3))
            m.pipe([(s * 1.35, 0.8, -1.0), (s * 1.35, 0.8, 0.0), (s * 1.35, 0.8, 0.9)], [0.27, 0.3, 0.08], "steel", t, 9)
            m.propeller("%d" % (s + 2), s * 1.35, 0.8, 1.05, 1.05, 2, 300, (0.5, 0.32, 0.18), 0.12, "cw" if s > 0 else "ccw")
        gear(m, 1.1, -0.65, -0.1, 0.34, 1.1)
        m.wing((0.05, 0.75, L - 0.6, L + 0.3), (1.7, 0.8, L - 0.35, L + 0.3), 0.08, "canvas", t)
        m.fin(0, (0.75, L - 0.6, L + 0.35), (1.8, L - 0.05, L + 0.5), 0.08, "canvas", t, (0.3, 0.95))
        return
    r = 0.6 if name != "b29" else 0.62
    if name == "he111":                                      # Vollsichtkanzel
        m.oval([(-L + 0.9, 0.5, r * 0.98, r), (-0.5, 0.5, r, r * 1.05), (1.4, 0.55, r * 0.75, r * 0.85), (L, 0.75, 0.06, 0.18)], "skin", t)
        rings = [(-L, 0.4, 0.12, 0.12), (-L + 0.3, 0.45, r * 0.68, r * 0.66), (-L + 0.9, 0.5, r * 0.98, r)]
        m.oval(rings, "plaster", (0.4, 0.62, 0.72), 12)
        for i in range(6):
            a = i * tau / 6 + 0.26
            m.pipe([(q[2] * 1.015 * sin(a), q[1] + q[3] * 1.015 * cos(a), q[0]) for q in rings], 0.03, "plaster", mix(t, IRON, 0.3), 4)
    else:
        nose = [(-L, 0.5, 0.2, 0.2), (-L + 0.35, 0.5, r * 0.78, r * 0.78)]
        m.oval(nose, "plaster", (0.4, 0.62, 0.72), 12)
        m.oval([(-L + 0.35, 0.5, r * 0.78, r * 0.78), (-L + 1.1, 0.5, r, r), (0.8, 0.5, r, r), (L - 1.0, 0.7, r * 0.45, r * 0.5), (L, 0.8, 0.16, 0.2)], "skin", t)
        if name == "b17":
            m.glass(-L + 0.9, -L + 2.1, 0.95, 0.38, 0.42, 1.0, 2, mix(t, IRON, 0.3))
        for z, y in ((-1.6, 1.05), (0.9, 1.05)):             # Waffenkuppeln
            m.lathe(0, y, z, [(0.27, 0), (0.24, 0.16), (0, 0.27)], "plaster", (0.45, 0.55, 0.6), 9, 1)
            for x in (-0.09, 0.09):
                m.pipe([(x, y + 0.13, z), (x, y + 0.24, z + (0.7 if z > 0 else -0.7))], 0.03, "plaster", BLACK, 4)
    z = -1.15
    m.wing((0.4, 0.35, z, z + 1.85), (span, 0.75, z + 0.75, z + 1.45), 0.26, "skin", t, band=(0.82, 0.96))
    crosses(m, 0.68, span * 0.68, z + 1.1, 0.42)
    n = 0
    for x in spec["engines"]:
        for s in (-1, 1):
            n += 1
            f = (x - 0.4) / (span - 0.4)
            nacelle(m, str(n), s * x, 0.32 + 0.4 * f, z + 0.75 * f - 0.75, 1.9, 0.31, mix(t, IRON, 0.12), 0.85, 4 if name == "b29" else 3, 375)
    m.pipe([(0, 0.62, 1.7), (0, 0.65, 2.1)], [r * 0.86, r * 0.8], "cloth", 1.0, 14, True)
    big = 1.75 if name != "he111" else 1.2
    m.wing((0.1, 0.85, L - 1.1, L - 0.1), (2.2, 0.9, L - 0.75, L - 0.15), 0.12, "skin", t)
    m.fin(0, (0.75, L - (2.2 if name == "b17" else 1.4), L), (0.75 + big, L - 0.65, L + 0.05), 0.13, "skin", t, (0.45, 0.94))


def swept_jet(m, name):
    """F-14, F-15 und A-10."""
    if name == "a10":
        t = (0.5, 0.56, 0.5)
        m.oval([(-3.9, 0.3, 0.24, 0.24), (-3.4, 0.35, 0.42, 0.48), (-1.0, 0.4, 0.48, 0.56), (1.6, 0.5, 0.4, 0.48), (3.6, 0.7, 0.12, 0.2)], "camo", t)
        m.pipe([(0, 0.12, -3.6), (0, 0.12, -4.35)], 0.11, "plaster", BLACK, 7)
        m.glass(-2.9, -1.2, 0.72, 0.33, 0.5, 1.0, 2, mix(t, IRON, 0.3))
        m.wing((0.4, 0.12, -0.9, 0.7), (1.8, 0.12, -0.9, 0.7), 0.24, "camo", t)
        m.wing((1.8, 0.12, -0.9, 0.7), (4.5, 0.4, -0.6, 0.45), 0.2, "camo", t, band=(0.78, 0.96))
        for s in (-1, 1):
            jet(m, s * 0.75, 1.15, 0.6, 2.3, 0.42, mix(t, IRON, 0.1))
            m.pipe([(s * 0.3, 0.8, 1.4), (s * 0.7, 1.05, 1.4)], 0.14, "skin", t, 6)
            m.fin(s * 1.55, (0.45, 2.75, 3.75), (1.9, 3.1, 3.85), 0.12, "camo", t, (0.45, 0.94))
            for x in (1.2, 1.9, 2.5, 3.1):
                m.pipe([(s * x, -0.18, -0.9), (s * x, -0.18, -0.6), (s * x, -0.18, 0.5)], [0.02, 0.12, 0.08], "plaster", (0.45, 0.48, 0.4), 7)
        m.wing((0.05, 0.62, 2.8, 3.7), (1.6, 0.62, 2.8, 3.7), 0.13, "camo", t)
        crosses(m, 0.42, 3.1, -0.1, 0.32)
        return
    t = (0.62, 0.67, 0.72) if name == "f15" else (0.68, 0.7, 0.7)
    m.oval([(-4.5, 0.42, 0.03, 0.03), (-3.6, 0.45, 0.28, 0.3), (-2.4, 0.5, 0.42, 0.48), (-0.6, 0.5, 0.5, 0.52), (1.5, 0.5, 0.42, 0.4), (3.0, 0.5, 0.1, 0.2)], "skin", t)
    m.oval([(-4.51, 0.42, 0.032, 0.032), (-3.95, 0.44, 0.19, 0.2)], "plaster", IRON, 10)
    m.glass(-3.1, -1.2, 0.82, 0.32, 0.5, 1.0, 2, mix(t, IRON, 0.3))
    for s in (-1, 1):                                        # Einlaeufe und Triebwerke
        x = s * (0.62 if name == "f15" else 0.8)
        m.slab([(x - 0.3, -1.5), (x + 0.3, -1.5), (x + 0.3, 2.6), (x - 0.3, 2.6)], [(x - 0.3, -1.95), (x + 0.3, -1.95), (x + 0.28, 2.6), (x - 0.28, 2.6)], "skin", t, 0.08, 0.72, ())
        m.picture((x, 0.1, -1.53), kit.BACK, 0.52, 0.56, "fan", up=(0, 0.82, -0.57))
        jet(m, x, 0.42, 2.3, 3.6, 0.32, mix(t, IRON, 0.35))
        if name == "f15":
            m.fin(s * 0.95, (0.6, 2.0, 3.5), (2.2, 3.1, 3.8), 0.1, "skin", t, (0.5, 0.94))
        else:
            m.fin(s * 1.0, (0.65, 1.9, 3.3), (2.0, 2.9, 3.6), 0.1, "skin", t, (0.5, 0.94), 0.08)
        for z in (-0.6, 0.9):
            m.pipe([(s * 1.05, -0.1, z - 0.8), (s * 1.05, -0.1, z - 0.55), (s * 1.05, -0.1, z + 0.6)], [0.01, 0.07, 0.07], "plaster", (0.92, 0.92, 0.9), 6)
    m.wing((0.6, 0.62, 2.2, 3.4), (2.2, 0.6, 3.1, 4.0), 0.1, "skin", t)
    if name == "f15":
        m.wing((0.6, 0.65, -1.3, 2.0), (3.6, 0.6, 1.1, 2.0), 0.16, "skin", t, band=(0.72, 0.95))
        crosses(m, 0.68, 2.0, 1.15, 0.32)
    else:                                                    # Schwenkfluegel
        m.wing((0.6, 0.62, -1.9, 1.6), (1.6, 0.62, -0.4, 1.5), 0.2, "skin", t)
        m.wing((1.6, 0.62, -0.4, 0.9), (4.6, 0.6, 0.9, 1.6), 0.14, "skin", t, band=(0.72, 0.95))
        crosses(m, 0.71, 2.4, 0.55, 0.3)


def flat(m, outline, high, y, tint, cell, belly=0.35, ridge=0.0):
    """Facettierter Tarnkappenrumpf: Umriss (x, z) und Kammlinie (x, y, z)."""
    n = len(outline)
    rim = [(x, y, z) for x, z in outline]
    low = [(x * 0.55, y - belly, z * 0.75 + ridge) for x, z in outline]
    top = [(x * high[0], y + high[1], z * high[2] + ridge) for x, z in outline]
    for i in range(n):
        j = (i + 1) % n
        mid = ((rim[i][0] + rim[j][0]) / 2, 0.6, (rim[i][2] + rim[j][2]) / 2)
        m.face([rim[i], rim[j], top[j], top[i]], cell, tint, outward=mid)
        m.face([rim[i], rim[j], low[j], low[i]], cell, mix(tint, BLACK, 0.3), outward=(mid[0], -0.6, mid[2]))
    m.face(top, cell, tint, outward=(0, 1, 0))
    m.face(low, cell, mix(tint, BLACK, 0.3), outward=(0, -1, 0))


def f117(m):
    t = (0.27, 0.28, 0.31)
    flat(m, [(-0.12, -3.6), (0.12, -3.6), (1.15, -0.6), (1.25, 1.7), (0.5, 2.7), (-0.5, 2.7), (-1.25, 1.7), (-1.15, -0.6)], (0.3, 0.75, 0.38), 0.45, t, "steel")
    m.wing((0.9, 0.45, -1.2, 1.7), (4.0, 0.4, 2.4, 3.3), 0.14, "steel", t, band=(0.72, 0.94))
    m.picture((0, 0.78, -1.98), kit.BACK, 0.42, 0.55, "canopy", up=(0, 0.55, 0.83))
    for s, right in ((-1, WEST), (1, EAST)):
        m.picture((s * 0.42, 0.82, -1.1), right, 0.8, 0.36, "canopy", up=(-s * 0.75, 0.66, 0))
        m.picture((s * 0.8, 0.72, -0.1), right, 0.75, 0.28, "grille", up=(-s * 0.75, 0.66, 0), tint=0.45)
        m.fin(s * 0.3, (0.55, 2.0, 2.9), (1.5, 2.9, 3.6), 0.09, "steel", t, (0.5, 0.92), s * 0.75)
        m.box(s * 0.6, 0.45, 2.45, 0.7, 0.08, 0.3, "plaster", (0.7, 0.45, 0.3), skip=())


def b2(m, name):
    """Nurfluegler: B-2, Tarnbomber und schwerer Atombomber."""
    t = {"b2": (0.3, 0.32, 0.36), "stealth_bomber": (0.5, 0.55, 0.64), "heavy_atomic_bomber": (0.72, 0.74, 0.8)}[name]
    late = name != "b2"
    span = 5.0 if name != "heavy_atomic_bomber" else 4.8
    if name == "b2":
        outline = [(0, -2.2), (span, 1.5), (span - 0.45, 2.0), (span - 1.55, 1.0), (1.55, 2.6), (0.75, 1.75), (0, 2.6), (-0.75, 1.75), (-1.55, 2.6), (-span + 1.55, 1.0), (-span + 0.45, 2.0), (-span, 1.5)]
    elif name == "stealth_bomber":
        outline = [(0, -3.4), (0.7, -1.6), (span, 2.4), (span - 0.5, 2.9), (2.0, 1.9), (1.1, 3.0), (0, 2.2), (-1.1, 3.0), (-2.0, 1.9), (-span + 0.5, 2.9), (-span, 2.4), (-0.7, -1.6)]
    else:
        outline = [(0, -3.0), (1.3, -2.4), (2.2, -0.2), (span, 1.0), (span, 1.9), (2.4, 2.0), (1.4, 3.2), (0, 2.7), (-1.4, 3.2), (-2.4, 2.0), (-span, 1.9), (-span, 1.0), (-2.2, -0.2), (-1.3, -2.4)]
    # nicht konvexer Umriss: jede Haelfte faecherfoermig von der Mitte aus
    c = (0.0, 0.62, 0.2)
    n = len(outline)
    for i in range(n):
        a, b = outline[i], outline[(i + 1) % n]
        for lift, way, k in ((0.13, 1, 1.0), (-0.13, -1, 0.6)):
            p, q = (a[0], 0.4 + lift * 0.3, a[1]), (b[0], 0.4 + lift * 0.3, b[1])
            m.face([(0, 0.4 + lift * 1.6, 0.2), p, q], "skin", mix(t, BLACK, 0 if way > 0 else 0.3), outward=(0, way, 0))
        m.face([(a[0], 0.35, a[1]), (b[0], 0.35, b[1]), (b[0], 0.45, b[1]), (a[0], 0.45, a[1])], "plaster", GLOW if late and i % 2 else mix(t, BLACK, 0.3), outward=(a[0] + b[0], 0, a[1] + b[1] - 0.4))
    m.oval([(-2.0 if name == "b2" else -3.0, 0.5, 0.08, 0.08), (-1.2, 0.55, 0.75, 0.4), (0.3, 0.55, 0.85, 0.5), (2.0, 0.5, 0.35, 0.12)], "skin", t, 12)
    m.picture((0, 0.68, -1.5 if name == "b2" else -1.95), kit.BACK, 0.75, 0.55, "canopy", up=(0, 0.42, 0.9))
    for s in (-1, 1):
        if name == "b2":
            m.slab([(s * 1.35 - 0.4, -0.35), (s * 1.35 + 0.4, -0.35), (s * 1.35 + 0.4, 1.2), (s * 1.35 - 0.4, 1.2)], [(s * 1.35 - 0.3, -0.1), (s * 1.35 + 0.3, -0.1), (s * 1.35 + 0.3, 0.9), (s * 1.35 - 0.3, 0.9)], "skin", t, 0.42, 0.85, ())
            m.picture((s * 1.35, 0.52, -0.36), kit.BACK, 0.62, 0.3, "grille", up=(0, 0.85, 0.5), tint=0.4)
        else:
            jet(m, s * 1.25, 0.62, 0.2, 2.5, 0.34, mix(t, SLATE, 0.3), "core")
            if name == "heavy_atomic_bomber":
                jet(m, s * 2.3, 0.5, 0.2, 2.0, 0.28, mix(t, SLATE, 0.3), "core")
                m.fin(s * 1.5, (0.6, 1.6, 2.9), (1.8, 2.7, 3.3), 0.1, "skin", t, (0.4, 0.94), s * 0.3)
        z = {"b2": 0.75, "stealth_bomber": 1.35, "heavy_atomic_bomber": 1.0}[name]
        x = 3.3
        y = 0.475 if name != "heavy_atomic_bomber" else 0.48
        m.face([(s * (x - 0.45), y + 0.07, z - 0.05), (s * (x + 0.35), y + 0.035, z + 0.3), (s * (x + 0.35), y + 0.035, z + 0.75), (s * (x - 0.45), y + 0.07, z + 0.42)], "cloth", player=True, outward=(0, 1, 0))


def b52(m):
    t = (0.5, 0.54, 0.52)
    m.oval([(-4.6, 0.6, 0.12, 0.14), (-4.2, 0.62, 0.42, 0.5), (-3.4, 0.7, 0.5, 0.62), (2.0, 0.7, 0.5, 0.6), (4.4, 0.9, 0.14, 0.24)], "skin", t)
    m.picture((0, 0.98, -4.02), kit.BACK, 0.66, 0.36, "canopy", up=(0, 0.72, 0.69))
    m.wing((0.4, 1.12, -1.7, 0.4), (5.3, 0.85, 1.6, 2.3), 0.24, "skin", t, band=(0.84, 0.97))
    crosses(m, 1.04, 3.5, 0.95, 0.36)
    for s in (-1, 1):
        for x, z in ((1.75, -1.25), (3.15, -0.25)):
            for d in (-0.2, 0.2):
                jet(m, s * (x + d), 0.55, z, z + 1.25, 0.2, mix(t, PALE, 0.3))
            m.box(s * x, 0.6, z + 0.75, 0.08, 0.42, 0.9, "skin", t, skip=())
    m.pipe([(0, 0.75, 2.35), (0, 0.78, 2.8)], [0.5, 0.45], "cloth", 1.0, 14, True)
    m.wing((0.1, 0.95, 3.1, 4.3), (2.0, 1.0, 3.9, 4.6), 0.12, "skin", t)
    m.fin(0, (1.0, 2.7, 4.4), (2.9, 3.9, 4.75), 0.14, "skin", t, (0.5, 0.94))


def future(m, name):
    """Jaeger der Epochen 13 bis 15, je eigener Grundriss."""
    t = {"multirole_fighter": (0.5, 0.56, 0.66), "supersonic_fighter": (0.62, 0.52, 0.46), "carrier_fighter": (0.55, 0.62, 0.55), "plasma_fighter": (0.8, 0.6, 0.42), "space_fighter": (0.6, 0.6, 0.82)}[name]
    m.oval([(-4.3, 0.45, 0.03, 0.03), (-3.3, 0.48, 0.26, 0.24), (-1.8, 0.52, 0.45, 0.42), (0.8, 0.52, 0.52, 0.42), (3.0, 0.5, 0.3, 0.26)], "steel", t, 8)
    m.glass(-3.0, -1.0, 0.76, 0.3, 0.42, 1.0, 1, mix(t, IRON, 0.4))
    if name == "multirole_fighter":                                      # vorgepfeilte Fluegel
        m.wing((0.4, 0.55, 0.2, 2.6), (3.9, 0.7, -1.2, -0.3), 0.16, "steel", t, band=(0.68, 0.95))
        m.wing((0.35, 0.55, -2.0, -1.2), (1.6, 0.6, -1.5, -1.0), 0.1, "steel", t)
        for s in (-1, 1):
            m.fin(s * 0.5, (0.75, 1.6, 2.9), (1.9, 2.7, 3.4), 0.09, "steel", t, (0.5, 0.92), s * 0.35)
    elif name == "supersonic_fighter":                                   # Deltafluegel mit Endscheiben
        m.wing((0.3, 0.5, -2.6, 2.6), (3.2, 0.45, 1.6, 2.7), 0.18, "steel", t, band=(0.55, 0.85))
        for s in (-1, 1):
            m.fin(s * 3.2, (0.1, 1.2, 2.9), (1.4, 2.2, 3.2), 0.09, "steel", t, (0.4, 0.9), s * 0.15)
    elif name == "carrier_fighter":                                  # X-Fluegel
        for up in (1.0, -0.35):
            m.wing((0.4, 0.5, 0.2, 2.2), (3.5, 0.5 + up * 1.1, 1.2, 2.0), 0.13, "steel", t, band=(0.72, 0.95))
        for s in (-1, 1):
            for up in (1.0, -0.35):
                m.pipe([(s * 3.5, 0.5 + up * 1.1, -0.9), (s * 3.5, 0.5 + up * 1.1, 2.1)], [0.06, 0.1], "plaster", SLATE, 6)
                m.pipe([(s * 3.5, 0.5 + up * 1.1, -1.05), (s * 3.5, 0.5 + up * 1.1, -0.85)], 0.05, "plaster", GLOW, 5)
    elif name == "plasma_fighter":                                  # geschwungene Schwingen
        m.wing((0.4, 0.55, -1.2, 1.9), (2.0, 1.05, -0.2, 1.7), 0.17, "steel", t)
        m.wing((2.0, 1.05, -0.2, 1.7), (4.1, 0.55, 2.2, 2.7), 0.13, "steel", t, band=(0.4, 0.92))
        for s in (-1, 1):
            m.wing((0.2 * 1, 0.5, 2.3, 3.0), (1.2, 0.5, 3.4, 3.7), 0.09, "steel", (0.95, 0.72, 0.4)) if s > 0 else None
        m.fin(0, (0.85, 1.4, 2.9), (1.9, 2.7, 3.3), 0.1, "steel", t, (0.4, 0.92))
    else:                                                    # Ringfluegel
        ring = [(3.0 * cos(a * tau / 20), 0.55 + 1.05 * sin(a * tau / 20) * 0.55, 1.1 + 0.4 * abs(cos(a * tau / 20))) for a in range(21)]
        for i, (a, b) in enumerate(zip(ring, ring[1:])):
            mine = i in (0, 9, 10, 19)
            for way in (-1, 1):
                q = [(a[0], a[1], a[2] - 0.75), (b[0], b[1], b[2] - 0.75), (b[0], b[1], b[2] + 0.55), (a[0], a[1], a[2] + 0.55)]
                m.face(q, "cloth" if mine else "steel", t, outward=(way * (a[0] + b[0]), way * (a[1] + b[1] - 1.1), 0), player=mine)
        m.pipe([(p[0], p[1], p[2] - 0.76) for p in ring], 0.05, "plaster", GLOW, 4)
        m.wing((0.4, 0.55, -0.2, 1.6), (3.0, 0.55, 0.8, 1.7), 0.12, "steel", t)
        m.fin(0, (0.8, 1.2, 2.6), (1.7, 2.3, 3.0), 0.1, "steel", t, (0.4, 0.92))
    for s in (-1, 1):
        jet(m, s * 0.42, 0.45, 1.2, 3.2, 0.3, mix(t, SLATE, 0.4), "core")
        m.slab([(s * 0.62 - 0.2, -0.9), (s * 0.62 + 0.2, -0.9), (s * 0.62 + 0.2, 1.4), (s * 0.62 - 0.2, 1.4)], [(s * 0.62 - 0.2, -1.2), (s * 0.62 + 0.2, -1.2), (s * 0.62 + 0.15, 1.4), (s * 0.62 - 0.15, 1.4)], "steel", t, 0.18, 0.62, ())
        m.picture((s * 0.62, 0.2, -0.92), kit.BACK, 0.34, 0.38, "grille", up=(0, 0.82, -0.57), tint=0.6)
        m.pipe([(s * 0.3, 0.7, -2.6), (s * 0.55, 0.62, -0.6), (s * 0.6, 0.62, 1.4)], 0.03, "plaster", GLOW, 4)
        m.face([(s * 0.14, 0.955, 0.0), (s * 0.4, 0.86, 0.0), (s * 0.4, 0.85, 1.2), (s * 0.14, 0.94, 1.2)], "cloth", player=True, outward=(s * 0.3, 1, 0))


def helicopter(m, name):
    olive, navy, grey = (0.42, 0.46, 0.32), (0.44, 0.52, 0.6), (0.5, 0.54, 0.48)
    if name == "transport":                                  # zwei Tragschrauben
        t = olive
        m.oval([(-3.6, 0.7, 0.35, 0.3), (-3.1, 0.85, 0.75, 0.62), (-2.2, 0.95, 0.85, 0.75), (2.4, 0.95, 0.85, 0.75), (3.4, 1.15, 0.6, 0.45)], "skin", t, 10)
        m.picture((0, 0.85, -3.42), kit.BACK, 1.15, 0.6, "canopy", up=(0, 0.75, 0.66))
        m.slab([(-0.4, -2.9), (0.4, -2.9), (0.4, -1.5), (-0.4, -1.5)], [(-0.3, -2.7), (0.3, -2.7), (0.3, -1.7), (-0.3, -1.7)], "skin", t, 1.6, 2.1, ())
        m.slab([(-0.45, 1.6), (0.45, 1.6), (0.45, 3.5), (-0.45, 3.5)], [(-0.25, 2.5), (0.25, 2.5), (0.25, 3.5), (-0.25, 3.5)], "skin", t, 1.5, 2.9, ())
        for s, right in ((-1, WEST), (1, EAST)):
            for i in range(5):
                m.picture((s * 0.87, 1.0, -1.6 + i * 0.75), right, 0.34, 0.3, "holes", crop=(0, 0.25, 0.5, 0.75), tint=t)
            m.face([(s * 0.875, 0.55, -0.4), (s * 0.875, 0.55, 1.4), (s * 0.875, 0.88, 1.4), (s * 0.875, 0.88, -0.4)], "cloth", player=True, outward=(s, 0, 0))
            m.pipe([(s * 0.8, 0.4, -1.8), (s * 0.95, 0.38, 0), (s * 0.8, 0.45, 2.2)], [0.1, 0.3, 0.1], "skin", t, 7)
            m.pipe([(s * 0.55, 2.0, 2.0), (s * 0.55, 2.0, 3.1)], 0.22, "plaster", IRON, 8)
            for z in (-2.0, 1.9):
                m.tyre(s * 0.8, 0.0, z, 0.22, 0.16, sides=10)
                m.pipe([(s * 0.7, 0.4, z), (s * 0.8, 0.0, z)], 0.05, "plaster", IRON, 4)
        m.rotor("01", 0, 2.25, -2.2, 3.0, 3, 300, "ccw", width=0.24)
        m.rotor("02", 0, 3.05, 3.0, 3.0, 3, 300, "cw", width=0.24)
    elif name in ("gunship", "at"):
        t = olive if name == "gunship" else (0.66, 0.6, 0.42)
        cell = "steel" if name == "gunship" else "camo"
        m.oval([(-3.4, 0.6, 0.16, 0.16), (-2.8, 0.7, 0.36, 0.42), (-1.2, 0.95, 0.42, 0.6), (0.6, 1.0, 0.45, 0.62), (1.5, 1.05, 0.26, 0.34), (4.2, 1.3, 0.1, 0.16)], cell, t, 8)
        for z, y in ((-2.75, 0.98), (-1.6, 1.35)):
            m.glass(z, z + 1.15, y, 0.27, 0.42, 1.0, 2, mix(t, IRON, 0.3))
        m.node("Turret", (0, 0.35, -2.4))
        m.lathe(0, 0.15, -2.4, [(0.1, 0), (0.18, 0.12), (0.18, 0.3)], "plaster", IRON, 8, 1)
        m.pipe([(0, 0.27, -2.4), (0, 0.25, -3.4)], 0.05, "plaster", BLACK, 6)
        m.use()
        for s in (-1, 1):
            m.pipe([(s * 0.5, 1.45, -0.6), (s * 0.55, 1.45, 0.9)], [0.27, 0.2], cell, t, 8)
            m.wing((0.35, 0.8, -0.8, 0.05), (1.6, 0.75, -0.7, 0.0), 0.1, cell, t) if s > 0 else None
            for x in ((0.95, 1.4) if name == "gunship" else (1.15,)):
                if name == "gunship":
                    m.pipe([(s * x, 0.52, -1.2), (s * x, 0.52, 0.2)], 0.17, "plaster", (0.36, 0.38, 0.3), 9)
                    disc(m, s * x, 0.52, -1.213, 0.15, "fan")
                else:
                    for a in (-0.18, 0.18):
                        for b in (0.45, 0.2):
                            m.pipe([(s * x + a, b, -1.3), (s * x + a, b, -1.15), (s * x + a, b, 0.2)], [0.03, 0.11, 0.11], "plaster", (0.75, 0.74, 0.66), 7)
            m.face([(s * 0.29, 1.0, 1.55), (s * 0.18, 1.12, 2.9), (s * 0.16, 1.32, 2.9), (s * 0.23, 1.28, 1.55)], "cloth", player=True, outward=(s, 0.2, 0))
            m.tyre(s * 0.75, 0.0, -1.5, 0.2, 0.13, sides=10)
            m.pipe([(s * 0.35, 0.6, -1.4), (s * 0.75, 0.0, -1.5)], 0.05, "plaster", IRON, 4)
        m.fin(0, (1.25, 3.5, 4.3), (2.4, 4.2, 4.75), 0.1, cell, t, (0.4, 0.92))
        m.wing((0.05, 1.3, 3.7, 4.3), (0.95, 1.3, 3.85, 4.3), 0.07, cell, t)
        m.pipe([(0, 1.5, -0.1), (0, 2.1, -0.1)], 0.12, "plaster", IRON, 7)
        if name == "at":
            m.lathe(0, 2.15, -0.1, [(0.14, 0), (0.26, 0.1), (0.24, 0.28), (0, 0.38)], "plaster", IRON, 9, 1)
        m.rotor("01", 0, 2.1, -0.1, 3.7, 4, 400)
        m.rotor("02", 0.18, 2.15, 4.35, 0.75, 4, 400, "cw", side=True, width=0.14)
    elif name == "seaking":
        t = navy
        m.oval([(-3.3, 0.75, 0.3, 0.3), (-2.8, 0.85, 0.7, 0.62), (-1.6, 0.95, 0.82, 0.78), (0.9, 0.95, 0.82, 0.76), (2.0, 1.25, 0.36, 0.4), (4.2, 1.6, 0.12, 0.17)], "skin", t, 12)
        m.picture((0, 0.95, -3.12), kit.BACK, 1.05, 0.55, "canopy", up=(0, 0.72, 0.69))
        for s, right in ((-1, WEST), (1, EAST)):
            m.pipe([(s * 0.35, 1.75, -1.9), (s * 0.35, 1.8, 0.0)], [0.26, 0.24], "skin", mix(t, IRON, 0.2), 8)
            disc(m, s * 0.35, 1.75, -1.913, 0.22, "fan")
            m.pipe([(s * 0.95, 0.35, -1.7), (s * 1.05, 0.33, -1.0), (s * 0.95, 0.38, 0.2)], [0.1, 0.28, 0.1], "skin", t, 8)
            for i in range(4):
                m.picture((s * 0.83, 1.0, -1.7 + i * 0.7), right, 0.32, 0.3, "holes", crop=(0, 0.25, 0.5, 0.75), tint=t)
            m.pipe([(s * 0.6, 0.16, 0.0), (s * 0.6, 0.16, 1.1)], [0.11, 0.09], "plaster", (0.85, 0.45, 0.25), 7)
            m.face([(s * 0.37, 1.2, 2.0), (s * 0.2, 1.42, 3.4), (s * 0.18, 1.62, 3.4), (s * 0.3, 1.5, 2.0)], "cloth", player=True, outward=(s, 0.2, 0))
        m.lathe(0, 1.85, 0.5, [(0.4, 0), (0.4, 0.3), (0, 0.5)], "plaster", (0.85, 0.87, 0.88), 10, 1)
        m.fin(0, (1.55, 3.6, 4.3), (2.6, 4.2, 4.7), 0.1, "skin", t, (0.4, 0.92))
        m.wing((0.05, 2.1, 4.0, 4.5), (0.9, 2.1, 4.1, 4.5), 0.07, "skin", t)
        m.pipe([(0, 1.7, -0.6), (0, 2.25, -0.6)], 0.13, "plaster", IRON, 7)
        m.rotor("01", 0, 2.25, -0.6, 3.7, 5, 400)
        m.rotor("02", 0.2, 2.3, 4.35, 0.75, 4, 400, "cw", side=True, width=0.14)


def ducted(m, name):
    """Schwebeflieger der Zukunft mit Mantelschrauben."""
    t = {"heavy_transport_helicopter": (0.78, 0.8, 0.84), "reaper": (0.4, 0.42, 0.5), "spectre": (0.68, 0.56, 0.42), "seaking2": (0.42, 0.62, 0.72)}[name]
    big = name == "heavy_transport_helicopter"
    if big:
        m.oval([(-3.8, 0.7, 0.2, 0.2), (-3.1, 0.85, 0.8, 0.6), (-1.8, 0.95, 1.0, 0.8), (2.4, 0.95, 1.0, 0.8), (3.6, 1.1, 0.5, 0.35)], "steel", t, 8)
        m.picture((0, 1.0, -3.33), kit.BACK, 1.2, 0.65, "canopy", up=(0, 0.62, 0.78))
        pods = ((1.95, -1.9), (1.95, 1.9))
        r, y = 0.95, 1.1
    else:
        m.oval([(-3.5, 0.6, 0.08, 0.08), (-2.7, 0.7, 0.4, 0.38), (-1.2, 0.85, 0.52, 0.55), (0.8, 0.85, 0.5, 0.5), (3.4, 1.0, 0.14, 0.16)], "steel", t, 8)
        m.glass(-2.7, -0.9, 1.05, 0.33, 0.42, 1.0, 1, mix(t, IRON, 0.4))
        pods = ((1.9, -0.3),) if name != "seaking2" else ((1.7, -1.3), (1.7, 1.2))
        r, y = (1.15 if len(pods) == 1 else 0.85), 0.95
    n = 0
    for px, pz in pods:
        for s in (-1, 1):
            n += 1
            m.lathe(s * px, y - 0.16, pz, [(r * 1.02, 0), (r * 1.12, 0.14), (r * 1.05, 0.34)], "steel", t, 16, 3)
            m.lathe(s * px, y + 0.18, pz, [(r * 1.06, 0), (r * 0.99, 0.02)], "plaster", GLOW, 16, 3)
            ring = lambda a, h: (s * px + r * cos(a), h, pz + r * sin(a))
            for i in range(16):
                a, b = i * tau / 16, (i + 1) * tau / 16
                m.face([ring(a, y - 0.16), ring(b, y - 0.16), ring(b, y + 0.2), ring(a, y + 0.2)], "plaster", SLATE, outward=(-cos((a + b) / 2), 0, -sin((a + b) / 2)))
            m.beam((s * 0.4, y, pz), (s * (px - r), y, pz), 0.24, t, "steel")
            m.pipe([(s * px - r, y - 0.1, pz), (s * px + r, y - 0.1, pz)], 0.04, "plaster", SLATE, 4)
            m.rotor("%02d" % n, s * px, y + 0.06, pz, r * 0.93, 5, 500, "ccw" if s > 0 else "cw", mix(t, IRON, 0.6), 0.2)
    for s in (-1, 1):
        w = 1.005 if big else 0.52
        m.face([(s * w, 0.8, -0.9), (s * w, 0.8, 0.7), (s * w, 1.08, 0.7), (s * w, 1.08, -0.9)], "cloth", player=True, outward=(s, 0, 0))
        if name == "reaper":
            m.pipe([(s * 0.45, 0.35, -1.4), (s * 0.45, 0.35, -2.9)], [0.12, 0.08], "plaster", IRON, 7)
            m.pipe([(s * 0.45, 0.35, -2.88), (s * 0.45, 0.35, -2.95)], 0.06, "plaster", GLOW, 6)
        elif name == "spectre":
            m.box(s * 0.72, 0.1, -1.0, 0.42, 0.42, 1.4, "steel", mix(t, IRON, 0.3), skip=())
            m.picture((s * 0.72, 0.12, -1.713), kit.BACK, 0.38, 0.38, "cells")
        elif name == "seaking2":
            m.pipe([(s * 0.4, 0.3, -0.9), (s * 0.4, 0.3, -0.6), (s * 0.4, 0.3, 0.8)], [0.03, 0.14, 0.1], "plaster", (0.9, 0.5, 0.25), 8)
        if not big:
            m.fin(s * 0.12, (1.05, 2.4, 3.4), (2.0, 3.1, 3.8), 0.08, "steel", t, (0.4, 0.92), s * 0.45)
    if big:
        m.fin(0, (1.6, 1.9, 3.4), (2.8, 2.9, 3.8), 0.12, "steel", t, (0.4, 0.92))
        m.picture((0, 0.6, 3.52), kit.FRONT, 0.8, 0.5, "grille", up=(0, 0.95, 0.2))


DESIGNS = {"fokker_dr_1": lambda m: biplane(m, "fokker"), "sopwith": lambda m: biplane(m, "sopwith"), "gotha": lambda m: bomber(m, "gotha"),
           "me_109": lambda m: fighter(m, "me109"), "spitfire": lambda m: fighter(m, "spitfire"), "p_51": lambda m: fighter(m, "p51"), "typhoon": lambda m: fighter(m, "typhoon"), "corsair": lambda m: fighter(m, "corsair"),
           "me_262": me262, "he_111": lambda m: bomber(m, "he111"), "b_17": lambda m: bomber(m, "b17"), "b_29": lambda m: bomber(m, "b29"),
           "f_117": f117, "f_15": lambda m: swept_jet(m, "f15"), "f_14": lambda m: swept_jet(m, "f14"), "a_10": lambda m: swept_jet(m, "a10"), "b_2": lambda m: b2(m, "b2"), "b_52": b52,
           "helicopter_transport": lambda m: helicopter(m, "transport"), "helicopter_gunship": lambda m: helicopter(m, "gunship"), "helicopter_at": lambda m: helicopter(m, "at"), "sea_king": lambda m: helicopter(m, "seaking"),
           "stealth_bomber": lambda m: b2(m, "stealth_bomber"), "heavy_atomic_bomber": lambda m: b2(m, "heavy_atomic_bomber"), **{n: (lambda m, n=n: future(m, n)) for n in ("multirole_fighter", "supersonic_fighter", "carrier_fighter", "plasma_fighter", "space_fighter")},
           "heavy_transport_helicopter": lambda m: ducted(m, "heavy_transport_helicopter"), "battle_helicopter": lambda m: ducted(m, "reaper"), "tank_hunter_helicopter": lambda m: ducted(m, "spectre"), "submarine_hunter_helicopter": lambda m: ducted(m, "seaking2")}
