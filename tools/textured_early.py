"""Gebaeude der Epochen 1 bis 5 fuer alle fuenf Bauregionen, angelehnt an Funde und Nachbauten der jeweiligen Zeit.

Epoche 1  Mammutknochenhuetten (Meschyritsch), Fellzelte, Rundhuetten aus Stein und Reisig (Natufien), Reisighuetten
Epoche 2  Langhaeuser der Bandkeramik, Lehmhaeuser wie in Catalhoeyuek, Grubenhaeuser (Banpo), Rindenhuetten
Epoche 3  Langhaeuser mit Palisade, Lehmziegelhaeuser (Baktrien), Grubenhaeuser mit Lehmwand (Longshan), Erdhuetten
Epoche 4  Rundhaeuser und Hallen der Bronzezeit, minoischer Palastbau, Lehmburgen, Shang-Hallen auf Stampflehm, Pueblos
Epoche 5  Hallen der Voelkerwanderung, spaetantike Ziegelbauten, Jurten, Tang-Hallen, Langhaeuser der Irokesen
Alles selbst entworfen. Der Eingang liegt bei +Z, also zum Spieler. Aufruf ueber tools/textured_buildings.py."""
from math import atan2, cos, hypot, pi, sin, tau

from textured_buildings import BACK, FRONT, dummy, mul
from textured_kits import (GREEN, big_target, boat, bow_rack, cart, catapult, disc, fence, haystack, herbs, horse, sacks, stall, stones, trough, wheel, well)
from textured_regions import (CLAY, GREY, OCHRE, RED, SAND, SIDE, arcade, cypress, lantern, mud_tower, mud_wall, palisade, pine, plum_tree,
                              pole_banner, pot, timber, walls, wood_pile, yurt)

EUROPE, MED, STEPPE, EAST, WEST = "europe", "mediterranean", "central_asia", "east_asia", "north_america"
EARTH, GRASS, WATTLE = (0.62, 0.47, 0.31), (0.42, 0.44, 0.24), (0.8, 0.64, 0.42)
STRAW, OLD, REED = (0.86, 0.8, 0.7), (0.6, 0.53, 0.44), (0.7, 0.68, 0.5)
HIDES = ((0.62, 0.45, 0.3), (0.52, 0.37, 0.25), (0.7, 0.53, 0.37))
BARK, IVORY, ADOBE, LIME = (0.6, 0.5, 0.42), (0.95, 0.9, 0.76), (0.86, 0.58, 0.38), (0.97, 0.87, 0.68)
RAMMED, OXIDE = (0.82, 0.66, 0.44), (0.62, 0.16, 0.1)


# --- Kleinteile ---
def steps(m, x, y, z, w, count, tint=1.0, cell="ashlar", rise=0.1):
    """Treppe vom Boden y aufwaerts; z: Lage der obersten Stufe, die Treppe laeuft nach vorn aus."""
    for i in range(count):
        m.box(x, y, z + 0.11 * i, w, rise * (count - i), 0.12, cell, tint, skip=(0,))


def rock(m, x, y, z, r, h, tint=(0.62, 0.58, 0.52)):
    """Unregelmaessiger Felsblock."""
    n = 11
    rows = []
    for k, (q, t) in enumerate(((1.0, 0.0), (0.97, 0.3), (0.8, 0.62), (0.45, 0.88))):
        rows.append([(x + r * q * (0.9 + 0.2 * ((i * 7 + k * 5) % 6) / 5) * cos(i * tau / n + 0.16 * (k % 2)), y + h * (t + (0.1 * ((i * 5 + k * 3) % 4) / 3 if k else 0)),
                      z + r * q * (0.9 + 0.2 * ((i * 3 + k * 7) % 6) / 5) * sin(i * tau / n + 0.16 * (k % 2))) for i in range(n)])
    top = (x - 0.1 * r, y + h * 1.04, z - 0.1 * r)
    for k, (a, b) in enumerate(zip(rows, rows[1:] + [None])):
        for i in range(n):
            j, c = (i + 1) % n, (i + 0.5) * tau / n
            shade = mul(tint, 0.86 + 0.07 * ((i * 5 + k * 3) % 5))
            if b is None:
                m.face([a[i], a[j], top], "plaster", shade, outward=(cos(c) * 0.3, 1, sin(c) * 0.3))
            else:
                m.face([a[i], a[j], b[j]], "plaster", shade, outward=(cos(c), 0.3, sin(c)))
                m.face([a[i], b[j], b[i]], "plaster", mul(shade, 1.06), outward=(cos(c), 0.3, sin(c)))


def yard(m, w, d, tint=EARTH):
    """Gestampfter Hof."""
    m.box(0, 0, 0, w, 0.07, d, "plaster", tint, taper=0.06)


def fire(m, x, z, y=0.05):
    for i in range(8):
        a = i * tau / 8
        m.lathe(x + 0.2 * cos(a), y, z + 0.2 * sin(a), [(0.05, 0), (0.06, 0.05), (0, 0.09)], "rubble", 0.9, 6, 1)
    for i in range(4):
        a = i * tau / 4 + 0.4
        m.beam((x + 0.15 * cos(a), y + 0.02, z + 0.15 * sin(a)), (x, y + 0.22, z), 0.05, 0.6)
    m.lathe(x, y, z, [(0.09, 0), (0.1, 0.09), (0.03, 0.24), (0, 0.32)], "plaster", (1.0, 0.45, 0.06), 7, 1)


def shield(m, x, y, z, r=0.17):
    """Rundschild in Spielerfarbe mit Buckel."""
    ring = [(x + r * cos(-a * tau / 12), y + r * sin(-a * tau / 12), z) for a in range(12)]
    m.face([(p[0], p[1], z - 0.015) for p in ring], "beam", 0.8, outward=(0, 0, -1))
    m.face([(x + (p[0] - x) * 1.12, y + (p[1] - y) * 1.12, z) for p in ring], "beam", 0.9, outward=(0, 0, 1))
    m.face([(p[0], p[1], z + 0.012) for p in ring], "cloth", player=True, outward=(0, 0, 1))
    m.gold(x, y - 0.045, z + 0.03, 0.05, 0.09)


