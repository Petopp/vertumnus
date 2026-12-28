#!/usr/bin/env python3
"""Fusssoldaten aus Teilen von 0 A.D. (CC BY-SA 3.0, Wildfire Games) und selbst gebauten Waffen.

Benutzt die Umwandlung aus zeroad_buerger.py. Aufruf im Projektordner:
python3 tools/zeroad_soldaten.py [club_man ...]   Ausgabe: assets/models/soldier_<Einheit>.gltf
"""
import math, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buerger_kleidung as kleidung
import zeroad_buerger as basis
from buerger_kleidung import Mesh, P, SKIN, cloth, fur, noise
from zeroad_buerger import CONVERTED, PROPS, SKINS, haired, tint

FIGHT = "animation/biped/infantry/"
DEATH = ("die", FIGHT + "death_a.dae", None, None)
PERIOD, HIT = 1.25, 0.55 / 1.25      # wie ATTACK_PERIOD und WINDUP in world.gd: so lange dauert ein Angriff, dann trifft er


class Atlas(basis.Atlas):
    """Wie beim Buerger, aber Helm und Farbtafel haben eigene Felder."""
    CELLS = {"body": (0, 0, 256), "head": (256, 0, 128), "own": (384, 0, 128), "hat": (256, 128, 128)}


# --- Formen. Waffen liegen laengs der z-Achse, Schilde und Boegen zeigen nach -y ---
def tube(m, path, thick, color, sides=6):
    """Rundstab entlang von Punkten; thick: eine Dicke oder je Punkt eine."""
    sizes = thick if isinstance(thick, (list, tuple)) else [thick] * len(path)
    rings = []
    for i, p in enumerate(path):
        a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
        along = basis.unit([b[k] - a[k] for k in range(3)])
        side = [1.0, 0.0, 0.0] if abs(along[0]) < 0.9 else [0.0, 1.0, 0.0]
        dot = sum(side[k] * along[k] for k in range(3))
        u = basis.unit([side[k] - dot * along[k] for k in range(3)])
        v = [along[1] * u[2] - along[2] * u[1], along[2] * u[0] - along[0] * u[2], along[0] * u[1] - along[1] * u[0]]
        ring = []
        for k in range(sides):
            angle = 2 * math.pi * k / sides
            n = [u[j] * math.cos(angle) + v[j] * math.sin(angle) for j in range(3)]
            ring.append(([p[j] + n[j] * sizes[i] for j in range(3)], n))
        rings.append(ring)
    for low, high in zip(rings, rings[1:]):
        for k in range(sides):
            four = [low[k], low[(k + 1) % sides], high[(k + 1) % sides], high[k]]
            m.quad([p for p, _ in four], [n for _, n in four], color)
    return m


def lean(m, angle, shift):
    """Teil seitlich neigen (um die y-Achse) und verschieben."""
    c, s = math.cos(angle), math.sin(angle)
    m.tris = [[(i, [p[0] * c - p[2] * s + shift[0], p[1] + shift[1], p[0] * s + p[2] * c + shift[2]],
                [n[0] * c - n[2] * s, n[1], n[0] * s + n[2] * c], uv) for i, p, n, uv in tri] for tri in m.tris]
    return m


def club():
    """Knorrige Keule, zum Ende hin dicker, mit eingesetzten Feuersteinen."""
    m = tube(Mesh(), [(0, 0, -0.45), (0, 0, 0.2), (0.03, 0, 0.8), (0, 0.02, 1.25), (0, 0, 1.6), (0, 0, 1.74)],
             [0.06, 0.055, 0.1, 0.19, 0.21, 0.08], "wood", 7)
    tube(m, [(0, 0, -0.3), (0, 0, 0.2)], 0.075, "sinew", 6)
    for turn, height in ((0.4, 1.1), (2.0, 1.45), (3.3, 1.2), (4.6, 1.5), (5.6, 1.3)):
        out = (math.cos(turn), math.sin(turn))
        tube(m, [(out[0] * 0.12, out[1] * 0.12, height), (out[0] * 0.36, out[1] * 0.36, height + 0.05)], [0.075, 0.005], "flint", 4)
    return m


def aspis():
    """Gewoelbter Rundschild: Flaeche in Spielerfarbe, Rand und Mittelscheibe aus Bronze."""
    m = Mesh()

    def color(ring, turn):
        if ring == 0:
            return "bronze"
        if ring == 3:
            return "bronze"
        return "bronze" if ring == 2 and int(turn * 16) % 2 else "player"
    m.lathe([(0.0, 0.0, -0.3), (0.2, 0.2, -0.28), (0.55, 0.55, -0.2), (0.8, 0.8, -0.08), (0.98, 0.98, -0.02)], color, sides=16, axis=1)
    return m.lathe([(0.98, 0.98, -0.02), (0.75, 0.75, -0.02), (0.0, 0.0, -0.2)], "leather", sides=16, axis=1)


def spear(front, back, ahead=1.0, thick=0.045, metal="steel", end="bronze_dark"):
    """ahead: 1 = Spitze bei +z, -1 = Spitze bei -z."""
    m = tube(Mesh(), [(0, 0, -back * ahead), (0, 0, front * ahead)], thick, "yew")
    tube(m, [(0, 0, front * ahead), (0, 0, (front + 0.12) * ahead), (0, 0, (front + 0.5) * ahead)], [0.05, 0.11, 0.004], metal, 4)
    return tube(m, [(0, 0, -back * ahead), (0, 0, -(back + 0.25) * ahead)], [0.06, 0.01], end, 4)


def pilum():
    """Wurfspeer: Holzschaft, langer duenner Eisenhals."""
    m = tube(Mesh(), [(0, 0, -1.6), (0, 0, 1.2)], 0.05, "yew")
    m.box((-0.07, -0.05, 1.0), (0.07, 0.05, 1.3), "wood_dark")
    tube(m, [(0, 0, 1.3), (0, 0, 2.4)], 0.025, "steel_dark", 4)
    return tube(m, [(0, 0, 2.38), (0, 0, 2.7)], [0.06, 0.003], "steel", 4)


def bow(half=2.0, curl=0.0, color="yew"):
    """half: halbe Laenge; curl: Enden biegen sich nach vorn zurueck (Kompositbogen)."""
    steps = [i / 6 for i in range(-6, 7)]
    limb = [(0, 0.55 * t * t - curl * max(0.0, abs(t) - 0.6) ** 2, half * t) for t in steps]
    m = tube(Mesh(), limb, [0.055 - 0.035 * abs(t) for t in steps], color, 5)
    tube(m, [(0, 0, -0.17), (0, 0, 0.17)], 0.07, "leather", 6)
    return tube(m, [limb[0], limb[-1]], 0.012, "string", 3)


def arrow():
    m = tube(Mesh(), [(0, 0.1, 0), (0, -1.75, 0)], 0.02, "string", 4)
    tube(m, [(0, -1.75, 0), (0, -1.95, 0)], [0.05, 0.003], "steel_dark", 4)
    return m.box((-0.06, -0.12, -0.006), (0.06, 0.1, 0.006), "white")


def quiver():
    m = tube(Mesh(), [(0, 0, -0.75), (0, 0, 0.5)], [0.13, 0.17], "leather", 8)
    tube(m, [(0, 0, 0.42), (0, 0, 0.52)], 0.185, "player", 8)
    for x, y in ((-0.07, 0.0), (0.06, 0.05), (0.03, -0.07), (-0.02, 0.09)):
        tube(m, [(x, y, 0.3), (x, y, 0.78)], 0.018, "string", 3)
        m.box((x - 0.05, y - 0.006, 0.62), (x + 0.05, y + 0.006, 0.8), "white")
    return lean(m, 0.42, (-0.05, 0.06, -0.4))


def rock():
    return tube(Mesh(), [(0.02, -0.05, -0.22), (0, -0.06, -0.1), (-0.02, -0.04, 0.08), (0.02, -0.06, 0.24), (0, -0.05, 0.3)],
                [0.05, 0.21, 0.25, 0.17, 0.04], "flint", 6)


def log():
    """Baumstamm mit Astansaetzen und hellem Schnitt."""
    m = tube(Mesh(), [(0, 0, -0.6), (0, 0, 0.5), (0.04, 0, 1.4), (0, 0, 2.6)], [0.11, 0.13, 0.24, 0.27], "wood_dark", 8)
    m.lathe([(0.27, 0.27, 2.6), (0.0, 0.0, 2.61)], "bone", sides=8)
    for turn, height in ((0.5, 1.3), (2.6, 1.9), (4.4, 2.2)):
        out = (math.cos(turn), math.sin(turn))
        tube(m, [(out[0] * 0.15, out[1] * 0.15, height), (out[0] * 0.42, out[1] * 0.42, height + 0.14)], [0.08, 0.05], "wood", 5)
    return m


def hanging(m):
    """Um die Hand auf den Kopf gedreht: haengt nach unten."""
    return lean(m, math.pi, (0.0, 0.0, 0.0))


def sling(loaded):
    """Schleuder: zwei Schnuere, am Ende der Lederbeutel, wahlweise mit Stein."""
    m = Mesh()
    if loaded:
        return tube(m, [(0, 0, 0.98), (0, 0, 1.08), (0, 0, 1.18)], [0.03, 0.09, 0.03], "flint", 5)
    for x in (-0.05, 0.05):
        tube(m, [(0, 0, 0), (x, 0, 1.0)], 0.014, "sinew", 3)
    return m.lathe([(0.02, 0.02, 1.17), (0.1, 0.07, 1.08), (0.1, 0.07, 1.0), (0.02, 0.02, 0.96)], "leather", sides=6)


def mace():
    m = tube(Mesh(), [(0, 0, -0.35), (0, 0, 1.25)], 0.05, "wood_dark")
    tube(m, [(0, 0, -0.2), (0, 0, 0.15)], 0.065, "leather")
    m.lathe([(0.05, 0.05, 1.0), (0.19, 0.19, 1.1), (0.22, 0.22, 1.24), (0.17, 0.17, 1.38), (0.0, 0.0, 1.45)], "bronze", sides=8)
    for i in range(6):
        out = (math.cos(i * math.pi / 3), math.sin(i * math.pi / 3))
        tube(m, [(out[0] * 0.17, out[1] * 0.17, 1.24), (out[0] * 0.33, out[1] * 0.33, 1.24)], [0.06, 0.005], "bronze_dark", 4)
    return m


def sword(length, width, metal="steel", guard=0.2, grip=0.3, taper=0.8):
    """Klinge laengs +z; der Griff reicht um grip nach hinten."""
    m = Mesh()
    w = width / 2
    m.prism([(0.14, -w), (0.14, w), (length * 0.8, w * taper), (length, 0.0), (length * 0.8, -w * taper)], 1, 0.035, metal)
    tube(m, [(0, 0, -grip), (0, 0, 0.12)], 0.045, "leather")
    m.lathe([(0.0, 0.0, -grip - 0.13), (0.08, 0.08, -grip - 0.06), (0.0, 0.0, -grip)], "bronze", sides=6)
    return m.box((-guard, -0.04, 0.1), (guard, 0.04, 0.16), "bronze")


def battle_axe():
    m = tube(Mesh(), [(0, 0, -0.4), (0, 0, 1.75)], 0.045, "wood")
    m.prism([(1.42, 0.05), (1.22, 0.5), (1.5, 0.58), (1.78, 0.46), (1.62, 0.05), (1.62, -0.12), (1.44, -0.12)], 1, 0.07, "steel")
    return m


def crossbow():
    """Armbrust: Schaft nach vorn (-y), Bogen quer."""
    m = Mesh().box((-0.055, -1.25, 0.05), (0.055, 0.5, 0.19), "wood")
    m.box((-0.07, 0.3, -0.04), (0.07, 0.62, 0.19), "wood_dark").box((-0.02, -0.1, -0.12), (0.02, 0.0, 0.06), "steel_dark")
    limb = [(0.85 * t, -1.2 + 0.32 * t * t, 0.13) for t in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)]
    tube(m, limb, [0.03, 0.045, 0.06, 0.065, 0.06, 0.045, 0.03], "steel_dark", 5)
    tube(m, [limb[0], (0, -0.45, 0.2), limb[-1]], 0.012, "string", 3)
    return tube(m, [(-0.09, -1.28, 0.1), (-0.09, -1.5, 0.05), (0.09, -1.5, 0.05), (0.09, -1.28, 0.1)], 0.022, "steel_dark", 4)


def bolt():
    m = tube(Mesh(), [(0, -0.45, 0.215), (0, -1.35, 0.215)], 0.02, "bone", 4)
    return tube(m, [(0, -1.35, 0.215), (0, -1.5, 0.215)], [0.045, 0.003], "steel", 4)


