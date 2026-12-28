"""Hirsch, Elefant und Baugerueste fuer tools/textured_machines.py."""
from math import cos, pi, sin, tau

from textured_machines import BLACK, IRON, kit, mix

STEPS = 8


def ball(m, x, y, z, rx, ry, rz, tint, sides=12):
    """Rundes Gelenk; schliesst die Luecken zwischen den Teilen."""
    at = lambda i, k: (x + rx * sin(pi * i / 6) * sin(k * tau / sides), y + ry * sin(pi * i / 6) * cos(k * tau / sides), z - rz * cos(pi * i / 6))
    for i in range(6):
        for k in range(sides):
            u, v = pi * (i + 0.5) / 6, (k + 0.5) * tau / sides
            m.face([at(i, k), at(i, k + 1), at(i + 1, k + 1), at(i + 1, k)], "plaster", tint, outward=(sin(u) * sin(v), sin(u) * cos(v), -cos(u)))


def limb(m, name, x, z, hip, knee, thick, tint, phase, stride, bend, back, hoof=(0.15, 0.13, 0.11), seconds=1.0, sides=8):
    """Bein aus zwei Teilen, das beim Laufen schwingt und einknickt."""
    kz = z + (0.12 if back else -0.05) * hip
    m.node(name, (x, hip, z))
    m.pipe([(x, hip + thick * 0.4, z), (x, (hip + knee) / 2, (z + kz) / 2), (x, knee, kz)], [thick * 1.5, thick * 1.2, thick * 0.75], "plaster", tint, sides)
    ball(m, x, hip + thick * 0.4, z, thick * 1.5, thick * 2.3, thick * 1.6, tint, sides + 2)
    m.node(name + "u", (x, knee, kz), name)
    ball(m, x, knee, kz, thick * 0.8, thick * 0.85, thick * 0.8, tint, sides)
    ball(m, x, thick * 0.95, z, thick * 0.69, thick * 0.7, thick * 0.69, tint, sides)
    m.pipe([(x, knee, kz), (x, knee * 0.5, (kz + z) / 2), (x, thick * 0.9, z)], [thick * 0.75, thick * 0.62, thick * 0.66], "plaster", tint, sides)
    m.pipe([(x, thick * 0.95, z), (x, 0.0, z - thick * 0.15)], [thick * 0.7, thick * 0.85], "plaster", hoof, sides)
    m.use()
    keys = [(seconds * i / STEPS, tau * i / STEPS + phase) for i in range(STEPS + 1)]
    m.turn_keys("walk", name, "x", [(t, stride * sin(a)) for t, a in keys])
    m.turn_keys("walk", name + "u", "x", [(t, -bend * max(0.0, cos(a))) for t, a in keys])
    m.length["walk"] = seconds


def soft(rings, steps=3):
    """Weitere Ringe zwischen den Vorgaben, damit der Koerper rund wird (Catmull-Rom)."""
    out = []
    for i in range(len(rings) - 1):
        a, b, c, d = rings[max(0, i - 1)], rings[i], rings[i + 1], rings[min(len(rings) - 1, i + 2)]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - u) * t * t + (3 * q - p - 3 * r + u) * t ** 3) for p, q, r, u in zip(a, b, c, d)))
    return out + [rings[-1]]


def finish(m, amount, folds=0.0):
    """Weiche Kanten und lebendige Haut: gemeinsame Normalen an gleichen Punkten, dazu Flecken und Falten als Farbe."""
    def skin(p):
        spots = sin(p[0] * 2.3 + sin(p[1] * 1.9)) * sin(p[1] * 2.7 + sin(p[2] * 2.1)) * sin(p[2] * 2.9 + sin(p[0] * 1.7))
        crease = max(0.0, sin(p[1] * 17 + 2.5 * sin(p[2] * 2.2) + 1.5 * sin(p[0] * 3.1))) ** 4
        return 1.0 + amount * spots - folds * crease
    for name, node in m.nodes.items():
        part, near = node["parts"]["Bauwerk"], {}
        for p, n, _, _ in part:
            near.setdefault(tuple(round(c, 3) for c in p), []).append(n)
        def normal(p, n):
            close = [q for q in near[tuple(round(c, 3) for c in p)] if kit.dot(q, n) > 0.45]
            return kit.unit(tuple(sum(q[i] for q in close) for i in range(3)))
        part[:] = [(p, normal(p, n), uv, tuple(max(0.0, min(1.0, c * (1.0 if name.startswith("Ohr") else skin(p)))) for c in color)) for p, n, uv, color in part]


