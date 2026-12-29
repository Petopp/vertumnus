#!/usr/bin/env python3
"""Baut Gebaeude mit der gemeinsamen Texturtafel (tools/building_textures.py). Alles selbst entworfen.

Aufruf: python3 -B tools/textured_buildings.py [gebaeude_epoche oder region/gebaeude_epoche ...]
Die anderen Bauregionen stehen in tools/textured_regions.py, die uebrigen Gebaeudetypen in tools/textured_kits.py,
die Epoche 7 in tools/textured_renaissance.py.
Eingang und Schauseite liegen bei +Z, denn von dort blickt die Kamera im Spiel."""
import json
from math import atan2, ceil, cos, floor, hypot, pi, sin, sqrt, tau
from pathlib import Path
import struct
import sys

from building_textures import CELL, NAMES, PAD, SIZE, TALL, chance

FOLDER = Path(__file__).resolve().parents[1] / "assets/buildings"
TILE = {"ashlar": 1.0, "rubble": 1.1, "brick": 1.0, "plaster": 1.3, "tiles": 1.0, "slate": 1.0, "thatch": 1.1, "planks": 0.9,
        "beam": 0.6, "paving": 1.3, "concrete": 1.2, "metal": 1.0, "cloth": 0.6,
        "pantile": 1.0, "glaze": 0.9, "logs": 0.95, "felt": 1.0, "mosaic": 1.0, "marble": 1.1}
# Ausschnitte auf der Tafel: Feld, dann links, oben, rechts, unten (0 bis 1)
PARTS = {"door": ("door", 0, 0, 1, 1), "gothic": ("windows", 0, 0, .5, .5), "lattice": ("windows", .5, 0, 1, .5), "slit": ("windows", 0, .5, .5, 1),
         "rose": ("windows", .5, .5, 1, 1), "gold": ("extras", .03, .03, .47, .47), "copper": ("extras", .53, .03, .97, .47),
         "dark": ("extras", .03, .53, .47, .97), "target": ("extras", .5, .5, 1, 1),
         "paper": ("windows2", 0, 0, .5, .5), "round": ("windows2", .5, 0, 1, .5), "cabin": ("windows2", 0, .5, .5, 1), "open": ("windows2", .5, .5, 1, 1),
         "red_door": ("portals", 0, 0, .5, .5), "moorish": ("portals", .5, 0, 1, .5), "yurt_door": ("portals", 0, .5, .5, 1), "plank_door": ("portals", .5, .5, 1, 1)}


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def unit(a):
    n = sqrt(dot(a, a)) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


def mul(tint, k):
    return tuple(c * k for c in tint) if isinstance(tint, tuple) else tint * k


def cut(poly, axis, at, keep):
    """Schneidet ein Vieleck aus (u, v) an einer Linie; keep: 1 = groessere Seite behalten."""
    out = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        a, b = (p[axis] - at) * keep, (q[axis] - at) * keep
        if a >= 0:
            out.append(p)
        if (a > 0 > b) or (a < 0 < b):
            t = a / (a - b)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