def shield(half_x, half_z, bulge, color, wrap=0.0, boss="bronze", sides=16, square=1.0):
    """Schild nach -y. bulge: Woelbung, wrap: seitlich um den Mann gebogen, color(Ring 0-3, Winkel 0-1, x, z)."""
    m = Mesh()
    rings = (0.0, 0.3, 0.6, 0.88, 1.0)

    def place(ring, k, back):
        angle = 2 * math.pi * k / sides
        c, s = math.cos(angle), math.sin(angle)
        x = half_x * ring * math.copysign(abs(c) ** square, c)
        z = half_z * ring * math.copysign(abs(s) ** square, s)
        return [x, -bulge * (1 - ring * ring) + wrap * (x / half_x) ** 2 + back, z]
    for i in range(4):
        for k in range(sides):
            for back in (0.0, 0.035):
                four = [place(rings[i], k, back), place(rings[i], k + 1, back), place(rings[i + 1], k + 1, back), place(rings[i + 1], k, back)]
                normals = [basis.unit([p[0] * (bulge + 0.1) / half_x, -1.0, p[2] * (bulge + 0.1) / half_z]) for p in four]
                if back:
                    normals = [[-v for v in n] for n in normals]
                middle = [sum(p[j] for p in four) / 4 for j in range(3)]
                m.quad(four, normals, "wood_dark" if back else color(i, (k + 0.5) / sides, middle[0] / half_x, middle[2] / half_z))
    if boss:
        m.lathe([(0.17, 0.17, -bulge + 0.02), (0.12, 0.12, -bulge - 0.1), (0.0, 0.0, -bulge - 0.14)], boss, sides=8, axis=1)
    return m


def wicker(ring, turn, _x, _z):
    if ring == 3:
        return "leather"
    return "player" if ring == 0 else ("straw" if (int(turn * 16) + ring) % 2 else "wood")


def rayed(ring, turn, _x, _z):
    return "bronze" if ring == 3 or ring == 1 and int(turn * 16) % 2 else "player"


def quartered(ring, turn, _x, _z):
    return "steel_dark" if ring == 3 else ("player" if int(turn * 8) % 2 else "bone")


def roman(ring, turn, x, z):
    if ring == 3:
        return "bronze"
    return "bronze" if abs(x) < 0.1 or ring == 1 and int(turn * 16) % 4 in (1, 2) else "player"


def gaulish(ring, _turn, x, _z):
    if ring == 3:
        return "leather"
    return "bronze" if abs(x) < 0.12 else ("player" if ring < 2 else "bone" if ring == 2 and abs(x) < 0.4 else "player")


# --- Kopfbedeckungen am Haltepunkt prop-head ---
def cap(color, band, low=0.3, high=0.6, nose=False, flaps=False):
    """Eng anliegende Haube oder Helm; flaps: Wangenklappen, nose: Nasenschutz."""
    m = Mesh().lathe([(0.215, 0.3, low), (0.23, 0.315, low + 0.07)], band, (0, kleidung.HEAD_Y))
    m.lathe(kleidung.dome(0.228, 0.313, low + 0.07, high, 5), color, (0, kleidung.HEAD_Y))
    if nose:
        m.box((-0.03, -0.37, 0.12), (0.03, -0.33, low + 0.05), band)
    if flaps:
        for x in (-1, 1):
            m.quad([(x * 0.215, -0.2, low), (x * 0.215, 0.04, low), (x * 0.2, -0.02, 0.0), (x * 0.19, -0.2, 0.02)], [(x, 0, 0)] * 4, color)
    return m


def petasos():
    """Breiter griechischer Reisehut aus Filz."""
    m = Mesh().lathe([(0.2, 0.28, 0.36), (0.46, 0.54, 0.29), (0.47, 0.55, 0.31), (0.23, 0.31, 0.41)], "straw", (0, kleidung.HEAD_Y))
    return m.lathe(kleidung.dome(0.23, 0.31, 0.41, 0.58), "straw", (0, kleidung.HEAD_Y))


def fur_cap():
    m = Mesh().lathe([(0.21, 0.3, 0.27), (0.27, 0.35, 0.33), (0.25, 0.34, 0.42), (0.17, 0.24, 0.55), (0.0, 0.0, 0.6)], "leather", (0, kleidung.HEAD_Y))
    for x in (-0.16, 0.16):
        tube(m, [(x, 0.0, 0.48), (x * 1.3, 0.0, 0.66)], [0.07, 0.01], "leather", 4)
    return m


def headband():
    m = Mesh().lathe([(0.205, 0.292, 0.27), (0.21, 0.298, 0.34)], "player", (0, kleidung.HEAD_Y))
    m.quad([(-0.03, 0.26, 0.31), (0.03, 0.26, 0.31), (0.07, 0.36, 0.02), (0.0, 0.36, 0.02)], [(0, 1, 0)] * 4, "player")
    return m


def kettle_hat():
    m = Mesh().lathe([(0.21, 0.29, 0.33), (0.42, 0.48, 0.24), (0.42, 0.48, 0.26), (0.235, 0.315, 0.37)], "steel", (0, kleidung.HEAD_Y))
    m.lathe([(0.235, 0.315, 0.37), (0.24, 0.32, 0.41)], "player", (0, kleidung.HEAD_Y))
    return m.lathe([(0.23, 0.31, 0.41), (0.2, 0.27, 0.52), (0.1, 0.14, 0.62), (0.0, 0.0, 0.65)], "steel", (0, kleidung.HEAD_Y))


def morion():
    """Eisenhut mit Kamm fuer den Pikenier."""
    m = Mesh().lathe([(0.21, 0.29, 0.31), (0.33, 0.5, 0.33), (0.33, 0.5, 0.35), (0.23, 0.31, 0.37)], "steel", (0, kleidung.HEAD_Y))
    m.lathe([(0.23, 0.31, 0.37), (0.21, 0.28, 0.5), (0.11, 0.17, 0.61), (0.0, 0.0, 0.64)], "steel", (0, kleidung.HEAD_Y))
    m.prism([(-0.3, 0.42), (-0.2, 0.64), (0.0, 0.76), (0.16, 0.64), (0.25, 0.42)][::-1], 0, 0.03, "steel_dark")
    tube(m, [(0.05, 0.24, 0.45), (0.06, 0.4, 0.72), (0.06, 0.6, 0.76), (0.06, 0.74, 0.62)], [0.04, 0.09, 0.08, 0.02], "player", 5)
    return m


def great_helm():
    """Topfhelm: geschlossen, mit Sehschlitz und Messingkreuz."""
    def color(ring, turn):
        front = min(turn, 1 - turn)
        if ring == 2 and front < 0.17 and front > 0.03:
            return "black"
        return "bronze" if front < 0.035 and ring < 4 else ("steel_dark" if ring == 3 else "steel")
    m = Mesh().lathe([(0.23, 0.31, -0.14), (0.25, 0.35, 0.0), (0.26, 0.355, 0.2), (0.262, 0.355, 0.255), (0.262, 0.355, 0.3),
                      (0.235, 0.31, 0.5), (0.16, 0.22, 0.58), (0.0, 0.0, 0.6)], color, (0, kleidung.HEAD_Y), 16)
    return tube(m, [(0, 0.0, 0.58), (0, 0.0, 0.64)], [0.03, 0.03], "bronze", 5)


def crest(color="player"):
    """Helmbusch laengs ueber dem Scheitel."""
    m = Mesh()
    arc = [(-100 + 25 * i) / 180 * math.pi for i in range(8)]
    inner = [(0.40 * math.sin(a), 0.22 + 0.44 * math.cos(a)) for a in arc]
    outer = [(0.62 * math.sin(a) + 0.02, 0.24 + 0.76 * math.cos(a)) for a in arc]
    for side in (-1.0, 1.0):
        for i in range(len(arc) - 1):
            corners = [(side * 0.03, *inner[i]), (side * 0.03, *inner[i + 1]), (side * 0.055, *outer[i + 1]), (side * 0.055, *outer[i])]
            m.quad(corners, [(side, 0.0, 0.0)] * 4, color)
    for i in range(len(arc) - 1):
        n = (0.0, math.sin(arc[i]), math.cos(arc[i]))
        m.quad([(-0.055, *outer[i]), (0.055, *outer[i]), (0.055, *outer[i + 1]), (-0.055, *outer[i + 1])], [n] * 4, color)
    return m


# --- Kleidung ---
def paint_club(p, x, y):
    """Fell um die Hueften, freier Oberkoerper mit Kriegsbemalung in Spielerfarbe."""
    base = kleidung.paint_e02(p, x, y)
    if y < 256:
        if x > 512 and (676 < x < 700 or 716 < x < 730):
            return cloth((214, 214, 214), x, y, 0.4), P
        return base
    side = min(x, 1024 - x)
    if y > 640 or y < 300:
        return base
    strap = 330 + (x - 300) * 0.72 if 250 < x < 780 else None
    if strap and abs(y - strap) < 24:
        return fur((112, 78, 50), x, y)
    if side > 300 and 440 < y < 600 and abs((y - 440) % 54 - 14) < 11 and side < 470:
        return cloth((214, 214, 214), x, y, 0.4), P
    return cloth(SKIN, x, y, 0.45)


def paint_linothorax(p, x, y):
    """Leinenpanzer aus 0 A.D., dazu Beinschienen aus Bronze."""
    if y < 256 and 176 < x < 352:
        ridge = 1.0 + 0.35 * math.cos((y - 64) / 256 * 2 * math.pi)
        edge = x < 188 or x > 340
        return cloth((112, 80, 40) if edge else tuple(min(255, int(c * ridge)) for c in (176, 130, 62)), x, y, 0.4)
    return (tuple(p[:3]), P) if p[3] < 128 else tuple(p[:3])