def deer(m):
    fur, belly, dark = (0.6, 0.4, 0.24), (0.86, 0.76, 0.62), (0.4, 0.26, 0.16)
    m.oval([(-1.75, 3.05, 0.3, 0.4), (-1.35, 2.85, 0.56, 0.72), (-0.4, 2.75, 0.6, 0.72), (0.7, 2.85, 0.58, 0.68), (1.5, 2.95, 0.5, 0.6), (1.95, 3.0, 0.2, 0.28)], "plaster", fur, 12)
    m.oval([(-1.2, 2.38, 0.3, 0.26), (-0.2, 2.25, 0.4, 0.27), (1.0, 2.42, 0.3, 0.25)], "plaster", belly, 10)
    for s in (-1, 1):                                        # helle Flecken auf dem Ruecken
        for i in range(5):
            z = -0.8 + i * 0.45
            m.pipe([(s * 0.36, 3.28 + 0.03 * (i % 2), z), (s * 0.4, 3.31 + 0.03 * (i % 2), z)], 0.07, "plaster", belly, 6)
    m.node("Hals", (0, 3.0, -1.5))
    m.pipe([(0, 2.9, -1.4), (0, 3.6, -2.0), (0, 4.25, -2.3)], [0.5, 0.34, 0.27], "plaster", fur, 10)
    m.pipe([(0, 2.75, -1.72), (0, 3.4, -2.2), (0, 4.0, -2.45)], [0.26, 0.2, 0.14], "plaster", belly, 8)
    m.oval([(-3.32, 4.12, 0.1, 0.09), (-3.2, 4.15, 0.14, 0.14), (-2.75, 4.28, 0.2, 0.21), (-2.4, 4.4, 0.27, 0.3), (-2.05, 4.38, 0.16, 0.2)], "plaster", fur, 10)
    m.oval([(-3.36, 4.15, 0.07, 0.06), (-3.27, 4.16, 0.11, 0.1)], "plaster", BLACK, 8)
    for s in (-1, 1):
        m.pipe([(s * 0.21, 4.45, -2.55), (s * 0.27, 4.46, -2.55)], 0.055, "plaster", (0.04, 0.03, 0.03), 7)
        m.pipe([(s * 0.2, 4.55, -2.2), (s * 0.45, 4.7, -2.12), (s * 0.68, 4.78, -2.08)], [0.07, 0.14, 0.02], "plaster", dark, 6)
        bone = (0.72, 0.6, 0.44)                             # Geweih
        main = [(s * 0.12, 4.65, -2.3), (s * 0.35, 5.05, -2.15), (s * 0.72, 5.45, -2.2), (s * 0.8, 5.95, -2.45)]
        m.pipe(main, [0.08, 0.07, 0.055, 0.015], "plaster", bone, 6)
        for a, b in ((main[1], (s * 0.3, 5.3, -2.65)), (main[2], (s * 1.05, 5.85, -2.0)), (main[2], (s * 0.55, 5.85, -2.6))):
            m.pipe([a, b], [0.05, 0.012], "plaster", bone, 5)
    m.use()
    m.turn_keys("walk", "Hals", "x", [(i / 4, 0.06 * sin(tau * i / 2)) for i in range(5)])
    m.pipe([(0, 3.15, 1.85), (0, 2.95, 2.12), (0, 2.65, 2.15)], [0.12, 0.13, 0.03], "plaster", belly, 7)
    for name, x, z, phase, back in (("VL", -0.33, -1.2, 0, False), ("VR", 0.33, -1.2, pi, False), ("HL", -0.34, 1.35, pi, True), ("HR", 0.34, 1.35, 0, True)):
        limb(m, name, x, z, 2.4 if not back else 2.55, 1.25, 0.2, fur, phase, 0.48, 0.75, back)
    finish(m, 0.12)