def spears(m, x, z, count=6, metal=True):
    """Staender mit Speeren, davor lehnen Schilde."""
    long = 0.15 * count
    for a in (0, long):
        m.beam((x + a, 0.05, z), (x + a, 0.55, z), 0.06)
    m.beam((x - 0.05, 0.47, z), (x + long + 0.05, 0.47, z), 0.05)
    for i in range(count):
        p = x + 0.075 + 0.15 * i
        m.beam((p, 0.06, z + 0.13), (p, 1.02, z - 0.07), 0.028, 1.4)
        m.lathe(p, 1.0, z - 0.07, [(0.035, 0), (0.03, 0.05), (0, 0.16)], "metal" if metal else "rubble", 0.85, 5, 1)
    for i in range(count // 2):
        shield(m, x + 0.18 + 0.32 * i, 0.24, z + 0.2)


def ground(m, r, tint=EARTH):
    """Festgetretener runder Platz."""
    m.round(0, 0, 0, r, 0.05, r * 0.97, "plaster", 22, tint)


def skins(m, x, y, z, profile, sides=9, tints=HIDES, cell="plaster"):
    """Huelle aus zusammengenaehten Bahnen."""
    for i in range(sides):
        a, b = i * tau / sides, (i + 1) * tau / sides
        for k, ((r1, h1), (r2, h2)) in enumerate(zip(profile, profile[1:])):
            quad = [(x + q * cos(t), y + h, z + q * sin(t)) for q, h, t in ((r1, h1, a), (r1, h1, b), (r2, h2, b), (r2, h2, a))]
            c = (a + b) / 2
            m.face(quad if r2 > 0.01 else quad[:3], cell, tints[(i * 2 + k) % len(tints)], outward=(cos(c), 0.4, sin(c)))


def tusk(m, x, z, angle, size=0.7, y=0.03, lean=0.45):
    """Gebogener Stosszahn; angle: Richtung, in die er sich neigt."""
    pts = [(lean * size * (1 - cos(t * pi * 0.62)), size * sin(t * pi * 0.62)) for t in (0, 0.25, 0.5, 0.75, 1)]
    at = [(x + a * cos(angle), y + h, z + a * sin(angle)) for a, h in pts]
    for i, (p, q) in enumerate(zip(at, at[1:])):
        m.beam(p, q, size * (0.12 - 0.022 * i), IVORY, "plaster")


def curtain(m, x, y, z, w, h):
    """Dunkler Eingang mit zur Seite gezogenem Fell in Spielerfarbe."""
    m.picture((x, y, z), FRONT, w, h, "dark")
    for s in (-1, 1):
        m.beam((x + s * w * 0.54, y, z + 0.01), (x + s * w * 0.54, y + h, z + 0.01), 0.06, 0.95)
    m.beam((x - w * 0.62, y + h, z + 0.02), (x + w * 0.62, y + h, z + 0.02), 0.07, 0.95)
    m.face([(x - w * 0.5, y + 0.03, z + 0.04), (x - w * 0.16, y + 0.05, z + 0.04), (x + w * 0.02, y + h, z + 0.04), (x - w * 0.5, y + h, z + 0.04)], "cloth", player=True, outward=(0, 0, 1))


def porch(m, x, z0, z1, w=0.62, h=0.72, rise=0.34, cell="thatch", tint=OLD, y=0.05, posts=True):
    """Vorspringender Eingang mit kleinem Dach, damit die Tuer von oben zu sehen ist."""
    for s in (-1, 1):
        for up in (1, -1):
            m.face([(x, y + h + rise, z0), (x, y + h + rise, z1 + 0.1), (x + s * w * 0.72, y + h - 0.06, z1 + 0.1), (x + s * w * 0.72, y + h - 0.06, z0)], cell, tint if up > 0 else 0.4, outward=(s * up, up, 0))
        m.beam((x, y + h + rise + 0.02, z1 + 0.1), (x + s * w * 0.74, y + h - 0.08, z1 + 0.1), 0.07, 1.0)
        m.face([(x + s * w * 0.5, y, z0), (x + s * w * 0.5, y, z1), (x + s * w * 0.5, y + h, z1), (x + s * w * 0.5, y + h, z0)], "planks", 0.8, outward=(s, 0, 0))
    m.face([(x - w * 0.5, y + h, z1 - 0.02), (x + w * 0.5, y + h, z1 - 0.02), (x, y + h + rise * 0.9, z1 - 0.02)], "planks", 0.8, outward=(0, 0, 1))
    curtain(m, x, y, z1, w * 0.8, h * 0.94)


def ridge_roof(m, x, y, z, w, d, h, eave=0.24, cell="thatch", tint=OLD, along="x", hipped=0.0, wall="planks", wall_tint=0.9, stripe=False, thick=0.11):
    """Dickes Dach aus Stroh, Schilf oder Rinde. hipped: Anteil der schraegen Enden (0 = Giebel)."""
    long, wide = (w, d) if along == "x" else (d, w)
    a, b = long / 2 + eave, wide / 2 + eave
    low, r = y - h * eave / (wide / 2) * 0.75, a - hipped * b
    p = (lambda u, v, q: (x + u, q, z + v)) if along == "x" else (lambda u, v, q: (x + v, q, z + u))
    top = y + h
    for s in (-1, 1):
        way = (0, 1, s) if along == "x" else (s, 1, 0)
        end = (s, 1, 0) if along == "x" else (0, 1, s)
        cuts = [(-1, -0.12, False), (-0.12, 0.12, stripe), (0.12, 1, False)] if stripe else [(-1, 1, False)]
        for f, g, mine in cuts:
            m.face([p(a * f, s * b, low), p(a * g, s * b, low), p(r * g, 0, top), p(r * f, 0, top)], "cloth" if mine else cell, 1.0 if mine else tint, outward=way, player=mine)
        m.face([p(-a, s * b, low), p(a, s * b, low), p(a, s * b * 0.97, low - thick), p(-a, s * b * 0.97, low - thick)], cell, mul(tint, 0.75), outward=(way[0], 0, way[2]))
        m.face([p(-a, s * b * 0.97, low - thick), p(a, s * b * 0.97, low - thick), p(r, 0, top - thick), p(-r, 0, top - thick)], "beam", 0.45, outward=(0, -1, 0))
        if hipped:
            m.face([p(s * a, -b, low), p(s * a, b, low), p(s * r, 0, top)], cell, mul(tint, 0.95), outward=end)
            m.face([p(s * a, -b, low), p(s * a, b, low), p(s * a * 0.98, b, low - thick), p(s * a * 0.98, -b, low - thick)], cell, mul(tint, 0.75), outward=(end[0], 0, end[2]))
        else:
            m.face([p(s * long / 2, -wide / 2, y), p(s * long / 2, wide / 2, y), p(s * long / 2, 0, top - 0.04)], wall, wall_tint, outward=(end[0], 0, end[2]))
            for q in (-1, 1):
                m.beam(p(s * a, 0, top), p(s * a, q * b, low - 0.03), 0.09, 0.95)
    if thick > 0.05:                                         # First mit Reitern aus Stangen
        m.beam(p(-r, 0, top + 0.03), p(r, 0, top + 0.03), 0.11, mul(tint, 0.8), cell)
        n = max(2, round(2 * r / 0.5))
        for i in range(n):
            u = -r + 2 * r * (i + 0.5) / n
            for q in (-1, 1):
                m.beam(p(u, -q * 0.05, top + 0.1), p(u, q * 0.17, top - 0.12), 0.04, 0.9)


def mark(m, x, z, e, h=1.5, y=0.05):
    """Zeichen des Spielers: frueh ein bemaltes Fell an der Stange, spaeter eine Fahne."""
    if e >= 4:
        m.flag(x, y, z, h * 1.1, 0.46, 0.3)
        return
    m.beam((x, y, z), (x + 0.04, y + h, z), 0.05, 1.05)
    m.beam((x - 0.2, y + h - 0.1, z + 0.02), (x + 0.26, y + h - 0.08, z + 0.02), 0.035)
    for side in (1, -1):
        m.face([(x - 0.16, y + h - 0.1, z + 0.04), (x + 0.22, y + h - 0.09, z + 0.04), (x + 0.17, y + h - 0.5, z + 0.06), (x + 0.04, y + h - 0.66, z + 0.06), (x - 0.11, y + h - 0.52, z + 0.06)], "cloth", player=True, outward=(0, 0, side))
    for i in (-1, 1):
        m.lathe(x + 0.03 + i * 0.22, y + h - 0.3, z + 0.03, [(0, 0), (0.035, 0.06), (0.012, 0.2)], "plaster", IVORY, 5, 1)


def hide_rack(m, x, z, tint=0):
    """Gespanntes Fell zum Trocknen."""
    for s in (-1, 1):
        m.beam((x + s * 0.3, 0.05, z), (x + s * 0.3, 0.8, z - 0.05), 0.05)
    for h in (0.14, 0.76):
        m.beam((x - 0.34, h, z), (x + 0.34, h, z), 0.04)
    shape = [(-0.2, 0.2), (0.2, 0.2), (0.16, 0.36), (0.25, 0.6), (0.12, 0.68), (0, 0.72), (-0.12, 0.68), (-0.25, 0.6), (-0.16, 0.36)]
    for s in (-1, 1):
        m.face([(x + a, b, z + s * 0.012) for a, b in shape], "plaster", HIDES[tint % 3], outward=(0, 0, s))


def fish_rack(m, x, z, count=6, y=0.05):
    for s in (-1, 1):
        for b in (-0.1, 0.1):
            m.beam((x + s * 0.45, y, z + b), (x + s * 0.45, y + 0.64, z - b * 0.3), 0.04)
    m.beam((x - 0.5, y + 0.58, z), (x + 0.5, y + 0.58, z), 0.035)
    for i in range(count):
        a = x - 0.38 + 0.76 * i / (count - 1)
        m.lathe(a, y + 0.3, z, [(0, 0), (0.045, 0.08), (0.03, 0.2), (0.012, 0.26)], "plaster", (0.72, 0.55, 0.42), 5, 1)


def bones(m, x, z):
    for i in range(3):
        a = i * 1.1
        m.beam((x - 0.2 * cos(a), 0.08 + 0.05 * i, z - 0.2 * sin(a)), (x + 0.2 * cos(a), 0.08 + 0.05 * i, z + 0.2 * sin(a)), 0.05, IVORY, "plaster")
    tusk(m, x + 0.25, z, 2.6, 0.45)


def quern(m, x, z):
    m.lathe(x, 0.05, z, [(0.16, 0), (0.17, 0.09), (0.1, 0.11)], "rubble", 1.0, 9, 1, )
    m.lathe(x, 0.13, z, [(0.09, 0), (0.09, 0.06), (0, 0.08)], "rubble", 0.8, 8, 1)


def dugout(m, x, z, y=-0.2, angle=0.0, s=1.0, tint=0.95):
    """Einbaum."""
    m.place(x, y, z, angle)
    rows = [(-0.85, 0.0), (-0.65, 0.12), (0, 0.16), (0.65, 0.12), (0.85, 0.0)]
    for (a, w), (b, v) in zip(rows, rows[1:]):
        for q in (-1, 1):
            m.face([(a * s, 0.24 * s, q * w * s), (b * s, 0.24 * s, q * v * s), (b * s * 0.85, 0, q * v * 0.5 * s), (a * s * 0.85, 0, q * w * 0.5 * s)], "beam", tint, outward=(0, -0.2, q))
            m.beam((a * s, 0.24 * s, q * w * s), (b * s, 0.24 * s, q * v * s), 0.035, tint)
        m.face([(a * s, 0.12 * s, -w * s), (b * s, 0.12 * s, -v * s), (b * s, 0.12 * s, v * s), (a * s, 0.12 * s, w * s)], "beam", 0.5, outward=(0, 1, 0))
    m.place()


def ladder(m, x, y0, z0, y1, z1):
    for s in (-1, 1):
        m.beam((x + s * 0.12, y0, z0), (x + s * 0.12, y1 + 0.2, z1), 0.045, 1.1)
    n = max(3, round((y1 - y0) / 0.2))
    for i in range(n):
        t = (i + 0.7) / n
        m.beam((x - 0.13, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), (x + 0.13, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), 0.035, 1.1)


# --- Wohnbauten ---
def tipi(m, x, z, r, h, band=True, y=0.04):
    """Fellzelt ueber Stangen."""
    at = lambda t: (r + (0.1 - r) * t, h * t)
    skins(m, x, y, z, [at(0), at(0.42)], 10)
    if band:
        m.lathe(x, y, z, [at(0.42), at(0.56)], "cloth", 1.0, 10, 6, player=True, turn=0.0)
        skins(m, x, y, z, [at(0.56), at(1)], 10)
    else:
        skins(m, x, y, z, [at(0.42), at(1)], 10)
    for i in range(7):
        a = i * tau / 7 + 0.3
        m.beam((x + 0.08 * cos(a), y + h * 0.95, z + 0.08 * sin(a)), (x - 0.17 * cos(a), y + h * 1.2, z - 0.17 * sin(a)), 0.035, 1.1)
    t0, t1 = 0.0, 0.44
    for (w, dark) in ((0.36, False), (0.27, True)):
        (r0, h0), (r1, h1) = at(t0), at(t1 if not dark else 0.38)
        k = 1.0 + (0.015 if not dark else 0.03)
        m.face([(x - w * r, y + h0, z + r0 * k), (x + w * r, y + h0, z + r0 * k), (x, y + h1, z + r1 * k + 0.02)], "beam" if dark else "plaster", 0.22 if dark else HIDES[2], outward=(0, 0.3, 1))
    for i in range(10):
        a = (i + 0.5) * tau / 10
        if abs(sin(a) - 1) > 0.08:
            m.lathe(x + r * 1.04 * cos(a), 0.03, z + r * 1.04 * sin(a), [(0.07, 0), (0.06, 0.07), (0, 0.1)], "rubble", 0.95, 5, 1)


def bone_hut(m, x, z, r, h, y=0.04):
    """Huette aus Mammutknochen mit Fellen, wie in Meschyritsch gefunden."""
    for i in range(16):                                      # Sockel aus Schaedeln und Kiefern
        a = i * tau / 16
        if sin(a) < 0.93:
            m.lathe(x + r * cos(a), y, z + r * sin(a), [(0.13, 0), (0.15, 0.13), (0.09, 0.27), (0, 0.3)], "plaster", mul(IVORY, 0.82 + 0.12 * (i % 3) / 2), 6, 1)
    skins(m, x, y, z, [(r * 0.97, 0.12), (r * 0.86, h * 0.5), (r * 0.55, h * 0.84), (r * 0.16, h)], 11)
    m.lathe(x, y + h - 0.02, z, [(r * 0.17, 0), (r * 0.13, 0.05), (0, 0.02)], "beam", 0.3, 8, 1)
    for i in range(7):                                       # Stosszaehne halten die Felle
        a = i * tau / 7 + pi / 2 + tau / 14
        tusk(m, x + r * 0.98 * cos(a), z + r * 0.98 * sin(a), a + pi, h * 0.98, y + 0.1, 0.75)
    for s in (-1, 1):                                        # Tor aus zwei Stosszaehnen
        tusk(m, x + s * r * 0.36, z + r * 1.12, pi / 2 - s * pi / 2 + pi * 0 if s > 0 else 0.0, h * 0.72, y, 0.42) if s < 0 else tusk(m, x + r * 0.36, z + r * 1.12, pi, h * 0.72, y, 0.42)
    m.box(x, y, z + r * 0.86, r * 0.5, h * 0.56, r * 0.4, "plaster", HIDES[1])
    m.picture((x, y, z + r * 1.065), FRONT, r * 0.4, h * 0.48, "dark")
    m.face([(x - r * 0.25, y + h * 0.58, z + r * 1.09), (x + r * 0.25, y + h * 0.58, z + r * 1.09), (x + r * 0.3, y + h * 0.4, z + r * 1.13), (x, y + h * 0.33, z + r * 1.13), (x - r * 0.3, y + h * 0.4, z + r * 1.13)], "cloth", player=True, outward=(0, 0, 1))


def brush_hut(m, x, z, r, h, stone=False, y=0.04):
    """Huette aus gebogenen Aesten und Reisig, auf Wunsch mit Trockenmauer."""
    base = 0.0
    if stone:
        base = 0.34
        m.lathe(x, y, z, [(r * 1.04, 0), (r * 0.98, base)], "rubble", mul(SAND, 0.95), 14, 5)
    m.lathe(x, y + base, z, [(r * 1.08, -0.06), (r * 0.98, h * 0.3), (r * 0.68, h * 0.66), (r * 0.26, h * 0.92), (0, h)], "thatch", mul(OLD, 0.92), 12, 4)
    for i in range(6):
        a = i * tau / 6 + 0.26
        pts = [(1.09, 0.0), (1.0, h * 0.32), (0.7, h * 0.68), (0.2, h * 0.98)]
        for p, q in zip(pts, pts[1:]):
            m.beam((x + r * p[0] * cos(a), y + base + p[1], z + r * p[0] * sin(a)), (x + r * q[0] * cos(a), y + base + q[1], z + r * q[0] * sin(a)), 0.045, 0.95)
    m.box(x, y, z + r * 0.86, r * 0.62, (h + base) * 0.56, r * 0.46, "thatch", mul(OLD, 0.8))
    curtain(m, x, y, z + r * 1.1, r * 0.46, (h + base) * 0.48)


def pit_house(m, x, z, r, h, wall=0.0, y=0.04):
    """Grubenhaus: Strohdach bis fast zum Boden, spaeter auf niedriger Lehmwand."""
    m.lathe(x, 0.0, z, [(r * 1.2, 0), (r * 1.12, 0.1 + y)], "plaster", mul(EARTH, 0.9), 14, 3)
    if wall:
        m.lathe(x, y, z, [(r, 0), (r, wall)], "plaster", WATTLE, 14, 3)
    m.lathe(x, y + wall, z, [(r * 1.16, -0.08), (r * 1.18, 0.02), (r * 0.22, h * 0.86)], "thatch", OLD, 14, 5)
    m.lathe(x, y + wall + h * 0.84, z, [(r * 0.27, 0), (r * 0.2, 0.07), (0, 0.24)], "thatch", mul(OLD, 0.75), 10, 3)
    porch(m, x, z + r * 0.45, z + r * 1.22, min(0.66, r * 0.8), min(0.7, 0.45 + wall), 0.3, y=y)


def roundhouse(m, x, z, r, h, y=0.05):
    """Rundhaus der Bronzezeit: Flechtwand mit Lehm, grosses Kegeldach."""
    m.lathe(x, y, z, [(r, 0), (r, 0.6)], "plaster", WATTLE, 16, 4)
    for i in range(16):
        a = i * tau / 16
        m.beam((x + r * 1.01 * cos(a), y, z + r * 1.01 * sin(a)), (x + r * 1.01 * cos(a), y + 0.58, z + r * 1.01 * sin(a)), 0.06, 1.0)
    m.lathe(x, y + 0.6, z, [(r * 1.27, -0.24), (r * 1.29, -0.12), (r * 0.6, h * 0.5), (r * 0.1, h), (0, h + 0.03)], "thatch", STRAW, 18, 6)
    m.lathe(x, y + 0.6, z, [(r * 0.62, h * 0.5), (r * 0.52, h * 0.59)], "cloth", 1.0, 18, 8, player=True)
    porch(m, x, z + r * 0.6, z + r * 1.34, 0.7, 0.78, 0.36, tint=STRAW, y=y)


def longhouse(m, x, z, w, d, h, roof, tint=OLD, stripe=False, y=0.05, wall=WATTLE, hipped=0.55):
    """Langhaus aus Pfosten, Flechtwerk und Lehm mit tiefem Strohdach."""
    along = "x" if w >= d else "z"
    m.box(x, y, z, w, h, d, "plaster", wall)
    at = walls(x, z, w, d)
    for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
        n = max(2, round(long / 0.42))
        for i in range(n + 1):
            p = at(q, -long / 2 + long * i / n, y, 0.02)
            m.beam(p, (p[0], y + h, p[2]), 0.08, 1.0)
    ridge_roof(m, x, y + h, z, w, d, roof, 0.26, "thatch", tint, along, hipped, stripe=stripe)
    porch(m, x, z + d / 2 - 0.3, z + d / 2 + 0.36, 0.72, min(0.8, h + 0.12), 0.34, tint=tint, y=y)


def mud_house(m, x, z, w, d, h, tint, levels=1, stairs=True, y=0.05, stripe=False):
    """Lehmhaus mit Flachdach, vorstehenden Balken und Leiter aufs Dach."""
    m.box(x, y, z, w, h, d, "plaster", tint, taper=0.035, top="plaster")
    k = 0.09
    for s in (-1, 1):                                        # Brustwehr
        m.box(x, y + h - 0.01, z + s * (d / 2 - k), w * 0.965, 0.15, k * 1.6, "plaster", mul(tint, 1.04))
        m.box(x + s * (w / 2 - k), y + h - 0.01, z, k * 1.6, 0.15, d * 0.965, "plaster", mul(tint, 1.04))
    n = max(3, round(w / 0.36))
    for i in range(n):
        a = x - w / 2 + w * (i + 0.5) / n
        m.beam((a, y + h * 0.86, z + d / 2 - 0.1), (a, y + h * 0.86, z + d / 2 + 0.13), 0.07, 0.95)
    curtain(m, x + (0 if w < 1.5 or levels > 1 else -w * 0.12), y, z + d / 2 + 0.012, 0.42, min(0.72, h * 0.72))
    if w > 1.3:
        for s in (-1, 1):
            m.picture((x + s * w * 0.36, y + h * 0.48, z + d / 2 + 0.014), FRONT, 0.17, 0.2, "dark")
    if stairs:
        ladder(m, x + w * 0.3, y, z + d / 2 + 0.38, y + h + 0.15, z + d / 2 - 0.03)
    if stripe:                                               # Matte in Spielerfarbe auf dem Dach
        m.box(x - w * 0.2, y + h, z + d * 0.12, w * 0.32, 0.03, d * 0.4, "cloth", 1.0, player=True)
    if levels > 1:
        mud_house(m, x + w * 0.1, z - d * 0.16, w * 0.62, d * 0.56, h * 0.82, mul(tint, 1.03), levels - 1, False, y + h)
        ladder(m, x - w * 0.16, y + h, z + d * 0.36, y + h * 1.8 + 0.15, z + d * 0.14)


def wigwam(m, x, z, r, h, y=0.04):
    """Kuppel aus Rindenbahnen ueber gebogenen Staeben."""
    tints = (BARK, mul(BARK, 0.86), mul(BARK, 1.12))
    skins(m, x, y, z, [(r, 0), (r * 0.95, h * 0.42), (r * 0.72, h * 0.76), (r * 0.2, h)], 11, tints, "planks")
    m.lathe(x, y + h - 0.02, z, [(r * 0.2, 0), (0, 0.02)], "beam", 0.25, 8, 1)
    for t in (0.42, 0.76):
        q = {0.42: 0.965, 0.76: 0.735}[t] * r
        for i in range(11):
            a, b = i * tau / 11, (i + 1) * tau / 11
            m.beam((x + q * cos(a), y + h * t, z + q * sin(a)), (x + q * cos(b), y + h * t, z + q * sin(b)), 0.035, 0.9)
    m.box(x, y, z + r * 0.82, r * 0.66, h * 0.66, r * 0.42, "planks", BARK)
    curtain(m, x, y, z + r * 1.04, r * 0.48, h * 0.57)


def bark_house(m, x, z, w, d, h, stripe=True, y=0.05):
    """Langhaus der Irokesen: Tonnendach aus Ulmenrinde, Stangen aussen."""
    long, wide, along = (w, d, "x") if w >= d else (d, w, "z")
    p = (lambda u, v, q: (x + u, y + q, z + v)) if along == "x" else (lambda u, v, q: (x + v, y + q, z + u))
    arc = [(wide / 2, 0)] + [(wide / 2 * cos(t * pi / 6), h * 0.52 + h * 0.48 * sin(t * pi / 6)) for t in range(7)] + [(-wide / 2, 0)]
    n = max(3, round(long / 0.62))
    for k in range(n):
        u0, u1 = -long / 2 + long * k / n, -long / 2 + long * (k + 1) / n
        for i, ((v0, q0), (v1, q1)) in enumerate(zip(arc, arc[1:])):
            mine = stripe and k == n // 2 and 0 < i < len(arc) - 2
            v, q = (v0 + v1) / 2, (q0 + q1) / 2 - h * 0.5
            m.face([p(u0, v0, q0), p(u1, v0, q0), p(u1, v1, q1), p(u0, v1, q1)], "cloth" if mine else "planks", 1.0 if mine else mul(BARK, 0.88 + 0.2 * ((k * 3 + i) % 4) / 3), player=mine,
                   outward=(0, max(0, q), v) if along == "x" else (v, max(0, q), 0))
    for k in range(n + 1):
        u = -long / 2 + long * k / n
        for (v0, q0), (v1, q1) in zip(arc, arc[1:]):
            m.beam(p(u, v0 * 1.02, q0 * 1.01), p(u, v1 * 1.02, q1 * 1.01), 0.045, 1.05)
    for s in (-1, 1):
        m.face([p(s * long / 2, v, q) for v, q in arc], "planks", mul(BARK, 0.9), outward=(s, 0, 0) if along == "x" else (0, 0, s))
    for u in (-long * 0.25, long * 0.25):                    # Rauchloecher
        m.box(*p(u, 0, h - 0.02), 0.22, 0.05, 0.22, "beam", 0.3)
    if along == "x":
        porch(m, x, z + d / 2 - 0.2, z + d / 2 + 0.3, 0.72, min(0.8, h * 0.7), 0.26, "planks", BARK, y)
    else:
        curtain(m, x, y, z + d / 2 + 0.03, 0.5, min(0.8, h * 0.66))


def earth_lodge(m, x, z, r, h, y=0.03, band=True):
    """Erdhuette: Balkengeruest unter Grassoden, Eingang aus Staemmen."""
    m.lathe(x, y, z, [(r * 1.08, 0), (r * 0.94, h * 0.42), (r * 0.58, h * 0.82), (r * 0.2, h), (r * 0.14, h * 0.99)], "plaster", GRASS, 16, 5)
    m.lathe(x, y + h * 0.98, z, [(r * 0.16, 0), (0, 0.01)], "beam", 0.25, 8, 1)
    for i in range(4):
        a = i * tau / 4 + 0.5
        m.beam((x + r * 0.2 * cos(a), y + h * 0.95, z + r * 0.2 * sin(a)), (x - r * 0.02 * cos(a), y + h * 1.16, z - r * 0.02 * sin(a)), 0.05)
    if band:
        m.lathe(x, y + 0.012, z, [(r * 0.62, h * 0.79), (r * 0.5, h * 0.88)], "cloth", 1.0, 16, 8, player=True)
    porch(m, x, z + r * 0.6, z + r * 1.4, 0.66, 0.68, 0.22, "logs", 0.9, y + 0.02)


def horns(m, x, y, z, s=0.2):
    """Kulthoerner auf minoischen Dachkanten."""
    m.box(x, y, z, s * 1.3, s * 0.35, s * 0.5, "plaster", 1.0)
    for q in (-1, 1):
        m.lathe(x + q * s * 0.45, y + s * 0.3, z, [(s * 0.2, 0), (s * 0.14, s * 0.5), (0, s)], "plaster", 1.0, 6, 1)


def column(m, x, y, z, h, r=0.1):
    """Rote Saeule, die sich nach unten verjuengt."""
    m.lathe(x, y, z, [(r * 1.2, 0), (r * 1.2, 0.05)], "marble", 1.0, 10, 1)
    m.lathe(x, y + 0.05, z, [(r * 0.78, 0), (r, h - 0.19)], "plaster", OXIDE, 10, 1)
    m.lathe(x, y + h - 0.15, z, [(r * 1.0, 0), (r * 1.45, 0.05), (r * 1.3, 0.09)], "plaster", (0.12, 0.1, 0.12), 10, 1)
    m.box(x, y + h - 0.07, z, r * 3, 0.07, r * 3, "plaster", (0.12, 0.1, 0.12))


def palace(m, x, z, w, d, h, levels=1, y=0.05, stripe=False):
    """Bau wie in Knossos und Akrotiri: Quadersockel, heller Putz, rote Baender, Flachdach."""
    m.box(x, y, z, w, h * 0.34, d, "ashlar", SAND)
    m.box(x, y + h * 0.34, z, w * 0.985, h * 0.66, d * 0.985, "plaster", LIME, top="paving")
    for q in (0.34, 0.8):
        m.box(x, y + h * q, z, w + 0.02, 0.07, d + 0.02, "plaster", OXIDE, skip=())
    m.box(x, y + h, z, w + 0.1, 0.09, d + 0.1, "plaster", LIME, skip=(), top="plaster")
    front = z + d / 2
    n = max(2, round(w / 0.62))
    if w > 1.5:                                              # Saeulenvorhalle
        for i in range(n):
            a = x - w * 0.42 + w * 0.84 * i / (n - 1)
            column(m, a, y, front + 0.42, h * 0.92, 0.085)
        m.box(x, y + h * 0.92, front + 0.28, w * 0.98, 0.1, 0.62, "plaster", LIME, skip=())
        m.box(x, y, front + 0.28, w * 0.98, 0.04, 0.62, "paving", 1.0)
    curtain(m, x, y, front + 0.015, 0.46, h * 0.66)
    for s in (-1, 1):
        for a in ((0.3,) if w < 2.2 else (0.2, 0.36)):
            m.picture((x + s * w * a, y + h * 0.42, front + 0.02), FRONT, 0.24, 0.28, "dark")
    if levels > 1:
        palace(m, x, z - d * 0.12, w * 0.6, d * 0.6, h * 0.78, 1, y + h + 0.09)
        for s in (-1, 1):
            horns(m, x + s * w * 0.42, y + h + 0.09, z + d * 0.42)
    else:
        for i in range(max(2, round(w / 0.7))):
            horns(m, x - w * 0.4 + w * 0.8 * i / (max(2, round(w / 0.7)) - 1), y + h + 0.09, z + d * 0.44, 0.17)
    if stripe:
        for s in (-1, 1):
            m.banner(x + s * w * 0.44, y + h * 0.95, front + (0.6 if w > 1.5 else 0.03), 0.22, h * 0.6)


def shang_hall(m, x, z, w, d, h, tiers=1, terrace=0.3, y=0.05, stripe=False):
    """Halle auf Stampflehmterrasse mit Pfosten und Strohdach (Erlitou, Anyang)."""
    m.box(x, y, z, w + 0.7, terrace, d + 0.8, "plaster", RAMMED, taper=0.05)
    steps(m, x, y, z + d / 2 + 0.42, 0.7, 3, RAMMED, "plaster", terrace / 3)
    top = y + terrace
    m.box(x, top, z, w, h, d, "plaster", (0.9, 0.8, 0.62))
    n = max(2, round(w / 0.5))
    for i in range(n + 1):
        a = x - w / 2 + w * i / n
        for s in (-1, 1):
            m.beam((a, top, z + s * (d / 2 + 0.2)), (a, top + h * 0.95, z + s * (d / 2 + 0.2)), 0.09, (0.8, 0.42, 0.28))
    curtain(m, x, top, z + d / 2 + 0.015, 0.5, h * 0.8)
    rise = d * 0.5
    ridge_roof(m, x, top + h, z, w + 0.24, d + 0.4, rise, 0.16, "thatch", STRAW, "x", 0.8, stripe=stripe and tiers == 1)
    if tiers > 1:
        m.box(x, top + h + rise * 0.45, z, w * 0.6, rise * 0.75, d * 0.5, "plaster", (0.9, 0.8, 0.62))
        for i in range(5):
            m.beam((x - w * 0.3 + w * 0.15 * i, top + h + rise * 0.45, z + d * 0.26), (x - w * 0.3 + w * 0.15 * i, top + h + rise * 1.2, z + d * 0.26), 0.07, (0.8, 0.42, 0.28))
        ridge_roof(m, x, top + h + rise * 1.2, z, w * 0.62, d * 0.54, rise * 0.7, 0.2, "thatch", STRAW, "x", 0.8, stripe=stripe)


def tang_hall(m, x, z, w, d, h, y=0.05, tiers=1, stripe=False):
    """Tang-Halle: Steinsockel, rote Pfosten, weisser Putz, graues Ziegeldach."""
    m.box(x, y, z, w + 0.5, 0.2, d + 0.5, "ashlar", 0.85, taper=0.03)
    steps(m, x, y, z + d / 2 + 0.27, 0.7, 2, 0.95, "ashlar", 0.1)
    timber(m, x, y + 0.2, z, w, h, d, max(3, 2 * round(w / 1.2) + 1), parts="wpd" if w > 1.7 else "wd")
    m.swept_roof(x, y + 0.2 + h, z, w, d, d * 0.42, "glaze", GREY, 0.36, w * 0.45, 0.14, open_top=0.0 if tiers == 1 else 0.35)
    if tiers > 1:
        q = y + 0.2 + h + d * 0.42 * 0.5
        timber(m, x, q, z, w * 0.58, h * 0.6, d * 0.55, 3, parts="p")
        m.swept_roof(x, q + h * 0.6, z, w * 0.58, d * 0.55, d * 0.36, "glaze", GREY, 0.3, w * 0.25, 0.14)
    if stripe:
        for s in (-1, 1):
            m.banner(x + s * 0.5, y + 0.2 + h * 0.95, z + d / 2 + 0.04, 0.2, h * 0.7)


def norse_hall(m, x, z, w, d, h, roof, y=0.05, stripe=False):
    """Halle der Voelkerwanderungszeit: Bohlenwand, Strohdach, gekreuzte Giebelbretter."""
    along = "x" if w >= d else "z"
    m.box(x, y, z, w * 1.02, 0.16, d * 1.02, "rubble", 0.95)
    m.box(x, y, z, w, h, d, "planks", 0.92)
    at = walls(x, z, w, d)
    for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
        n = max(2, round(long / 0.55))
        for i in range(n + 1):
            p = at(q, -long / 2 + long * i / n, y, 0.03)
            m.beam(p, (p[0], y + h, p[2]), 0.09, 1.05)
    ridge_roof(m, x, y + h, z, w, d, roof, 0.2, "thatch", STRAW, along, stripe=stripe)
    long, wide = (w, d) if along == "x" else (d, w)
    for s in (-1, 1):
        for b in (-1, 1):
            e, v = s * (long / 2 + 0.22), 0.2 * b
            p, q = (e, y + h + roof - 0.12, v), (e, y + h + roof + 0.26, -v)
            m.beam(*[(x + c[0], c[1], z + c[2]) if along == "x" else (x + c[2], c[1], z + c[0]) for c in (p, q)], 0.07, 1.0)
    if along == "x":
        porch(m, x, z + d / 2 - 0.25, z + d / 2 + 0.36, 0.8, min(0.86, h), 0.4, "thatch", STRAW, y)
    else:
        curtain(m, x, y, z + d / 2 + 0.03, 0.5, min(0.85, h * 0.9))


def roman_house(m, x, z, w, d, h, y=0.05, stripe=False, colonnade=True):
    """Spaetantikes Haus aus Bruchstein, Ziegel und Putz."""
    m.box(x, y, z, w, h, d, "plaster", OCHRE)
    m.box(x, y, z, w * 1.02, 0.22, d * 1.02, "ashlar", SAND)
    if w >= d:
        m.gable(x, y + h, z, w, d, d * 0.32, "pantile", 0.14, wall="plaster", stripe=stripe, wall_tint=OCHRE)
    else:
        m.place(x, 0, z, -pi / 2)
        m.gable(0, y + h, 0, d, w, w * 0.32, "pantile", 0.14, wall="plaster", stripe=stripe, wall_tint=OCHRE)
        m.place()
    if colonnade and w > 1.8:
        arcade(m, x, y, z + d / 2 + 0.42, w * 0.94, h * 0.72, max(3, round(w / 0.55)), OCHRE, 0.36)
    m.picture((x, y, z + d / 2 + 0.015), FRONT, 0.46, h * 0.68, "plank_door")
    for s in (-1, 1):
        m.arched(x + s * w * 0.32, y + h * 0.5, z + d / 2 + 0.014, 0.22, 0.32)


STYLE = {EUROPE: ("bone", "long", "long", "round", "norse"), MED: ("natuf", "mud", "mud", "palace", "roman"), STEPPE: ("bone", "pit", "mud", "mud", "yurt"),
         EAST: ("brush", "pit", "clay", "shang", "tang"), WEST: ("tipi", "bark", "lodge", "mud", "iroquois")}
MUD = {MED: (0.95, 0.8, 0.58), STEPPE: CLAY, WEST: ADOBE}


def dwell(m, r, e, x, z, w, d, big=False, stripe=False, y=0.05):
    """Wohnbau der Region und Zeit auf etwa w mal d; big: Bau fuer Versammlung oder Anfuehrer."""
    kind, q = STYLE[r][e - 1], (w + d) / 4
    if kind == "bone":
        bone_hut(m, x, z, q * 0.92, q * 1.1) if big or r == STEPPE and w > 1.3 else tipi(m, x, z, q * 0.95, q * 1.75, stripe or big)
    elif kind == "tipi":
        tipi(m, x, z, q * 0.98, q * (1.7 if big else 2.0), True)
    elif kind == "natuf":
        brush_hut(m, x, z, q * 0.95, q * 0.95, True)
    elif kind == "brush":
        brush_hut(m, x, z, q * 0.95, q * 1.35)
    elif kind == "pit":
        pit_house(m, x, z, q * 0.86, q * 1.25)
    elif kind == "clay":
        longhouse(m, x, z, w * 0.9, d * 0.8, 0.52, d * 0.55, OLD, stripe) if big else pit_house(m, x, z, q * 0.86, q * 1.15, 0.34)
    elif kind == "long":
        longhouse(m, x, z, w * 0.92, d * 0.8, 0.5 if e == 2 else 0.6, min(w, d) * 0.66, OLD if e == 2 else mul(OLD, 1.15), stripe)
    elif kind == "round":
        longhouse(m, x, z, w * 0.92, d * 0.82, 0.72, min(w, d) * 0.62, STRAW, stripe, wall=0.95 and (0.72, 0.56, 0.36), hipped=0.7) if big else roundhouse(m, x, z, q * 0.8, q * 1.1)
    elif kind == "lodge":
        earth_lodge(m, x, z, q * 0.94, q * 0.9)
    elif kind == "bark":
        bark_house(m, x, z, w * 0.94, d * 0.86, min(w, d) * 0.72, stripe) if big else wigwam(m, x, z, q * 0.94, q * 0.98)
    elif kind == "iroquois":
        bark_house(m, x, z, w * 0.96, d * 0.86, min(1.5, min(w, d) * 0.86), stripe)
    elif kind == "mud":
        level = (3 if r == WEST else 2) if big and e >= 3 else 2 if big or (e >= 4 and w > 1.6) else 1
        mud_house(m, x, z, w * 0.94, d * 0.86, 0.74 if e < 4 else 0.8, MUD[r], level, stripe=stripe)
    elif kind == "palace":
        palace(m, x, z, w * 0.94, d * 0.76, 0.86, 2 if big else 1, stripe=stripe)
    elif kind == "shang":
        shang_hall(m, x, z, w * 0.78, d * 0.62, 0.72, 2 if big else 1, 0.4 if big else 0.22, stripe=stripe)
    elif kind == "yurt":
        yurt(m, x, z, q * 0.9, q * 0.66 if q > 0.8 else q * 0.75, 0.05)
    elif kind == "tang":
        tang_hall(m, x, z, w * 0.8, d * 0.66, 0.85 if big else 0.76, tiers=2 if big else 1, stripe=stripe)
    elif kind == "roman":
        roman_house(m, x, z, w * 0.92, d * 0.76, 1.15 if big else 0.95, stripe=stripe)
    else:
        norse_hall(m, x, z, w * 0.94, d * 0.82, 0.82 if big else 0.7, min(w, d) * 0.62, stripe=stripe)


def tree(m, r, x, z, s=1.0):
    if r == MED:
        cypress(m, x, z, 1.35 * s)
    elif r == EAST:
        plum_tree(m, x, z, s=0.95 * s, tint=(0.42, 0.55, 0.24))
    elif r == STEPPE:
        stones(m, x, z)
    else:
        pine(m, x, z, 1.35 * s)


# --- Befestigung ---
def rampart(m, r, e, x1, z1, x2, z2, h):
    """Gerades Stueck Umwehrung in der Bauweise der Region."""
    x, z, w, d = (x1 + x2) / 2, (z1 + z2) / 2, abs(x2 - x1), abs(z2 - z1)
    flat = w > d
    thick = 0.26 if e >= 3 else 0.2
    if e == 1 or r in (EUROPE, WEST) and not (r == WEST and e == 4) or r == EAST and e == 2:
        palisade(m, x1, z1, x2, z2, h)
        if r == EUROPE and e >= 4:                           # Wall aus Erde und Stein am Fuss
            m.box(x, 0.03, z, w + 0.36 if flat else 0.4, 0.3, 0.4 if flat else d + 0.36, "rubble", 0.9, taper=0.08)
    elif r == MED:
        cell, tint = ("ashlar", SAND) if e == 5 else ("rubble", mul(SAND, 1.05))
        m.box(x, 0.03, z, w + thick if flat else thick * 1.2, h, thick * 1.2 if flat else d + thick, cell, tint, taper=0.03, top="paving")
        if e == 5:
            m.battlements(x, 0.03 + h, z, w + thick if flat else thick * 1.2, thick * 1.2 if flat else d + thick, sides="NS" if flat else "EW", tint=SAND)
    elif r == EAST:
        m.box(x, 0.03, z, w + thick if flat else thick, h, thick if flat else d + thick, "plaster", RAMMED if e < 5 else (0.9, 0.86, 0.78), taper=0.03)
        for k in (0.3, 0.6):                                 # Schichten des Stampflehms
            m.box(x, 0.03 + h * k, z, (w + thick) if flat else thick + 0.012, 0.03, thick + 0.012 if flat else d + thick, "plaster", mul(RAMMED, 0.75), skip=())
        ridge_roof(m, x, 0.05 + h, z, w + thick if flat else thick, thick if flat else d + thick, 0.16, 0.1, "thatch" if e < 5 else "glaze", STRAW if e < 5 else GREY, "x" if flat else "z", thick=0.04)
    else:
        tint = ADOBE if r == WEST else CLAY
        mud_wall(m, x, z, w + thick if flat else thick, thick if flat else d + thick, h, 0.03, tint)


def watchtower(m, r, e, x, z, h):
    """Wachturm: Pfahlgeruest, Rundturm aus Bruchstein, Lehmturm oder Stampflehm mit Dach."""
    if r == STEPPE and e in (3, 4, 5):
        mud_tower(m, x, z, 0.42, h)
        mark(m, x, z, e, 0.95, 0.05 + h)
        return
    if r == MED and e >= 2 or r == WEST and e == 4:
        cell, tint = ("plaster", ADOBE) if r == WEST else ("ashlar", SAND) if e == 5 else ("rubble", mul(SAND, 1.05))
        m.lathe(x, 0.03, z, [(0.48, 0), (0.42, h)], cell, tint, 12, 3)
        m.round(x, h, z, 0.45, 0.08, 0.45, cell, 12, tint, skip=(), top="paving")
        m.lathe(x, h + 0.06, z, [(0.45, 0), (0.45, 0.22), (0.35, 0.22), (0.35, 0.0)], cell, tint, 12, 3)
        m.picture((x, h * 0.5, z + 0.465), FRONT, 0.16, 0.26, "dark")
        mark(m, x, z, e, 0.95, h + 0.05)
        return
    if r == EAST and e >= 3:
        m.box(x, 0.03, z, 0.9, h * 0.75, 0.9, "plaster", RAMMED, taper=0.08)
        for a in (-1, 1):
            for b in (-1, 1):
                m.beam((x + a * 0.34, h * 0.75, z + b * 0.34), (x + a * 0.34, h * 0.75 + 0.62, z + b * 0.34), 0.07, (0.8, 0.42, 0.28))
        for s in (-1, 1):
            m.box(x, h * 0.76, z + s * 0.36, 0.76, 0.2, 0.04, "planks", 0.95)
        ridge_roof(m, x, h * 0.75 + 0.62, z, 0.8, 0.8, 0.45, 0.16, "thatch" if e < 5 else "glaze", STRAW if e < 5 else GREY, "x", 0.8, thick=0.07)
        mark(m, x + 0.3, z - 0.25, e, 1.25, h * 0.76)
        return
    w = 0.38
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((x + a * w * 1.25, 0.03, z + b * w * 1.25), (x + a * w * 0.9, h, z + b * w * 0.9), 0.1, 1.1)
    for s in (-1, 1):
        m.beam((x - s * w * 1.15, 0.2, z + w * 1.14), (x + s * w * 0.95, h * 0.9, z + w * 0.96), 0.055, 1.0)
        m.beam((x + w * 1.14, 0.2, z - s * w * 1.15), (x + w * 0.96, h * 0.9, z + s * w * 0.95), 0.055, 1.0)
    m.box(x, h, z, 2.3 * w, 0.08, 2.3 * w, "logs", 1.0, skip=())
    for s in (-1, 1):
        for q in (0.16, 0.32):
            m.beam((x - w * 1.1, h + q, z + s * w * 1.08), (x + w * 1.1, h + q, z + s * w * 1.08), 0.05, 1.15)
            m.beam((x + s * w * 1.08, h + q, z - w * 1.1), (x + s * w * 1.08, h + q, z + w * 1.1), 0.05, 1.15)
    ladder(m, x, 0.04, z + w * 1.75, h, z + w * 1.12)
    if e >= 2:
        for a in (-1, 1):
            for b in (-1, 1):
                m.beam((x + a * w * 0.95, h, z + b * w * 0.95), (x + a * w * 0.95, h + 0.75, z + b * w * 0.95), 0.06, 1.1)
        cell, tint = ("planks", BARK) if r == WEST else ("thatch", OLD if e < 4 else STRAW)
        ridge_roof(m, x, h + 0.78, z, 2 * w, 2 * w, 0.42, 0.14, cell, tint, "x", 0.8, thick=0.07)
    if e >= 4:
        shield(m, x, h + 0.24, z + w * 1.08 + 0.05, 0.16)
    mark(m, x + w * 0.8, z - w * 0.8, e, 1.35, h + 0.06)


def camp_gate(m, r, e, z, h=1.35):
    """Toroeffnung im Wall mit Zeichen des Spielers."""
    if r == MED and e >= 3 or r == STEPPE and e >= 3 or r == WEST and e == 4:
        cell, tint = ("ashlar" if e == 5 else "rubble", SAND) if r == MED else ("plaster", MUD[r])
        for s in (-1, 1):
            m.box(s * 0.62, 0.03, z, 0.36, h, 0.44, cell, tint, taper=0.02)
        m.box(0, h - 0.02, z, 1.62, 0.2, 0.42, cell if r != MED else "ashlar", mul(tint, 1.05), skip=())
    else:
        for s in (-1, 1):
            m.beam((s * 0.58, 0.03, z), (s * 0.58, h + 0.2, z), 0.17, 1.05)
        m.beam((-0.8, h, z), (0.8, h, z), 0.15, 1.05)
        if e == 1:
            for s in (-1, 1):
                tusk(m, s * 0.95, z + 0.1, pi if s > 0 else 0.0, 1.1, 0.03, 0.4)
        elif e >= 3 or r == EAST:
            cell, tint = ("planks", BARK) if r == WEST else ("glaze", GREY) if r == EAST and e == 5 else ("thatch", OLD if e < 4 else STRAW)
            ridge_roof(m, 0, h + 0.14, z, 1.7, 0.4, 0.3, 0.14, cell, tint, "x", thick=0.07)
    for s in (-1, 1):
        m.banner(s * 0.6, h - 0.1, z + 0.23, 0.26, 0.7) if e >= 4 else mark(m, s * 0.95, z + 0.35, e, 1.35)


def enclosure(m, r, e, half, back, front, h, gap=0.72, towers=(1, 1)):
    rampart(m, r, e, -half, back, half, back, h)
    for s, up in zip((-1, 1), towers):
        rampart(m, r, e, s * half, back, s * half, front, h)
        rampart(m, r, e, s * gap, front, s * half, front, h * 0.82)
        if up:
            watchtower(m, r, e, s * (half - 0.2), front - 0.12, up)
    camp_gate(m, r, e, front)


# --- Gebaeude ---
def house(m, r, e):
    ground(m, 1.62, GRASS if e in (2, 3) and r in (EUROPE, EAST, WEST) else EARTH)
    dwell(m, r, e, -0.1, -0.25, 2.3, 1.85, e == 1 and r in (EUROPE, STEPPE), True)
    if e <= 3:
        fire(m, 0.85, 1.0)
        hide_rack(m, -1.05, 0.95, e) if e == 1 or r == WEST else quern(m, -0.85, 1.05)
        pot(m, 1.2, 0.55, s=0.9, plant=False) if e > 1 else bones(m, 1.2, 0.4)
        mark(m, -1.35, 0.55, e, 1.25)
    else:
        wood_pile(m, 0.95, 0.75, 3)
        pot(m, -0.95, 0.95, s=1.0, plant=False)
        fence(m, [(-1.35, 0.75), (-0.9, 1.3), (-0.4, 1.5)], 0.3)
        mark(m, 1.3, 0.35, e, 1.3)


def settlement(m, r, e):
    ground(m, 2.45)
    dwell(m, r, e, -0.35, -1.0, 2.5, 1.75, True, True)
    dwell(m, r, e, -1.45, 0.75, 1.25, 1.2)
    dwell(m, r, e, 1.5, 0.15, 1.25, 1.2)
    fire(m, 0.1, 0.95)
    mark(m, -0.35, 1.75, e, 1.6)
    if e <= 2:
        hide_rack(m, 0.95, 1.5, 1)
        fish_rack(m, 0.2, 1.75)
        wood_pile(m, 1.75, -1.0, 3)
        bones(m, 1.0, -0.75) if e == 1 else quern(m, 0.65, 0.55)
    else:
        well(m, 0.75, 1.45) if e >= 4 else quern(m, 0.6, 1.3)
        cart(m, 1.35, 1.5, angle=0.4) if r != WEST else fish_rack(m, 1.3, 1.5)
        for i in range(3):
            pot(m, 1.1 + 0.22 * i, -0.75 + 0.1 * (i % 2), s=0.95, plant=False)
        sacks(m, -0.65, 1.2)
    tree(m, r, -1.95, -0.45, 0.8)


def town_center(m, r, e):
    ground(m, 3.0) if e <= 2 else yard(m, 5.6, 5.4)
    dwell(m, r, e, -0.2, -1.35, 3.6, 2.2, True, True)
    dwell(m, r, e, -1.95, 0.75, 1.35, 1.25)
    dwell(m, r, e, 2.0, 0.55 if e <= 2 else -0.1, 1.3, 1.2)
    fire(m, 0.0, 1.15)
    for i in range(7):                                       # Sitzsteine um das Feuer
        a = i * tau / 7 + 0.4
        m.lathe(0.55 * cos(a), 0.04, 1.15 + 0.55 * sin(a), [(0.11, 0), (0.1, 0.12), (0, 0.15)], "rubble" if i % 2 else "logs", 0.95, 6, 1)
    for s in (-1, 1):
        mark(m, s * 1.05, 2.15, e, 1.7)
    if e <= 2:
        hide_rack(m, -1.25, 1.85, 1)
        fish_rack(m, 1.55, 1.75)
        for i in range(3):
            standing(m, -0.9 + 0.9 * i, 2.45, 0.35 + 0.12 * (i == 1))
        wood_pile(m, 2.1, -0.75, 3)
    else:
        watchtower(m, r, e, 2.3, -1.9, 1.5)
        if e >= 4:
            for x, z, g in ((1.35, 1.0, 0), (2.25, 1.45, 1)):
                stall(m, x, z + 0.3, 0.9, g)
        else:
            for i in range(4):
                pot(m, 1.45 + 0.25 * i, 1.45 + 0.12 * (i % 2), s=1.1, plant=False)
        well(m, -0.95, 1.55) if e >= 4 else quern(m, 0.85, 1.75)
        cart(m, -1.9, 2.05, angle=-0.2) if r != WEST else fish_rack(m, -1.9, 2.05)
        sacks(m, 1.55, 2.2)
    tree(m, r, -2.45, -0.75, 0.9)


def standing(m, x, z, h, w=0.24, y=0.04, tint=1.05, lean=0.0):
    """Aufrechter Stein."""
    m.prism([(x - w / 2, y, z - w * 0.35), (x + w / 2, y, z - w * 0.35), (x + w / 2, y, z + w * 0.35), (x - w / 2, y, z + w * 0.35),
             (x - w * 0.36 + lean, y + h * 0.94, z - w * 0.24), (x + w * 0.38 + lean, y + h, z - w * 0.24), (x + w * 0.38 + lean, y + h, z + w * 0.24), (x - w * 0.36 + lean, y + h * 0.94, z + w * 0.24)], 4, "rubble", tint)


def capitol(m, r, e):
    """Sitz des Anfuehrers: groesster Bau der Zeit, von Wall und Tor umgeben."""
    yard(m, 6.4, 6.2)
    enclosure(m, r, e, 2.95, -2.85, 2.6, 0.85 if e < 3 else 1.05, 0.78, (0, 0) if e == 1 else (1.25, 1.25) if e == 2 else (1.55, 1.55))
    y = 0.05
    if e >= 3:                                               # erhoehter Platz
        m.box(0, 0.03, -1.15, 4.6, 0.02, 2.9, "paving", SAND)
    dwell(m, r, e, 0, -1.3, 4.2, 2.6, True, True)
    if r == STEPPE and e == 5:
        for s in (-1, 1):
            yurt(m, s * 2.0, -1.5, 0.72, 0.6, 0.05)
    else:
        for s in (-1, 1):
            dwell(m, r, e, s * 2.1, 0.75, 1.25, 1.2)
    fire(m, 0, 1.05)
    for s in (-1, 1):
        if e <= 2:
            tusk(m, s * 0.75, 1.0, pi if s > 0 else 0.0, 1.0, 0.03, 0.5) if e == 1 else standing(m, s * 0.8, 1.05, 0.85)
        elif e == 3:
            standing(m, s * 0.8, 1.05, 1.0)
        else:
            pole_banner(m, s * 0.75, 1.15, 1.6)
        mark(m, s * 1.25, 1.75, e, 1.7)
    if e >= 4:
        well(m, -1.35, 1.9)
        spears(m, 1.15, 1.95, 4)
    else:
        hide_rack(m, -1.3, 1.95, 2)
        spears(m, 1.05, 1.95, 3, e == 3)


def temple(m, r, e):
    if e == 5:
        return shrine(m, r)
    if e == 1:                                               # Ort der Schamanen
        ground(m, 2.1, GRASS if r in (EUROPE, EAST, WEST) else EARTH)
        for i in range(12):
            a = pi / 2 + (i + 0.5) * tau / 12
            if 0 < i < 11:
                standing(m, 1.75 * cos(a), 1.6 * sin(a), 0.4 + 0.18 * (i * 5 % 3), 0.28)
        rock(m, 0, 0.02, -0.8, 1.0, 1.35, (0.62, 0.58, 0.52) if r != MED else (0.8, 0.66, 0.46))
        rock(m, -1.0, 0.02, -0.95, 0.5, 0.75)
        rock(m, 0.95, 0.02, -1.05, 0.55, 0.6)
        m.box(0, 0.03, -0.1, 0.95, 0.78, 0.6, "plaster", (0.55, 0.51, 0.46), taper=0.1)
        m.picture((0, 0.04, 0.215), FRONT, 0.6, 0.62, "dark")    # Hoehle im Fels
        for s in (-1, 1):
            tusk(m, s * 0.55, 0.32, pi if s > 0 else 0.0, 1.05, 0.03, 0.5)
            for k in range(2):                               # bemalte Felsflaechen
                c = (s * (0.36 + 0.5 * k), 0.5 - 0.08 * k, 0.09 - 0.02 * k)
                m.face([(c[0] + 0.1 * cos(-t * tau / 8), c[1] + 0.12 * sin(-t * tau / 8), c[2] + 0.13) for t in range(8)], "cloth", player=True, outward=(0, 0, 1))
        fire(m, 0, 0.95)
        bones(m, -0.8, 0.95)
        mark(m, 1.05, 0.95, e, 1.5)
        mark(m, -1.3, 0.6, e, 1.3)
        return
    yard(m, 4.4, 4.2, GRASS if r in (EUROPE, EAST, WEST) else (0.72, 0.58, 0.4))
    if r == EUROPE:                                          # Steinkreis, in Epoche 3 und 4 mit Decksteinen
        n = 12
        h = 0.75 if e == 2 else 1.05
        spots = [(1.65 * cos(pi / 2 + (i + 0.5) * tau / n), -0.1 + 1.55 * sin(pi / 2 + (i + 0.5) * tau / n)) for i in range(n)]
        for i, (x, z) in enumerate(spots):
            standing(m, x, z, h * (1 if e > 2 else 0.8 + 0.1 * (i * 7 % 4)), 0.36)
        if e >= 3:
            for i in range(n - 1 if e == 4 else 6):
                (a, b), (c, d) = spots[i if e == 4 else 2 + i], spots[i + 1 if e == 4 else 3 + i]
                m.beam((a, h + 0.1, b), (c, h + 0.1, d), 0.2, 1.05, "rubble")
        for s in (-1, 1):                                    # Grab oder Trilithen in der Mitte
            standing(m, s * 0.42, -0.45, 0.62 if e == 2 else 1.35, 0.34)
        m.box(0, 0.65 if e == 2 else 1.36, -0.45, 1.35, 0.22, 0.5 if e > 2 else 0.95, "rubble", 1.1, taper=0.03, skip=())
        if e == 4:
            for s in (-1, 1):
                standing(m, s * 0.95, 0.1, 1.15, 0.3)
        m.box(0, 0.04, 0.55, 0.62, 0.22, 0.32, "rubble", 1.15)
        m.gold(0, 0.26, 0.55, 0.1, 0.2) if e >= 3 else pot(m, 0, 0.55, 0.26, 0.7, False)
        fire(m, 0.0, 1.2)
    elif r == MED:
        if e == 2:                                           # Pfeilerkreis wie am Goebekli Tepe
            m.lathe(0, 0.03, -0.1, [(1.85, 0), (1.8, 0.5), (1.5, 0.5), (1.48, 0.05)], "rubble", SAND, 18, 7)
            m.box(0, 0.03, 1.55, 0.8, 0.52, 0.55, "paving", SAND)
            for i in range(9):
                a = pi / 2 + (i + 1) * tau / 10
                x, z = 1.42 * cos(a), -0.1 + 1.42 * sin(a)
                m.box(x, 0.05, z, 0.16, 0.85, 0.24, "ashlar", SAND)
                m.box(x, 0.9, z, 0.36, 0.16, 0.26, "ashlar", mul(SAND, 1.08), skip=())
            for s in (-1, 1):
                m.box(s * 0.42, 0.05, -0.2, 0.2, 1.35, 0.42, "ashlar", mul(SAND, 1.08))
                m.box(s * 0.42, 1.4, -0.2, 0.3, 0.26, 0.78, "ashlar", mul(SAND, 1.12), skip=())
                m.banner(s * 0.42, 1.3, 0.02, 0.18, 0.5)
            fire(m, 0, 0.55)
        elif e == 3:                                         # Stufenbau aus Lehmziegeln
            for i, (w, h) in enumerate(((3.4, 0.55), (2.5, 0.5), (1.6, 0.45))):
                b = 0.03 + (0, 0.55, 1.05)[i]
                m.box(0, b, -0.35, w, h, w * 0.86, "ashlar", mul(CLAY, 0.92), taper=0.06, top="plaster")
            steps(m, 0, 0.03, 0.7, 0.62, 9, SAND, "ashlar", 0.115)
            mud_house(m, 0, -0.45, 1.05, 0.85, 0.6, LIME, 1, False, 1.5)
            for s in (-1, 1):
                m.lathe(s * 0.95, 0.03, 1.35, [(0.16, 0), (0.1, 0.4), (0.2, 0.5), (0.12, 0.5)], "plaster", CLAY, 8, 1)
                m.lathe(s * 0.95, 0.5, 1.35, [(0.12, 0), (0, 0.3)], "plaster", (1.0, 0.45, 0.06), 6, 1)
        else:
            m.box(0, 0.03, -0.35, 3.7, 0.25, 2.9, "ashlar", SAND, taper=0.05, top="paving")
            steps(m, 0, 0.03, 1.12, 1.1, 3, SAND, "ashlar", 0.085)
            palace(m, 0, -0.75, 2.7, 1.5, 0.95, 2, 0.28, True)
            for s in (-1, 1):
                horns(m, s * 1.5, 0.28, 0.75, 0.42)
                pot(m, s * 0.75, 1.65, s=1.6, plant=False)
            m.box(0, 0.03, 1.75, 0.55, 0.32, 0.32, "marble", 1.0)
    elif r == STEPPE:
        if e == 2:                                           # Kurgan mit Steinstelen
            m.lathe(0, 0.02, -0.35, [(1.65, 0), (1.4, 0.4), (0.8, 0.85), (0, 1.0)], "plaster", (0.6, 0.55, 0.32), 16, 5)
            for i in range(16):
                a = i * tau / 16
                m.lathe(1.68 * cos(a), 0.03, -0.35 + 1.68 * sin(a), [(0.13, 0), (0.12, 0.14), (0, 0.2)], "rubble", 1.0, 6, 1)
            standing(m, 0, -0.35, 0.9, 0.34, 0.95)
            for s in (-1, 1):
                standing(m, s * 0.7, 1.55, 0.95, 0.26)
            m.box(0, 0.03, 0.95, 0.8, 0.62, 0.6, "rubble", 0.95)
            m.picture((0, 0.04, 1.26), FRONT, 0.44, 0.48, "dark")
            fire(m, 0, 1.75)
        else:                                                # Feuertempel aus Lehm
            w = 2.7 if e == 3 else 3.1
            m.box(0, 0.03, -0.35, w + 0.7, 0.28, w + 0.2, "plaster", mul(CLAY, 0.95), taper=0.05, top="paving")
            steps(m, 0, 0.03, w / 2 - 0.22, 0.9, 3, CLAY, "plaster", 0.09)
            for s in (-1, 1):
                mud_wall(m, s * w * 0.46, -0.4, 0.26, w * 0.86, 0.75, 0.3)
                mud_wall(m, s * w * 0.3, w * 0.36, w * 0.3, 0.26, 0.6, 0.3)
                mud_tower(m, s * w * 0.46, w * 0.34, 0.33, 1.1 if e == 3 else 1.4, 0.3, count=6)
                mark(m, s * 0.95, 1.8, e, 1.5)
            mud_wall(m, 0, -0.4 - w * 0.42, w * 0.92, 0.26, 0.85, 0.3)
            for i in range(3):
                m.box(0, 0.3 + 0.24 * i, -0.45, 1.25 - 0.32 * i, 0.24, 1.15 - 0.3 * i, "ashlar", mul(CLAY, 0.85))
            fire(m, 0, -0.45, 1.0)
            if e == 4:
                for s in (-1, 1):
                    m.box(s * 0.85, 0.3, -1.2, 0.4, 1.3, 0.4, "plaster", CLAY, taper=0.05)
                    m.banner(s * 0.85, 1.5, -0.98, 0.24, 0.7)
    elif r == EAST:
        if e < 4:                                            # runder Altar aus Erde, mit Pfosten
            for i, (q, h) in enumerate(((1.75, 0.28), (1.3, 0.28), (0.85, 0.28)) if e == 3 else ((1.7, 0.3), (1.1, 0.3))):
                m.round(0, 0.03 + 0.28 * i, -0.3, q, h, q * 0.96, "plaster", 18, RAMMED)
                for k in range(20):
                    a = k * tau / 20
                    m.lathe(q * cos(a), 0.03 + 0.28 * i, -0.3 + q * sin(a), [(0.08, 0), (0.07, 0.1), (0, 0.13)], "rubble", 1.05, 5, 1)
            top = 0.87 if e == 3 else 0.63
            steps(m, 0, 0.03, 0.75, 0.6, 5 if e == 3 else 4, RAMMED, "plaster", 0.15)
            for i in range(6):
                a = i * tau / 6
                x, z = 0.62 * cos(a), -0.3 + 0.62 * sin(a)
                m.beam((x, top, z), (x, top + 0.95, z), 0.1, (0.9, 0.45, 0.28))
                m.lathe(x, top + 0.95, z, [(0.09, 0), (0.05, 0.12), (0, 0.16)], "marble", (0.55, 0.8, 0.6), 6, 1)
            if e == 3:
                m.lathe(0, top + 0.95, -0.3, [(0.98, -0.1), (0.95, 0.02), (0, 0.72)], "thatch", OLD, 14, 5)
            m.lathe(0, top, -0.3, [(0.16, 0), (0.22, 0.2), (0.14, 0.3)], "plaster", (0.45, 0.25, 0.18), 9, 1)
            for s in (-1, 1):
                pot(m, s * 0.75, 1.55, s=1.2, plant=False)
        else:
            shang_hall(m, 0, -0.55, 2.5, 1.5, 0.85, 2, 0.55, 0.03, True)
            for s in (-1, 1):                                # Bronzekessel
                for k in range(3):
                    m.beam((s * 1.15 + 0.13 * cos(k * tau / 3), 0.04, 1.5 + 0.13 * sin(k * tau / 3)), (s * 1.15 + 0.13 * cos(k * tau / 3), 0.25, 1.5 + 0.13 * sin(k * tau / 3)), 0.05, (0.5, 0.42, 0.22), "metal")
                m.lathe(s * 1.15, 0.22, 1.5, [(0.12, 0), (0.24, 0.1), (0.25, 0.28), (0.2, 0.28), (0.18, 0.2)], "metal", (0.6, 0.5, 0.26), 10, 1)
                mark(m, s * 1.85, 1.6, e, 1.6)
    else:
        if e == 2:                                           # Kreis aus Pfaehlen und Steinen
            for i in range(14):
                a = pi / 2 + (i + 0.5) * tau / 14
                m.lathe(1.7 * cos(a), 0.03, -0.05 + 1.6 * sin(a), [(0.12, 0), (0.12, 0.09), (0, 0.17)], "rubble", 1.0, 6, 1)
                if i % 2:
                    m.beam((1.35 * cos(a), 0.03, -0.05 + 1.25 * sin(a)), (1.35 * cos(a), 1.1, -0.05 + 1.25 * sin(a)), 0.13, 1.1)
            for i in range(4):                               # Speichen des Medizinrades
                a = i * tau / 4
                for k in range(4):
                    m.lathe((0.45 + 0.28 * k) * cos(a), 0.03, -0.05 + (0.45 + 0.28 * k) * sin(a), [(0.08, 0), (0, 0.1)], "rubble", 1.1, 5, 1)
            totem(m, 0, -0.05, 1.7)
        elif e == 3:                                         # Tempelhuegel mit Strohhuette
            for i, (w, h) in enumerate(((3.8, 0.55), (2.5, 0.5))):
                m.box(0, 0.03 + 0.55 * i, -0.35, w, h, w * 0.86, "plaster", mul(GRASS, 1.0 + 0.1 * i), taper=0.13)
            steps(m, 0, 0.03, 0.85, 0.6, 7, 0.95, "logs", 0.15)
            longhouse(m, 0, -0.45, 1.5, 1.05, 0.55, 0.85, OLD, True, 1.07)
        else:                                                # runde Kiva vor einem Pueblo
            mud_house(m, 0, -1.15, 3.2, 1.3, 0.8, ADOBE, 2, False, 0.03, True)
            m.lathe(0, 0.03, 0.75, [(0.95, 0), (0.92, 0.42), (0.78, 0.42), (0.76, 0.32), (0, 0.34)], "plaster", mul(ADOBE, 0.95), 18, 5)
            m.picture((0, 0.38, 0.75), FRONT, 0.34, 0.34, "dark", up=(0, 0, -1))
            ladder(m, 0, 0.2, 0.62, 1.1, 0.9)
            for s in (-1, 1):
                totem(m, s * 1.55, 1.2, 1.3)
        fire(m, 0.95, 1.5)
    if r in (EUROPE, WEST) or e == 2 or r == EAST and e == 3:
        for s in (-1, 1):
            mark(m, s * 1.95, 1.55, e, 1.5)


def totem(m, x, z, h):
    """Geschnitzter Pfahl."""
    n = 4
    for k in range(n):
        m.lathe(x, 0.03 + h / n * k, z, [(0.12, 0), (0.17, h / n * 0.35), (0.13, h / n)], "beam", mul((RED, OCHRE, (0.25, 0.42, 0.42), (0.9, 0.8, 0.6))[k], 1.25), 8, 1)
    m.beam((x - 0.4, h * 0.84, z), (x + 0.4, h * 0.84, z), 0.1, mul(RED, 1.3))


def shrine(m, r):
    """Heiligtum des Dunklen Zeitalters."""
    if r == STEPPE:                                        # Steinhuegel mit Gebetsfahnen
        yard(m, 4.4, 4.0, (0.66, 0.55, 0.38))
        for i, (q, h) in enumerate(((1.35, 0.35), (1.05, 0.35), (0.72, 0.35))):
            m.round(0, 0.05 + 0.35 * i, -0.45, q, h, q * 0.94, "rubble", 14, 1.0, top="paving")
        m.lathe(0, 1.1, -0.45, [(0.5, 0), (0.42, 0.3), (0, 0.75)], "rubble", 1.0, 10, 2)
        m.beam((0, 1.6, -0.45), (0, 3.0, -0.45), 0.07, 1.2)
        m.gold(0, 2.98, -0.45, 0.1, 0.26)
        for i in range(8):                                   # Schnuere mit Tuechern
            a = i * tau / 8 + 0.2
            p, q = (0, 2.7, -0.45), (1.75 * cos(a), 0.35, -0.3 + 1.6 * sin(a))
            m.beam(p, q, 0.02, 1.3)
            for k in (0.3, 0.45, 0.6, 0.75):
                c = tuple(p[j] + (q[j] - p[j]) * k for j in range(3))
                for w in (-1, 1):
                    m.face([(c[0] - 0.08 * cos(a), c[1] + 0.03, c[2] - 0.08 * sin(a)), (c[0] + 0.08 * cos(a), c[1] - 0.05, c[2] + 0.08 * sin(a)),
                            (c[0] + 0.08 * cos(a), c[1] - 0.24, c[2] + 0.08 * sin(a)), (c[0] - 0.08 * cos(a), c[1] - 0.16, c[2] - 0.08 * sin(a))], "cloth", player=(i + int(k * 20)) % 2 == 0,
                           tint=(0.95, 0.85, 0.6) if (i + int(k * 20)) % 2 else 1.0, outward=(-sin(a) * w, 0, cos(a) * w))
        steps(m, 0, 0.05, 0.95, 0.8, 4, cell="ashlar", rise=0.085)
        yurt(m, -1.55, 1.05, 0.52, 0.5)
        for s in (-1, 1):
            pole_banner(m, s * 0.62, 1.7, 1.5)
        fire(m, 1.3, 1.25)
        stones(m, 1.65, 0.6)
    elif r == EAST:                                     # Zweistufige Halle mit geschwungenen Daechern
        m.box(0, 0, 0, 4.4, 0.07, 4.0, "paving", 0.95, taper=0.05)
        m.box(0, 0.05, -0.4, 3.3, 0.26, 2.6, "ashlar", 0.95, taper=0.05)
        steps(m, 0, 0.05, 1.0, 0.9, 3, cell="ashlar", rise=0.085)
        for y, w, d, h, lid in ((0.3, 2.2, 1.7, 0.95, 0.45), (1.75, 1.25, 0.95, 0.6, 0.0)):
            m.box(0, y, -0.4, w, h, d, "plaster", (0.92, 0.84, 0.68))
            at = walls(0, -0.4, w, d)
            for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
                n = max(2, round(long / 0.45))
                for i in range(n + 1):
                    p = at(q, -long / 2 + long * i / n, y, 0.02)
                    m.beam(p, (p[0], y + h, p[2]), 0.09, RED)
                m.beam(at(q, -long / 2, y + h - 0.05, 0.02), at(q, long / 2, y + h - 0.05, 0.02), 0.09, RED)
            m.swept_roof(0, y + h, -0.4, w, d, 0.85 if lid else 0.75, "glaze", GREY, eave=0.42 if lid else 0.32, ridge=0.5 if lid else 0.35, open_top=lid)
        m.picture((0, 0.33, 0.475), FRONT, 0.66, 0.8, "red_door", crop=(.05, .06, .95, 1))
        for s in (-1, 1):
            m.banner(s * 0.72, 1.15, 0.5, 0.24, 0.74)
            lantern(m, s * 1.0, 0.6, 1.35)
            m.flag(s * 1.95, 0.05, 1.7, 1.6, 0.42, 0.3)
        plum_tree(m, -1.75, 0.6, s=1.1)
        m.lathe(0, 0.05, 1.55, [(0.16, 0), (0.2, 0.16), (0.24, 0.26), (0.18, 0.26), (0.14, 0.2)], "metal", (0.7, 0.55, 0.3), 10, 2)
    elif r == MED:                                           # kleine Kuppelkirche auf Kreuzgrundriss
        m.box(0, 0, 0, 4.4, 0.07, 4.2, "paving", SAND, taper=0.05)
        for w, d in ((3.1, 1.15), (1.15, 3.0)):
            roman_house(m, 0, -0.35, w, d, 1.2, colonnade=False)
        m.box(0, 1.2, -0.35, 1.2, 0.6, 1.2, "brick", 0.95)
        m.lathe(0, 1.75, -0.35, [(0.62, 0), (0.6, 0.42)], "brick", 1.0, 14, 4)
        for i in range(8):
            a = i * tau / 8 + pi / 8
            m.arched(0.615 * cos(a), 1.83, -0.35 + 0.615 * sin(a), 0.17, 0.3, right=(sin(a), 0, -cos(a)))
        m.dome(0, 2.15, -0.35, 0.68, 0.5, "pantile", 1.0, 14, 5)
        m.gold(0, 2.62, -0.35, 0.07, 0.3)
        m.lathe(0, 0.05, -1.95, [(0.5, 0), (0.5, 0.95)], "plaster", OCHRE, 12, 3)
        m.lathe(0, 0.98, -1.95, [(0.58, 0), (0, 0.4)], "pantile", 1.0, 12, 4)
        for s in (-1, 1):
            m.banner(s * 0.42, 1.05, 1.17, 0.2, 0.66)
            cypress(m, s * 1.7, 1.25, 1.5)
            pot(m, s * 0.75, 1.7, s=1.3)
        mark(m, 1.95, 1.75, 5, 1.6)
    elif r == WEST:                                          # Huegel mit Haus aus Rinde und Pfahlkreis
        yard(m, 4.4, 4.2, GRASS)
        m.box(0, 0.03, -0.45, 3.3, 0.6, 2.7, "plaster", mul(GRASS, 1.1), taper=0.14)
        steps(m, 0, 0.03, 0.95, 0.75, 4, 0.95, "logs", 0.15)
        bark_house(m, 0, -0.5, 2.3, 1.35, 1.25, True, 0.63)
        for s in (-1, 1):
            totem(m, s * 1.2, 1.45, 1.7)
            mark(m, s * 1.95, 1.7, 5, 1.5)
            for i in range(3):
                m.beam((s * 1.95, 0.03, -1.4 + i * 1.0), (s * 1.95, 1.0, -1.4 + i * 1.0), 0.13, 1.05)
        fire(m, 0, 1.75)
    else:                                                    # Holzheiligtum mit gestaffelten Daechern im Steinkreis
        yard(m, 4.4, 4.0, (0.46, 0.48, 0.28))
        cell, tint, wall = "thatch", STRAW, "planks"
        m.box(0, 0.05, -0.45, 2.5, 0.24, 2.3, "rubble", 1.0, taper=0.05)
        steps(m, 0, 0.05, 0.75, 0.9, 3, cell="ashlar", rise=0.08)
        m.place(0, 0, -0.45, -pi / 2)
        for y, w, d, h, roof, lid in ((0.28, 1.9, 1.9, 0.75, 0.75, True), (1.25, 1.45, 1.05, 0.6, 0.8, False)):
            m.box(0, y, 0, w, h, d, wall, 1.05)
            m.gable(0, y + h, 0, w, d, roof, cell, 0.24, thick=0.11, wall=wall, stripe=not lid, tint=tint)
            for s in (-1, 1):
                e = s * (w / 2 + 0.2)
                for b in (-1, 1):
                    m.beam((e, y + h, b * d / 2), (e, y + h + roof + 0.26, -b * 0.16), 0.08, 0.9)
        m.place()
        m.box(0, 2.6, -0.45, 0.5, 0.5, 0.5, wall, 1.05)      # Dachreiter
        m.hip(0, 3.1, -0.45, 0.5, 0.5, 0.7, cell, 0.14, tint=tint)
        m.gold(0, 3.76, -0.45, 0.09, 0.24)
        m.box(0, 0.28, 0.52, 0.7, 0.88, 0.1, "beam", 0.75)
        m.picture((0, 0.29, 0.575), FRONT, 0.54, 0.78, "plank_door")
        for s in (-1, 1):
            m.banner(s * 0.66, 1.02, 0.56, 0.24, 0.66)
        ring = [(1.95 * cos(a), 0.0 + 1.75 * sin(a)) for a in [pi / 2 + (i + 1) * tau / 11 for i in range(10)]]
        for i, (x, z) in enumerate(ring):
            standing(m, x, z, 0.55 + 0.1 * (i * 5 % 4))
        fire(m, 0, 1.45)


def barracks(m, r, e):
    """Lager der Krieger: Umwehrung mit Tor und Wachturm, Unterkunft, Waffen und Uebungsplatz."""
    yard(m, 4.9, 4.7)
    enclosure(m, r, e, 2.2, -2.1, 1.85, 0.75 if e < 3 else 0.95, 0.72, (0, 1.0) if e == 1 else (0, 1.2) if e == 2 else (1.35, 1.35))
    if e <= 2 or r == STEPPE:
        dwell(m, r, e, 0, -1.15, 2.0, 1.6, True, True)
        for s in (-1, 1):
            dwell(m, r, e, s * 1.55, -1.3, 1.0, 1.0)
    else:
        dwell(m, r, e, -0.1, -1.2, 3.7, 1.5, True if r not in (EAST, MED) else e == 3, True)
    spears(m, 0.75, 0.1, 4 if e < 3 else 6, e >= 3)
    dummy(m, -1.6, 0.35)
    dummy(m, -1.1, 0.75)
    straw_target(m, 1.35, 0.95) if e < 5 else big_target(m, 1.35, 0.9, 0.75)
    fire(m, -0.15, 0.7)
    if e >= 4:
        for x in (-1.0, -0.65):
            shield(m, x, 0.22, 0.2)
        m.barrel(-1.85, -0.3) if e == 5 else pot(m, -1.85, -0.25, s=1.1, plant=False)
    else:
        hide_rack(m, -1.65, -0.35, 1) if e <= 2 else pot(m, -1.75, -0.2, s=1.1, plant=False)


def straw_target(m, x, z, s=1.0):
    """Strohballen mit aufgemaltem Fleck."""
    for a in (-0.2, 0.2):
        m.beam((x + a * s, 0.05, z - 0.02), (x + a * s, 0.75 * s, z - 0.06), 0.05)
    disc(m, x, 0.48 * s, z + 0.06, 0.27 * s, 0.16, "thatch", STRAW, 12)
    m.face([(x + 0.1 * s * cos(-t * tau / 9), 0.48 * s + 0.1 * s * sin(-t * tau / 9), z + 0.15) for t in range(9)], "plaster", OXIDE, outward=(0, 0, 1))
    for a, b in ((0.05, 0.55), (-0.1, 0.44)):
        m.beam((x + a * s, b * s, z + 0.12), (x + (a + 0.02) * s, (b + 0.05) * s, z + 0.36), 0.018, 1.5)


def shelter(m, r, e, x, z, w, d, h=0.85):
    """Offenes Schutzdach auf Pfosten."""
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((x + a * w * 0.46, 0.04, z + b * d * 0.44), (x + a * w * 0.46, h, z + b * d * 0.44), 0.08, 1.05)
    for b in (-1, 1):
        m.beam((x - w * 0.5, h, z + b * d * 0.44), (x + w * 0.5, h, z + b * d * 0.44), 0.07)
    if STYLE[r][e - 1] in ("mud", "palace"):
        m.box(x, h + 0.02, z, w * 1.06, 0.1, d * 1.06, "plaster", MUD.get(r, SAND), skip=())
        for i in range(max(3, round(w / 0.4))):
            a = x - w * 0.46 + w * 0.92 * i / (max(3, round(w / 0.4)) - 1)
            m.beam((a, h - 0.03, z - d * 0.6), (a, h - 0.03, z + d * 0.62), 0.05)
        return
    cell, tint = {"iroquois": ("planks", BARK), "tang": ("glaze", GREY), "roman": ("pantile", 1.0), "yurt": ("felt", (1.0, 0.88, 0.7)), "lodge": ("thatch", OLD)}.get(STYLE[r][e - 1], ("thatch", OLD if e < 4 else STRAW))
    ridge_roof(m, x, h, z, w, d, d * 0.42, 0.14, cell, tint, "x", thick=0.08)


def farm(m, r, e):
    ground(m, 1.75)
    dwell(m, r, e, -0.35, -0.5, 2.0, 1.6, False, True)
    shelter(m, r, e, 1.05, -0.65, 0.95, 1.0, 0.75)
    haystack(m, 1.05, -0.7, 0.3, 0.52)
    haystack(m, 1.2, 0.55, 0.24, 0.42)
    fence(m, [(-1.5, 0.6), (-1.1, 1.25), (-0.4, 1.55)], 0.32)
    quern(m, 0.5, 0.75)
    sacks(m, -0.75, 0.75)
    pot(m, 0.75, 1.1, s=1.0, plant=False)
    cart(m, 0.15, 1.3, "hay", 0.15) if r != WEST else herbs(m, 0.1, 1.25, 0.9, 0.4)
    mark(m, 1.5, 0.1, e, 1.3)


def granary(m, r, e):
    """Speicher auf Stelzen zum Schutz vor Maeusen, dazu Vorratskruege."""
    ground(m, 1.9)
    for x, z in ((-0.7, -0.5), (0.85, -0.55)):
        for a in (-1, 1):
            for b in (-1, 1):
                m.beam((x + a * 0.45, 0.03, z + b * 0.4), (x + a * 0.45, 0.5, z + b * 0.4), 0.1)
                m.round(x + a * 0.45, 0.4, z + b * 0.4, 0.12, 0.05, 0.12, "rubble", 8, 1.0, skip=())
        m.box(x, 0.48, z, 1.2, 0.08, 1.1, "logs", 1.0, skip=())
        m.box(x, 0.55, z, 1.05, 0.62, 0.92, "planks", 1.0) if e >= 4 else m.lathe(x, 0.55, z, [(0.5, 0), (0.55, 0.3), (0.48, 0.62)], "plaster", WATTLE, 12, 3)
        ridge_roof(m, x, 1.15, z, 1.05, 0.95, 0.55, 0.2, "thatch", OLD if e < 4 else STRAW, "x", 0.8)
        curtain(m, x, 0.56, z + (0.47 if e >= 4 else 0.56), 0.3, 0.45)
        ladder(m, x, 0.04, z + 1.0, 0.5, z + 0.6)
    for i in range(5):
        pot(m, -1.1 + 0.4 * i, 1.0 + 0.15 * (i % 2), s=1.35, plant=False)
    sacks(m, 1.2, 0.75)
    mark(m, -1.5, 0.45, e, 1.4)


def university(m, r, e):
    """Ort des Wissens: Rat der Aeltesten, Himmelsbeobachtung, Schrifttafeln."""
    yard(m, 5.0, 4.7)
    dwell(m, r, e, 0, -1.2, 3.2, 1.7, True, True)
    dwell(m, r, e, -1.85, 0.6, 1.2, 1.15)
    x, z = 1.25, 0.75                                        # Kreis zum Beobachten von Sonne und Mond
    for i in range(10):
        a = i * tau / 10
        if e == 3:
            m.beam((x + 0.85 * cos(a), 0.03, z + 0.75 * sin(a)), (x + 0.85 * cos(a), 0.75 + 0.2 * (i % 3 == 0), z + 0.75 * sin(a)), 0.13, 1.1)
        else:
            m.lathe(x + 0.85 * cos(a), 0.03, z + 0.75 * sin(a), [(0.12, 0), (0.1, 0.18 + 0.14 * (i % 5 == 0)), (0, 0.24 + 0.14 * (i % 5 == 0))], "rubble", 1.05, 6, 1)
    if e == 3:
        standing(m, x, z, 0.9, 0.3)
    else:                                                    # Schattenstab
        m.round(x, 0.03, z, 0.5, 0.08, 0.5, "ashlar", 16, SAND)
        m.box(x, 0.1, z, 0.16, 1.15, 0.16, "ashlar", mul(SAND, 1.05), taper=0.05)
        m.gold(x, 1.24, z, 0.08, 0.16)
    shelter(m, r, e, -0.7, 1.45, 1.35, 0.75, 0.8)            # Werkbank mit Tafeln oder Rollen
    m.box(-0.7, 0.04, 1.45, 1.0, 0.3, 0.35, "planks", 1.05)
    for i in range(4):
        m.box(-1.05 + 0.23 * i, 0.34, 1.47, 0.15, 0.04 if e < 5 else 0.07, 0.2, "plaster", CLAY if e < 5 else (OXIDE, IVORY)[i % 2], skip=())
    for s in (-1, 1):
        standing(m, s * 0.75, 0.3, 0.85, 0.3) if e < 5 else pole_banner(m, s * 0.72, 0.15, 1.4)
    tree(m, r, -2.15, 1.75, 0.85)
    mark(m, 2.2, 1.85, e, 1.6)


def hospital(m, r, e):
    """Haus der Heilkundigen mit Kraeutern, Liegeplaetzen und Schwitzhuette."""
    yard(m, 4.9, 4.4)
    dwell(m, r, e, -0.35, -1.1, 2.9, 1.7, True, True)
    if STYLE[r][e - 1] in ("yurt", "tang", "roman", "palace"):
        dwell(m, r, e, 1.75, 0.15, 1.15, 1.1)
    else:
        m.lathe(1.7, 0.03, 0.1, [(0.6, 0), (0.55, 0.35), (0.3, 0.62), (0, 0.7)], "plaster", HIDES[1] if e < 5 else BARK, 11, 4)
        m.picture((1.7, 0.04, 0.68), FRONT, 0.3, 0.32, "dark")
    for i, z in enumerate((0.4, 0.95, 1.5)):
        herbs(m, -1.6, z, 1.05, 0.38)
    shelter(m, r, e, 0.35, 1.2, 1.7, 0.95, 0.85)
    for a in (-0.4, 0.4):                                    # Lager aus Fellen
        m.box(0.35 + a, 0.04, 1.2, 0.5, 0.12, 0.8, "thatch", OLD)
        m.box(0.35 + a, 0.16, 1.28, 0.46, 0.03, 0.55, "cloth", 1.0, player=True)
        m.box(0.35 + a, 0.16, 0.9, 0.36, 0.06, 0.16, "plaster", IVORY)
    fire(m, 1.75, 1.35)
    for i in range(3):
        pot(m, 2.05, 0.95 + 0.25 * i, s=0.85, plant=False)
    well(m, -0.75, 0.45) if e >= 4 else quern(m, -0.7, 0.4)
    mark(m, -2.2, 1.9, e, 1.6)
    mark(m, 2.2, 1.85, e, 1.6)


def stable(m, r, e):
    yard(m, 4.8, 4.4)
    dwell(m, r, e, -1.3, -1.15, 1.75, 1.6, False, True)
    shelter(m, r, e, 1.0, -1.25, 2.4, 1.15, 0.95)
    for i in range(3):
        horse(m, 0.3 + 0.7 * i, -1.1, -pi / 2, ((1.0, 0.7, 0.45), (0.45, 0.32, 0.25), (0.85, 0.72, 0.55))[i])
        m.beam((0.65 + 0.7 * i, 0.45, -1.75), (0.65 + 0.7 * i, 0.45, -0.65), 0.05)
    fence(m, [(-0.55, 1.9), (2.15, 1.9), (2.15, -0.2), (-0.55, -0.2), (-0.55, 0.85)])
    horse(m, 0.35, 0.6, 0.5, (0.8, 0.5, 0.3), 1.05)
    horse(m, 1.4, 1.15, 2.6, (0.5, 0.35, 0.28), 1.05)
    trough(m, 1.4, 0.15)
    haystack(m, -1.65, 0.45, 0.32, 0.55)
    haystack(m, 1.75, 1.6, 0.2, 0.36)
    wheel(m, -1.0, 0.3, -0.2, 0.26) if e >= 4 and r != WEST else hide_rack(m, -1.0, 0.35, 2)
    mark(m, -2.15, 1.85, e, 1.6)
    wood_pile(m, -1.5, 1.6, 3)


def archery_range(m, r, e):
    yard(m, 5.0, 4.7)
    dwell(m, r, e, -1.4, -1.15, 1.75, 1.6, False, True)
    rampart(m, r, e, -0.2, -2.05, 2.25, -2.05, 0.75)
    for x in (0.2, 1.05, 1.9):
        straw_target(m, x, -1.5, 1.2) if e < 5 else big_target(m, x, -1.5, 1.05)
        m.beam((x - 0.42, 0.08, -0.9), (x - 0.42, 0.08, 1.15), 0.05, 1.1)
    m.beam((-0.25, 0.08, 1.15), (2.3, 0.08, 1.15), 0.07, 1.3)
    shelter(m, r, e, 1.05, 1.75, 2.2, 0.75, 0.8)
    bow_rack(m, -1.1, 0.55)
    dummy(m, -2.0, 0.4)
    straw_target(m, -1.85, 1.3, 0.95)
    fire(m, -0.75, 1.5)
    for i in range(4):
        m.beam((-0.45 + 0.03 * i, 0.05, 1.0), (-0.45 + 0.05 * i, 0.6, 0.95 + 0.04 * i), 0.02, 1.5)
    mark(m, 2.3, -0.95, e, 1.5)
    mark(m, -2.3, 2.05, e, 1.6)


def siege_factory(m, r, e):
    """Werkplatz fuer Rammen, Leitern und Wurfmaschinen."""
    yard(m, 5.6, 5.2)
    dwell(m, r, e, -1.5, -1.4, 2.2, 1.9, False, True)
    shelter(m, r, e, 1.25, -1.5, 2.5, 1.5, 1.25)
    if e == 5:
        catapult(m, 1.25, -1.35, 0.0, 0.95)
        catapult(m, 0.3, 1.0, -0.35, 1.2)
    else:
        for x, z in ((1.25, -1.4), (0.3, 1.0)):              # Rammbock unter Fellen
            for a in (-0.75, 0.75):
                for s in (-1, 1):
                    wheel(m, x + a, 0.24, z + s * 0.42, 0.22)
                    m.beam((x + a, 0.24, z + s * 0.36), (x + a, 0.95, z), 0.07, 1.1)
            for s in (-1, 1):
                m.beam((x - 0.9, 0.26, z + s * 0.34), (x + 0.9, 0.26, z + s * 0.34), 0.09, 1.1)
            m.beam((x - 1.1, 0.5, z), (x + 1.15, 0.5, z), 0.2, 1.05)
            m.lathe(x + 1.12, 0.38, z, [(0.0, 0), (0.15, 0.06), (0.15, 0.2), (0.0, 0.26)], "metal", (0.75, 0.55, 0.25), 8, 1)
            for s in (-1, 1):
                m.face([(x - 0.8, 0.98, z), (x + 0.55, 0.98, z), (x + 0.55, 0.5, z + s * 0.42), (x - 0.8, 0.5, z + s * 0.42)], "plaster", HIDES[0], outward=(0, 0.6, s))
    m.lathe(-2.15, 0.04, 0.35, [(0.34, 0), (0.3, 0.4), (0.16, 0.7), (0.12, 0.72)], "plaster", CLAY, 10, 2)    # Schmelzofen
    m.picture((-2.15, 0.06, 0.7), FRONT, 0.22, 0.22, "dark")
    m.lathe(-2.15, 0.06, 0.62, [(0.08, 0), (0, 0.13)], "plaster", (1.0, 0.4, 0.05), 6, 1)
    wood_pile(m, -1.7, 1.75, 5)
    wood_pile(m, 1.5, 2.0, 5)
    stones(m, -0.6, 1.85)
    ladder(m, 2.45, 0.05, 0.9, 1.6, -0.35)
    hide_rack(m, -1.0, 0.45, 0)
    sacks(m, 2.0, 1.05)
    mark(m, -2.55, 2.25, e, 1.7)
    mark(m, 2.55, 2.25, e, 1.7)


def fortress(m, r, e):
    """Befestigter Platz mit vier Tuermen und Wohnbau im Hof."""
    yard(m, 5.9, 5.7)
    h = 1.05 if e == 3 else 1.25
    enclosure(m, r, e, 2.45, -2.35, 2.2, h, 0.78, (1.7, 1.7))
    if r in (EUROPE, WEST) and not (r == WEST and e == 4):   # zweite Reihe und Spiesse davor
        for s in (-1, 1):
            for i in range(6):
                x = s * (1.0 + 0.27 * i)
                m.beam((x, 0.04, 2.35), (x, 0.45, 2.7), 0.06, 1.3)
    for s in (-1, 1):
        watchtower(m, r, e, s * 2.25, -2.15, 1.9)
    dwell(m, r, e, 0, -1.05, 2.9, 1.7, True, True)
    dwell(m, r, e, -1.5, 0.75, 1.1, 1.05)
    spears(m, 0.9, 0.65, 5)
    catapult(m, 1.35, 1.25, -0.6, 0.6) if e == 5 else stones(m, 1.35, 1.2)
    fire(m, 0, 0.85)
    dummy(m, -0.6, 1.3)


def tower(m, r, e):
    """Einzelner Wehrturm, im Spiel hoeher als breit."""
    w = 1.0
    if e == 1 or r in (EUROPE, WEST) and e == 2 or r == EAST and e == 2 or r == EUROPE:
        h = 1.9 if e == 1 else 2.2 if e == 2 else 2.4
        m.round(0, 0, 0, 1.0, 0.05, 0.98, "plaster", 14, EARTH)
        if e >= 4:
            m.box(0, 0.03, 0, 1.7, 0.75, 1.7, "rubble", 0.95, taper=0.06)
            m.box(0, 0.75, 0, 1.4, h - 0.75, 1.4, "logs", 1.0)
            m.picture((0, 0.8, 0.71), FRONT, 0.4, 0.62, "plank_door")
            ladder(m, 0, 0.05, 1.3, 0.8, 0.85)
        else:
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((a * 0.85, 0.03, b * 0.85), (a * 0.6, h, b * 0.6), 0.14, 1.05)
            for i in range(3):
                q, t = 0.4 + i * 0.6, 0.6 + 0.25 * (1 - (0.4 + i * 0.6) / h)
                for s in (-1, 1):
                    m.beam((-t, q, s * t), (t, q + 0.45, s * t * 0.96), 0.07)
                    m.beam((s * t, q + 0.45, -t), (s * t * 0.96, q, t), 0.07)
            ladder(m, 0, 0.05, 1.2, h, 0.72)
        m.box(0, h, 0, 1.7, 0.1, 1.7, "logs", 1.05, skip=())
        for s in (-1, 1):
            if e == 1:
                for i in range(5):
                    c = HIDES[i % 3]
                    m.face([(-0.8 + 0.32 * i, h + 0.08, s * 0.82), (-0.48 + 0.32 * i, h + 0.08, s * 0.82), (-0.48 + 0.32 * i, h + 0.5, s * 0.84), (-0.8 + 0.32 * i, h + 0.5, s * 0.84)], "plaster", c, outward=(0, 0, s))
                    m.face([(s * 0.82, h + 0.08, -0.8 + 0.32 * i), (s * 0.82, h + 0.08, -0.48 + 0.32 * i), (s * 0.84, h + 0.5, -0.48 + 0.32 * i), (s * 0.84, h + 0.5, -0.8 + 0.32 * i)], "plaster", c, outward=(s, 0, 0))
            else:
                m.box(0, h + 0.1, s * 0.8, 1.7, 0.42, 0.07, "logs", 1.05)
                m.box(s * 0.8, h + 0.1, 0, 0.07, 0.42, 1.7, "logs", 1.05)
        if e >= 2:
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((a * 0.72, h, b * 0.72), (a * 0.72, h + 1.05, b * 0.72), 0.09)
            ridge_roof(m, 0, h + 1.05, 0, 1.5, 1.5, 0.8, 0.2, "planks" if r == WEST else "thatch", BARK if r == WEST else OLD if e < 4 else STRAW, "x", 0.85)
        top, edge = h + (0.5 if e == 1 else 0.3), 0.86
    elif r == EAST:
        m.box(0, 0, 0, 1.9, 2.1, 1.9, "plaster", RAMMED, taper=0.13)
        for i in range(5):
            q = 1.9 - 0.5 * (0.35 + 0.38 * i) / 2.1
            m.box(0, 0.35 + 0.38 * i, 0, q + 0.02, 0.035, q + 0.02, "plaster", mul(RAMMED, 0.72), skip=())
        m.box(0, 2.1, 0, 1.65, 0.1, 1.65, "logs", 1.0, skip=())
        for a in (-1, 1):
            for b in (-1, 0, 1):
                m.beam((a * 0.68, 2.1, b * 0.68), (a * 0.68, 3.05, b * 0.68), 0.1, (0.8, 0.42, 0.28))
                m.beam((b * 0.68, 2.1, a * 0.68), (b * 0.68, 3.05, a * 0.68), 0.1, (0.8, 0.42, 0.28))
            m.box(0, 2.2, a * 0.7, 1.5, 0.36, 0.06, "planks", 1.0)
            m.box(a * 0.7, 2.2, 0, 0.06, 0.36, 1.5, "planks", 1.0)
        ridge_roof(m, 0, 3.05, 0, 1.5, 1.5, 0.75, 0.28, "thatch", STRAW, "x", 0.85)
        top, edge = 2.5, 0.8
    else:                                                    # Rundturm aus Stein oder Lehm
        cell, tint = ("rubble", mul(SAND, 1.05)) if r == MED else ("plaster", MUD[r])
        h = 2.3 if e == 2 else 2.8
        m.lathe(0, 0, 0, [(1.0, 0), (0.86, h * 0.5), (0.76, h)], cell, tint, 16, 6)
        m.round(0, h - 0.02, 0, 0.84, 0.12, 0.84, cell, 16, mul(tint, 1.05), skip=(), top="paving")
        n = 10
        for i in range(n):
            a = i * tau / n
            m.lathe(0.74 * cos(a), h + 0.08, 0.74 * sin(a), [(0.14, 0), (0.13, 0.22), (0, 0.36)] if r != MED else [(0.17, 0), (0.16, 0.26), (0, 0.27)], cell, mul(tint, 1.05), 6, 1)
        for i in range(10):
            a = (i + 0.5) * tau / 10
            m.beam((0.7 * cos(a), h * 0.82, 0.7 * sin(a)), (0.98 * cos(a), h * 0.82, 0.98 * sin(a)), 0.09)
        if r == STEPPE:                                      # Jurtendach als Ausguck
            m.lathe(0, h + 0.1, 0, [(0.5, 0), (0.5, 0.42)], "felt", (1.0, 0.9, 0.74), 12, 3)
            m.lathe(0, h + 0.5, 0, [(0.6, 0), (0, 0.42)], "felt", (1.0, 0.85, 0.66), 12, 3)
        else:
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((a * 0.42, h + 0.08, b * 0.42), (a * 0.42, h + 0.85, b * 0.42), 0.07)
            ridge_roof(m, 0, h + 0.85, 0, 0.95, 0.95, 0.42, 0.16, "thatch", OLD if e < 4 else STRAW, "x", 0.85)
        curtain(m, 0, 0.02, 0.985, 0.42, 0.68)
        top, edge = h - 0.35, 0.86
    for q, right in ((1, FRONT), (-1, BACK)):
        if e >= 4 or r in (MED, STEPPE):
            m.banner(0, top, q * edge, 0.46, 0.95, right)
        else:
            m.face([(-0.25, top, q * (edge + 0.03)), (0.25, top, q * (edge + 0.03)), (0.2, top - 0.6, q * (edge + 0.06)), (0, top - 0.8, q * (edge + 0.06)), (-0.2, top - 0.6, q * (edge + 0.06))], "cloth", player=True, outward=(0, 0, q))
    floor = 2.15 if r == EAST and e >= 4 else h + 0.08
    mark(m, 0.6 if r != STEPPE else 0.0, -0.6 if r != STEPPE else 0.0, e, 1.45 if e == 1 else 1.7 if r in (MED, STEPPE) or r == WEST and e == 4 else 2.2, floor)


BARRIER = 2.2                                                # Entwurfsmass gegenueber Spielmass bei Mauer und Tor


def wall(m, r, e):
    long, thick, h = 1.06 * BARRIER, 0.42 * BARRIER, (0.98 if e == 2 else 1.12) * BARRIER
    if r == MED or r == STEPPE or r == WEST and e == 4 or r == EAST and e == 4:
        cell, tint = {MED: ("rubble", mul(SAND, 1.05)), STEPPE: ("plaster", CLAY), WEST: ("plaster", ADOBE), EAST: ("plaster", RAMMED)}[r]
        m.box(0, 0, 0, long, h, thick * 0.9, cell, tint, top="paving", taper=0.0)
        for s in (-1, 1):                                    # Fuss und Brustwehr
            m.box(0, 0, s * thick * 0.42, long, 0.32, thick * 0.18, "rubble", mul(SAND, 0.9))
            if r == EAST:
                for k in range(5):
                    m.box(0, 0.45 + 0.42 * k, s * thick * 0.452, long, 0.04, 0.02, "plaster", mul(RAMMED, 0.72))
            elif e == 2 and r == MED:
                m.box(0, h, s * thick * 0.34, long, 0.2, thick * 0.2, cell, mul(tint, 1.06))
            else:
                for i in range(4):
                    x = -long / 2 + long * (i + 0.5) / 4
                    if r == MED:
                        m.box(x, h, s * thick * 0.35, long / 7, 0.36, thick * 0.2, cell, mul(tint, 1.08))
                    else:
                        m.lathe(x, h - 0.02, s * thick * 0.33, [(0.18, 0), (0.17, 0.2), (0, 0.4)], "plaster", mul(tint, 1.03), 7, 1)
        if r == EAST:
            ridge_roof(m, 0, h + 0.05, 0, long, thick * 0.9, 0.42, 0.0, "thatch", STRAW, "x", thick=0.05)
    else:
        deep = 0.0
        if e == 4:                                           # Holz-Erde-Mauer mit Steinfront
            deep = 0.85
            m.box(0, 0, 0, long, deep, thick, "rubble", 0.95, top="paving")
            for i in range(5):
                for s in (-1, 1):
                    m.beam((-long / 2 + long * (i + 0.5) / 5, 0.45, s * thick * 0.3), (-long / 2 + long * (i + 0.5) / 5, 0.45, s * (thick * 0.5 + 0.06)), 0.13)
        for z in ((-0.16, 0.16) if e == 2 else (-thick * 0.32, thick * 0.32)):
            n = 9
            for i in range(n):
                x = -long / 2 + long * (i + 0.5) / n
                k = h * (0.96 + 0.05 * ((i * 7 + (z > 0) * 3) % 4) / 3)
                m.lathe(x, deep * 0.9, z, [(0.145, 0), (0.135, k - deep), (0, k - deep + 0.26)], "beam", (1.4, 1.2, 0.98) if (i + (z > 0)) % 3 else (1.15, 1.0, 0.82), 7, 1)
        for q in (0.45, 0.78):
            for s in (-1, 1):
                m.beam((-long / 2, h * q if e == 2 else deep + (h - deep) * q, s * (0.33 if e == 2 else thick * 0.5)), (long / 2, h * q if e == 2 else deep + (h - deep) * q, s * (0.33 if e == 2 else thick * 0.5)), 0.09)
        if e == 4:
            m.box(0, deep + 0.75, 0, long, 0.08, thick * 0.5, "planks", 1.0, skip=())
    for q, right in ((1, FRONT), (-1, BACK)):
        z = q * (thick * 0.47 if r in (MED, STEPPE) or e == 4 else 0.38)
        m.banner(0, h * 0.86, z, 0.4, 0.8, right) if e >= 4 else shield(m, 0, h * 0.62, z, 0.2) if q > 0 else shield_back(m, 0, h * 0.62, z, 0.2)
    m.shrink, m.quarter = 1 / BARRIER, True


def shield_back(m, x, y, z, r):
    ring = [(x + r * cos(a * tau / 12), y + r * sin(a * tau / 12), z) for a in range(12)]
    m.face([(p[0], p[1], z - 0.012) for p in ring], "cloth", player=True, outward=(0, 0, -1))


def gate(m, r, e):
    """Torturm, Gegenpfosten und Sturz; Masse wie beim Tor der Epoche 6."""
    w, h = 0.9 * BARRIER, 1.42 * BARRIER
    x, mid = -1.95 * BARRIER, (-1.95 - 0.4) / 2 * BARRIER
    if r in (EUROPE, WEST) and not (r == WEST and e == 4) or r == EAST and e == 2:
        if e == 4:
            m.box(0, 0, 0, w, h * 0.4, w, "rubble", 0.95, taper=0.05)
        m.box(0, 0, 0, w * 0.86, h * 0.72, w * 0.86, "logs", 1.0)
        m.box(0, h * 0.72, 0, w, 0.1, w, "logs", 1.1, skip=())
        for s in (-1, 1):
            m.box(0, h * 0.75, s * w * 0.46, w, 0.42, 0.08, "logs", 1.05)
            m.box(s * w * 0.46, h * 0.75, 0, 0.08, 0.42, w, "logs", 1.05)
            for b in (-1, 1):
                m.beam((s * w * 0.42, h * 0.72, b * w * 0.42), (s * w * 0.42, h * 1.02, b * w * 0.42), 0.12)
        cell, tint = ("planks", BARK) if r == WEST else ("thatch", OLD if e == 2 else STRAW)
        ridge_roof(m, 0, h * 1.02, 0, w * 0.9, w * 0.9, 0.7, 0.14, cell, tint, "x", 0.85)
        m.beam((x, 0, 0), (x, 1.62 * BARRIER, 0), 0.36, 1.05)
        m.beam((x - 0.2, 1.5 * BARRIER, 0), (-0.4 * BARRIER, 1.5 * BARRIER, 0), 0.32, 1.05)
        ridge_roof(m, mid, 1.58 * BARRIER, 0, 1.65 * BARRIER, 0.36 * BARRIER, 0.42, 0.1, cell, tint, "x")
    else:
        cell, tint = {MED: ("rubble", mul(SAND, 1.05)), STEPPE: ("plaster", CLAY), WEST: ("plaster", ADOBE), EAST: ("plaster", RAMMED)}[r]
        m.box(0, 0, 0, w, h, w, cell, tint, taper=0.06, top="paving")
        if r == EAST:
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((a * w * 0.36, h, b * w * 0.36), (a * w * 0.36, h + 0.75, b * w * 0.36), 0.11, (0.8, 0.42, 0.28))
            ridge_roof(m, 0, h + 0.75, 0, w * 0.86, w * 0.86, 0.62, 0.16, "thatch", STRAW, "x", 0.85)
        else:
            for i in range(4):
                for s in (-1, 1):
                    k = -0.36 * w + 0.24 * w * i
                    for a, b in ((k, s * w * 0.4), (s * w * 0.4, k)):
                        m.box(a, h, b, w * 0.14, 0.34, w * 0.12, cell, mul(tint, 1.06)) if r == MED else m.lathe(a, h - 0.02, b, [(0.15, 0), (0.14, 0.18), (0, 0.36)], "plaster", mul(tint, 1.04), 6, 1)
        m.box(x, 0, 0, 0.2 * BARRIER, 1.5 * BARRIER, 0.4 * BARRIER, cell, tint)
        m.box(mid, 1.42 * BARRIER, 0, 1.62 * BARRIER, 0.2 * BARRIER, 0.36 * BARRIER, "ashlar" if r == MED else "beam", mul(SAND, 1.05) if r == MED else 1.05, skip=())
        if r == EAST:
            ridge_roof(m, mid, 1.63 * BARRIER, 0, 1.62 * BARRIER, 0.36 * BARRIER, 0.4, 0.1, "thatch", STRAW, "x")
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(0, 1.0 * BARRIER, q * 0.455 * BARRIER, 0.5, 1.15, right)
    m.shrink, m.quarter, m.centered = 1 / BARRIER, True, False


def gate_leaf(m, r, e):
    """Torfluegel aus Pfaehlen oder Bohlen; Ursprung wie beim Turm."""
    low, high, tall = -1.865 * BARRIER, -0.45 * BARRIER, 0.84 * BARRIER
    n = 11
    for i in range(n):
        x = low + (high - low) * (i + 0.5) / n
        if e == 2:
            m.lathe(x, 0, 0, [(0.135, 0), (0.13, tall - 0.18), (0, tall)], "beam", (1.35, 1.15, 0.95) if i % 3 else (1.1, 0.95, 0.8), 6, 1)
        else:
            m.box(x, 0, 0, (high - low) / n * 0.96, tall, 0.11, "planks", 1.0 + 0.1 * (i % 2), skip=(0,))
    for k in (0.2, 0.7):
        for s in (-1, 1):
            m.beam((low, tall * k, s * 0.12), (high, tall * k, s * 0.12), 0.1, 0.95)
    mid = (low + high) / 2
    shield(m, mid, tall * 0.46, 0.2, 0.26)
    shield_back(m, mid, tall * 0.46, -0.2, 0.26)
    m.shrink, m.quarter, m.centered = 1 / BARRIER, True, False


def dock(m, r, e):
    """Landeplatz: Bohlenstege auf Pfaehlen, Einbaeume oder Segelboot, Netze und Fisch."""
    top = 0.27
    cell = "logs" if e < 4 else "planks"
    for x, z, a, b in ((0, -1.45, 4.6, 1.7), (-1.72, 0.85, 1.05, 2.9), (1.72, 0.85, 1.05, 2.9)):
        m.box(x, top - 0.14, z, a, 0.14, b, cell, 1.0, skip=())
    for x, zs in ((-2.2, (-2.2, -0.8, 0.7, 2.2)), (2.2, (-2.2, -0.8, 0.7, 2.2)), (-1.24, (-0.6, 0.8, 2.2)), (1.24, (-0.6, 0.8, 2.2)), (0, (-0.68,))):
        for z in zs:
            m.beam((x, -0.5, z), (x, top + 0.28, z), 0.16, 0.95)
    dwell(m, r, e, -1.15, -1.72, 1.6, 1.2, False, True, top)
    if e >= 4:
        boat(m, 0.05, 0.85, angle=-pi / 2, s=1.1)
    else:
        for x, z, s in ((-0.35, 0.75, 1.15), (0.5, 1.1, 1.05)):
            dugout(m, x, z, -0.2, -pi / 2, s)
    fish_rack(m, 1.15, -1.6, 6, top)
    fish_rack(m, 1.7, 0.6, 5, top)
    for i in range(3):
        pot(m, 0.45 + 0.24 * i, -0.95, top, 0.9, False)
    for i in range(4):                                       # Netze zum Trocknen
        m.beam((-2.05, top, 1.0 + 0.32 * i), (-2.05, top + 0.55, 1.0 + 0.32 * i), 0.04)
    m.beam((-2.05, top + 0.55, 0.95), (-2.05, top + 0.55, 2.0), 0.035)
    for i in range(6):
        m.beam((-2.05, top + 0.5, 1.0 + 0.17 * i), (-1.8, top + 0.02, 1.05 + 0.17 * i), 0.018, (1.8, 1.6, 1.2))
    fire(m, 1.72, 1.9, top)
    mark(m, -1.72, 2.1, e, 1.5, top)
    mark(m, 2.0, -1.9, e, 1.5, top)


REGIONS = {"": EUROPE, "mediterranean/": MED, "central_asia/": STEPPE, "east_asia/": EAST, "north_america/": WEST}
STAGES = {house: (1, 2, 3, 4, 5), settlement: (1, 2, 3, 4, 5), town_center: (1, 2, 3, 4, 5), capitol: (1, 2, 3, 4, 5), temple: (1, 2, 3, 4, 5), barracks: (1, 2, 3, 4, 5),
          farm: (3, 4, 5), granary: (3, 4), university: (3, 4, 5), hospital: (3, 4, 5), stable: (3, 4, 5), fortress: (3, 4, 5), archery_range: (2, 3, 4, 5), siege_factory: (4, 5),
          tower: (1, 2, 4), wall: (2, 4), gate: (2, 4), gate_leaf: (2, 4), dock: (2, 3, 4, 5)}
DESIGNS = {}
for folder, region in REGIONS.items():
    for design, stages in STAGES.items():
        for number in stages:
            DESIGNS["%s%s_%02d" % (folder, design.__name__, number)] = lambda m, f=design, r=region, e=number: f(m, r, e)