def paint_archer(x, y):
    """Langbogenschuetze: Lederwams ueber wollenem Kittel in Spielerfarbe, enge Hose, Armschutz."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        return cloth((74, 50, 34), x, y, 0.5) if a > 250 else cloth((92, 82, 62), x, y)
    if kind == "shoe":
        return cloth((74, 50, 34), x, y, 0.5)
    if kind == "arm":
        if a > 740:
            return (64, 42, 28) if (a // 14) % 4 == 0 else cloth((122, 82, 50), x, y, 0.5)
        return cloth((214, 214, 214), x, y), P
    if kind == "hand" or kleidung.neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if 736 < b < 764:
        return (190, 160, 84) if a > 492 else cloth((58, 40, 26), x, y, 0.5)
    if b < 736:
        if kind == "front" and a > 500:
            return (60, 42, 28) if (b // 16) % 2 else (176, 142, 96)
        seam = b < 320 or abs(a - 256) < 8
        return cloth((78, 52, 34) if seam else (124, 86, 54), x, y, 0.8)
    if b > 862:
        return cloth((150, 150, 150), x, y), P
    return cloth((214, 214, 214), x, y), P


def paint_wolf(p, x, y):
    """Fellkittel in Wolfsgrau."""
    result = kleidung.paint_e02(p, x, y)
    if isinstance(result[0], tuple) or result[0] > 185:
        return result
    grey = sum(result) / 3
    return tuple(int(min(255, grey * c)) for c in (1.12, 1.06, 0.98))


def paint_deer(p, x, y):
    """Fellkittel in Rotbraun mit Zierband in Spielerfarbe."""
    result = kleidung.paint_e02(p, x, y)
    if isinstance(result[0], tuple) or result[0] > 185:
        return result
    if 840 < y < 862:
        return cloth((214, 214, 214), x, y, 0.4), P
    return tuple(int(min(255, v * c)) for v, c in zip(result, (1.05, 0.78, 0.6)))


def paint_strongman(p, x, y):
    """Simson: freier Oberkoerper, breiter Guertel, Schurz in Spielerfarbe, lederne Armschienen."""
    base = kleidung.paint_e02(p, x, y)
    if y < 256:
        if 720 < x < 850:
            return (64, 42, 28) if (x // 14) % 4 == 0 else cloth((122, 82, 50), x, y, 0.5)
        return base
    if y > 893:
        return base
    if y < 610:
        return cloth(SKIN, x, y, 0.45)
    if y < 690:
        middle = abs(x - 512) < 34
        return (196, 146, 72) if middle and 624 < y < 676 else cloth((70, 46, 30) if y < 618 or y > 682 else (112, 74, 44), x, y, 0.5)
    return cloth((226, 200, 150), x, y) if y > 862 else (cloth((214, 214, 214), x, y), P)


def paint_leather(p, x, y):
    """Lederpanzer mit Bronzenieten ueber Kittel in Spielerfarbe (kurzer Kittel von 0 A.D.)."""
    skin = tuple(p[:3])
    if y < 256 or y > 893:
        return skin
    side = min(x, 1024 - x)
    if kleidung.neck(side, y):
        return cloth(SKIN, x, y, 0.3)
    if y < 690:
        if y > 640:
            return (186, 138, 66) if side > 484 else cloth((62, 40, 26), x, y, 0.5)
        if (x % 64 - 32) ** 2 + (y % 64 - 32) ** 2 < 60:
            return (206, 160, 84)
        return cloth((124, 82, 48), x, y, 0.9)
    strips = y < 800
    if strips:
        return cloth((62, 40, 26) if x % 48 < 5 else (124, 82, 48), x, y, 0.7)
    return cloth((214, 214, 214), x, y), P


def tunic(color, trim=True):
    """Einfacher Wollkittel: Stoff einfarbig, Saum, Schultern und Guertelschal in Spielerfarbe."""
    def paint(p, x, y):
        if y < 256 or y > 893:
            return tuple(p[:3])
        side = min(x, 1024 - x)
        if kleidung.neck(side, y):
            return cloth(SKIN, x, y, 0.3)
        if 640 < y < 700 or y > 850 or trim and y < 400:
            return cloth((214, 214, 214), x, y), P
        return cloth(color, x, y)
    return paint


def mail(x, y):
    """Kettengeflecht: versetzte Ringe."""
    row = int(y // 9)
    dx, dy = (x + (row % 2) * 5.5) % 11 - 5.5, y % 9 - 4.5
    ring = 1.0 - abs(math.sqrt(dx * dx + dy * dy) - 3.6) / 3.0
    k = (0.45 + 0.6 * max(0.0, ring)) * (0.88 + 0.24 * noise(x, y, 70))
    return tuple(min(255, int(c * k)) for c in (176, 180, 188))


def quilt(color, x, y):
    """Gesteppter Waffenrock mit senkrechten Naehten."""
    k = 0.72 + 0.32 * math.sin((x % 36) / 36 * math.pi)
    return tuple(min(255, int(c * k)) for c in cloth(color, x, y, 0.5))


def paint_viking(x, y):
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        if a > 190:                                          # Wadenwickel
            return cloth((92, 70, 48) if (a + int(b * 0.3)) % 40 < 7 else (156, 134, 98), x, y, 0.6)
        return cloth((86, 74, 60), x, y)
    if kind == "shoe":
        return cloth((74, 50, 34), x, y, 0.5)
    if kind == "arm":
        return mail(x, y) if a < 640 else ((cloth((214, 214, 214), x, y), P) if a < 830 else cloth((92, 62, 40), x, y, 0.5))
    if kind == "hand" or kleidung.neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if 736 < b < 764:
        return (190, 160, 84) if a > 490 else cloth((66, 44, 28), x, y, 0.5)
    if b > 835:
        return (196, 160, 80) if b > 985 else (cloth((214, 214, 214), x, y), P)
    return mail(x, y)


def paint_crossbow(x, y):
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        return cloth((66, 46, 32), x, y, 0.5) if a > 290 else cloth((70, 66, 72), x, y)
    if kind == "shoe":
        return cloth((66, 46, 32), x, y, 0.5)
    if kind == "arm":
        return quilt((198, 176, 134), x, y)
    if kind == "hand":
        return cloth((96, 66, 42), x, y, 0.5)
    if kleidung.neck(a, b):
        return mail(x, y)
    if 736 < b < 764:
        return (170, 172, 178) if a > 492 else cloth((58, 40, 26), x, y, 0.5)
    if b > 985:
        return cloth((90, 62, 40), x, y, 0.5)
    return quilt((214, 214, 214), x, y), P


def paint_knight(x, y):
    kind, a, b = kleidung.region(x, y)
    if kind in ("leg", "shoe"):
        if kind == "leg" and 190 < a < 260 and 60 < b < 196:
            return cloth((176, 180, 188), x, y, 0.4)          # Kniebuckel
        return mail(x, y)
    if kind == "arm":
        return mail(x, y)
    if kind == "hand":
        return cloth((150, 154, 162), x, y, 0.5)
    if kleidung.neck(a, b) or abs(a - 250) < 46 and b < 470:
        return mail(x, y)
    if 736 < b < 764:
        return (206, 166, 80) if a > 484 else cloth((58, 40, 26), x, y, 0.5)
    if b > 980 or kind == "front" and a > 494 and b < 736:
        return cloth((222, 190, 104), x, y, 0.5)              # goldene Borte
    return cloth((214, 214, 214), x, y), P


def paint_pikeman(x, y):
    kind, a, b = kleidung.region(x, y)
    stripe = int(b // 32) % 2
    if kind == "leg":
        if a < 200:
            return (cloth((214, 214, 214), x, y), P) if stripe else cloth((214, 190, 130), x, y)
        return cloth((58, 40, 28), x, y, 0.5) if a > 330 else cloth((206, 196, 176), x, y, 0.6)
    if kind == "shoe":
        return cloth((58, 40, 28), x, y, 0.5)
    if kind == "arm":
        if a > 740:
            return cloth((96, 66, 42), x, y, 0.5)
        return (cloth((214, 214, 214), x, y), P) if stripe else cloth((214, 190, 130), x, y)
    if kind == "hand" or b < 262:
        return cloth(SKIN, x, y, 0.3)
    if b < 745:                                              # Brustpanzer, zur Mitte hin heller
        ridge = 0.72 + 0.5 * (a / 512 if kind == "front" else 0.4)
        edge = b < 300 or abs(a - 256) < 7 or b > 728
        return tuple(min(255, int(c * (0.55 if edge else ridge))) for c in cloth((170, 174, 182), x, y, 0.35))
    if b < 850:                                              # Schoesse des Panzers
        return cloth((96, 100, 108) if b % 35 < 5 else (166, 170, 178), x, y, 0.4)
    return cloth((214, 214, 214), x, y), P


def persian(p, _row):
    """Rote Stoffe der Vorlage in Spielerfarbe, Muster darin wird golden, Schuppen bleiben."""
    if p[3] < 128:
        return (222, 178, 84, 255)
    if p[0] > 60 and p[0] > 1.55 * p[1] and p[1] < 90:
        return (min(255, int(p[0] * 1.6)),) * 3 + (0,)
    return tuple(p[:3]) + (255,)


def helmet_metal(color):
    def paint(p, _row):
        return tuple(min(255, int(sum(p[:3]) / 3 * c / 105)) for c in color) + (255,)
    return paint


def hood(p, _row):
    return p[:3] + (0,) if p[3] < 128 else p[:3] + (255,)


# --- Einheiten: Teile sind (Feld, Datei oder Form, Haltepunkt, sichtbar nur in diesen Bewegungen) ---
def head(mesh="head_beard_small"):
    return ("head", PROPS + "new/%s.dae" % mesh, "prop-head", None)


def crossbow_moves():
    """Anlegen, zielen, schiessen, absetzen. Das lange Spannen der Vorlage passt nicht in 1,25 Sekunden."""
    folder = FIGHT + "crossbowman/"

    def shot(way):
        if way < 0.2:
            return 0.62 + way / 0.2 * 0.11
        return 0.73 + (way - 0.2) / (HIT - 0.2) * 0.08 if way < HIT else 0.81 + (way - HIT) / (1 - HIT) * 0.18
    return [("walk", folder + "jog_ready.dae", basis.STEP, None), ("action", folder + "attack_ranged.dae", PERIOD, shot),
            ("idle", folder + "idle_ready.dae", None, None), DEATH]


def moves(kind, attack, idle, walk, strike):
    """Angriff, Stehen und Gehen. strike: Stelle im Angriff (0 bis 1), an der Schlag oder Schuss sitzt."""
    folder = FIGHT + kind + "/"

    def on_time(way):
        return way / HIT * strike if way < HIT else strike + (way - HIT) / (1 - HIT) * (1 - strike)
    return [("walk", folder + walk + ".dae", basis.STEP, None), ("action", folder + attack + ".dae", PERIOD, on_time),
            ("idle", folder + idle + ".dae", None, None), DEATH]


SOLDIERS = {
    "club_man": {
        "body": "m_tunic_short", "paint_over": (SKINS / "skeletal/hele/tunic_02_01.png", paint_club),
        "images": {"head": (CONVERTED / "hele_c.png", haired((70, 48, 34)))},
        "parts": [head(), ("own", club(), "prop-weapon_R", None)],
        "clips": moves("swordsman", "attack_melee_shield_01", "idle_ready_shield_01", "walk_ready_shield", 0.53)},
    "phalanx": {
        "body": "m_armor_tunic_short", "paint_over": (SKINS / "skeletal/hele/linothorax_01_01.png", paint_linothorax),
        "images": {"head": (CONVERTED / "hele_c.png", haired((86, 60, 40))),
                   "hat": (SKINS / "props/helmet/hele_corinthian_01_iron.png", helmet_metal((196, 146, 72)))},
        "parts": [head(), ("hat", PROPS + "helmet/hele_corinthian_a.dae", "prop-helmet", None), ("own", crest(), "prop-helmet", None),
                  ("own", aspis(), "prop-shield_arm", None), ("own", spear(3.6, 2.2, -1.0), "prop-weapon_R", None)],
        "clips": moves("hoplite", "attack_melee_01", "idle_ready_01", "walk_ready", 0.49)},
    "long_bow": {
        "body": "m_pants_tunic_long", "paint": paint_archer,
        "images": {"head": (CONVERTED / "celt_a.png", haired((130, 92, 56))), "hat": (CONVERTED / "celt_hood_1.png", hood)},
        "parts": [head("dude_head"), ("hat", PROPS + "helmet/celt_hood.dae", "prop-head", None),
                  ("own", bow(), "prop-weapon_bow", None), ("own", arrow(), "prop-weapon_R", {"action": [(0.0, 0.48), (0.74, 1.0)]}),
                  ("own", quiver(), "prop-quiver_back", None)],
        "clips": moves("archer", "attack_ranged", "idle_ready", "walk_ready", 0.48)},
}
SWORD = ("swordsman", "attack_melee_shield_01", "idle_ready_shield_01", "walk_ready_shield", 0.53)
TWO_HANDS = ("swordsman", "attack_melee_2h_01", "idle_ready_2h", "walk_ready_2h", 0.51)
SPEAR = ("spearman", "attack_melee_01", "idle_ready_shield", "walk_ready_shield", 0.49)
PIKE = ("pikeman", "attack_melee_01", "idle_ready_01", "walk_ready", 0.33)
ARCHER = ("archer", "attack_ranged", "idle_ready", "walk_ready", 0.48)
SLINGER = ("slinger", "attack_ranged", "idle_ready", "walk_ready", 0.49)
HELE, CELT = "hele_c.png", "celt_a.png"
SKELETAL, HELMETS = SKINS / "skeletal", SKINS / "props/helmet"
TUNIC = SKELETAL / "hele/tunic_02_01.png"


def soldier(body, hair, parts, motion, mesh="head_beard_small", face=HELE, images=None, **paint):
    """parts: (Form, Haltepunkt[, sichtbar in]); images: weitere Bilder fuer body oder hat."""
    fixed = [p if len(p) == 4 else ("own", p[0], p[1], p[2] if len(p) > 2 else None) for p in parts]
    return dict(paint, body=body, images=dict({"head": (CONVERTED / face, haired(hair))}, **(images or {})), parts=[head(mesh)] + fixed,
                clips=motion if isinstance(motion, list) else moves(*motion))


def helmet(name):
    return ("hat", PROPS + "helmet/%s.dae" % name, "prop-helmet", None)


HAND, SHIELD, HEAD, LEFT, BACK = "prop-weapon_R", "prop-shield", "prop-head", "prop-weapon_bow", "prop-quiver_back"
DRAWN = {"action": [(0.0, 0.48), (0.74, 1.0)]}
SOLDIERS.update({
    # 1-2 Vorgeschichte, Steinzeit
    "rock_thrower": soldier("m_tunic_short", (120, 84, 54), [(rock(), HAND)], SWORD, "head_longhair", CELT, paint_over=(TUNIC, paint_wolf)),
    "wall_breaker": soldier("m_tunic_short", (54, 38, 28), [(log(), HAND)], TWO_HANDS, "head_longhair", CELT, paint_over=(TUNIC, paint_strongman)),
    "slinger": soldier("m_tunic_short", (92, 62, 40), [(headband(), HEAD), (sling(False), HAND, ["action"]), (sling(True), HAND, {"action": [(0.0, 0.49)]}),
                                                         (hanging(sling(False)), HAND, ["walk", "idle", "die"])],
                       SLINGER, paint_over=(TUNIC, tunic((196, 170, 124), False))),
    "spear_man": soldier("m_tunic_short", (84, 56, 36), [(fur_cap(), HEAD), (spear(2.4, 1.5, metal="flint", end="sinew"), HAND),
                         (shield(0.6, 0.85, 0.12, wicker, boss=None, sides=12), SHIELD)], SPEAR, paint_over=(TUNIC, paint_deer)),
    # 3-4 Kupferzeit, Bronzezeit
    "mace_man": soldier("m_tunic_short", (48, 36, 30), [(cap("bronze", "bronze_dark", low=0.26, high=0.72, flaps=True), HEAD), (mace(), HAND),
                        (shield(0.72, 0.72, 0.14, wicker, boss="bronze", sides=14), SHIELD)], SWORD, paint_over=(TUNIC, paint_leather)),
    "simple_bowman": soldier("m_tunic_short", (70, 48, 34), [(headband(), HEAD), (bow(1.55), LEFT), (arrow(), HAND, DRAWN), (quiver(), BACK)],
                             ARCHER, paint_over=(TUNIC, tunic((150, 108, 70)))),
    "javelin_thrower": soldier("m_tunic_short", (110, 74, 46), [(petasos(), HEAD), (spear(2.1, 1.4, metal="bronze", end="bronze_dark"), HAND),
                               (shield(0.62, 0.62, 0.1, rayed, sides=14), SHIELD)], SPEAR, paint_over=(TUNIC, tunic((222, 208, 176)))),
    "short_sword": soldier("m_armor_tunic_short", (78, 54, 38), [(cap("bronze", "player", low=0.26, high=0.72, flaps=True), HEAD), (sword(1.35, 0.2, "bronze"), HAND),
                           (shield(0.82, 0.82, 0.2, rayed), SHIELD)], SWORD, paint_over=(SKELETAL / "hele/linothorax_01_01.png", paint_linothorax)),
    # 5 Eisenzeit
    "barbarian": soldier("m_pants_tunic_long", (196, 124, 62), [(sword(2.0, 0.2, guard=0.14), HAND), (shield(0.62, 1.1, 0.1, gaulish), SHIELD)], SWORD,
                         "head_longhair", CELT, {"body": (SKELETAL / "gaul/tunic_sleeveless_01_01.png", basis.as_mask)}),
    "composite_bow": soldier("m_armor_pants_tunic_long", (44, 34, 30), [helmet("pers_conical_a"), (bow(1.5, 2.6, "leather"), LEFT), (arrow(), HAND, DRAWN), (quiver(), BACK)],
                             ARCHER, images={"body": (SKELETAL / "pers/scale_01_01.png", persian),
                                             "hat": (HELMETS / "pers_conical_01_bronze.png", helmet_metal((196, 146, 72)))}),
    "cross_bow": soldier("m_pants_tunic_long", (112, 78, 48), [(kettle_hat(), HEAD), (crossbow(), HAND),
                         (bolt(), HAND, {"action": [(0.0, 0.81)], "walk": [(0, 1)], "idle": [(0, 1)]})], crossbow_moves(), "dude_head", CELT, paint=paint_crossbow),
    "pilum": soldier("m_armor_tunic_short", (66, 46, 34), [helmet("rome_montefortino_a"), (pilum(), HAND),
                     (shield(0.72, 1.12, 0.04, roman, wrap=0.3, square=0.55), SHIELD)], SPEAR, "dude_head", CELT,
                     {"body": (SKELETAL / "rome/chainmail_01_01.png", basis.as_mask),
                      "hat": (HELMETS / "rome_montefortino_bronze.png", helmet_metal((196, 146, 72)))}),
    "viking": soldier("m_pants_tunic_long", (208, 150, 84), [(cap("steel", "bronze", high=0.68, nose=True), HEAD), (battle_axe(), HAND),
                      (shield(0.92, 0.92, 0.06, quartered, boss="steel"), SHIELD)], SWORD, paint=paint_viking),
    # 6 Mittelalter
    "long_sword": soldier("m_pants_tunic_long", (90, 62, 42), [(great_helm(), HEAD), (sword(2.7, 0.2, guard=0.32, grip=0.62), HAND)], TWO_HANDS, paint=paint_knight),
    "pike_man": soldier("m_pants_tunic_long", (120, 82, 50), [(morion(), HEAD), (spear(4.6, 2.2), HAND)], PIKE, "dude_head", CELT, paint=paint_pikeman, trousers=True),
})


# --- Epochen 7 bis 9: Pulverwaffen. Gewehre zeigen nach -y, die rechte Hand liegt am Nullpunkt ---
def gun(length, wood="wood", lock="steel", bayonet=False, bands="bronze", thick=0.035):
    """Vorderlader: Kolben, Schaft, Lauf, Schloss; length: vom Griff bis zur Muendung."""
    m = Mesh().box((-0.045, -length * 0.82, 0.05), (0.045, 0.08, 0.14), wood)
    outline = [(0.02, 0.1), (0.62, -0.14), (0.66, 0.1), (0.08, 0.17)]            # Kolben als (y, z), quer zur x-Achse
    m.prism(outline, 0, 0.075, wood)
    m.box((-0.04, 0.6, -0.13), (0.04, 0.67, 0.1), bands)
    tube(m, [(0, 0.02, 0.17), (0, -length, 0.17)], [thick * 1.25, thick], "steel_dark", 6)
    for way in (0.35, 0.6, 0.8):
        m.box((-0.055, -length * way - 0.03, 0.045), (0.055, -length * way + 0.03, 0.2), bands)
    m.box((-0.085, -0.22, 0.09), (-0.04, 0.0, 0.17), lock)
    tube(m, [(-0.07, -0.02, 0.16), (-0.07, 0.02, 0.27), (-0.07, -0.06, 0.3)], [0.022, 0.022, 0.03], lock, 4)
    tube(m, [(0, -0.12, 0.05), (0, -0.06, -0.03), (0, 0.02, 0.05)], 0.012, bands, 3)
    if bayonet:
        tube(m, [(0.05, -length + 0.12, 0.17), (0.06, -length - 0.05, 0.17), (0.03, -length - 0.65, 0.17)], [0.03, 0.03, 0.003], "steel", 4)
    return m


def hand_cannon():
    """Handkanone: kurzes, dickes Bronzerohr auf einem Schaft."""
    m = Mesh().box((-0.06, -0.6, 0.0), (0.06, 0.62, 0.12), "wood_dark")
    m.prism([(0.1, 0.1), (0.66, -0.16), (0.7, 0.12), (0.2, 0.17)], 0, 0.09, "wood_dark")
    tube(m, [(0, -0.1, 0.24), (0, -0.18, 0.24), (0, -0.5, 0.24), (0, -1.1, 0.24), (0, -1.25, 0.24)], [0.1, 0.16, 0.14, 0.15, 0.2], "bronze", 10)
    m.lathe([(0.2, 0.2, -1.25), (0.13, 0.13, -1.255)], "bronze_dark", (0, 0.24), 10, axis=1)
    m.lathe([(0.13, 0.13, -1.255), (0.0, 0.0, -1.1)], "black", (0, 0.24), 10, axis=1)
    for y in (-0.3, -0.75):
        m.box((-0.15, y - 0.03, 0.0), (0.15, y + 0.03, 0.12), "steel_dark")
    return m


def halberd():
    m = tube(Mesh(), [(0, 0, -2.0), (0, 0, 2.7)], 0.045, "yew")
    m.prism([(2.2, 0.04), (2.08, 0.42), (2.4, 0.5), (2.68, 0.36), (2.62, 0.04), (2.52, -0.05), (2.44, -0.4), (2.36, -0.05)], 1, 0.05, "steel")
    tube(m, [(0, 0, 2.65), (0, 0, 2.85), (0, 0, 3.4)], [0.045, 0.075, 0.003], "steel", 4)
    return tube(m, [(0, 0, 1.95), (0, 0, 2.08)], [0.1, 0.05], "player", 6)


def plume(m, start, color, rise=0.3, back=0.45, thick=0.07):
    x, y, z = start
    return tube(m, [(x, y, z), (x * 1.1, y + back * 0.35, z + rise), (x * 1.15, y + back * 0.8, z + rise * 0.9), (x * 1.1, y + back * 1.1, z + rise * 0.3)],
                [0.03, thick, thick * 0.9, 0.01], color, 5)


def wide_hat(color, feather=None, tilt=0.0):
    """Breitkrempiger Hut mit Band in Spielerfarbe; tilt: eine Seite hochgeschlagen."""
    at = (0, kleidung.HEAD_Y)
    m = Mesh().lathe([(0.21, 0.29, 0.33), (0.46, 0.52, 0.34 + tilt * 0.3), (0.46, 0.52, 0.36 + tilt * 0.3), (0.235, 0.315, 0.37)], color, at)
    m.lathe([(0.234, 0.314, 0.37), (0.228, 0.306, 0.44)], "player", at)
    m.lathe([(0.226, 0.304, 0.44), (0.2, 0.265, 0.58), (0.0, 0.0, 0.61)], color, at)
    return plume(m, (0.22, 0.0, 0.42), feather) if feather else m


def feather_beret():
    """Flaches Landsknechtbarett mit Federn."""
    at = (0, kleidung.HEAD_Y)
    m = Mesh().lathe([(0.21, 0.29, 0.3), (0.22, 0.3, 0.38)], "black", at)
    m.lathe([(0.22, 0.3, 0.38), (0.42, 0.47, 0.43), (0.42, 0.47, 0.48), (0.28, 0.34, 0.54), (0.0, 0.0, 0.57)], lambda ring, turn: "player" if int(turn * 12) % 2 or ring > 1 else "string", at)
    plume(m, (0.2, -0.1, 0.5), "white", 0.32, 0.5)
    return plume(m, (0.06, -0.05, 0.52), "player", 0.24, 0.55)


def lobster_pot():
    """Reiterhelm mit Nackenschirm aus Platten, Schirm und Wangenklappen."""
    at = (0, kleidung.HEAD_Y)
    m = Mesh().lathe([(0.215, 0.3, 0.27), (0.228, 0.315, 0.34)], "steel_dark", at)
    m.lathe(kleidung.dome(0.232, 0.318, 0.34, 0.66, 5), lambda ring, turn: "steel" if int(turn * 12) % 2 else "steel_dark", at)
    m.box((-0.19, -0.5, 0.31), (0.19, -0.28, 0.335), "steel")
    for i in range(3):
        m.box((-0.2, 0.24 + i * 0.06, 0.2 - i * 0.1), (0.2, 0.3 + i * 0.06, 0.32 - i * 0.1), "steel" if i % 2 else "steel_dark")
    for x in (-0.225, 0.2):
        m.box((x, -0.16, 0.02), (x + 0.025, 0.04, 0.3), "steel")
    return plume(m, (0.04, 0.22, 0.5), "player", 0.2, 0.4)


def visor(m, z, color="black"):
    m.quad([(-0.19, -0.27, z), (0.19, -0.27, z), (0.13, -0.47, z - 0.05), (-0.13, -0.47, z - 0.05)], [(0, -0.3, 0.9)] * 4, color)
    return m


def shako():
    at = (0, kleidung.HEAD_Y)
    m = visor(Mesh(), 0.32)
    m.lathe([(0.212, 0.295, 0.3), (0.225, 0.305, 0.38)], "bronze", at)
    m.lathe([(0.225, 0.305, 0.38), (0.235, 0.315, 0.68)], "black", at)
    m.lathe([(0.24, 0.32, 0.68), (0.25, 0.33, 0.75), (0.0, 0.0, 0.76)], lambda ring, turn: "player" if ring == 0 else "black", at)
    m.box((-0.09, -0.365, 0.45), (0.09, -0.335, 0.63), "bronze")
    return tube(m, [(0, -0.3, 0.72), (0, -0.31, 0.88), (0, -0.3, 1.08)], [0.035, 0.065, 0.03], "player", 6)


def bearskin():
    """Baerenfellmuetze mit Messingschild und Stutz in Spielerfarbe."""
    at = (0, kleidung.HEAD_Y)
    m = Mesh().lathe([(0.215, 0.3, 0.27), (0.27, 0.35, 0.36), (0.285, 0.36, 0.6), (0.25, 0.32, 0.82), (0.14, 0.18, 0.94), (0.0, 0.0, 0.97)], "black", at, 14)
    m.box((-0.12, -0.42, 0.36), (0.12, -0.37, 0.6), "bronze")
    return tube(m, [(0.27, 0.0, 0.5), (0.31, 0.0, 0.78), (0.28, 0.0, 1.06)], [0.03, 0.075, 0.03], "player", 6)


def knapsack():
    """Tornister mit gerollter Decke."""
    m = kleidung.crate((-0.32, 0.0, -0.45), (0.32, 0.34, 0.2), "leather", "wood_dark")
    return tube(m, [(-0.4, 0.16, 0.3), (0.4, 0.16, 0.3)], 0.12, "player", 8)


def crossed(x, y, wide=17):
    """Kreuzriemen ueber Brust und Ruecken."""
    if not 290 < y < 736:
        return False
    if 262 < x < 762:
        way = (y - 300) * 0.8
        return abs(x - 335 - way) < wide or abs(x - 689 + way) < wide
    back = x if x < 512 else x - 1024
    way = (y - 290) * 0.72
    return abs(back + 160 - way) < wide or abs(back - 160 + way) < wide


def strap(x, y, wide=20):
    """Ein Riemen von der rechten Schulter zur linken Huefte."""
    if not 290 < y < 736:
        return False
    if 262 < x < 762:
        return abs(x - 335 - (y - 300) * 0.8) < wide
    back = x if x < 512 else x - 1024
    return abs(back - 160 + (y - 290) * 0.72) < wide


def paint_arquebus(x, y):
    """Landsknecht: geschlitzte Aermel und Beinkleider, Lederwams, Pulverflaeschchen am Riemen."""
    kind, a, b = kleidung.region(x, y)
    stripe = int(b // 21) % 2
    if kind == "leg":
        if a > 350:
            return cloth((58, 40, 28), x, y, 0.5)
        if a > 190:
            return cloth((206, 196, 176), x, y, 0.6)
        return cloth((226, 206, 150), x, y) if stripe else (cloth((214, 214, 214), x, y), P)
    if kind == "shoe":
        return cloth((58, 40, 28), x, y, 0.5)
    if kind == "arm":
        if a > 850:
            return cloth((230, 224, 206), x, y, 0.5)
        return cloth((226, 206, 150), x, y) if stripe else (cloth((214, 214, 214), x, y), P)
    if kind == "hand" or kleidung.neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if strap(x, y, 15):
        return (196, 150, 84) if int(y // 26) % 2 else cloth((60, 40, 26), x, y, 0.4)
    if 736 < b < 764:
        return (190, 160, 84) if a > 490 else cloth((50, 34, 22), x, y, 0.5)
    if b < 736:
        return cloth((86, 58, 36) if a > 505 or b < 312 else (138, 98, 60), x, y, 0.8)
    if kleidung.trousers_mark(a, b):
        return cloth((90, 74, 50), x, y)
    return cloth((226, 206, 150), x, y) if int(x // 32) % 2 else (cloth((214, 214, 214), x, y), P)


def paint_carabineer(x, y):
    """Abgesessener Reiter: Kuerass ueber Lederkoller, Schaerpe in Spielerfarbe, hohe Stulpenstiefel."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        if a > 120:
            return cloth((92, 62, 40) if a < 150 else (66, 44, 30), x, y, 0.5)
        return cloth((190, 190, 190), x, y), P
    if kind == "shoe":
        return cloth((66, 44, 30), x, y, 0.5)
    if kind == "arm":
        return cloth((120, 84, 52), x, y, 0.5) if a > 790 else (cloth((214, 214, 214), x, y), P)
    if kind == "hand":
        return cloth((150, 112, 72), x, y, 0.5)
    if kleidung.neck(a, b):
        return cloth((232, 226, 210), x, y, 0.4)
    if strap(x, y, 26) or 712 < b < 768:
        return cloth((214, 214, 214), x, y, 0.8), P
    if b < 712:
        edge = b < 312 or abs(a - 256) < 7
        ridge = 0.62 + 0.5 * (a / 512 if kind == "front" else 0.5)
        return tuple(min(255, int(c * (0.5 if edge else ridge))) for c in cloth((166, 170, 178), x, y, 0.35))
    return cloth((150, 112, 66) if b > 985 else (196, 158, 104), x, y)