def elephant(m):
    """Afrikanischer Elefant: gewoelbter Ruecken, hohe Stirn, grosse Ohren, Saeulenbeine."""
    hide, pale, ivory = (0.47, 0.43, 0.39), (0.6, 0.5, 0.45), (0.93, 0.87, 0.72)
    dark = mix(hide, BLACK, 0.35)
    m.oval(soft([(-2.35, 4.35, 0.7, 0.9), (-1.7, 4.4, 1.22, 1.5), (-0.7, 4.12, 1.5, 1.62), (0.4, 4.02, 1.62, 1.68), (1.4, 4.2, 1.5, 1.64), (2.15, 4.15, 1.2, 1.45), (2.7, 3.95, 0.75, 1.0), (2.95, 3.85, 0.25, 0.4)]), "plaster", hide, 22)
    m.node("Kopf", (0, 4.7, -2.1))
    m.oval(soft([(-4.0, 4.3, 0.36, 0.45), (-3.8, 4.6, 0.6, 0.85), (-3.35, 4.95, 0.8, 1.15), (-2.75, 5.05, 0.92, 1.25), (-2.1, 4.75, 0.95, 1.2), (-1.5, 4.45, 0.8, 1.0)]), "plaster", hide, 18)
    m.oval(soft([(-3.75, 3.72, 0.16, 0.12), (-3.35, 3.72, 0.36, 0.3), (-2.8, 3.95, 0.5, 0.5), (-2.3, 4.2, 0.4, 0.4)]), "plaster", hide, 12)
    for s in (-1, 1):
        m.pipe([(s * 0.6, 4.86, -3.52), (s * 0.77, 4.88, -3.56)], 0.15, "plaster", dark, 10)      # Augenhoehle
        m.pipe([(s * 0.7, 4.87, -3.55), (s * 0.8, 4.89, -3.58)], 0.075, "plaster", (0.03, 0.02, 0.02), 8)
        tusk = soft([(s * 0.42, 4.12, -3.55), (s * 0.58, 3.55, -4.05), (s * 0.66, 3.2, -4.6), (s * 0.62, 3.2, -5.1), (s * 0.5, 3.45, -5.45)], 2)
        m.pipe(tusk[:2], 0.24, "plaster", hide, 10)
        m.pipe(tusk, [0.17 - 0.155 * (i / (len(tusk) - 1)) ** 1.5 for i in range(len(tusk))], "plaster", ivory, 10)
    for s in (-1, 1):                                        # Ohren als eigene Teile, sie wedeln
        name = "OhrL" if s < 0 else "OhrR"
        m.node(name, (s * 0.8, 5.1, -2.55), "Kopf")
        edge = soft([(0.0, 0.75), (0.45, 1.05), (0.95, 1.05), (1.35, 0.7), (1.45, 0.1), (1.25, -0.5), (0.9, -1.05), (0.55, -1.35), (0.32, -0.95), (0.0, -0.6)], 2)
        place = lambda u, v, lift: (s * (0.74 + u * 0.93), 5.1 + v, -2.6 + u * 0.5 + 0.09 * sin(v * 3.2 + u * 2.0) - lift)
        for lift, tint, way in ((0.05, pale, -1), (-0.05, hide, 1)):
            for q, r in zip(edge, edge[1:]):
                mid = (0.5, 0.0)
                half = lambda p: (mid[0] + (p[0] - mid[0]) * 0.55, mid[1] + (p[1] - mid[1]) * 0.55)
                a, b = half(q), half(r)
                m.face([place(*q, lift), place(*r, lift), place(*b, lift + 0.07 * way * -1), place(*a, lift + 0.07 * way * -1)], "plaster", tint, outward=(0, 0, way))
                m.face([place(*a, lift + 0.07 * way * -1), place(*b, lift + 0.07 * way * -1), place(*mid, lift + 0.1 * way * -1)], "plaster", tint, outward=(0, 0, way))
        m.pipe([place(*p, 0.0) for p in edge], 0.065, "plaster", hide, 6)
        m.turn_keys("walk", name, "y", [(1.4 * i / 8, s * 0.16 * sin(tau * i / 8)) for i in range(9)])
    m.node("Ruessel", (0, 4.4, -3.8), "Kopf")
    ball(m, 0, 4.5, -3.72, 0.56, 0.62, 0.56, hide, 14)
    path = soft([(0, 4.75, -3.5), (0, 3.95, -4.2), (0, 3.0, -4.42), (0, 2.0, -4.4), (0, 1.2, -4.42), (0, 0.78, -4.72), (0, 0.95, -5.08)], 4)
    m.pipe(path, [0.55 - 0.4 * (i / (len(path) - 1)) ** 0.75 for i in range(len(path))], "plaster", hide, 14)
    for i in range(3, len(path) - 3, 2):                     # Querfalten
        r, p, q = 0.55 - 0.4 * (i / (len(path) - 1)) ** 0.75, path[i], path[i + 1]
        m.pipe([p, tuple(p[k] + (q[k] - p[k]) * 0.3 for k in range(3))], r * 1.025, "plaster", mix(hide, BLACK, 0.16), 14)
    m.use()
    m.turn_keys("walk", "Kopf", "x", [(i / 4 * 1.4, 0.05 * sin(tau * i / 2)) for i in range(5)])
    m.turn_keys("walk", "Ruessel", "z", [(i / 4 * 1.4, 0.14 * sin(tau * i / 4)) for i in range(5)])
    m.pipe([(0, 4.5, 2.7), (0, 3.7, 3.08), (0, 2.6, 3.0)], [0.13, 0.08, 0.05], "plaster", hide, 8)
    m.pipe([(0, 2.65, 3.0), (0, 2.4, 3.0), (0, 2.1, 2.98)], [0.05, 0.12, 0.02], "plaster", BLACK, 7)
    for name, x, z, phase, back in (("VL", -0.88, -1.45, 0, False), ("VR", 0.88, -1.45, pi, False), ("HL", -0.88, 1.75, pi * 1.5, True), ("HR", 0.88, 1.75, pi * 0.5, True)):
        limb(m, name, x, z, 2.9, 1.5, 0.52, hide, phase, 0.3, 0.45, back, mix(hide, BLACK, 0.2), 1.4, 14)
        m.use(name + "u")
        for i in (-1, 0, 1):                                 # Zehennaegel
            m.pipe([(x + i * 0.24, 0.1, z - 0.46 + 0.07 * abs(i)), (x + i * 0.25, 0.1, z - 0.54 + 0.07 * abs(i))], [0.11, 0.08], "plaster", (0.8, 0.72, 0.6), 7)
    finish(m, 0.1, 0.16)