class Model:
    def __init__(self):
        self.parts = {"Bauwerk": [], "PlayerCloth": []}
        self.turn = (1.0, 0.0, 0.0, 0.0, 0.0)              # cos, sin, Verschiebung
        self.shrink, self.centered, self.quarter = 1.0, True, False   # fuer Mauer und Tor: Massstab, Ursprung behalten, laengs Z

    def place(self, x=0.0, y=0.0, z=0.0, angle=0.0):
        self.turn = (cos(angle), sin(angle), x, y, z)

    def _emit(self, name, points, normal, uvs, colors):
        c, s, x, y, z = self.turn
        move = lambda p: (p[0] * c + p[2] * s + x, p[1] + y, -p[0] * s + p[2] * c + z)
        spin = (normal[0] * c + normal[2] * s, normal[1], -normal[0] * s + normal[2] * c)
        for i in range(1, len(points) - 1):
            for k in (0, i, i + 1):
                self.parts[name].append((move(points[k]), spin, uvs[k], colors[k]))

    def shade(self, p, tint, floor_y=0.0):
        """tint: Helligkeit oder Farbe (rot, gruen, blau); nahe am Boden etwas dunkler."""
        k = 0.7 + 0.3 * min(1.0, max(0.0, (p[1] - floor_y) / 0.35))
        return tuple(min(1.0, k * c) for c in (tint if isinstance(tint, tuple) else (tint,) * 3))

    def face(self, points, cell, tint=1.0, along=None, player=False, outward=None):
        """Ebene Flaeche mit wiederholter Textur. along: Richtung der Maserung nach unten."""
        n = unit(cross(sub(points[1], points[0]), sub(points[2], points[0])))
        if n == (0.0, 0.0, 0.0):
            return
        if outward and dot(n, outward) < 0:
            points, n = points[::-1], (-n[0], -n[1], -n[2])
        size = TILE[cell]
        if along and abs(dot(along, n)) < 0.97:
            up = unit(sub(along, tuple(n[i] * dot(along, n) for i in range(3))))
        elif abs(n[1]) > 0.97:
            up = unit((n[2] * n[0], n[2] * n[1], n[2] * n[2] - 1.0))   # nach -Z, genau in der Flaeche
        else:
            up = unit((-n[0] * n[1], 1 - n[1] * n[1], -n[2] * n[1]))
        side = cross(up, n)
        origin = tuple(n[i] * dot(points[0], n) for i in range(3))
        flat = [(dot(p, side) / size, -dot(p, up) / size) for p in points]
        us, vs = [p[0] for p in flat], [p[1] for p in flat]
        number = NAMES.index(cell)
        for i in range(floor(min(us) + 1e-6), ceil(max(us) - 1e-6)):
            strip = cut(cut(flat, 0, i, 1), 0, i + 1, -1)
            if len(strip) < 3:
                continue
            for j in range(floor(min(vs) + 1e-6), ceil(max(vs) - 1e-6)):
                piece = cut(cut(strip, 1, j, 1), 1, j + 1, -1)
                if len(piece) < 3:
                    continue
                area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(piece, piece[1:] + piece[:1]))
                if abs(area) < 1e-6:
                    continue
                where = [tuple(origin[k] + (side[k] * u - up[k] * v) * size for k in range(3)) for u, v in piece]
                uvs = [self.uv(number, u - i, v - j) for u, v in piece]
                self._emit("PlayerCloth" if player else "Bauwerk", where, n, uvs, [self.shade(p, tint) for p in where])

    def mapped(self, points, places, cell, tint=1.0, outward=None, player=False):
        """Beliebige Flaeche mit vorgegebenen Texturkoordinaten (Einheit: eine Kachel)."""
        number = NAMES.index(cell)
        for k in range(1, len(points) - 1):
            a, b, c = points[0], points[k], points[k + 1]
            u, v, w = places[0], places[k], places[k + 1]
            n = cross(sub(b, a), sub(c, a))
            if dot(n, n) < 1e-12:
                continue
            if outward and dot(n, outward) < 0:
                b, c, v, w, n = c, b, w, v, (-n[0], -n[1], -n[2])
            n = unit(n)
            whole = (v[0] - u[0]) * (w[1] - u[1]) - (w[0] - u[0]) * (v[1] - u[1])
            if abs(whole) < 1e-9:
                continue
            us, vs = [q[0] for q in (u, v, w)], [q[1] for q in (u, v, w)]
            for i in range(floor(min(us) + 1e-6), ceil(max(us) - 1e-6)):
                strip = cut(cut([u, v, w], 0, i, 1), 0, i + 1, -1)
                for j in range(floor(min(vs) + 1e-6), ceil(max(vs) - 1e-6)) if len(strip) > 2 else ():
                    piece = cut(cut(strip, 1, j, 1), 1, j + 1, -1)
                    if len(piece) < 3 or abs(sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(piece, piece[1:] + piece[:1]))) < 1e-6:
                        continue
                    where = []
                    for q in piece:
                        f = ((q[0] - u[0]) * (w[1] - u[1]) - (w[0] - u[0]) * (q[1] - u[1])) / whole
                        g = ((v[0] - u[0]) * (q[1] - u[1]) - (q[0] - u[0]) * (v[1] - u[1])) / whole
                        where.append(tuple(a[t] + (b[t] - a[t]) * f + (c[t] - a[t]) * g for t in range(3)))
                    self._emit("PlayerCloth" if player else "Bauwerk", where, n, [self.uv(number, q[0] - i, q[1] - j) for q in piece],
                               [self.shade(q, tint) for q in where])

    def lathe(self, x, y, z, profile, cell, tint=1.0, sides=14, repeat=4, start=0.0, player=False, turn=0.0):
        """Drehkoerper aus (Radius, Hoehe) von unten nach oben; repeat: Kacheln rundum."""
        down = start
        for (r1, h1), (r2, h2) in zip(profile, profile[1:]):
            step = hypot(r2 - r1, h2 - h1) / TILE[cell]
            for i in range(sides):
                a, b = turn + i * tau / sides, turn + (i + 1) * tau / sides
                at = lambda r, h, t: (x + r * cos(t), y + h, z + r * sin(t))
                u, w = -repeat * i / sides, -repeat * (i + 1) / sides
                mid = (a + b) / 2
                self.mapped([at(r1, h1, a), at(r1, h1, b), at(r2, h2, b), at(r2, h2, a)], [(u, down), (w, down), (w, down - step), (u, down - step)], cell, tint,
                            ((h2 - h1) * cos(mid) or 1e-6 * cos(mid), r1 - r2, (h2 - h1) * sin(mid)), player)
            down -= step

    def dome(self, x, y, z, r, h, cell, tint=1.0, sides=16, repeat=4, onion=False):
        if onion:
            shape = [(0.9, 0), (1.06, 0.17), (1.05, 0.32), (0.86, 0.52), (0.52, 0.71), (0.2, 0.87), (0.0, 1)]
        else:
            shape = [(cos(i * pi / 12), sin(i * pi / 12)) for i in range(6)] + [(0.0, 1.0)]
        self.lathe(x, y, z, [(r * a, h * b) for a, b in shape], cell, tint, sides, repeat)

    def swept_roof(self, x, y, z, w, d, h, cell="glaze", tint=1.0, eave=0.3, ridge=0.0, lift=0.2, rows=4, cols=6, edge=(0.42, 0.13, 0.1), open_top=0.0):
        """Geschwungenes Walmdach mit hochgezogenen Ecken. open_top: Anteil, der oben fuer ein weiteres Geschoss fehlt."""
        wide, deep, size = w / 2 + eave, d / 2 + eave, TILE[cell]
        last = 1.0 - open_top
        half = lambda t: (wide + (ridge / 2 - wide) * t, deep * (1 - t))
        tall = lambda t, q: y + h * t ** 1.35 + lift * abs(q) ** 4 * (1 - t) ** 2
        for side in range(4):
            def at(q, t, down=0.0):
                a, b = half(t)
                px, pz = ((q * a, b), (a, -q * b), (-q * a, -b), (-a, q * b))[side]
                return (x + px, tall(t, q) - down, z + pz)
            out = ((0, .5, 1), (1, .5, 0), (0, .5, -1), (-1, .5, 0))[side]
            slope = hypot(deep if side % 2 == 0 else wide - ridge / 2, h)
            for j in range(rows):
                t1, t2 = last * j / rows, last * (j + 1) / rows
                for i in range(cols):
                    q1, q2 = -1 + 2 * i / cols, -1 + 2 * (i + 1) / cols
                    corner = [(q1, t1), (q2, t1), (q2, t2), (q1, t2)]
                    self.mapped([at(*c) for c in corner], [(q * half(t)[side % 2] / size, -t * slope / size) for q, t in corner], cell, tint, out)
                    if j == 0:
                        self.face([at(q1, t1), at(q2, t1), at(q2, t1, 0.07), at(q1, t1, 0.07)], "beam", edge, outward=(out[0], 0, out[2]))
                        for tri in (corner[:3], [corner[0], corner[2], corner[3]]):
                            self.face([at(*c, 0.07) for c in tri], "beam", mul(edge, 0.8), outward=(0, -1, 0))
            for j in range(rows):                            # Gratziegel
                a, b = at(1, last * j / rows), at(1, last * (j + 1) / rows)
                if dot(sub(a, b), sub(a, b)) > 1e-4:
                    self.beam(a, b, 0.085, mul(tint, 0.7), cell)
        if ridge and not open_top:
            self.beam((x - ridge / 2 - 0.06, y + h + 0.03, z), (x + ridge / 2 + 0.06, y + h + 0.03, z), 0.12, mul(tint, 0.72), cell)
            for s in (-1, 1):
                self.beam((x + s * (ridge / 2 + 0.02), y + h, z), (x + s * (ridge / 2 + 0.14), y + h + 0.24, z), 0.1, mul(tint, 0.8), cell)

    def arched(self, x, y, z, w, h, part="round", right=(1.0, 0.0, 0.0), half=0.41, tint=1.0):
        """Rundbogenfenster oder offener Bogen, am Rand sauber ausgeschnitten."""
        arc = [(0.5 + half * cos(a * pi / 8), 0.42 - half * sin(a * pi / 8)) for a in range(9)]
        self.picture((x, y, z), right, w, h, part, [(0.5 - half, 1), (0.5 + half, 1)] + arc, tint=tint)

    @staticmethod
    def uv(number, u, v):
        inner = CELL - 2 * PAD
        return ((number % 4 * CELL + PAD + u * inner) / SIZE, (number // 4 * CELL + PAD + v * inner) / TALL)

    def picture(self, center, right, w, h, part, shape=None, crop=(0, 0, 1, 1), tint=1.0, up=(0.0, 1.0, 0.0)):
        """Bild auf einer Flaeche; center: Mitte unten. shape: Umriss in Bildkoordinaten (0 bis 1, y nach unten)."""
        cell, a, b, c, d = PARTS[part]
        n = cross(right, up)
        shape = shape or [(0, 1), (1, 1), (1, 0), (0, 0)]
        points, uvs = [], []
        for x, y in shape:
            points.append(tuple(center[k] + right[k] * (x - 0.5) * w + up[k] * (1 - y) * h for k in range(3)))
            u, v = crop[0] + (crop[2] - crop[0]) * x, crop[1] + (crop[3] - crop[1]) * y
            uvs.append(self.uv(NAMES.index(cell), a + (c - a) * u, b + (d - b) * v))
        self._emit("Bauwerk", points, n, uvs, [tint if isinstance(tint, tuple) else (min(1.0, tint),) * 3] * len(points))

    def solid(self, points, faces, cell, tint=1.0, skip=(), top=None, **more):
        mid = tuple(sum(p[k] for p in points) / len(points) for k in range(3))
        for number, f in enumerate(faces):
            if number in skip:
                continue
            corners = [points[i] for i in f]
            out = sub(tuple(sum(p[k] for p in corners) / len(corners) for k in range(3)), mid)
            self.face(corners, top if top and number == 1 else cell, tint, outward=out, **more)

    def prism(self, points, sides, cell, tint=1.0, skip=(0,), top=None, **more):
        """Boden, Deckel, dann die Seiten; der Boden entfaellt normalerweise."""
        faces = [tuple(range(sides)), tuple(range(sides, 2 * sides))]
        faces += [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides) for i in range(sides)]
        self.solid(points, faces, cell, tint, skip, top, **more)

    def box(self, x, y, z, w, h, d, cell, tint=1.0, taper=0.0, skip=(0,), top=None, **more):
        self.prism([(x + a * (w / 2 - t), y + r, z + b * (d / 2 - t)) for r, t in ((0, 0), (h, taper)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                   4, cell, tint, skip, top, **more)

    def round(self, x, y, z, r, h, r2, cell, sides=12, tint=1.0, skip=(0,), top=None, **more):
        if r2 < 0.02:
            for i in range(sides):
                a, b = i * tau / sides, (i + 1) * tau / sides
                corners = [(x + r * cos(a), y, z + r * sin(a)), (x + r * cos(b), y, z + r * sin(b)), (x, y + h, z)]
                self.face(corners, cell, tint, outward=(cos((a + b) / 2), 0.3, sin((a + b) / 2)), **more)
            return
        self.prism([(x + q * cos(i * tau / sides), y + v, z + q * sin(i * tau / sides)) for v, q in ((0, r), (h, r2)) for i in range(sides)],
                   sides, cell, tint, skip, top, **more)

    def gold(self, x, y, z, w, h, part="gold"):
        """Kleiner Knauf aus einem Doppelkegel."""
        ring = [(x + w * cos(i * tau / 6), y + h * 0.4, z + w * sin(i * tau / 6)) for i in range(6)]
        cell, a, b, c, d = PARTS[part]
        uv = [self.uv(NAMES.index(cell), a + (c - a) * u, b + (d - b) * v) for u, v in ((0, 1), (1, 1), (.5, 0))]
        for p, q in zip(ring, ring[1:] + ring[:1]):
            for tip, order in (((x, y + h, z), (q, p)), ((x, y, z), (p, q))):
                corners = [*order, tip]
                n = unit(cross(sub(corners[1], corners[0]), sub(corners[2], corners[0])))
                self._emit("Bauwerk", corners, n, uv, [(1.0,) * 3] * 3)

    def beam(self, p, q, thick, tint=1.0, cell="beam", deep=None):
        """Balken von p nach q mit Maserung in Laengsrichtung."""
        way = unit(sub(q, p))
        side = unit(cross(way, (0.0, 0.0, 1.0) if abs(way[2]) < 0.9 else (1.0, 0.0, 0.0)))
        other = cross(way, side)
        t, d = thick / 2, (deep or thick) / 2
        ends = [tuple(e[k] + side[k] * a * t + other[k] * b * d for k in range(3)) for e in (p, q) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.prism(ends, 4, cell, tint, (), along=way)

    # --- Daecher ---
    def gable(self, x, y, z, w, d, h, cell, eave=0.14, thick=0.07, wall=None, stripe=False, tint=1.0, wall_tint=1.0):
        """Satteldach, First laengs der Seite w; Giebel an den Enden aus wall."""
        run = d / 2 + eave
        drop = h / (d / 2) * eave
        half = w / 2 + eave * 0.8
        for s in (-1, 1):
            up = [(x - half, y - drop + thick, z + s * run), (x + half, y - drop + thick, z + s * run), (x + half, y + h + thick, z), (x - half, y + h + thick, z)]
            self.face(up, cell, tint, outward=(0, 1, s))
            low = [(p[0], p[1] - thick, p[2]) for p in up]
            self.face(low, "planks", 0.5, outward=(0, -1, -s))
            self.face([up[0], up[1], low[1], low[0]], "beam", 0.9, outward=(0, 0, s))
            for e in (0, 1):
                a, b = (up[0], up[3]) if e == 0 else (up[1], up[2])
                self.beam((a[0], a[1] - thick * 0.7, a[2]), (b[0], b[1] - thick * 0.7, b[2]), 0.075, 0.95)
            if stripe:
                self.face([(x + (p[0] - x) * 0.13, p[1] + 0.012, p[2]) for p in up], "cloth", player=True, outward=(0, 1, s))
        if wall:
            for s in (-1, 1):
                self.face([(x + s * w / 2, y, z - d / 2), (x + s * w / 2, y, z + d / 2), (x + s * w / 2, y + h, z)], wall, wall_tint, outward=(s, 0, 0))
        n = max(2, int(half * 2 / 0.26))
        for i in range(n):                                   # Firstziegel
            a = x - half + 2 * half * i / n
            self.beam((a, y + h + thick, z), (a + 2 * half / n * 1.04, y + h + thick + 0.012, z), 0.085, mul(tint, 0.8 + 0.25 * chance(i, 3)), cell)

    def hip(self, x, y, z, w, d, h, cell, eave=0.12, ridge=0.0, tint=1.0):
        """Walm- oder Zeltdach."""
        a, b = w / 2 + eave, d / 2 + eave
        low = [(x - a, y, z - b), (x + a, y, z - b), (x + a, y, z + b), (x - a, y, z + b)]
        if ridge > 0:
            r = [(x - ridge / 2, y + h, z), (x + ridge / 2, y + h, z)]
            sides = [([low[0], low[1], r[1], r[0]], (0, 1, -1)), ([low[2], low[3], r[0], r[1]], (0, 1, 1)), ([low[1], low[2], r[1]], (1, 1, 0)), ([low[3], low[0], r[0]], (-1, 1, 0))]
        else:
            tip = (x, y + h, z)
            sides = [([low[i], low[(i + 1) % 4], tip], v) for i, v in enumerate(((0, .5, -1), (1, .5, 0), (0, .5, 1), (-1, .5, 0)))]
        for corners, out in sides:
            self.face(corners, cell, tint, outward=out)
        self.box(x, y - 0.07, z, 2 * a, 0.07, 2 * b, "beam", 0.8, skip=(1,))

    def battlements(self, x, y, z, w, d, cell="ashlar", size=0.17, tall=0.17, thick=0.11, sides="NSEW", tint=1.0):
        for name, long, ox, oz, axis in (("N", w, 0, -d / 2 + thick / 2, 0), ("S", w, 0, d / 2 - thick / 2, 0), ("W", d, -w / 2 + thick / 2, 0, 1), ("E", d, w / 2 - thick / 2, 0, 1)):
            if name not in sides:
                continue
            self.box(x + ox, y, z + oz, thick if axis else long, tall * 0.55, long if axis else thick, cell, tint)
            n = max(2, round(long / (size * 1.9)))
            for i in range(n):
                at = -long / 2 + size / 2 + (long - size) * i / (n - 1)
                self.box(x + ox + (0 if axis else at), y + tall * 0.55, z + oz + (at if axis else 0), thick if axis else size, tall, size if axis else thick, cell, mul(tint, 1.05))

    def round_battlements(self, x, y, z, r, count=9, cell="ashlar"):
        self.round(x, y, z, r, 0.1, r, cell, 14, top="paving")
        for i in range(count):
            a = i * tau / count
            old = self.turn
            c, s = cos(a), sin(a)
            corners = [(x + q * cos(a + t), y + v, z + q * sin(a + t)) for v in (0.1, 0.28) for q, t in ((r - 0.1, -.2), (r, -.2), (r, .2), (r - 0.1, .2))]
            self.prism(corners, 4, cell, 1.05)

    # --- Zubehoer in Spielerfarbe ---
    def flag(self, x, y, z, tall, w=0.42, h=0.28):
        """Mast mit wehendem Wimpel."""
        self.beam((x, y, z), (x, y + tall, z), 0.035, 1.1)
        self.gold(x, y + tall - 0.02, z, 0.04, 0.11)
        top = y + tall - 0.04
        rows = [(0.0, 0.0, h), (0.34, 0.05, h * 0.86), (0.68, -0.03, h * 0.72), (1.0, 0.04, h * 0.5)]
        for (a, da, ha), (b, db, hb) in zip(rows, rows[1:]):
            quad = [(x + a * w, top - ha - a * 0.05, z + da), (x + b * w, top - hb - b * 0.05, z + db), (x + b * w, top - b * 0.05, z + db), (x + a * w, top - a * 0.05, z + da)]
            for side in (1, -1):
                self.face(quad, "cloth", 1.0, player=True, outward=(0, 0, side))

    def banner(self, x, y, z, w, h, right=(1.0, 0.0, 0.0)):
        """Wandbehang mit Schwalbenschwanz, haengt vor einer Wand; y: Oberkante."""
        n = cross(right, (0.0, 1.0, 0.0))
        at = lambda a, b, out: tuple((x, y, z)[k] + right[k] * a * w + (0, 1, 0)[k] * b * h + n[k] * out for k in range(3))
        self.beam(at(-0.6, 0, 0.05), at(0.6, 0, 0.05), 0.04)
        for part in ([(-.5, 0), (-.5, -1), (0, -0.82), (0, 0)], [(0, 0), (0, -0.82), (.5, -1), (.5, 0)]):
            self.face([at(a, b, 0.045 + 0.02 * -b) for a, b in part], "cloth", player=True, outward=n)
        self.picture(at(0, -0.62, 0.075), right, w * 0.42, w * 0.42, "gold", [(.5, 1), (1, .5), (.5, 0), (0, .5)])

    def awning(self, x, y, z, w, d, drop=0.2):
        """Stoffdach vor einer Tuer."""
        for side in (1, -1):
            self.face([(x - w / 2, y, z), (x + w / 2, y, z), (x + w / 2, y - drop, z + d), (x - w / 2, y - drop, z + d)], "cloth", player=True, outward=(0, side, side * 0.5))
        for s in (-1, 1):
            self.beam((x + s * w * 0.46, 0.05, z + d * 0.94), (x + s * w * 0.46, y - drop, z + d * 0.94), 0.045)

    def door(self, x, y, z, w, h, right=(1.0, 0.0, 0.0)):
        shape = [(0.04, 1), (0.96, 1), (0.96, 0.44)] + [(0.5 + 0.46 * cos(a * pi / 8), 0.46 - 0.46 * sin(a * pi / 8)) for a in range(1, 8)] + [(0.04, 0.44)]
        self.picture((x, y, z), right, w, h, "door", shape)

    def gothic(self, x, y, z, w, h, right=(1.0, 0.0, 0.0)):
        arc = [(0.86, 0.45), (0.81, 0.29), (0.7, 0.14), (0.5, 0.015), (0.3, 0.14), (0.19, 0.29), (0.14, 0.45)]
        self.picture((x, y, z), right, w, h, "gothic", [(0.1, 1), (0.9, 1), (0.9, 0.93), (0.86, 0.93)] + arc + [(0.14, 0.93), (0.1, 0.93)])

    def barrel(self, x, z, r=0.13, h=0.32, y=0.0):
        self.round(x, y, z, r * 0.84, h * 0.5, r, "planks", 9, 1.05)
        self.round(x, y + h * 0.5, z, r, h * 0.5, r * 0.84, "planks", 9, 1.05, top="beam")
        self.round(x, y + h * 0.44, z, r * 1.03, 0.035, r * 1.03, "metal", 9, 0.6)

    def crate(self, x, z, s=0.3, y=0.0):
        self.box(x, y, z, s, s, s, "planks", 1.1)
        for a in (-1, 1):
            self.box(x + a * s * 0.46, y, z + s * 0.5, 0.05, s, 0.03, "beam")

    def ground(self, w, d, cell="paving", h=0.07, sides=None):
        self.box(0, 0, 0, w, h, d, cell, 0.95, taper=0.05)


FRONT, BACK, EAST, WEST = (1.0, 0.0, 0.0), (-1.0, 0.0, 0.0), (0.0, 0.0, -1.0), (0.0, 0.0, 1.0)


def framing(m, x, y, z, w, h, d, faces="FBEW", windows=True, fields=4):
    """Fachwerk auf einem Geschoss: Schwellen, Staender, Streben, Fenster."""
    t = 0.075
    for name, right, out, long in (("F", FRONT, d / 2, w), ("B", BACK, d / 2, w), ("E", EAST, w / 2, d), ("W", WEST, w / 2, d)):
        if name not in faces:
            continue
        n = cross(right, (0.0, 1.0, 0.0))
        at = lambda a, b: tuple((x, y, z)[k] + right[k] * a + (0, 1, 0)[k] * b + n[k] * (out + 0.012) for k in range(3))
        for b in (t / 2, h - t / 2):
            m.beam(at(-long / 2, b), at(long / 2, b), t, deep=0.05)
        k = max(2, round(fields * long / w))
        for i in range(k + 1):
            a = -long / 2 + t / 2 + (long - t) * i / k
            m.beam(at(a, 0), at(a, h), t, deep=0.05)
        step = (long - t) / k
        for i in range(k):
            left = -long / 2 + t / 2 + step * i
            if windows and i % 2 == 1:
                p = at(left + step / 2, h * 0.2)
                m.picture(tuple(p[j] + n[j] * 0.02 for j in range(3)), right, min(step * 0.94, 0.62), h * 0.66, "lattice")
            elif i in (0, k - 1):
                a, b = (left, left + step) if i == 0 else (left + step, left)
                m.beam(at(a, h - t), at(b, t), t * 0.85, deep=0.04)
            else:
                m.beam(at(left, h * 0.5), at(left + step, h * 0.5), t * 0.85, deep=0.04)


def chimney(m, x, y, z, h, w=0.26):
    m.box(x, y, z, w, h, w, "brick", taper=0.01)
    m.box(x, y + h, z, w * 1.3, 0.07, w * 1.3, "ashlar")
    for s in (-1, 1):
        m.round(x + s * w * 0.22, y + h + 0.07, z, 0.055, 0.14, 0.045, "tiles", 7, 0.8, top="beam")


# --- Epoche 6: Mittelalter ---
def house_06(m):
    m.ground(3.1, 2.9)
    m.box(-0.1, 0.05, -0.2, 2.2, 0.14, 1.8, "rubble", 0.85)
    m.box(-0.1, 0.05, -0.2, 2.1, 0.95, 1.7, "rubble")
    # Obergeschoss kragt vor
    m.box(-0.1, 1.0, -0.17, 2.36, 0.9, 1.94, "plaster", skip=())
    framing(m, -0.1, 1.0, -0.17, 2.36, 0.9, 1.94)
    for i in range(7):
        a = -1.2 + 2.2 * i / 6
        m.beam((a, 0.965, 0.55), (a, 0.965, 0.86), 0.08)
    m.gable(-0.1, 1.9, -0.17, 2.36, 1.94, 1.3, "tiles", wall="plaster")
    for s, right in ((1, EAST), (-1, WEST)):                 # Giebel
        x = -0.1 + s * 1.2
        m.beam((x, 1.9, -0.17), (x, 3.05, -0.17), 0.075, deep=0.05)
        m.beam((x, 2.42, -0.72), (x, 2.42, 0.38), 0.07, deep=0.05)
        m.picture((x + s * 0.03, 1.98, -0.17), right, 0.5, 0.42, "lattice")
    # Gaube zur Strasse
    m.box(-0.1, 2.0, 0.42, 0.62, 0.5, 0.5, "plaster")
    m.picture((-0.1, 2.05, 0.68), FRONT, 0.52, 0.42, "lattice")
    m.face([(-0.41, 2.5, 0.67), (0.21, 2.5, 0.67), (-0.1, 2.86, 0.67)], "plaster", outward=(0, 0, 1))
    for s in (-1, 1):
        m.face([(-0.1, 2.93, 0.78), (-0.1, 2.93, -0.2), (-0.1 + s * 0.42, 2.44, -0.2), (-0.1 + s * 0.42, 2.44, 0.78)], "tiles", outward=(s, 1, 0))
        m.beam((-0.1, 2.91, 0.77), (-0.1 + s * 0.42, 2.42, 0.77), 0.06)
    chimney(m, 0.72, 2.3, -0.62, 1.15)
    m.door(-0.1, 0.07, 0.665, 0.62, 0.88)
    m.box(-0.1, 0.05, 0.78, 0.7, 0.07, 0.26, "ashlar")
    for a in (-0.78, 0.6):
        m.picture((a, 0.34, 0.665), FRONT, 0.56, 0.46, "lattice")
    m.awning(-0.1, 1.0, 0.86, 0.95, 0.34, 0.16)
    # Schuppen rechts mit Brennholz
    m.box(1.22, 0.05, -0.3, 0.5, 0.78, 1.3, "planks")
    m.face([(0.94, 1.12, -1.03), (0.94, 1.12, 0.43), (1.56, 0.78, 0.43), (1.56, 0.78, -1.03)], "tiles", 0.92, outward=(1, 2, 0))
    m.face([(0.97, 0.83, 0.35), (1.47, 0.83, 0.35), (0.97, 1.09, 0.35)], "planks", outward=(0, 0, 1))
    for i in range(3):
        for j in range(3 - i):
            m.beam((1.0 + 0.17 * j + 0.085 * i, 0.15 + 0.145 * i, 0.36), (1.0 + 0.17 * j + 0.085 * i, 0.15 + 0.145 * i, 0.78), 0.14, 1.2)
    m.barrel(-1.27, 0.86)
    m.barrel(-1.3, 0.55, 0.11, 0.27)
    m.crate(-1.25, 1.18, 0.24)
    m.flag(1.38, 0.05, 0.98, 1.7, 0.4, 0.3)


def tower(m, x, z, w, h, cell="ashlar", windows=(), y=0.05):
    m.box(x, y, z, w * 1.12, 0.22, w * 1.12, cell, 0.88, taper=0.03)
    m.box(x, y, z, w, h, w, cell)
    for level in windows:
        m.box(x, level, z, w * 1.07, 0.07, w * 1.07, cell, 1.08, skip=())


def buttress(m, x, z, h, out, deep=0.3, right=FRONT):
    """Strebepfeiler: steht vor der Wand und laeuft schraeg aus."""
    s = 1 if out > 0 else -1
    m.box(x, 0.05, z + s * deep * 0.5, 0.17, h * 0.7, deep, "ashlar")
    a, b = 0.05 + h * 0.7, 0.05 + h
    for q in (-1, 1):
        m.face([(x + q * 0.085, a, z), (x + q * 0.085, a, z + s * deep), (x + q * 0.085, b, z)], "ashlar", outward=(q, 0, 0))
    m.face([(x - 0.085, a, z + s * deep), (x + 0.085, a, z + s * deep), (x + 0.085, b, z), (x - 0.085, b, z)], "slate", outward=(0, 1, s))


def holy_cross(m, x, y, z, h=0.34):
    m.gold(x, y - 0.03, z, 0.06, 0.12)
    for p, q in (((x, y + 0.04, z), (x, y + h, z)), ((x - h * 0.3, y + h * 0.66, z), (x + h * 0.3, y + h * 0.66, z))):
        way = unit(sub(q, p))
        for right, up in ((cross(way, (0, 0, 1)), way), (cross((0, 0, 1), way), way)):
            m.picture(tuple(p[k] + (0, 0, 0.0)[k] for k in range(3)), right, 0.05, sqrt(dot(sub(q, p), sub(q, p))), "gold", up=up)


def temple_06(m):
    m.ground(4.6, 3.7)
    m.box(0, 0.05, 0, 4.2, 0.1, 3.1, "ashlar", 0.9, taper=0.03, top="paving")
    # Langhaus von links nach rechts, Seitenschiffe davor und dahinter
    m.box(0.35, 0.1, -0.25, 3.0, 2.0, 1.15, "ashlar")
    m.gable(0.495, 2.1, -0.25, 2.75, 1.15, 0.95, "slate", eave=0.12, wall="ashlar")
    for s in (-1, 1):
        z = -0.25 + s * 0.84
        m.box(0.35, 0.1, z, 2.9, 0.98, 0.56, "ashlar")
        a, b = -0.25 + s * 0.56, -0.25 + s * 1.2
        m.face([(-1.16, 1.52, a), (1.86, 1.52, a), (1.86, 1.02, b), (-1.16, 1.02, b)], "slate", outward=(0, 1, s))
        for e in (-1.1, 1.8):
            m.face([(e, 1.08, -0.25 + s * 0.575), (e, 1.08, -0.25 + s * 1.12), (e, 1.46, -0.25 + s * 0.575)], "ashlar", outward=(e, 0, 0))
        right = FRONT if s > 0 else BACK
        wall = -0.25 + s * 1.125
        for x in (-0.72, -0.22, 1.02, 1.52):
            m.gothic(x, 0.24, wall, 0.4, 0.74, right)
            m.gothic(x, 1.5, -0.25 + s * 0.58, 0.32, 0.56, right)
        for x in (-0.98, -0.47, 1.27, 1.78):
            buttress(m, x, wall - s * 0.01, 1.0, s, 0.26)
    # Querhaus mit Portal und Rosette
    m.box(0.4, 0.1, -0.1, 0.98, 2.0, 2.9, "ashlar")
    m.place(0.4, 0, -0.1, -pi / 2)
    m.gable(0, 2.1, 0, 2.9, 0.98, 0.88, "slate", eave=0.1, wall="ashlar")
    m.place()
    front = 1.352
    m.box(0.4, 0.1, front, 0.94, 1.02, 0.14, "ashlar", 1.05)
    m.face([(-0.12, 1.12, 1.43), (0.92, 1.12, 1.43), (0.4, 1.5, 1.43)], "ashlar", 1.08, outward=(0, 0, 1))
    for s in (-1, 1):
        m.face([(0.4, 1.54, 1.44), (0.4, 1.54, 1.33), (0.4 + s * 0.56, 1.1, 1.33), (0.4 + s * 0.56, 1.1, 1.44)], "slate", outward=(s, 1, 0))
        buttress(m, 0.4 + s * 0.57, 1.3, 1.9, 1, 0.24)
        m.banner(0.4 + s * 0.57, 1.18, 1.555, 0.2, 0.72)
    m.door(0.4, 0.14, 1.428, 0.72, 0.94)
    m.picture((0.4, 1.56, front + 0.002), FRONT, 0.68, 0.68, "rose", [(0.5 + 0.485 * cos(-a * tau / 20), 0.5 + 0.485 * sin(-a * tau / 20)) for a in range(20)])
    holy_cross(m, 0.4, 3.08, 1.34)
    for i in range(3):
        m.box(0.4, 0.05, 1.56 + 0.0 + 0.1 * (2 - i), 1.05 + 0.12 * (2 - i), 0.045 * (i + 1), 0.1, "ashlar", 1.04, skip=())
    # Chor rechts
    m.round(1.85, 0.1, -0.25, 0.56, 1.75, 0.56, "ashlar", 10)
    m.round(1.85, 1.85, -0.25, 0.68, 0.95, 0, "slate", 10)
    m.gold(1.85, 2.76, -0.25, 0.05, 0.16)
    for a in (-0.942, -0.314, 0.314, 0.942):
        r = 0.542
        m.gothic(1.85 + r * cos(a), 0.62, -0.25 + r * sin(a), 0.3, 0.8, (sin(a), 0.0, -cos(a)))
    # Glockenturm links mit hohem Helm
    x, z, w = -1.5, -0.1, 1.02
    tower(m, x, z, w, 3.1, windows=(1.05, 2.1))
    for right, dx, dz in ((FRONT, 0, 1), (BACK, 0, -1), (EAST, 1, 0), (WEST, -1, 0)):
        at = lambda y, off=0.0: (x + dx * (w / 2 + 0.008) + right[0] * off, y, z + dz * (w / 2 + 0.008) + right[2] * off)
        for off in (-0.21, 0.21):
            m.gothic(*at(2.28, off), 0.4, 0.74, right)
        if right != FRONT:
            m.picture(at(1.3), right, 0.36, 0.6, "slit", crop=(.3, .02, .7, .98))
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * 0.5, 0.05, z + b * 0.5, 0.2, 2.6, 0.2, "ashlar", 1.03, taper=0.02)
            m.box(x + a * 0.44, 3.15, z + b * 0.44, 0.18, 0.28, 0.18, "ashlar", 1.06)
            m.hip(x + a * 0.44, 3.45, z + b * 0.44, 0.18, 0.18, 0.4, "slate", 0.02)
    m.box(x, 3.12, z, 1.14, 0.09, 1.14, "ashlar", 1.08, skip=())
    m.hip(x, 3.24, z, 0.86, 0.86, 1.95, "slate", 0.05)
    holy_cross(m, x, 5.18, z, 0.42)
    m.door(x, 0.14, z + w / 2 + 0.012, 0.52, 0.72)
    m.banner(x, 2.16, z + w / 2 + 0.02, 0.36, 0.76)
    m.flag(1.95, 0.05, 1.45, 1.5, 0.42, 0.3)


def dummy(m, x, z):
    m.beam((x, 0.05, z), (x, 0.66, z), 0.06)
    m.beam((x - 0.2, 0.46, z), (x + 0.2, 0.46, z), 0.045)
    m.round(x, 0.28, z, 0.09, 0.24, 0.11, "thatch", 8)
    m.round(x, 0.55, z, 0.07, 0.14, 0.05, "thatch", 7)


def barracks_06(m):
    m.ground(4.7, 4.4)
    # Haupthaus hinten
    m.box(0, 0.05, -1.3, 3.5, 1.2, 1.3, "rubble")
    m.box(0, 1.25, -1.28, 3.64, 0.72, 1.42, "plaster", skip=())
    framing(m, 0, 1.25, -1.28, 3.64, 0.72, 1.42, fields=8)
    m.gable(0, 1.97, -1.28, 3.64, 1.42, 0.95, "tiles", wall="plaster", stripe=True)
    m.door(0, 0.07, -0.642, 0.78, 1.04)
    for x in (-1.35, -0.8, 0.8, 1.35):
        m.picture((x, 0.42, -0.644), FRONT, 0.42, 0.56, "slit", crop=(.25, .02, .75, .98))
    chimney(m, 1.2, 2.45, -1.62, 0.8)
    for x in (-0.52, 0.52):
        m.banner(x, 1.2, -0.56, 0.26, 0.78)
    # Ringmauer
    wall = 0.86
    for s in (-1, 1):
        m.box(s * 2.02, 0.05, 0.25, 0.26, wall, 3.0, "ashlar")
        m.battlements(s * 2.02, 0.05 + wall, 0.25, 0.26, 3.0, sides="E" if s > 0 else "W")
        m.box(s * 1.28, 0.05, 1.72, 1.4, wall, 0.26, "ashlar")
        m.battlements(s * 1.28, 0.05 + wall, 1.72, 1.4, 0.26, sides="S")
        m.round(s * 1.98, 0.05, 1.68, 0.5, 0.2, 0.44, "ashlar", 14, 0.9)
        m.round(s * 1.98, 0.05, 1.68, 0.42, 1.5, 0.4, "ashlar", 14)
        m.round(s * 1.98, 1.5, 1.68, 0.4, 0.12, 0.48, "ashlar", 14)
        m.round_battlements(s * 1.98, 1.62, 1.68, 0.48)
        m.picture((s * 1.98, 0.62, 2.1), FRONT, 0.26, 0.56, "slit", crop=(.3, .02, .7, .98))
        m.flag(s * 1.98, 1.7, 1.68, 1.05, 0.44 , 0.3)
        # Torpfeiler
        m.box(s * 0.56, 0.05, 1.72, 0.36, 1.35, 0.46, "ashlar")
        m.banner(s * 0.56, 1.28, 1.955, 0.24, 0.74)
    m.box(0, 1.02, 1.72, 0.9, 0.38, 0.42, "ashlar", skip=())
    m.battlements(0, 1.4, 1.72, 1.48, 0.46)
    m.box(0, 1.36, 1.72, 1.46, 0.05, 0.44, "paving")
    m.beam((-0.4, 1.0, 1.72), (0.4, 1.0, 1.72), 0.09)
    for s in (-1, 1):                                        # offene Torfluegel
        m.box(s * 0.36, 0.07, 2.08, 0.05, 0.9, 0.4, "planks", skip=())
    # Uebungshof
    dummy(m, -1.25, 0.55)
    dummy(m, -0.75, 0.85)
    for x, z in ((1.3, 0.15), (1.62, 0.62)):
        m.beam((x - 0.14, 0.05, z - 0.12), (x, 0.72, z), 0.045)
        m.beam((x + 0.14, 0.05, z - 0.12), (x, 0.72, z), 0.045)
        m.picture((x, 0.24, z + 0.05), FRONT, 0.44, 0.44, "target", [(0.5 + 0.46 * cos(-a * tau / 16), 0.5 + 0.46 * sin(-a * tau / 16)) for a in range(16)])
    m.beam((0.5, 0.42, -0.35), (1.2, 0.42, -0.35), 0.05)     # Waffenstaender
    for x in (0.52, 1.18):
        m.beam((x, 0.05, -0.35), (x, 0.5, -0.35), 0.06)
    for i in range(5):
        x = 0.6 + 0.125 * i
        m.beam((x, 0.06, -0.24), (x, 0.92, -0.42), 0.026, 1.3)
        m.gold(x, 0.9, -0.42, 0.03, 0.13, "dark")
    m.crate(-1.62, -0.1, 0.32)
    m.crate(-1.6, 0.24, 0.26)
    m.barrel(-1.3, -0.25)


def capitol_06(m):
    m.ground(6.2, 5.8)
    m.box(0, 0.05, -0.25, 5.3, 0.36, 4.5, "rubble", 0.92, taper=0.12, top="paving")
    base = 0.4
    # Ringmauer mit vier Rundtuermen
    for x, z, w, d, side in ((0, -2.2, 4.4, 0.3, "N"), (-2.3, -0.25, 0.3, 3.8, "W"), (2.3, -0.25, 0.3, 3.8, "E"), (-1.5, 1.72, 1.6, 0.3, "S"), (1.5, 1.72, 1.6, 0.3, "S")):
        m.box(x, base, z, w, 1.05, d, "ashlar")
        m.battlements(x, base + 1.05, z, w, d, sides=side)
    for x, z in ((-2.3, -2.2), (2.3, -2.2), (-2.3, 1.72), (2.3, 1.72)):
        m.round(x, 0.05, z, 0.66, 0.5, 0.55, "ashlar", 14, 0.9)
        m.round(x, 0.3, z, 0.52, 1.95, 0.5, "ashlar", 14)
        m.round(x, 2.2, z, 0.5, 0.14, 0.6, "ashlar", 14)
        m.round(x, 2.34, z, 0.58, 0.34, 0.58, "plaster", 14)
        m.round(x, 2.66, z, 0.72, 1.25, 0, "slate", 14)
        m.flag(x, 3.8, z, 0.7, 0.42, 0.26)
        if z > 0:
            m.picture((x, 1.2, z + 0.515), FRONT, 0.3, 0.62, "slit", crop=(.3, .02, .7, .98))
            m.picture((x, 2.36, z + 0.585), FRONT, 0.28, 0.27, "lattice", crop=(.2, .05, .8, .95))
    # Torhaus
    for s in (-1, 1):
        m.box(s * 0.62, 0.05, 1.8, 0.56, 2.05, 0.7, "ashlar")
        m.battlements(s * 0.62, 2.1, 1.8, 0.62, 0.76)
        m.banner(s * 0.62, 1.86, 2.16, 0.34, 1.05)
        m.beam((s * 0.3, 0.45, 2.5), (s * 0.3, 1.5, 2.17), 0.03, 0.8, "metal")
    m.box(0, 0.05, 1.76, 0.72, 1.85, 0.52, "ashlar")
    m.battlements(0, 1.9, 1.76, 0.72, 0.52, sides="S")
    m.door(0, base, 2.03, 0.68, 0.95)
    m.box(0, 0.05, 2.5, 0.72, 0.3, 0.9, "planks", 1.05, top="planks")
    m.box(0, 0.05, 2.86, 0.9, 0.14, 0.3, "ashlar")
    # Palas: hoher Saalbau mit steilem Dach
    m.box(0.35, base, -1.0, 2.9, 2.1, 1.5, "ashlar")
    m.box(0.35, base + 1.02, -1.0, 2.98, 0.07, 1.58, "ashlar", 1.08, skip=())
    m.hip(0.35, base + 2.14, -1.0, 2.9, 1.5, 1.5, "slate", 0.14, ridge=1.75)
    m.beam((-0.55, base + 3.66, -1.0), (1.25, base + 3.66, -1.0), 0.07, 1.0, "metal")
    for x in (-0.5, 1.06, 1.52):
        m.gothic(x, base + 1.2, -0.246, 0.4, 0.8, FRONT)
        m.picture((x, base + 0.32, -0.246), FRONT, 0.36, 0.52, "lattice", crop=(.2, .05, .8, .95))
    for z in (-1.35, -0.65):
        m.gothic(1.806, base + 1.2, z, 0.42, 0.8, EAST)
    for x in (-0.3, 1.0):                                    # Gauben
        m.box(x, base + 2.35, -0.42, 0.42, 0.42, 0.5, "plaster")
        m.picture((x, base + 2.38, -0.165), FRONT, 0.34, 0.36, "lattice", crop=(.2, .05, .8, .95))
        m.hip(x, base + 2.79, -0.42, 0.42, 0.5, 0.42, "slate", 0.05)
        m.gold(x, base + 3.17, -0.42, 0.035, 0.12)
    # Treppenrisalit mit Prunkportal
    m.box(0.35, base, -0.1, 0.92, 2.45, 0.36, "ashlar", 1.05)
    m.face([(-0.13, base + 2.45, 0.085), (0.83, base + 2.45, 0.085), (0.35, base + 3.05, 0.085)], "ashlar", 1.08, outward=(0, 0, 1))
    for s in (-1, 1):
        m.face([(0.35, base + 3.12, 0.14), (0.35, base + 3.12, -0.7), (0.35 + s * 0.54, base + 2.42, -0.7), (0.35 + s * 0.54, base + 2.42, 0.14)], "slate", outward=(s, 1, 0))
    m.door(0.35, base + 0.2, 0.084, 0.72, 0.98)
    m.picture((0.35, base + 1.5, 0.086), FRONT, 0.72, 0.72, "rose", [(0.5 + 0.485 * cos(-a * tau / 20), 0.5 + 0.485 * sin(-a * tau / 20)) for a in range(20)])
    m.gold(0.35, base + 3.08, 0.08, 0.06, 0.24)
    for i in range(4):
        m.box(0.35, base, 0.5 - 0.1 * i, 1.1 - 0.06 * i, 0.05 * (i + 1), 0.12, "ashlar", 1.05, skip=())
    # Bergfried links mit Spielerbannern
    x, z, w = -1.38, -1.05, 1.2
    tower(m, x, z, w, 4.0, windows=(1.6, 2.8), y=base)
    m.box(x, base + 3.88, z, w * 1.18, 0.14, w * 1.18, "ashlar", 1.08, skip=())
    m.battlements(x, base + 4.02, z, w * 1.18, w * 1.18)
    m.box(x, base + 4.0, z, 0.8, 0.4, 0.8, "ashlar")
    m.hip(x, base + 4.42, z, 0.8, 0.8, 1.15, "slate", 0.09)
    m.gold(x, base + 5.5, z, 0.06, 0.2)
    m.flag(x, base + 5.55, z, 0.85, 0.62, 0.38)
    m.banner(x, base + 3.55, z + w / 2 + 0.02, 0.52, 1.5)
    m.banner(x - w / 2 - 0.02, base + 3.55, z, 0.52, 1.5, WEST)
    for off in (-0.36, 0.36):
        m.gothic(x + off, base + 2.92, z + w / 2 + 0.01, 0.3, 0.6)
    m.picture((x, base + 0.5, z + w / 2 + 0.01), FRONT, 0.4, 0.8, "slit", crop=(.3, .02, .7, .98))
    for off in (-0.3, 0.3):
        m.gothic(x + w / 2 + 0.01, base + 2.92, z + off, 0.34, 0.64, EAST)
    # Hof
    m.round(1.35, base, 0.72, 0.27, 0.24, 0.27, "rubble", 10, top="beam")
    for s in (-1, 1):
        m.beam((1.35 + s * 0.24, base, 0.72), (1.35 + s * 0.24, base + 0.62, 0.72), 0.05)
    m.gable(1.35, base + 0.62, 0.72, 0.6, 0.42, 0.24, "tiles", eave=0.05, thick=0.03, wall="planks")
    m.barrel(-1.75, 0.6, y=base)
    m.crate(-1.4, 0.75, 0.28, base)
    m.crate(-1.72, 0.95, 0.24, base)


DESIGNS = {"house_06": house_06, "temple_06": temple_06, "barracks_06": barracks_06, "capitol_06": capitol_06}


def write(path, model, texture):
    """GLB mit gemeinsamer Textur; Bauwerk und Spielerfarbe sind je eine Flaeche."""
    if model.quarter or model.shrink != 1.0:
        k = model.shrink
        spin = (lambda p, f: (-p[2] * f, p[1] * f, p[0] * f)) if model.quarter else (lambda p, f: tuple(c * f for c in p))
        model.parts = {name: [(spin(p, k), spin(n, 1.0), uv, color) for p, n, uv, color in part] for name, part in model.parts.items()}
    corners = [v[0] for part in model.parts.values() for v in part]
    cx, cz = (0.0, 0.0) if not model.centered else ((min(p[k] for p in corners) + max(p[k] for p in corners)) / 2 for k in (0, 2))
    blob, views, accessors, materials = bytearray(), [], [], []

    def store(rows, kind, code, target, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        start = len(blob)
        for r in rows:
            blob.extend(struct.pack("<" + code * len(r), *r))
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(blob) - start, "target": target})
        item = {"bufferView": len(views) - 1, "componentType": {"f": 5126, "H": 5123, "I": 5125}[code], "count": len(rows), "type": kind}
        if bounds:
            item.update(min=[min(c) for c in zip(*rows)], max=[max(c) for c in zip(*rows)])
        accessors.append(item)
        return len(accessors) - 1

    total, meshes, nodes = 0, [], []
    # Zusaetzliche bewegliche Teile (Ruder der Schiffe): eigener Knoten mit eigenem Ursprung
    for title, at, parts in [(path.stem, (0.0, 0.0, 0.0), model.parts)] + list(getattr(model, "extra", [])):
        primitives = []
        for name, vertices in parts.items():
            if not vertices:
                continue
            index, order, unique = {}, [], []
            for p, n, uv, color in vertices:
                v = ((round(p[0] - cx - at[0], 4), round(p[1] - at[1], 4), round(p[2] - cz - at[2], 4)), tuple(round(c, 3) for c in n), tuple(round(c, 5) for c in uv), tuple(round(c, 3) for c in color))
                if v not in index:
                    index[v] = len(unique)
                    unique.append(v)
                order.append(index[v])
            total += len(order) // 3
            materials.append({"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.92}})
            primitives.append({"attributes": {"POSITION": store([v[0] for v in unique], "VEC3", "f", 34962, True), "NORMAL": store([v[1] for v in unique], "VEC3", "f", 34962),
                                              "TEXCOORD_0": store([v[2] for v in unique], "VEC2", "f", 34962), "COLOR_0": store([v[3] for v in unique], "VEC3", "f", 34962)},
                               "indices": store([(i,) for i in order], "SCALAR", "I" if len(unique) > 65535 else "H", 34963), "material": len(materials) - 1})
        nodes.append({"mesh": len(meshes), "name": title, **({"translation": [round(c, 5) for c in at]} if any(at) else {})})
        meshes.append({"primitives": primitives})
    if len(nodes) > 1:
        nodes[0]["children"] = list(range(1, len(nodes)))
    document = {"asset": {"version": "2.0", "generator": "Vertumnus tools/textured_buildings.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
                "nodes": nodes, "meshes": meshes, "materials": materials,
                "textures": [{"source": 0, "sampler": 0}], "images": [{"uri": texture}], "samplers": [{"magFilter": 9729, "minFilter": 9987}],
                "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    while len(blob) % 4:
        blob.append(0)
    document["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    print(path.stem, total, "Dreiecke", path.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    sys.modules["textured_buildings"] = sys.modules["__main__"]   # dieselbe Klasse Model fuer beide Dateien
    from textured_regions import DESIGNS as REGIONS
    from textured_kits import DESIGNS as KITS
    DESIGNS.update(REGIONS)
    DESIGNS.update(KITS)
    from textured_renaissance import DESIGNS as RENAISSANCE
    DESIGNS.update(RENAISSANCE)
    from textured_early import DESIGNS as EARLY
    DESIGNS.update(EARLY)
    for wanted in sys.argv[1:] or DESIGNS:
        building = Model()
        DESIGNS[wanted](building)
        region, _, name = wanted.rpartition("/")
        write(FOLDER / region / ("bld_%s.glb" % name), building, ("../" if region else "") + "textures/buildings.png")