def paint_musketeer(x, y):
    """Musketier: langer Rock in Spielerfarbe mit Borten, weisser Kragen, Bandelier, Stulpenstiefel."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        return cloth((96, 64, 40) if 150 < a < 186 else (72, 48, 32), x, y, 0.5) if a > 150 else cloth((84, 74, 62), x, y)
    if kind == "shoe":
        return cloth((72, 48, 32), x, y, 0.5)
    if kind == "arm":
        if a > 800:
            return cloth((234, 230, 218), x, y, 0.5)
        return (212, 178, 96) if 786 < a else (cloth((214, 214, 214), x, y), P)
    if kind == "hand":
        return cloth((168, 128, 84), x, y, 0.5)
    if b < 350 - abs(a - 512) * 0.12:
        return cloth((236, 232, 220), x, y, 0.4)              # breiter Kragen
    if strap(x, y, 24):
        return (212, 178, 96) if int(y // 22) % 2 else cloth((110, 72, 42), x, y, 0.4)
    if 736 < b < 764:
        return (212, 178, 96) if a > 488 else cloth((58, 40, 26), x, y, 0.5)
    if a > 505 or b > 990:
        return (212, 178, 96)
    return cloth((214, 214, 214), x, y), P


def paint_halberdier(x, y):
    """Gardist in senkrecht gestreifter Pluderkleidung mit Halskrause und Brustpanzer."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        if a > 200:
            return cloth((50, 36, 28), x, y, 0.5) if a > 360 else (cloth((190, 190, 190), x, y), P)
        return cloth((232, 184, 62), x, y) if int(b // 21) % 2 else (cloth((214, 214, 214), x, y), P)
    if kind == "shoe":
        return cloth((50, 36, 28), x, y, 0.5)
    if kind == "arm":
        if a > 850:
            return cloth((236, 232, 220), x, y, 0.5)
        return cloth((232, 184, 62), x, y) if int(b // 21) % 2 else (cloth((214, 214, 214), x, y), P)
    if kind == "hand":
        return cloth(SKIN, x, y, 0.3)
    if b < 306:
        return cloth((240, 238, 230), x, y, 0.9)
    if b < 700:
        if abs(a - 250) < 46:
            return cloth((232, 184, 62), x, y)
        ridge = 0.68 + 0.5 * (a / 512 if kind == "front" else 0.42)
        return tuple(min(255, int(c * (0.55 if b < 318 or b > 684 else ridge))) for c in cloth((172, 176, 184), x, y, 0.35))
    if b < 742:
        return cloth((66, 46, 30), x, y, 0.5)
    return cloth((232, 184, 62), x, y) if int(x // 32) % 2 else (cloth((214, 214, 214), x, y), P)


def paint_cannoneer(x, y):
    """Handkanonier: Lederschuerze, aufgekrempelte Aermel, Kniehose."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        if a > 330:
            return cloth((52, 38, 28), x, y, 0.5)
        return cloth((210, 202, 184), x, y, 0.6) if a > 160 else cloth((78, 66, 54), x, y)
    if kind == "shoe":
        return cloth((52, 38, 28), x, y, 0.5)
    if kind == "arm":
        if a > 850:
            return cloth((110, 74, 46), x, y, 0.5)
        return (cloth((214, 214, 214), x, y), P)
    if kind == "hand":
        return cloth((110, 74, 46), x, y, 0.5)
    if kleidung.neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if 730 < b < 760:
        return cloth((52, 36, 24), x, y, 0.5)
    if kind == "front" and a > 330 and b > 400:
        return cloth((84, 56, 36) if a < 342 or b < 412 else (134, 92, 56), x, y, 1.1)
    if kind == "front" and abs(a - 372) < 14 or kind == "back" and abs(a - 90) < 14 and b < 730:
        return cloth((84, 56, 36), x, y, 0.5)
    return (cloth((214, 214, 214), x, y), P) if b < 730 else cloth((78, 66, 54), x, y)


def uniform(facing, breeches, gaiter, epaulette, long_coat=False):
    """Rock der Napoleonzeit in Spielerfarbe: Aufschlaege, Kreuzriemen, helle Hose, Gamaschen."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        if kind == "leg":
            if a > 130:
                return (206, 170, 90) if abs(b - 64) < 5 and int(a // 13) % 2 and a < 372 else cloth(gaiter, x, y, 0.4)
            return cloth(breeches, x, y, 0.7)
        if kind == "shoe":
            return cloth((38, 32, 30), x, y, 0.5)
        if kind == "arm":
            if a < 556:
                return cloth(epaulette, x, y, 0.8)
            return cloth(facing, x, y, 0.5) if a > 820 else (cloth((214, 214, 214), x, y), P)
        if kind == "hand":
            return cloth((236, 234, 226), x, y, 0.4)
        if b < 300:
            return cloth(facing, x, y, 0.4)
        if crossed(x, y):
            return cloth((240, 238, 230), x, y, 0.3)
        if kind == "front" and b < 640:
            if a > 440:
                button = abs(a - 456) < 6 and int(b // 20) % 2
                return (214, 178, 90) if button else cloth(facing, x, y, 0.5)
            if a > 432:
                return (214, 178, 90)
        open_front = kind == "front" and a > 430 + (b - 640) * -0.9
        if b >= 640 and open_front:                             # Rockschoesse gehen vorn auseinander
            return cloth((58, 48, 40), x, y) if kleidung.trousers_mark(a, b) else cloth(breeches, x, y, 0.7)
        if b > 850 and not long_coat:
            return cloth((150, 146, 136), x, y) if kleidung.trousers_mark(a, b) else cloth(breeches, x, y, 0.7)
        if b > 832 and not long_coat:
            return cloth(facing, x, y, 0.5)
        return cloth((214, 214, 214), x, y), P
    return paint


def paint_partisan(x, y):
    """Freischaerler: Schaffellweste, Hemd, Schaerpe in Spielerfarbe, Patronengurte, geflickte Hose."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        if a > 230:
            return cloth((58, 40, 28), x, y, 0.5)
        patch = 90 < a < 140 and 40 < b < 90
        return cloth((132, 110, 76) if patch else (94, 80, 62), x, y)
    if kind == "shoe":
        return cloth((58, 40, 28), x, y, 0.5)
    if kind == "arm":
        return cloth((222, 212, 188), x, y)
    if kind == "hand":
        return cloth(SKIN, x, y, 0.4)
    if b < 330 and not kleidung.neck(a, b):
        return cloth((214, 214, 214), x, y), P                  # Halstuch
    if kleidung.neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if crossed(x, y, 14):
        return (206, 166, 84) if int(y // 13) % 2 else cloth((62, 42, 28), x, y, 0.3)
    if 690 < b < 780:
        return cloth((214, 214, 214), x, y, 1.4), P
    if b < 690:
        if kind == "front" and a > 455:
            return cloth((222, 212, 188), x, y)
        if kind == "front" and a > 432:
            return fur((226, 214, 190), x, y)
        return fur((112, 80, 52), x, y)
    return cloth((60, 50, 38), x, y) if kleidung.trousers_mark(a, b) else cloth((94, 80, 62), x, y)


WOOL = "m_pants_tunic_long"
KNAPSACK = "prop-back"
MOUSTACHE = dict(mesh="dude_head", face=CELT)
SOLDIERS.update({
    # 7 Renaissance
    "arquebus": soldier(WOOL, (124, 80, 46), [(feather_beret(), HEAD), (gun(2.0, "wood_dark", thick=0.045), HAND)], crossbow_moves(), paint=paint_arquebus, trousers=True),
    "carabineer": soldier(WOOL, (92, 62, 42), [(lobster_pot(), HEAD), (gun(1.45), HAND)], crossbow_moves(), paint=paint_carabineer, **MOUSTACHE),
    # 8 Imperiales Zeitalter
    "musketeer": soldier(WOOL, (76, 52, 36), [(wide_hat("black", "white", 0.12), HEAD), (gun(2.35), HAND)], crossbow_moves(), paint=paint_musketeer, **MOUSTACHE),
    "halberdier": soldier(WOOL, (150, 96, 52), [(morion(), HEAD), (halberd(), HAND)], PIKE, paint=paint_halberdier, trousers=True),
    "hand_cannoneer": soldier(WOOL, (60, 44, 34), [(wide_hat("leather"), HEAD), (hand_cannon(), HAND)], crossbow_moves(), paint=paint_cannoneer, trousers=True),
    "elite_guard": soldier(WOOL, (70, 50, 36), [(shako(), HEAD), (gun(2.25, bayonet=True), HAND), (knapsack(), KNAPSACK)], crossbow_moves(),
                           paint=uniform((238, 234, 224), (238, 234, 224), (232, 230, 222), (214, 178, 90)), trousers=True, **MOUSTACHE),
    # 9 Industriezeitalter
    "grenadier": soldier(WOOL, (56, 42, 34), [(bearskin(), HEAD), (gun(2.25, "wood_dark", bayonet=True), HAND), (knapsack(), KNAPSACK)], crossbow_moves(),
                         paint=uniform((176, 40, 36), (238, 234, 224), (46, 44, 48), (176, 40, 36)), trousers=True, **MOUSTACHE),
    "partisan": soldier(WOOL, (84, 58, 40), [(wide_hat("felt"), HEAD), (gun(1.95, bands="steel_dark"), HAND)], crossbow_moves(), paint=paint_partisan, trousers=True),
})


# --- Epochen 10 bis 14 ---
def rifle(length=1.9, stock="wood", mag=False, scope=False, bayonet=False, bipod=False):
    """Repetiergewehr oder Sturmgewehr; stock: Farbe von Kolben und Schaft."""
    m = Mesh().box((-0.045, -length * 0.55, 0.05), (0.045, 0.1, 0.15), stock)
    m.prism([(0.02, 0.12), (0.62, -0.12), (0.66, 0.1), (0.08, 0.17)], 0, 0.07, stock)
    tube(m, [(0, 0.05, 0.17), (0, -length, 0.17)], [0.04, 0.026], "steel_dark", 6)
    m.box((-0.05, -0.32, 0.12), (0.05, 0.08, 0.2), "steel_dark").box((-0.02, -length + 0.02, 0.17), (0.02, -length + 0.06, 0.25), "steel_dark")
    tube(m, [(-0.05, 0.0, 0.17), (-0.13, 0.02, 0.15)], [0.015, 0.025], "steel", 4)
    if mag:
        m.box((-0.035, -0.42, -0.2), (0.035, -0.28, 0.1), "black").box((-0.03, 0.02, -0.14), (0.03, 0.1, 0.06), "black")
    if scope:
        tube(m, [(0, 0.12, 0.29), (0, 0.0, 0.29), (0, -0.4, 0.29), (0, -0.52, 0.29)], [0.05, 0.035, 0.035, 0.06], "black", 6)
    if bayonet:
        tube(m, [(0, -length + 0.05, 0.12), (0, -length - 0.5, 0.12)], [0.03, 0.003], "steel", 4)
    if bipod:
        for x in (-0.16, 0.16):
            tube(m, [(0, -length * 0.8, 0.14), (x, -length * 0.72, -0.35)], 0.018, "steel_dark", 4)
    return m


def machine_gun():
    """Schweres Maschinengewehr mit Kuehlmantel, Dreibeinstummeln und Patronengurt."""
    m = Mesh().box((-0.09, -0.5, 0.0), (0.09, 0.3, 0.24), "steel_dark").box((-0.04, 0.3, 0.02), (0.04, 0.62, 0.16), "wood_dark")
    tube(m, [(0, -0.5, 0.14), (0, -1.55, 0.14)], 0.095, "field_grey", 8)
    tube(m, [(0, -1.55, 0.14), (0, -1.85, 0.14)], [0.035, 0.05], "steel_dark", 6)
    for x in (-0.22, 0.22):
        tube(m, [(0, -1.2, 0.06), (x, -1.05, -0.42)], 0.025, "steel_dark", 4)
    m.box((0.09, -0.4, -0.22), (0.3, -0.1, 0.06), "olive")
    for k in range(5):
        m.box((-0.13 - 0.02 * k, -0.3, 0.06 - 0.1 * k), (-0.09 - 0.02 * k, -0.18, 0.12 - 0.1 * k), "gold")
    return m


def launcher(front, back, thick, color, missile=None, sight=True, shield_plate=False):
    """Rohr auf der Schulter; missile: Farbe der Raketenspitze."""
    z = 0.32
    m = tube(Mesh(), [(0, back, z), (0, back - 0.12, z), (0, -front + 0.12, z), (0, -front, z)], [thick * 1.25, thick, thick, thick * 1.2], color, 10)
    for y in (back, -front):
        m.lathe([(thick * 1.1, thick * 1.1, y), (0.0, 0.0, y * 0.97)], "black", (0, z), 10, axis=1)
    m.box((-0.03, -0.05, -0.02), (0.03, 0.04, 0.24), "wood_dark").box((-0.03, -0.5, 0.0), (0.03, -0.42, 0.24), "wood_dark")
    if sight:
        m.box((-0.26, -0.55, z - 0.02), (-0.13, -0.35, z + 0.22), "steel_dark")
    if shield_plate:
        m.box((-0.36, -0.72, z - 0.2), (0.3, -0.69, z + 0.36), color)
    if missile:
        tube(m, [(0, -front, z), (0, -front - 0.18, z), (0, -front - 0.42, z)], [thick * 0.8, thick * 0.75, 0.01], missile, 8)
    return m


def flame_gun():
    m = tube(Mesh(), [(0, 0.35, 0.1), (0, -1.5, 0.12)], 0.04, "steel_dark", 6)
    tube(m, [(0, -1.4, 0.12), (0, -1.75, 0.13)], [0.06, 0.1], "steel", 8)
    m.box((-0.04, -0.08, -0.12), (0.04, 0.05, 0.12), "wood_dark").box((-0.04, -0.62, -0.1), (0.04, -0.52, 0.12), "wood_dark")
    return tube(m, [(0, 0.35, 0.1), (0.12, 0.62, -0.05), (0.2, 0.75, -0.4)], 0.03, "rubber", 5)


def fuel_tanks():
    m = Mesh()
    for x in (-0.17, 0.17):
        m.lathe([(0.0, 0.0, -0.62), (0.13, 0.13, -0.52), (0.16, 0.16, -0.4), (0.16, 0.16, 0.36), (0.12, 0.12, 0.48), (0.0, 0.0, 0.55)], "olive", (x, 0.2), 9)
        m.lathe([(0.165, 0.165, 0.05), (0.165, 0.165, 0.15)], "player", (x, 0.2), 9)
    return m.box((-0.2, 0.0, -0.45), (0.2, 0.07, 0.4), "leather").box((-0.15, 0.17, 0.5), (0.15, 0.23, 0.56), "steel")


def pistol(energy=False):
    """Pistole mit Anschlagschaft, beide Haende halten sie."""
    if energy:
        m = Mesh().box((-0.05, -0.9, 0.06), (0.05, 0.3, 0.2), "suit").box((-0.055, -0.75, 0.11), (0.055, 0.1, 0.15), "glow")
        tube(m, [(0, -0.9, 0.13), (0, -1.25, 0.13)], [0.035, 0.05], "suit_dark", 6)
        return m.box((-0.035, -0.03, -0.18), (0.035, 0.08, 0.08), "suit_dark")
    m = Mesh().box((-0.04, -0.4, 0.07), (0.04, 0.1, 0.19), "steel_dark").box((-0.035, -0.42, -0.1), (0.035, -0.28, 0.08), "steel_dark")
    tube(m, [(0, -0.4, 0.15), (0, -1.1, 0.15)], [0.034, 0.026], "steel_dark", 6)
    m.box((-0.04, -0.7, 0.07), (0.04, -0.45, 0.12), "wood_dark")
    m.prism([(0.06, 0.06), (0.52, -0.1), (0.55, 0.12), (0.1, 0.16)], 0, 0.05, "wood")
    return m.box((-0.035, -0.02, -0.16), (0.035, 0.09, 0.1), "wood_dark")


def laser_rifle(heavy=False, trim="glow"):
    wide = 0.1 if heavy else 0.07
    m = Mesh().box((-wide, -0.7, 0.02), (wide, 0.15, 0.24), "suit").box((-0.05, 0.15, 0.0), (0.05, 0.6, 0.16), "suit_dark")
    m.box((-wide - 0.01, -0.6, 0.11), (wide + 0.01, -0.05, 0.16), trim)
    for z in ((0.07, 0.2) if heavy else (0.13,)):
        tube(m, [(0, -0.7, z), (0, -1.55, z)], 0.045, "suit_dark", 6)
        tube(m, [(0, -1.5, z), (0, -1.65, z)], [0.05, 0.035], trim, 6)
    m.box((-0.03, -0.45, 0.24), (0.03, -0.1, 0.32), "suit_dark")
    return m.box((-0.035, -0.02, -0.15), (0.035, 0.08, 0.04), "suit_dark").box((-0.05, -0.55, -0.12), (0.05, -0.4, 0.04), "suit_dark")


def arm_cannon():
    """Waffenarm des Cyborgs: umschliesst Hand und Unterarm."""
    m = tube(Mesh(), [(0, 0.45, 0.08), (0, 0.1, 0.08), (0, -0.7, 0.08)], [0.13, 0.17, 0.14], "steel", 9)
    for y in (0.05, -0.25, -0.5):
        m.lathe([(0.178, 0.178, y), (0.178, 0.178, y - 0.06)], "glow_red", (0, 0.08), 9, axis=1)
    return tube(m, [(0, -0.7, 0.08), (0, -1.1, 0.08), (0, -1.2, 0.08)], [0.075, 0.075, 0.1], "steel_dark", 8)


def mortar():
    """Moerser, steht vor dem Mann am Boden (Figurenmasse: 4,6 hoch, vorn ist -y)."""
    m = Mesh().box((-0.45, -1.15, 0.0), (0.45, -0.35, 0.08), "steel_dark")
    m = tube(m, [(0, -0.72, 0.1), (0, -1.55, 2.1)], [0.2, 0.17], "olive", 10)
    tube(m, [(0, -1.5, 1.98), (0, -1.56, 2.13)], 0.2, "steel_dark", 10)
    for x in (-0.55, 0.55):
        tube(m, [(0, -1.4, 1.45), (x, -2.25, 0.0)], 0.045, "steel_dark", 5)
    m.box((-0.3, -1.98, 0.62), (0.3, -1.9, 0.7), "steel_dark")
    m.box((0.75, -0.9, 0.0), (1.35, -0.45, 0.35), "wood")
    for x in (0.9, 1.05, 1.2):
        tube(m, [(x, -0.67, 0.33), (x, -0.67, 0.5), (x, -0.67, 0.62)], [0.06, 0.06, 0.005], "gold", 6)
    return m


def shell():
    return tube(Mesh(), [(0, 0, -0.28), (0, 0, -0.12), (0, 0, 0.12), (0, 0, 0.3)], [0.04, 0.1, 0.1, 0.005], "gold", 7)


def mortar_pack():
    return tube(Mesh(), [(-0.3, 0.2, -0.8), (0.3, 0.2, 0.75)], [0.16, 0.13], "olive", 9)


# Kopfbedeckungen
def field_helmet(color, kind="pot", band="player"):
    """pot: runder Stahlhelm, brim: flacher Tellerhelm, flare: heruntergezogener Nackenschutz."""
    at = (0, kleidung.HEAD_Y)
    m = Mesh()
    if kind == "brim":
        m.lathe([(0.2, 0.28, 0.37), (0.4, 0.47, 0.33), (0.4, 0.47, 0.35), (0.24, 0.32, 0.41)], color, at, 14)
        m.lathe([(0.24, 0.32, 0.41), (0.236, 0.315, 0.45)], band, at, 14)
        return m.lathe(kleidung.dome(0.235, 0.314, 0.45, 0.6), color, at, 14)
    if kind == "flare":
        m.lathe([(0.21, 0.3, 0.2), (0.285, 0.37, 0.16), (0.25, 0.335, 0.33)], color, at, 14, open_front=3)
        m.box((-0.17, -0.42, 0.33), (0.17, -0.3, 0.355), color)
    else:
        m.lathe([(0.215, 0.3, 0.25), (0.27, 0.36, 0.26), (0.25, 0.335, 0.33)], color, at, 14)
    m.lathe([(0.25, 0.335, 0.33), (0.247, 0.33, 0.385)], band, at, 14)
    return m.lathe(kleidung.dome(0.246, 0.328, 0.385, 0.65, 5), color, at, 14)


def peaked_cap(color, goggles=False):
    at = (0, kleidung.HEAD_Y)
    m = visor(Mesh(), 0.34)
    m.lathe([(0.212, 0.295, 0.31), (0.215, 0.298, 0.41)], "player", at)
    m.lathe([(0.215, 0.298, 0.41), (0.3, 0.38, 0.5), (0.27, 0.34, 0.54), (0.0, 0.0, 0.56)], color, at)
    m.box((-0.035, -0.35, 0.36), (0.035, -0.32, 0.43), "gold")
    return add_goggles(m, 0.43, 0.36) if goggles else m


def add_goggles(m, z, y):
    for x in (-0.09, 0.09):
        m.lathe([(0.08, 0.065, -y - 0.05), (0.08, 0.065, -y + 0.04)], "leather", (x, z), 8, axis=1)
        m.lathe([(0.065, 0.05, -y - 0.055), (0.0, 0.0, -y - 0.06)], "visor", (x, z), 8, axis=1)
    return m


def flight_cap():
    """Lederne Fliegerhaube mit Brille, dazu ein wehender Schal in Spielerfarbe."""
    m = kleidung.headscarf("leather")
    add_goggles(m, 0.36, 0.31)
    m.lathe([(0.2, 0.26, -0.14), (0.235, 0.29, -0.06), (0.2, 0.25, 0.0)], "player", (0, 0.02), 10)
    m.quad([(-0.02, 0.27, -0.03), (0.16, 0.25, -0.05), (0.3, 0.78, -0.12), (0.08, 0.84, -0.16)], [(0, 0.2, 1)] * 4, "player")
    return m


def side_beret(eyepiece=False):
    at = (0.05, kleidung.HEAD_Y)
    m = Mesh().lathe([(0.2, 0.3, 0.33), (0.22, 0.31, 0.37)], "black", (0, kleidung.HEAD_Y))
    m.lathe([(0.22, 0.31, 0.37), (0.31, 0.37, 0.46), (0.24, 0.3, 0.53), (0.0, 0.0, 0.55)], "player", at)
    m.box((-0.17, -0.36, 0.38), (-0.09, -0.33, 0.46), "gold")
    if eyepiece:
        m.box((-0.17, -0.36, 0.18), (-0.03, -0.33, 0.28), "glow").box((-0.22, -0.34, 0.19), (-0.19, 0.02, 0.26), "steel_dark")
    return m


def ghillie_hood():
    m = kleidung.headscarf("camo_dark")
    for k in range(16):
        turn, height = k * 2.4, 0.16 + 0.026 * k
        out = (math.sin(turn), 0.25 - math.cos(turn))
        if out[1] < -0.55 and height < 0.4:
            continue
        x, y = out[0] * 0.21, out[1] * 0.28
        tube(m, [(x, y, height), (x * 1.5, y * 1.35, height - 0.1)], [0.06, 0.005], ("olive", "khaki", "camo_dark")[k % 3], 3)
    return m


def fire_hood():
    """Schutzhaube mit Gasmaske."""
    m = Mesh().lathe([(0.26, 0.32, -0.16), (0.24, 0.32, 0.05), (0.25, 0.35, 0.28), (0.19, 0.27, 0.5), (0.0, 0.0, 0.59)], "sand", (0, kleidung.HEAD_Y), 12)
    m.box((-0.15, -0.42, 0.02), (0.15, -0.33, 0.34), "rubber")
    for x in (-0.075, 0.075):
        m.lathe([(0.065, 0.065, -0.44), (0.0, 0.0, -0.45)], "gold", (x, 0.24), 8, axis=1)
    return tube(m, [(0, -0.4, 0.08), (0, -0.56, 0.04)], [0.08, 0.075], "olive", 8)


def trooper_helmet(color, accent):
    """Geschlossener Helm mit dunklem Visier."""
    def paint(ring, turn):
        front = min(turn, 1 - turn)
        if ring in (2, 3) and front < 0.22:
            return "visor"
        return accent if ring == 4 or ring == 1 and front > 0.2 else color
    return Mesh().lathe([(0.17, 0.2, -0.12), (0.25, 0.32, -0.02), (0.27, 0.35, 0.13), (0.275, 0.36, 0.28), (0.26, 0.33, 0.42), (0.2, 0.26, 0.54), (0.0, 0.0, 0.6)],
                        paint, (0, kleidung.HEAD_Y), 14)


def glass_helmet():
    """Raumhelm mit offenem Gesicht: Ring, Schale hinten und oben."""
    m = Mesh().lathe([(0.2, 0.24, -0.16), (0.31, 0.37, -0.1), (0.31, 0.37, -0.03), (0.27, 0.33, 0.0)], "suit_dark", (0, kleidung.HEAD_Y), 14)
    m.lathe([(0.27, 0.33, 0.0), (0.29, 0.36, 0.2), (0.27, 0.33, 0.38)], "suit", (0, kleidung.HEAD_Y), 14, open_front=3)
    return m.lathe([(0.27, 0.33, 0.38), (0.2, 0.25, 0.54), (0.0, 0.0, 0.6)], lambda ring, turn: "player" if ring else "suit", (0, kleidung.HEAD_Y), 14)


def cyborg_plate():
    """Metallene Schaedelhaelfte mit rotem Auge."""
    m = Mesh()
    rings = [(0.205, 0.27, -0.02), (0.212, 0.31, 0.15), (0.212, 0.31, 0.32), (0.16, 0.23, 0.48), (0.0, 0.0, 0.56)]
    full = Mesh().lathe(rings, "steel", (0, kleidung.HEAD_Y), 12)
    m.tris = [t for t in full.tris if all(c[1][0] > -0.02 for c in t)]
    m.lathe([(0.05, 0.05, -0.36), (0.0, 0.0, -0.37)], "glow_red", (0.09, 0.24), 8, axis=1)
    m.box((0.03, -0.355, 0.19), (0.15, -0.3, 0.29), "steel_dark")
    return tube(m, [(0.2, 0.05, 0.35), (0.26, 0.05, 0.6)], [0.03, 0.01], "steel_dark", 4)


def visor_mask():
    """Schmales Leuchtvisier und zwei Zoepfe mit Ringen in Spielerfarbe."""
    m = Mesh().box((-0.19, -0.35, 0.2), (0.19, -0.27, 0.3), "suit").box((-0.17, -0.365, 0.225), (0.17, -0.345, 0.275), "glow")
    for x in (-0.13, 0.13):
        tube(m, [(x, 0.18, 0.38), (x * 1.5, 0.34, 0.2), (x * 1.6, 0.36, -0.25), (x * 1.4, 0.34, -0.6)], [0.05, 0.06, 0.05, 0.01], "suit", 5)
        tube(m, [(x * 1.58, 0.35, 0.02), (x * 1.6, 0.36, -0.08)], 0.075, "player", 5)
    return m


def field_pack(color="olive"):
    m = Mesh().box((-0.32, 0.0, -0.45), (0.32, 0.3, 0.3), color).box((-0.22, 0.3, -0.4), (0.22, 0.38, 0.0), color)
    return tube(m, [(-0.38, 0.15, 0.4), (0.38, 0.15, 0.4)], 0.1, "player", 7)


def power_pack(jets=False):
    m = Mesh().box((-0.3, 0.0, -0.45), (0.3, 0.26, 0.4), "suit").box((-0.06, 0.26, -0.35), (0.06, 0.28, 0.3), "glow")
    if jets:
        for x in (-0.36, 0.36):
            m.lathe([(0.16, 0.16, -0.7), (0.13, 0.13, -0.5), (0.13, 0.13, 0.35), (0.0, 0.0, 0.5)], "suit_dark", (x, 0.18), 8)
            m.lathe([(0.12, 0.12, -0.69), (0.0, 0.0, -0.66)], "glow_red", (x, 0.18), 8)
    return m


# Stoffe
def plain(color, strong=1.0):
    return lambda x, y: cloth(color, x, y, strong)


def camo(*colors):
    """Fleckentarn aus drei bis vier Farben."""
    def paint(x, y):
        value = 0.65 * noise(x, y, 52) + 0.35 * noise(x + 300, y + 90, 23)
        step = min(len(colors) - 1, max(0, int((value - 0.3) / 0.4 * len(colors))))
        return cloth(colors[step], x, y, 0.45)
    return paint


def combat(stoff, boots=(50, 40, 32), boot_at=270, gear=(112, 98, 66), puttee=None, vest=None, gloves=None, collar=None, suspenders=True):
    """Felduniform: Oberarme in Spielerfarbe, Koppelzeug mit Taschen, Stiefel; vest: Splitterweste."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        if kind == "leg":
            if a > boot_at:
                return cloth(boots, x, y, 0.5)
            if puttee and a > 170:
                return cloth(tuple(int(c * 0.7) for c in puttee) if (a + int(b * 0.2)) % 24 < 4 else puttee, x, y, 0.5)
            if vest and 146 < a < 190 and 70 < b < 190:
                return cloth(vest, x, y, 0.5)                    # Knieschutz
            return stoff(x, y)
        if kind == "shoe":
            return cloth(boots, x, y, 0.5)
        if kind == "arm":
            return (cloth((214, 214, 214), x, y), P) if a < 672 else stoff(x, y)
        if kind == "hand":
            return cloth(gloves or SKIN, x, y, 0.4)
        if kleidung.neck(a, b):
            return cloth(collar or SKIN, x, y, 0.3)
        if 728 < b < 768:
            return (150, 142, 110) if a > 492 else cloth(gear, x, y, 0.5)
        if 768 <= b < 830 and 300 < a < 470 and a % 60 > 8 or 690 < b <= 728 and 330 < a < 470 and a % 48 > 7:
            return cloth(tuple(int(c * (0.7 if b < 700 or 768 <= b < 778 else 1.05)) for c in gear), x, y, 0.4)
        if vest and b < 728 and (a > 300 or a < 215):
            line = b % 74 < 6 or kind == "front" and abs(a - 508) < 4
            pocket = kind == "front" and 540 < b < 680 and a < 480 and a % 62 < 5
            return cloth(tuple(int(c * 0.65) for c in vest) if line or pocket else vest, x, y, 0.6)
        if suspenders and b < 728 and (abs(a - 408) < 13 if kind == "front" else abs(a - (18 + max(0, 620 - b) * 0.28)) < 13):
            return cloth(gear, x, y, 0.4)
        if kind == "front" and a > 506 and b < 728:
            return tuple(int(c * 0.6) for c in stoff(x, y))
        if kleidung.trousers_mark(a, b):
            return tuple(int(c * 0.6) for c in stoff(x, y))
        return stoff(x, y)
    return paint


def officer(coat, breeches, boots=(52, 38, 28), buttons=(206, 172, 90), scarf=None, belt=(84, 54, 32)):
    """Offiziersmantel, zweireihig, mit Koppel und Schulterriemen; Oberarme und Kragen in Spielerfarbe."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        if kind == "leg":
            return cloth(boots, x, y, 0.5) if a > 200 else cloth(breeches, x, y)
        if kind == "shoe":
            return cloth(boots, x, y, 0.5)
        if kind == "arm":
            return (cloth((214, 214, 214), x, y), P) if a < 660 else cloth(tuple(int(c * 0.8) for c in coat) if a > 820 else coat, x, y)
        if kind == "hand":
            return cloth((120, 84, 54), x, y, 0.4)
        if kleidung.neck(a, b):
            return cloth(scarf or (222, 216, 200), x, y, 0.5)
        if b < 322:
            return cloth((214, 214, 214), x, y), P
        if 728 < b < 768:
            return buttons if a > 488 else cloth(belt, x, y, 0.4)
        if strap(x, y, 12):
            return cloth(belt, x, y, 0.4)
        if kind == "front":
            lapel = 512 - max(0, 520 - b) * 0.42
            if a > lapel and b < 520:
                return cloth(scarf or (196, 190, 170), x, y, 0.6)
            if abs(a - lapel) < 5 or abs(a - 508) < 4:
                return cloth(tuple(int(c * 0.6) for c in coat), x, y, 0.4)
            if b > 500 and (a - 462) ** 2 + (b % 84 - 42) ** 2 < 70:
                return buttons
        return cloth(tuple(int(c * 0.75) for c in coat) if b > 1000 else coat, x, y)
    return paint


def paint_pilot(x, y):
    """Flieger des Ersten Weltkriegs: Lederjacke mit Pelzkragen, helle Reithose, hohe Stiefel."""
    kind, a, b = kleidung.region(x, y)
    if kind == "leg":
        return cloth((56, 38, 28), x, y, 0.5) if a > 180 else cloth((206, 192, 158), x, y)
    if kind == "shoe":
        return cloth((56, 38, 28), x, y, 0.5)
    if kind == "arm":
        return (cloth((214, 214, 214), x, y), P) if a < 660 else cloth((126, 78, 44), x, y, 0.9)
    if kind == "hand":
        return cloth((84, 56, 36), x, y, 0.5)
    if b < 340:
        return fur((196, 160, 110), x, y)
    if 728 < b < 764:
        return (206, 172, 90) if a > 490 else cloth((66, 42, 26), x, y, 0.5)
    if b < 840:
        dark = kind == "front" and abs(a - 470) < 5 or 824 < b
        return cloth((76, 46, 28) if dark else (126, 78, 44), x, y, 1.0)
    return cloth((120, 108, 84), x, y) if kleidung.trousers_mark(a, b) else cloth((206, 192, 158), x, y)


def paint_ghillie(x, y):
    """Tarnanzug aus Netz und Laub."""
    kind, a, b = kleidung.region(x, y)
    if kind == "hand":
        return cloth((86, 84, 56), x, y, 0.5)
    if kind == "shoe" or kind == "leg" and a > 320:
        return cloth((52, 42, 32), x, y, 0.5)
    if kind == "arm" and 560 < a < 640 or kind not in ("arm", "leg") and 716 < b < 764:
        return cloth((214, 214, 214), x, y), P
    pick = noise(x, y, 40)
    return fur((74, 88, 48) if pick < 0.42 else ((108, 112, 62) if pick < 0.68 else (120, 98, 62)), y if kind in ("arm", "leg") else x, x if kind in ("arm", "leg") else y)


def paint_robe(x, y):
    """Bodenlange Robe mit Leuchtlinie (Aufteilung des Kleides f_dress)."""
    part = kleidung.region_dress(x, y)
    kind, a, b = part
    if kind == "hand":
        return cloth(SKIN, x, y, 0.3)
    if kind == "arm":
        return (cloth((214, 214, 214), x, y), P) if a < 672 else cloth((112, 86, 62), x, y, 1.2)
    if kind in ("leg", "shoe"):
        return cloth((66, 50, 38), x, y, 0.5)
    if kind == "front" and a > 500 and b > 330:
        return (90, 235, 255), "glow"
    if abs(b - 620) < 24:
        return cloth((214, 214, 214), x, y), P
    return cloth((112, 86, 62), x, y, 1.5)


def armor(main, dark, legs_player=True, chest_player=False, glow=(90, 235, 255), plates=True):
    """Panzeranzug der Zukunft: Platten, Fugen, Leuchtstreifen."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        if kind == "leg":
            if a > 250:
                return (glow, "glow") if abs(a - 262) < 5 else cloth(dark if a > 300 else main, x, y, 0.3)
            if 150 < a < 200 and 60 < b < 196:
                return cloth(main, x, y, 0.3)
            return (cloth((206, 206, 206), x, y, 0.5), P) if legs_player else cloth(dark, x, y, 0.4)
        if kind == "shoe":
            return cloth(dark, x, y, 0.3)
        if kind == "arm":
            if 690 < a < 706:
                return glow, "glow"
            return (cloth((214, 214, 214), x, y, 0.4), P) if a < 620 else cloth(dark if a < 745 else main, x, y, 0.3)
        if kind == "hand" or b < 286:
            return cloth(dark, x, y, 0.3)
        if 716 < b < 760:
            return (glow, "glow") if a > 480 else cloth(dark, x, y, 0.3)
        if b < 716:
            if plates and (abs(b - 520) < 5 or abs(b - 620) < 5 or abs(a - 262) < 8 or kind == "front" and a > 507):
                return cloth(dark, x, y, 0.2)
            if kind == "front" and 380 < b < 440 and a > 462:
                return glow, "glow"
            if chest_player and b < 520 and a > 280 or not legs_player and kind == "back" and a < 150:
                return cloth((214, 214, 214), x, y, 0.4), P
            return cloth(main, x, y, 0.3)
        return (cloth((206, 206, 206), x, y, 0.5), P) if legs_player and b > 800 else cloth(dark, x, y, 0.4)
    return paint


def paint_cyborg(x, y):
    """Halb Mensch, halb Maschine: linke Rumpfhaelfte aus Metall, Arme verkabelt, olive Hose."""
    kind, a, b = kleidung.region(x, y)
    metal = lambda: (cloth((84, 90, 98), x, y, 0.2) if (int(x) % 58 < 6 or int(y) % 74 < 6) else cloth((176, 182, 190), x, y, 0.3))
    if kind in ("leg", "shoe"):
        if a > 250:
            return cloth((50, 44, 40), x, y, 0.4)
        return cloth((86, 92, 58), x, y)
    if kind == "arm":
        if a < 640:
            return cloth((214, 214, 214), x, y, 0.5), P
        return ((255, 96, 60), "glow") if abs(a - 652) < 5 else metal()
    if kind == "hand":
        return cloth((110, 116, 124), x, y, 0.3)
    if b > 760:
        return cloth((52, 56, 36), x, y) if kleidung.trousers_mark(a, b) else cloth((86, 92, 58), x, y)
    if b > 716:
        return cloth((214, 214, 214), x, y, 0.5), P
    side = x if 262 < x < 762 else (x + 512) % 1024
    if abs(side - 512) < 5 and kind == "front":
        return (255, 96, 60), "glow"
    return metal() if x > 512 else cloth(SKIN, x, y, 0.45)


def paint_agent(x, y):
    """Schwarzer Kampfanzug mit Naehten und Akzenten in Spielerfarbe."""
    kind, a, b = kleidung.region(x, y)
    black = (50, 52, 62)
    if kind == "leg":
        if a > 210:
            return (cloth((190, 190, 190), x, y, 0.4), P) if a < 226 else cloth((34, 34, 40), x, y, 0.4)
        return cloth(black, x, y, 0.8)
    if kind == "shoe":
        return cloth((34, 34, 40), x, y, 0.4)
    if kind == "arm":
        if a < 600 or 760 < a < 850:
            return cloth((214, 214, 214), x, y, 0.4), P
        return cloth(black, x, y, 0.7)
    if kind == "hand":
        return cloth((34, 34, 40), x, y, 0.4)
    if b < 300:
        return cloth(black, x, y, 0.5)
    if 716 < b < 752:
        return ((90, 235, 255), "glow") if a > 488 else (cloth((214, 214, 214), x, y, 0.4), P)
    if b < 716 and kind == "front" and abs(a - (340 + (b - 300) * 0.3)) < 9:
        return cloth((214, 214, 214), x, y, 0.4), P
    return cloth(black, x, y, 0.8)


def mortar_moves():
    """Granate hinter der Schulter greifen und ins Rohr fallen lassen (Nachladen der Armbrust aus 0 A.D.)."""
    def load(way):
        return 0.40 + way / HIT * 0.21 if way < HIT else 0.61 - (way - HIT) / (1 - HIT) * 0.21
    return [basis.WALK, ("action", FIGHT + "crossbowman/attack_ranged.dae", PERIOD, load),
            ("idle", basis.CITIZEN + "idle_relax_m_a.dae", None, None), DEATH]


KHAKI, OLIVE, FIELD = (152, 130, 88), (98, 102, 66), (112, 118, 106)
JUNGLE = camo((62, 72, 42), (104, 108, 62), (150, 132, 88), (70, 54, 38))
WOODLAND = camo((48, 58, 38), (88, 98, 56), (128, 112, 74), (46, 42, 34))
AIM = crossbow_moves
SOLDIERS.update({
    # 10 Erster Weltkrieg
    "doughboy": soldier(WOOL, (92, 64, 42), [(field_helmet("khaki", "brim"), HEAD), (rifle(2.0, bayonet=True), HAND), (field_pack("khaki"), KNAPSACK)], AIM(),
                        paint=combat(plain(KHAKI), puttee=(176, 156, 112), boot_at=340), trousers=True, **MOUSTACHE),
    "sharpshooter": soldier(WOOL, (112, 74, 44), [(wide_hat("camo_dark", "player", 0.1), HEAD), (rifle(2.2, scope=True), HAND)], AIM(),
                            paint=combat(plain((82, 98, 62)), boot_at=230, gear=(96, 64, 40)), trousers=True),
    "sniper": soldier(WOOL, (76, 54, 38), [(ghillie_hood(), HEAD), (rifle(2.3, "camo_dark", scope=True, bipod=True), HAND)], AIM(), paint=paint_ghillie, trousers=True, **MOUSTACHE),
    "grenade_launcher": soldier(WOOL, (84, 60, 40), [(field_helmet("field_grey", "flare"), HEAD), (launcher(1.15, 0.7, 0.17, "field_grey"), HAND)], AIM(),
                                paint=combat(plain(FIELD), boot_at=200), trousers=True, **MOUSTACHE),
    "machine_gun": soldier(WOOL, (70, 50, 36), [(field_helmet("field_grey", "flare"), HEAD), (machine_gun(), HAND)], AIM(),
                           paint=combat(plain(FIELD), boot_at=200, gear=(84, 58, 38), gloves=(84, 58, 38)), trousers=True),
    # 11 Zweiter Weltkrieg
    "marine": soldier(WOOL, (96, 68, 44), [(field_helmet("olive"), HEAD), (rifle(1.85), HAND), (field_pack(), KNAPSACK)], AIM(),
                      paint=combat(JUNGLE, puttee=(168, 152, 112), boot_at=330), trousers=True, **MOUSTACHE),
    "bazooka": soldier(WOOL, (120, 84, 52), [(field_helmet("olive"), HEAD), (launcher(1.7, 1.1, 0.13, "olive", shield_plate=True), HAND)], AIM(),
                       paint=combat(plain(OLIVE), boot_at=250), trousers=True, **MOUSTACHE),
    "flame_thrower": soldier(WOOL, (90, 64, 44), [(fire_hood(), HEAD), (flame_gun(), HAND), (fuel_tanks(), KNAPSACK)], AIM(),
                             paint=combat(plain((204, 184, 128)), boots=(60, 48, 38), boot_at=230, gear=(84, 66, 44), gloves=(84, 62, 42), collar=(204, 184, 128)), trousers=True, **MOUSTACHE),
    # 12 Atomzeitalter
    "stinger_soldier": soldier(WOOL, (84, 60, 40), [(field_helmet("camo_dark"), HEAD), (launcher(1.35, 0.9, 0.11, "camo_dark", missile="white"), HAND)], AIM(),
                               paint=combat(WOODLAND, boots=(38, 36, 34), boot_at=280, vest=(84, 90, 60)), trousers=True, **MOUSTACHE),
    "heavy_mortar": soldier(WOOL, (100, 72, 46), [(field_helmet("olive"), HEAD), (mortar(), None, ["action", "idle"]),
                            (shell(), "prop-weapon_L", {"action": [(0.46, 0.607)]}), (mortar_pack(), KNAPSACK, ["walk", "die"])], mortar_moves(),
                            paint=combat(plain(OLIVE), boot_at=260, vest=(92, 88, 58)), trousers=True, **MOUSTACHE),
    # 13 Digitales Zeitalter
    "sentinel": soldier(WOOL, (120, 84, 52), [(trooper_helmet("suit", "player"), HEAD), (laser_rifle(), HAND), (power_pack(), KNAPSACK)], AIM(),
                        paint=armor((214, 220, 228), (62, 68, 82)), trousers=True, glow=True, **MOUSTACHE),
    # 14 Nanozeitalter
    "guardian": soldier(WOOL, (120, 84, 52), [(trooper_helmet("suit_dark", "glow"), HEAD), (laser_rifle(True), HAND), (power_pack(True), KNAPSACK)], AIM(),
                        paint=armor((128, 138, 154), (44, 48, 60), legs_player=False, chest_player=True), trousers=True, glow=True, **MOUSTACHE),
})
# Soldatinnen ab Epoche 11: gleiche Ausruestung, eigener Koerper und Kopf; Name mit angehaengtem w
for unit_name, tone in (("marine", (120, 80, 50)), ("bazooka", (170, 120, 74)), ("flame_thrower", (96, 66, 44)), ("stinger_soldier", (112, 78, 48)),
                        ("heavy_mortar", (150, 100, 62)), ("sentinel", (190, 150, 100)), ("guardian", (96, 66, 44))):
    man = SOLDIERS[unit_name]
    SOLDIERS[unit_name + "w"] = dict(man, body="f_tunic_short", height=0.96, images=dict(man["images"], head=(basis.FACE, haired(tone))),
                                     parts=[head("head_female_shorthair")] + man["parts"][1:])


def body_factor(body, atlas, head_part):
    """Massstab nur aus Koerper und Kopf im normalen Gang, damit Soldaten so gross wie Buerger sind."""
    figure = basis.Figure(body, atlas, [head_part])
    points, _ = figure.pose(basis.Clip(basis.WALK[1]).world(0), "walk")
    heights = [p[1] for p in points]
    return basis.HEIGHT / (max(heights) - min(heights))


def build(unit):
    spec, name = SOLDIERS[unit], "soldier_" + unit
    body = basis.Body("meshes/skeletal/new/%s.dae" % spec["body"], spec.get("trousers", False))
    atlas = Atlas(2)
    for cell, (path, paint) in spec["images"].items():
        atlas.put(cell, path, paint)
    if "paint" in spec:
        atlas.draw("body", spec["paint"], 1024)
    elif "paint_over" in spec:
        atlas.paint_over("body", *spec["paint_over"])
    atlas.draw("own", basis.swatches, 1.0)
    if not spec.get("glow"):
        atlas.glow = {}                  # Leuchtfarben gibt es erst in der Zukunft
    atlas.save(name)
    factor = body_factor(body, atlas, spec["parts"][0]) * spec.get("height", 1.0)
    print(basis.export(name, basis.Figure(body, atlas, spec["parts"]), spec["clips"], name, factor)[0])


if __name__ == "__main__":
    for wanted in sys.argv[1:] or SOLDIERS:
        build(wanted)