def wooden_scaffold(m, tied):
    """Holzgeruest: gebundene Stangen (frueh) oder gezimmerte Balken mit Bohlen, Leiter und Kran."""
    e, levels = 4.6, (2.8, 5.4)
    posts = [(x, z) for x in (-e, 0, e) for z in (-e, 0, e) if x or z]
    for i, (x, z) in enumerate(posts):
        lean = 0.12 * (1 if i % 2 else -1) if tied else 0.0
        if tied:
            m.pipe([(x, 0, z), (x + lean, 7.0 + 0.5 * (i % 3), z - lean)], [0.17, 0.11], "beam", 1.15, 6)
        else:
            m.beam((x, 0, z), (x, 7.4, z), 0.26, 1.05)
    for y in levels:
        for s in (-1, 1):
            for a, b in (((-e - 0.4, y, s * e), (e + 0.4, y, s * e)), ((s * e, y, -e - 0.4), (s * e, y, e + 0.4))):
                m.pipe([a, b], 0.11, "beam", 1.1, 5) if tied else m.beam(a, b, 0.2, 1.0)
            if tied:
                for x in (-e, 0, e):
                    m.pipe([(x, y - 0.14, s * e), (x, y + 0.14, s * e)], 0.2, "canvas", (0.75, 0.62, 0.42), 7)
        m.box(0, y + 0.1, -e, 2 * e, 0.12, 1.1, "deck", 0.9, skip=())
        m.box(e, y + 0.1, 0, 1.1, 0.12, 2 * e, "deck", 0.85, skip=())
    if not tied:
        for s in (-1, 1):
            m.beam((s * e, 0.2, -e), (s * e, 5.4, 0), 0.16, 0.85)
            m.beam((-e, 0.2, s * e), (0, 5.4, s * e), 0.16, 0.85)
        m.beam((e, 7.4, -e), (e, 9.0, -e), 0.24, 0.95)       # Kranbaum mit Last
        m.beam((e, 8.8, -e), (e - 2.8, 8.8, -e), 0.2, 0.95)
        m.rope((e - 2.6, 8.7, -e), (e - 2.6, 6.6, -e), 0.05)
        m.box(e - 2.6, 5.9, -e, 0.8, 0.7, 0.8, "beam", 1.2, skip=())
    for x in (-1.9, -1.2):                                   # Leiter
        m.pipe([(x, 0, -e - 1.3), (x, 5.9, -e - 0.55)], 0.07, "beam", 1.2, 5)
    for i in range(9):
        t = (i + 0.7) / 9.5
        m.pipe([(-1.95, 5.9 * t, -e - 1.3 + 0.75 * t), (-1.15, 5.9 * t, -e - 1.3 + 0.75 * t)], 0.05, "beam", 1.2, 4)
    for x, z in ((3.0, 3.2), (-3.2, 3.4)):                   # Baustoffe
        for i in range(3):
            m.pipe([(x - 1.0, 0.16 + (i == 2) * 0.28, z + (i % 2) * 0.34 - (i == 2) * -0.17), (x + 1.0, 0.16 + (i == 2) * 0.28, z + (i % 2) * 0.34 - (i == 2) * -0.17)], 0.16, "beam", 1.2, 7)
    m.box(-e + 0.05, 5.55, 0, 0.08, 1.3, 2.4, "cloth", 1.0, skip=(), player=True)


def steel_scaffold(m):
    """Stahlrohrgeruest mit Laufrosten, Netz und Turmdrehkran."""
    e, tube = 4.6, (0.66, 0.68, 0.7)
    for x in (-e, -e / 3, e / 3, e):
        for z in (-e, e):
            for deep in (0, 1.0):
                m.pipe([(x, 0, z - deep * (1 if z > 0 else -1)), (x, 8.2, z - deep * (1 if z > 0 else -1))], 0.07, "plaster", tube, 6)
    for z in (-e / 3, e / 3):
        for x in (-e, e):
            for deep in (0, 1.0):
                m.pipe([(x - deep * (1 if x > 0 else -1), 0, z), (x - deep * (1 if x > 0 else -1), 8.2, z)], 0.07, "plaster", tube, 6)
    for y in (2.4, 4.8, 7.2):
        for s in (-1, 1):
            m.box(0, y, s * (e - 0.5), 2 * e, 0.1, 1.0, "grip", (0.75, 0.76, 0.76), skip=())
            m.box(s * (e - 0.5), y, 0, 1.0, 0.1, 2 * e - 2, "grip", (0.75, 0.76, 0.76), skip=())
            for h in (0.5, 0.95):
                m.pipe([(-e, y + h, s * e), (e, y + h, s * e)], 0.05, "plaster", (0.9, 0.66, 0.2), 5)
                m.pipe([(s * e, y + h, -e), (s * e, y + h, e)], 0.05, "plaster", (0.9, 0.66, 0.2), 5)
    for s in (-1, 1):
        m.pipe([(-e, 0.1, s * e), (-e / 3, 4.8, s * e)], 0.05, "plaster", tube, 5)
        m.pipe([(e, 0.1, s * e), (e / 3, 4.8, s * e)], 0.05, "plaster", tube, 5)
    for a, b in ((-e, -e / 3), (e / 3, e)):                  # Planen in Spielerfarbe
        m.box((a + b) / 2, 4.95, -e - 0.06, b - a - 0.2, 2.1, 0.04, "cloth", 1.0, skip=(), player=True)
    c, yellow = (3.2, 3.0), (0.92, 0.7, 0.18)                # Kran
    for x in (-0.3, 0.3):
        for z in (-0.3, 0.3):
            m.pipe([(c[0] + x, 0, c[1] + z), (c[0] + x, 11.5, c[1] + z)], 0.07, "plaster", yellow, 5)
    for i in range(9):
        y, s = 0.4 + i * 1.22, 1 if i % 2 else -1
        for z in (-0.3, 0.3):
            m.pipe([(c[0] - 0.3 * s, y, c[1] + z), (c[0] + 0.3 * s, y + 1.2, c[1] + z)], 0.04, "plaster", yellow, 4)
        for x in (-0.3, 0.3):
            m.pipe([(c[0] + x, y, c[1] - 0.3 * s), (c[0] + x, y + 1.2, c[1] + 0.3 * s)], 0.04, "plaster", yellow, 4)
    m.box(c[0], 11.4, c[1], 0.9, 0.8, 0.9, "steel", yellow, skip=())
    for z in (-0.22, 0.22):
        m.pipe([(c[0] + 1.6, 12.1, c[1] + z), (c[0] - 7.0, 12.1, c[1] + z)], 0.07, "plaster", yellow, 5)
    m.pipe([(c[0] + 1.6, 12.6, c[1]), (c[0] - 7.0, 12.55, c[1])], 0.07, "plaster", yellow, 5)
    for i in range(9):
        x = c[0] - 0.6 - i * 0.75
        m.pipe([(x, 12.1, c[1] - 0.22), (x - 0.37, 12.57, c[1]), (x - 0.75, 12.1, c[1] + 0.22)], 0.035, "plaster", yellow, 4)
    m.box(c[0] + 1.3, 11.6, c[1], 0.7, 0.9, 0.8, "plaster", (0.5, 0.5, 0.5), skip=())
    m.rope((c[0] - 5.2, 12.1, c[1]), (c[0] - 5.2, 9.2, c[1]), 0.04, IRON)
    m.box(c[0] - 5.2, 8.6, c[1], 1.6, 0.3, 0.5, "steel", (0.62, 0.4, 0.28), skip=())


DESIGNS = {"tier_deer": deer, "tier_elephant": elephant, "geruest_stangen": lambda m: wooden_scaffold(m, True),
           "geruest_balken": lambda m: wooden_scaffold(m, False), "geruest_stahl": steel_scaffold}
