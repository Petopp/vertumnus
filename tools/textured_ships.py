#!/usr/bin/env python3
"""Baut die 48 Schiffe mit der gemeinsamen Texturtafel (tools/fleet_textures.py). Alles selbst entworfen.

Aufruf: python3 -B tools/textured_ships.py [einheit ...]
Bug bei -Z, Wasserlinie auf y = 0, Laenge genau 10. Die Holzschiffe stehen hier, die Stahlschiffe in tools/textured_steelships.py."""
from math import cos, hypot, pi, sin, sqrt, tau
from pathlib import Path
import sys

import textured_buildings as kit
import fleet_textures as sheet

kit.NAMES, kit.SIZE, kit.TALL = sheet.NAMES, sheet.SIZE, sheet.SIZE
kit.TILE = {"strake": 1.15, "deck": 1.5, "beam": 0.7, "sail": 1.5, "steel": 3.2, "grip": 2.0, "net": 0.8, "reed": 1.3,
            "cloth": 0.7, "ribs": 0.6, "plaster": 1.6, "gilt": 0.6}
kit.PARTS = {"stern": ("wood_parts", 0, 0, .5, .5), "port": ("wood_parts", .5, 0, 1, .5), "grating": ("wood_parts", 0, .5, .5, 1), "eye": ("wood_parts", .5, .5, 1, 1),
             "holes": ("steel_parts", 0, 0, .5, .5), "door": ("steel_parts", .5, 0, 1, .5), "cells": ("steel_parts", 0, .5, .5, 1), "radar": ("steel_parts", .5, .5, 1, 1),
             "bridge": ("glass_parts", 0, 0, .5, .5), "glow": ("glass_parts", .5, 0, 1, .5), "canopy": ("glass_parts", 0, .5, .5, 1), "core": ("glass_parts", .5, .5, 1, 1),
             "helipad": ("signs", 0, 0, .5, .5), "warning": ("signs", .5, 0, 1, .5), "lift": ("signs", 0, .5, .5, 1), "crate": ("signs", .5, .5, 1, 1),
             "gold": ("gilt", .02, .02, .04, .04)}
FOLDER = Path(__file__).resolve().parents[1] / "assets/ships"
GOLD = (0.92, 0.68, 0.26)
BRONZE, IRON = (0.5, 0.29, 0.1), (0.2, 0.21, 0.23)
EAST, WEST = (0.0, 0.0, -1.0), (0.0, 0.0, 1.0)
mix = lambda a, b, t: tuple(p + (q - p) * t for p, q in zip(a, b))


class Ship(kit.Model):
    def shade(self, p, tint, floor_y=0.0):
        k = 1.0 if p[1] > 0.12 else 0.78
        return tuple(min(1.0, k * c) for c in (tint if isinstance(tint, tuple) else (tint,) * 3))

    def pipe(self, points, radii, cell="beam", tint=1.0, sides=6, player=False):
        """Rundholz oder Rohr entlang beliebiger Punkte; Maserung laengs."""
        rings, along = [], 0.0
        for i, p in enumerate(points):
            d = kit.unit(kit.sub(points[min(i + 1, len(points) - 1)], points[max(i - 1, 0)]))
            a = kit.unit(kit.cross(d, (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (0.0, 0.0, 1.0)))
            if i:                                            # Richtung vom vorigen Ring uebernehmen, sonst verdreht sich das Rohr an Knicken
                last = rings[-1][1]
                kept = tuple(last[k] - d[k] * kit.dot(last, d) for k in range(3))
                a = kit.unit(kept) if kit.dot(kept, kept) > 0.01 else a
            b = kit.cross(d, a)
            if i:
                along += sqrt(sum(c * c for c in kit.sub(p, points[i - 1]))) / kit.TILE[cell]
            rings.append((p, a, b, radii[i] if isinstance(radii, (list, tuple)) else radii, along))
        at = lambda ring, t: tuple(ring[0][k] + ring[3] * (ring[1][k] * cos(t) + ring[2][k] * sin(t)) for k in range(3))
        for low, high in zip(rings, rings[1:]):
            for i in range(sides):
                s, t = i * tau / sides, (i + 1) * tau / sides
                g = (s + t) / 2
                out = tuple(low[1][k] * cos(g) + low[2][k] * sin(g) for k in range(3))
                self.mapped([at(low, s), at(low, t), at(high, t), at(high, s)], [(i / sides, low[4]), ((i + 1) / sides, low[4]), ((i + 1) / sides, high[4]), (i / sides, high[4])], cell, tint, out, player)
        for ring, way in ((rings[0], -1), (rings[-1], 1)):
            if ring[3] > 0.03:
                n = kit.cross(ring[1], ring[2])
                self.face([at(ring, i * tau / sides) for i in range(sides)], cell, tint, outward=tuple(c * -way for c in n) if way < 0 else n, player=player)
                self.face([at(ring, i * tau / sides) for i in range(sides)], cell, tint, outward=tuple(-c for c in n) if way > 0 else n, player=player)

    def rope(self, p, q, thick=0.022, tint=(0.62, 0.5, 0.36)):
        self.pipe([p, q], thick, "plaster", tint, 3)

    def sheet(self, rows, cell="sail", tint=1.0, stripe=None):
        """Gewoelbtes Tuch aus Punktreihen (oben nach unten), beidseitig sichtbar. stripe: Spalten in Spielerfarbe."""
        for j, (up, low) in enumerate(zip(rows, rows[1:])):
            n = len(up) - 1
            for i in range(n):
                quad = [up[i], up[i + 1], low[i + 1], low[i]]
                w = max(sqrt(sum(c * c for c in kit.sub(rows[-1][0], rows[-1][-1]))), sqrt(sum(c * c for c in kit.sub(rows[0][0], rows[0][-1])))) / kit.TILE[cell]
                h = sqrt(sum(c * c for c in kit.sub(rows[0][n // 2], rows[-1][n // 2]))) / kit.TILE[cell]
                m = len(rows) - 1
                places = [(w * i / n, h * j / m), (w * (i + 1) / n, h * j / m), (w * (i + 1) / n, h * (j + 1) / m), (w * i / n, h * (j + 1) / m)]
                mine = bool(stripe) and stripe(i, j)
                normal = kit.cross(kit.sub(quad[2], quad[0]), kit.sub(quad[3], quad[1]))
                for s in (1, -1):
                    self.mapped(quad, places, "cloth" if mine else cell, tint, tuple(c * s for c in normal), mine)

    def square_sail(self, y, z, top, bottom, h, belly=0.32, yaw=0.5, stripe=None, tint=1.0, thick=0.05, x=0.0):
        """Rahsegel, y: Hoehe der Rah. Leicht angebrasst, damit man es auch von der Seite sieht."""
        c, s = cos(yaw), sin(yaw)
        spot = lambda a, v, out: (x + a * c - out * s, y - v, z - a * s - out * c)
        rows = []
        for j in range(5):
            t = j / 4
            half = (top + (bottom - top) * t) / 2
            rows.append([spot((-1 + 2 * i / 6) * half, h * t - 0.1 * h * t * (1 - abs(-1 + 2 * i / 6)), 0.07 + belly * sin(pi * min(1, 0.12 + t * 0.8)) * (1 - (-1 + 2 * i / 6) ** 2 * 0.75)) for i in range(7)])
        self.sheet(rows, "sail", tint, stripe)
        self.pipe([spot(-top * 0.57, 0, 0.06), spot(0, 0, 0.06), spot(top * 0.57, 0, 0.06)], [thick * 0.5, thick, thick * 0.5])

    def tri_sail(self, head, tack, clew, belly=0.25, tint=1.0, stripe=None):
        """Dreiecksegel; belly: Woelbung zur Seite."""
        rows = []
        for j in range(6):
            t = j / 5
            a, b = (tuple(head[k] + (e[k] - head[k]) * t for k in range(3)) for e in (tack, clew))
            rows.append([tuple(a[k] + (b[k] - a[k]) * i / 4 + (belly * sin(pi * i / 4) * sin(pi * min(1.0, 0.1 + t * 0.75)) if k == 0 else 0.0) for k in range(3)) for i in range(5)])
        self.sheet(rows, "sail", tint, stripe)

    def lateen(self, z, base, mast, long, tilt=0.75, belly=0.35, tint=1.0, stripe=None, yaw=0.3, rake=0.0):
        """Lateinersegel: schraege Rute, vorn tief, hinten hoch."""
        self.pipe([(0, base, z), (0, base + mast, z - rake)], [0.075, 0.05])
        mid = (0.07, base + mast * 0.93, z - rake)
        way = (sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
        low = tuple(mid[k] - way[k] * long * 0.42 for k in range(3))
        peak = tuple(mid[k] + way[k] * long * 0.58 for k in range(3))
        clew = (low[0] + sin(yaw) * long * 0.92, max(base + 0.35, low[1] + 0.05), low[2] + cos(yaw) * long * 0.92)
        rows = []
        for j in range(7):
            t = j / 6
            a = tuple(peak[k] + (low[k] - peak[k]) * t for k in range(3))
            b = tuple(peak[k] + (clew[k] - peak[k]) * t for k in range(3))
            rows.append([tuple(a[k] + (b[k] - a[k]) * i / 5 + (belly * sin(pi * i / 5) * sin(pi * min(1.0, 0.1 + t * 0.7)) if k == 0 else 0.0) for k in range(3)) for i in range(6)])
        self.sheet(rows, "sail", tint, stripe)
        self.pipe([low, mid, peak], [0.03, 0.055, 0.025])

    def pennant(self, x, y, z, long=0.7, h=0.26):
        """Wimpel an der Mastspitze, weht nach achtern."""
        rows = [[(x + 0.07 * sin(i * 1.9), y - h * 0.5 - s * h * 0.5 * (1 - 0.7 * i / 4) - 0.04 * i, z + long * i / 4) for i in range(5)] for s in (-1, 1)]
        self.sheet(rows, "cloth", 1.0, lambda i, j: True)

    def ensign(self, z, y, tall=0.9, w=0.75, h=0.48, x=0.0):
        """Heckflagge in Spielerfarbe."""
        self.pipe([(x, y, z), (x, y + tall, z + 0.12)], 0.022)
        top = y + tall - 0.03
        rows = [[(x + 0.06 * sin(i * 1.7), top - h * j / 2 - 0.05 * i, z + 0.1 + w * i / 4) for i in range(5)] for j in range(3)]
        self.sheet(rows, "cloth", 1.0, lambda i, j: True)

    def disc(self, x, y, z, r, side, tint=1.0, player=False, boss=GOLD):
        """Rundschild an der Bordwand."""
        ring = [(x + side * 0.03, y + r * cos(i * tau / 8), z + r * sin(i * tau / 8)) for i in range(8)]
        hub = (x + side * (0.03 + r * 0.3), y, z)
        for a, b in zip(ring, ring[1:] + ring[:1]):
            self.face([a, b, hub], "cloth" if player else "plaster", tint, outward=(side, 0, 0), player=player)
        self.lathe(x + side * (0.02 + r * 0.28), y - r * 0.2, z, [(r * 0.22, 0), (r * 0.22, r * 0.4)], "plaster", boss, 5, 1)

    def cargo(self, x, y, z, s=0.4, tint=1.0):
        self.box(x, y, z, s, s * 0.85, s, "beam", 1.2, top=None)
        for right, dx, dz in ((kit.FRONT, 0, .5), (kit.BACK, 0, -.5), (EAST, .5, 0), (WEST, -.5, 0)):
            self.picture((x + dx * s * 1.01, y, z + dz * s * 1.01), right, s, s * 0.85, "crate", tint=tint)
        self.plate(x, y + s * 0.852, z, s, s, "crate", tint)

    def plate(self, x, y, z, w, d, part, tint=1.0):
        """Bild flach auf dem Deck, oben zeigt zum Bug."""
        self.picture((x, y, z + d / 2), (1.0, 0.0, 0.0), w, d, part, tint=tint, up=(0.0, 0.0, -1.0))

    def keg(self, x, y, z, r=0.15, h=0.36):
        self.lathe(x, y, z, [(r * 0.8, 0), (r, h * 0.5), (r * 0.8, h), (0, h)], "beam", 1.25, 8, 2)
        for v in (0.25, 0.7):
            self.lathe(x, y + h * v, z, [(r * 0.97, 0), (r * 0.97, 0.03)], "plaster", IRON, 8, 1)


class Hull:
    """Gestrakter Rumpf. t laeuft vom Bug (0) zum Heck (1)."""
    def __init__(self, beam, deck, draught, z0=-5.0, z1=5.0, entry=0.4, power=0.75, run=0.4, stern=0.55, bow_rise=0.35, stern_rise=0.3,
                 rake=0.5, stern_rake=0.0, tumble=0.06, wall=0.22, tip=0.03, flare=0.0, count=18, round_stern=False):
        self.__dict__.update({k: v for k, v in locals().items() if k != "self"})

    def half(self, t):
        w = 1.0
        if t < self.entry:
            w = max(self.tip, sin(t / self.entry * pi / 2) ** self.power)
        if t > 1 - self.run:
            u = (t - 1 + self.run) / self.run
            w = min(w, 1 - (1 - self.stern) * (1 - cos(u * pi / 2) if not self.round_stern else 1 - sqrt(max(0.0, 1 - u * u))))
        return self.beam / 2 * w

    def rail(self, t):
        """Hoehe der Reling ueber Wasser."""
        rise = self.bow_rise * max(0.0, 1 - t / 0.42) ** 2 + self.stern_rise * max(0.0, (t - 0.58) / 0.42) ** 2
        return self.deck + self.wall + rise

    def floor(self, t):
        return self.rail(t) - self.wall

    def t(self, z):
        return min(1.0, max(0.0, (z - self.z0) / (self.z1 - self.z0)))

    def z(self, t, f=1.0):
        """f: Hoehenanteil zwischen Wasser (0) und Reling (1); der Bug faellt nach vorn aus."""
        lean = self.rake * (1 - f) * max(0.0, 1 - t / 0.3) ** 1.5 - self.stern_rake * (1 - f) * max(0.0, (t - 0.75) / 0.25) ** 1.5
        return self.z0 + (self.z1 - self.z0) * t + lean

    def point(self, t, f, side=1, out=0.0):
        """Punkt auf der Bordwand."""
        w = self.half(t)
        if f >= 0:
            bulge = (0.93 + 0.07 * sin(min(1.0, f * 1.6) * pi / 2)) - self.tumble * f * f + self.flare * (f - 0.5) * max(0.0, 1 - t / 0.45)
            return (side * (w * bulge + out), self.rail(t) * f, self.z(t, f))
        depth = self.draught * (0.55 + 0.45 * sin(min(1.0, t / 0.22) * pi / 2)) * (1 - 0.3 * max(0.0, (t - 0.8) / 0.2))
        return (side * (w * 0.93 * sqrt(max(0.0, 1 - f * f * 0.97)) + out), depth * f, self.z(t, f * 0.6))

    def build(self, m, bands, under=("strake", (0.62, 0.55, 0.5)), deck=("deck", 1.0), inner=None, cap=("beam", 0.95), transom=None):
        """bands: (bis zu welchem Hoehenanteil, Textur, Farbe) von der Wasserlinie aufwaerts; Farbe 'player' ist die Spielerfarbe."""
        n = self.count
        ts = [i / n for i in range(n + 1)]
        levels, low = [(-1.0, -0.62, *under), (-0.62, 0.0, *under)], 0.0
        for f, cell, tint in bands:
            levels.append((low, f, cell, tint))
            low = f
        for f1, f2, cell, tint in levels:
            mine = tint == "player"
            color = 1.0 if mine else tint
            size = kit.TILE["cloth" if mine else cell]
            for a, b in zip(ts, ts[1:]):
                for s in (-1, 1):
                    quad = [self.point(a, f1, s), self.point(b, f1, s), self.point(b, f2, s), self.point(a, f2, s)]
                    places = [(p[2] / size, -p[1] / size) for p in quad]
                    m.mapped(quad, places, "cloth" if mine else cell, color, (s, 0.05, -0.4 if a < 0.2 else 0), mine)
            for t, way in ((0.0, -1), (1.0, 1)):
                l1, r1, r2, l2 = self.point(t, f1, -1), self.point(t, f1, 1), self.point(t, f2, 1), self.point(t, f2, -1)
                look = transom if transom and t and f1 >= 0 and not mine else ("cloth" if mine else cell, color)
                m.face([l1, r1, r2, l2], look[0], look[1], outward=(0, 0, way), player=mine)
        for a, b in zip(ts, ts[1:]):                         # Deck und Schanzkleid innen
            inset = 0.05
            f, g = self.floor(a), self.floor(b)
            wa, wb = max(0.01, self.half(a) - inset), max(0.01, self.half(b) - inset)
            m.face([(-wa, f, self.z(a)), (wa, f, self.z(a)), (wb, g, self.z(b)), (-wb, g, self.z(b))], deck[0], deck[1], along=(0, 0, 1), outward=(0, 1, 0))
            for s in (-1, 1):
                p, q = self.point(a, 1, s), self.point(b, 1, s)
                pi_, qi = (s * wa, p[1], p[2]), (s * wb, q[1], q[2])
                if self.wall > 0.03:
                    m.face([(s * wa, f, p[2]), (s * wb, g, q[2]), qi, pi_], (inner or bands[-1][1:])[0] if (inner or bands[-1][1:])[1] != "player" else "strake",
                           (inner or (0, 0.8))[1] if inner else 0.8, outward=(-s, 0, 0))
                m.face([p, q, qi, pi_], cap[0], cap[1], outward=(0, 1, 0))
        if self.wall > 0.03:
            w = self.half(1) - 0.05
            m.face([(-w, self.floor(1), self.z1 - 0.05), (w, self.floor(1), self.z1 - 0.05), (w, self.rail(1), self.z1 - 0.05), (-w, self.rail(1), self.z1 - 0.05)], cap[0], 0.85, outward=(0, 0, -1))
            m.face([(-w, self.rail(1), self.z1 - 0.05), (w, self.rail(1), self.z1 - 0.05), (w, self.rail(1), self.z1), (-w, self.rail(1), self.z1)], cap[0], cap[1], outward=(0, 1, 0))

    def ledge(self, m, t0, t1, f, thick=0.05, cell="beam", tint=0.8, count=8, player=False):
        """Barkholz: Leiste entlang der Bordwand."""
        for s in (-1, 1):
            m.pipe([self.point(t0 + (t1 - t0) * i / count, f, s, 0.012) for i in range(count + 1)], thick / 2, cell, tint, 4, player)

    def castle(self, m, t0, t1, h, cell="strake", tint=1.0, rail=0.2, windows=0, trim=GOLD, grow=0.0, base=None, step=4, stripe=False, floor=("deck", 1.0)):
        """Aufbau auf ganzer Rumpfbreite (Vor- oder Achterkastell); gibt die Deckhoehe zurueck."""
        ts = [t0 + (t1 - t0) * i / step for i in range(step + 1)]
        foot = lambda t: self.rail(t) if base is None else base + (t - t0) * 0.6
        top = max(foot(t) for t in ts) + h
        wide = lambda t, k: self.half(t) * (1 - self.tumble) * (1 + grow * k) - 0.02
        for a, b in zip(ts, ts[1:]):
            za, zb = self.z(a), self.z(b)
            for s in (-1, 1):
                m.face([(s * wide(a, 0), foot(a) - 0.02, za), (s * wide(b, 0), foot(b) - 0.02, zb), (s * wide(b, 1), top, zb), (s * wide(a, 1), top, za)], cell, tint, outward=(s, 0, 0))
                p, q = (s * wide(a, 1), top, za), (s * wide(b, 1), top, zb)
                if rail:
                    lift = lambda e, y: (e[0], e[1] + y, e[2])
                    band = [p, q, lift(q, rail), lift(p, rail)]
                    m.face(band, "cloth" if stripe else "strake", 1.0 if stripe else 0.8, outward=(s, 0, 0), player=stripe)
                    m.face(band, "strake", 0.7, outward=(-s, 0, 0))
                    m.pipe([lift(p, rail), lift(q, rail)], 0.035, "beam", 0.9, 4)
                m.pipe([p, q], 0.035, "plaster", trim, 4)
            m.face([(-wide(a, 1), top, za), (wide(a, 1), top, za), (wide(b, 1), top, zb), (-wide(b, 1), top, zb)], floor[0], floor[1], along=(0, 0, 1), outward=(0, 1, 0))
        for t, way in ((t0, -1), (t1, 1)):
            w0, w1, z = wide(t, 0), wide(t, 1), self.z(t)
            low = self.floor(t) if base is None else foot(t)
            m.face([(-w0, low, z), (w0, low, z), (w1, top, z), (-w1, top, z)], cell, tint, outward=(0, 0, way))
            if way > 0 and rail and t1 > 0.9:
                for o in (1, -1):
                    m.face([(-w1, top, z), (w1, top, z), (w1, top + rail, z), (-w1, top + rail, z)], "gilt" if trim == GOLD else "strake", 1.0, outward=(0, 0, o))
            if way < 0 and rail or t1 < 0.5 and rail:
                m.pipe([(-w1, top + rail, z), (w1, top + rail, z)], 0.03, "beam", 0.9, 4)
                for i in range(5):
                    x = w1 * (-1 + i / 2)
                    m.pipe([(x, top, z), (x, top + rail, z)], 0.02, "beam", 0.9, 4)
        if windows:
            z, w = self.z(t1) + 0.02, wide(t1, 0.5) * 2
            for i in range(windows):
                m.picture((w * (-0.5 + (i + 0.5) / windows), top - h * 0.86, z), kit.FRONT, w / windows * 0.92, h * 0.72, "stern")
            for s, right in ((-1, WEST), (1, EAST)):
                for i in range(2):
                    t = t1 - (0.06 + 0.1 * i) * min(1.0, (t1 - t0) / 0.22)
                    m.picture((s * (wide(t, 0.6) + 0.03), top - h * 0.8, self.z(t)), right, 0.3, h * 0.6, "stern")
        return top


def mast(m, z, base, tall, r=0.085, x=0.0, rake=0.0):
    m.pipe([(x, base, z), (x, base + tall * 0.6, z + rake * 0.6), (x, base + tall, z + rake)], [r, r * 0.8, r * 0.4])


def shrouds(m, hull, z, top, spread=0.55, count=3, ladder=4):
    """Wanten von der Bordwand zum Mast, mit Webeleinen."""
    for s in (-1, 1):
        feet = []
        for i in range(count):
            t = hull.t(z + 0.12 + spread * i / max(1, count - 1))
            p = hull.point(t, 1.0, s, 0.05)
            feet.append(p)
            m.rope(p, (s * 0.05, top, z), 0.018, (0.3, 0.23, 0.17))
        for j in range(1, ladder + 1):
            k = j / (ladder + 2)
            a, b = (tuple(e[c] + ((s * 0.05, top, z)[c] - e[c]) * k for c in range(3)) for e in (feet[0], feet[-1]))
            m.rope(a, b, 0.013, (0.38, 0.3, 0.22))


def crow(m, y, z, r=0.27):
    m.lathe(0, y, z, [(r * 0.6, 0), (r, 0.06), (r, 0.2), (r * 0.85, 0.2), (r * 0.8, 0.07), (0, 0.07)], "strake", 0.9, 9, 3)


def ports(m, hull, f, t0, t1, count, size=0.17, gun=True):
    """Geschuetzpforten mit Rohren."""
    for s, right in ((-1, WEST), (1, EAST)):
        for i in range(count):
            t = t0 + (t1 - t0) * i / (count - 1)
            x, y, z = hull.point(t, f, s, 0.03)
            m.picture((x, y - size / 2, z), right, size, size, "port")
            if gun:
                m.pipe([(x - s * 0.05, y, z), (x + s * 0.17, y + 0.01, z)], [0.042, 0.036], "plaster", IRON, 6)


def deck_guns(m, hull, zs, s=1.0):
    for z in zs:
        for side in (-1, 1):
            t = hull.t(z)
            y, x = hull.floor(t), hull.half(t) - 0.42
            m.box(side * x, y, z, 0.4 * s, 0.09, 0.2 * s, "beam", 1.1)
            m.pipe([(side * (x - 0.2 * s), y + 0.17, z), (side * (x + 0.34 * s), y + 0.17, z)], [0.075 * s, 0.05 * s], "plaster", BRONZE, 7)


def boat(m, x, y, z, long=1.3):
    """Beiboot an Deck."""
    for s in (-1, 1):
        for i in range(4):
            a, b = -0.5 + i / 4, -0.25 + i / 4
            w = lambda t: 0.2 * sqrt(max(0.0, 1 - (2 * t) ** 2 * 0.98))
            quad = [(x, y, z + a * long), (x, y, z + b * long), (x + s * w(b), y + 0.24, z + b * long), (x + s * w(a), y + 0.24, z + a * long)]
            m.face(quad, "strake", 1.1, outward=(s, -0.4, 0))
            m.face(quad, "strake", 0.7, outward=(-s, 0.4, 0))
    for i in (-0.22, 0.05, 0.28):
        m.box(x, y + 0.16, z + i * long, 0.34, 0.03, 0.1, "deck")


def oars(m, hull, t0, t1, count, f=0.72, reach=1.15, tint=1.05):
    """Ruder je Seite als eigener Knoten (OarsL1, OarsR1, ...) mit Ursprung an der Bordwand: model_visual.gd bewegt sie."""
    if not hasattr(m, "extra"):
        m.extra = []
    body, row = m.parts, len(m.extra) // 2 + 1
    middle = hull.point((t0 + t1) / 2, f, 1)
    for s in (-1, 1):
        m.parts = {"Bauwerk": [], "PlayerCloth": []}
        m.extra.append(["Oars%s%d" % ("L" if s < 0 else "R", row), (s * middle[0], middle[1], 0.0), m.parts])
        for i in range(count):
            t = t0 + (t1 - t0) * i / max(1, count - 1)
            p = hull.point(t, f, s)
            blade = (p[0] + s * reach, -0.02, p[2] + 0.42)
            m.pipe([p, blade], 0.026, "plaster", (0.62 * tint, 0.44 * tint, 0.27 * tint), 4)
            d = kit.unit(kit.sub(blade, p))
            a = tuple(blade[k] - d[k] * 0.32 for k in range(3))
            m.prism([(a[0] + u, a[1] + v, a[2] + w) for u, v, w in ((0, 0.015, -.06), (0, 0.015, .06), (0, -.015, .06), (0, -.015, -.06))]
                    + [(blade[0] + u, blade[1] + v, blade[2] + w) for u, v, w in ((0, 0.015, -.07), (0, 0.015, .07), (0, -.015, .07), (0, -.015, -.07))], 4, "plaster", (0.74, 0.55, 0.34), ())
    m.parts = body


def curl(m, z, y, way, h=1.1, r=0.1, tint=1.0, cell="beam"):
    """Hochgezogener Steven, oben eingerollt. way: -1 Bug, 1 Heck."""
    pts = [(0, y, z), (0, y + h * 0.4, z + way * 0.12), (0, y + h * 0.75, z + way * 0.08), (0, y + h, z - way * 0.12), (0, y + h * 1.02, z - way * 0.34), (0, y + h * 0.86, z - way * 0.42)]
    m.pipe(pts, [r * 1.5, r * 1.2, r, r * 0.85, r * 0.7, r * 0.5], cell, tint, 6)


def eyes(m, hull, t=0.1, f=0.62, size=0.36):
    for s, right in ((-1, WEST), (1, EAST)):
        x, y, z = hull.point(t, f, s, 0.05)
        a, b = hull.point(t - 0.05, f, s), hull.point(t + 0.05, f, s)
        way = kit.unit((b[0] - a[0], 0, b[2] - a[2]))
        right = way if s < 0 else tuple(-c for c in way)
        shape = [(0.5 + 0.46 * cos(i * tau / 10), 0.5 + 0.3 * sin(i * tau / 10)) for i in range(10)][::-1]
        m.picture((x, y - size / 2, z), right, size, size, "eye", shape)


# --- Floesse ---
def raft(m, name):
    count, r = (9, 0.22) if name == "transport_raft" else (7, 0.23)
    for i in range(count):
        x = (i - (count - 1) / 2) * r * 1.96
        off = 0.32 * (1 - abs(2 * i / (count - 1) - 1)) + 0.1 * sin(i * 2.7)
        m.pipe([(x, 0.02, -4.55 - off), (x, 0.02, 4.75 + 0.12 * sin(i * 3.1))], [r * 0.9, r], "beam", 1.25 + 0.16 * sin(i * 2.1), 8)
    w = count * r * 0.98
    for z in (-3.6, -1.3, 1.5, 3.9):
        m.pipe([(-w - 0.12, 0.29, z), (w + 0.12, 0.29, z)], 0.09, "beam", 0.9, 6)
        for i in range(count):
            m.box((i - (count - 1) / 2) * r * 1.96, 0.24, z, 0.09, 0.17, 0.22, "plaster", (0.72, 0.58, 0.38))
    m.box(0, 0.26, 0.4, w * 1.72, 0.07, 5.6, "deck", 0.95, along=(0, 0, 1))
    m.pipe([(0, 0.45, 4.2), (0.35, 0.5, 4.75), (0.5, -0.1, 5.2)], [0.05, 0.05, 0.05])
    if name == "war_raft":
        mast(m, -0.4, 0.3, 3.0, 0.1)
        m.square_sail(3.0, -0.4, 2.4, 2.7, 1.9, 0.4, stripe=lambda i, j: j == 1, tint=(1.0, 0.9, 0.74))
        m.pennant(0, 3.4, -0.4)
        for s in (-1, 1):
            for i in range(6):
                z = -2.3 + i * 0.95
                m.pipe([(s * w * 0.92, 0.3, z), (s * w * 0.96, 1.12, z)], [0.08, 0.02], "beam", 1.2, 5)
                m.face([(s * (w * 0.92 + 0.07), 0.38, z - 0.33), (s * (w * 0.92 + 0.07), 0.38, z + 0.33), (s * (w * 0.92 + 0.09), 1.0, z + 0.27), (s * (w * 0.92 + 0.09), 1.0, z - 0.27)], "cloth" if i % 2 else "reed", 1.0, outward=(s, 0, 0), player=bool(i % 2))
                m.face([(s * w * 0.92, 0.38, z - 0.33), (s * w * 0.92, 0.38, z + 0.33), (s * w * 0.94, 1.0, z + 0.27), (s * w * 0.94, 1.0, z - 0.27)], "strake", 0.8, outward=(-s, 0, 0))
        for i in range(5):
            m.pipe([(-0.5 + i * 0.13, 0.35, 1.9), (-0.7 + i * 0.2, 1.75, 1.6 + 0.1 * i)], 0.025, "beam", 1.3, 4)
            m.lathe(-0.7 + i * 0.2, 1.72, 1.6 + 0.1 * i, [(0.05, 0), (0, 0.2)], "plaster", (0.5, 0.5, 0.52), 4, 1)
    else:
        z = 1.9 if name == "fishing_raft" else 2.5
        for s in (-1, 1):                                     # Schilfhuette
            m.face([(s * 0.95, 0.33, z - 0.8), (s * 0.95, 0.33, z + 0.8), (0, 1.75, z + 0.8), (0, 1.75, z - 0.8)], "reed", 1.05, outward=(s, 0.5, 0))
            m.face([(-0.93, 0.33, z + s * 0.78), (0.93, 0.33, z + s * 0.78), (0, 1.7, z + s * 0.78)], "reed", 0.8, outward=(0, 0, s))
            m.pipe([(-1.0, 0.3, z + s * 0.82), (0.1, 1.95, z + s * 0.82)], 0.045)
            m.pipe([(1.0, 0.3, z + s * 0.82), (-0.1, 1.95, z + s * 0.82)], 0.045)
        m.face([(-0.28, 0.33, z - 0.81), (0.28, 0.33, z - 0.81), (0.2, 1.05, z - 0.81), (-0.2, 1.05, z - 0.81)], "plaster", (0.12, 0.09, 0.07), outward=(0, 0, -1))
        m.ensign(3.7, 0.3, 1.7, 0.9, 0.55, -w * 0.8)
        if name == "fishing_raft":
            for x in (-0.75, 0.75):
                m.pipe([(x, 0.3, -1.5), (x, 1.7, -1.5)], 0.045)
            m.pipe([(-0.95, 1.65, -1.5), (0.95, 1.65, -1.5)], 0.035)
            m.sheet([[(-0.75 + i * 0.3, 1.62 - 0.1 * j - 0.35 * j * (1 - abs(i / 2.5 - 1) * 0.4), -1.5 + 0.06 * j) for i in range(6)] for j in range(3)], "net")
            for x, zz in ((-0.7, -2.6), (-0.3, -2.95)):
                m.lathe(x, 0.3, zz, [(0.2, 0), (0.27, 0.3), (0.2, 0.32), (0.17, 0.2), (0, 0.2)], "reed", 0.9, 9, 2)
            for i in range(5):
                m.pipe([(0.5 + 0.09 * i, 0.4, -2.9), (0.46 + 0.1 * i, 0.4, -2.45)], [0.02, 0.055], "plaster", (0.62, 0.7, 0.76), 5)
            m.pipe([(0.9, 0.35, -2.2), (1.7, 1.5, -3.9)], [0.04, 0.02])
            m.rope((1.7, 1.5, -3.9), (1.75, 0.0, -4.1), 0.012)
        else:
            for x, zz, s in ((-0.85, -2.4, 0.62), (0.05, -2.5, 0.55), (0.85, -2.2, 0.62), (-0.8, -1.5, 0.55), (0.8, -1.3, 0.52), (-0.1, -0.4, 0.6)):
                m.cargo(x, 0.33, zz, s)
            for x, zz in ((0.05, -1.55), (0.9, -0.3), (-0.95, -0.4)):
                m.keg(x, 0.33, zz, 0.24, 0.52)
            m.pipe([(w * 0.9, 0.4, 0.6), (w * 0.9 + 0.7, 0.0, 1.5)], 0.035)


# --- Rudergaleeren, Epoche 3 bis 6 ---
def galley(m, name, era):
    kind = name.split("_")[0]
    light, large = kind == "frigate", kind == "battleship"
    beam = {"frigate": 1.75, "galley": 2.1, "battleship": 2.65}[kind]
    paint = {3: 0.98, 4: (0.92, 0.78, 0.66), 5: (0.86, 0.66, 0.56), 6: (0.8, 0.7, 0.62)}[era]
    accent = {3: GOLD, 4: (0.62, 0.2, 0.14), 5: (0.56, 0.16, 0.18), 6: (0.3, 0.24, 0.18)}[era]
    ends = {3: (0.75, 0.75), 4: (0.25, 0.5), 5: (0.2, 0.55), 6: (0.3, 0.45)}[era]
    h = Hull(beam, 0.55 + 0.05 * (era - 3) + (0.18 if large else 0), 0.45, -4.45 if era > 3 else -4.7, 4.75, 0.42, 0.7, 0.42, 0.25 if era < 6 else 0.45,
             ends[0], ends[1], 0.35 if era == 3 else -0.25, 0.4, 0.03, 0.2)
    bands = [(0.42, "strake", paint), (0.58, "plaster", accent), (0.86, "strake", paint), (1.0, "cloth", "player")]
    if era == 3:
        bands = [(0.6, "reed" if light else "strake", 1.0), (0.8, "strake", 1.12), (1.0, "cloth", "player")]
    h.build(m, bands, under=("strake", (0.5, 0.42, 0.38)))
    h.ledge(m, 0.03, 0.97, 0.42, 0.07)
    n = {"frigate": 6, "galley": 8, "battleship": 9}[kind] + (era - 3 if not light else 0)
    oars(m, h, 0.24, 0.8, n, 0.66, 1.05 if light else 1.2)
    if large and era >= 4:
        oars(m, h, 0.26, 0.78, n - 1, 0.36, 0.9, 0.85)
    top = h.rail(0.5)
    # Laufgang und Ruderbaenke
    for i in range(n):
        z = h.z(0.24 + 0.56 * i / (n - 1))
        m.box(0, h.floor(h.t(z)), z, beam * 0.86, 0.13, 0.12, "beam", 1.2)
    m.box(0, h.floor(0.5) + 0.02, 0.1, beam * 0.24, 0.16, 6.0, "deck", 1.05, along=(0, 0, 1))
    if era == 3:
        curl(m, -4.55, h.rail(0) - 0.1, -1, 0.95, 0.11, 1.1, "reed")
        curl(m, 4.62, h.rail(1) - 0.1, 1, 1.25, 0.12, 1.1, "reed")
    elif era in (4, 5):
        curl(m, 4.6, h.rail(1) - 0.12, 1, 1.35, 0.13, 1.0)
        m.pipe([(0, h.rail(0) - 0.2, -4.3), (0, h.rail(0) + 0.55, -4.62), (0, h.rail(0) + 0.8, -4.5)], [0.12, 0.09, 0.06])
        m.pipe([(0, 0.02, -4.1), (0, 0.04, -4.85), (0, 0.06, -5.25)], [0.22, 0.14, 0.05], "plaster", BRONZE, 8)
    else:
        m.pipe([(0, h.rail(0) - 0.1, -4.2), (0, h.rail(0) + 0.25, -5.25)], [0.1, 0.04])
        m.pipe([(0, h.rail(1) - 0.3, 4.65), (0, h.rail(1) + 0.4, 4.85)], [0.12, 0.08])
    if era < 6:
        eyes(m, h, 0.085 if era == 4 else 0.1, 0.62, 0.42)
    # Steuerruder
    for s in (-1, 1):
        m.pipe([(s * (h.half(0.92) + 0.08), h.rail(0.92) + 0.35, h.z(0.9)), (s * (h.half(0.94) + 0.22), -0.2, h.z(0.985))], [0.035, 0.06])
    # Achterdeck mit Zelt oder Kastell
    if era <= 4:
        z, y = h.z(0.87), h.rail(0.87)
        for s in (-1, 1):
            for d in (-0.5, 0.45):
                m.pipe([(s * 0.42, y - 0.2, z + d), (s * 0.42, y + 0.62, z + d)], 0.03)
            m.face([(0, y + 0.95, z - 0.6), (0, y + 0.95, z + 0.55), (s * 0.62, y + 0.55, z + 0.55), (s * 0.62, y + 0.55, z - 0.6)], "cloth", player=True, outward=(s * 0.4, 1, 0))
            m.face([(0, y + 0.94, z - 0.6), (0, y + 0.94, z + 0.55), (s * 0.62, y + 0.54, z + 0.55), (s * 0.62, y + 0.54, z - 0.6)], "cloth", player=True, outward=(-s * 0.4, -1, 0))
    else:
        h.castle(m, 0.8, 0.97, 0.5 if not large else 0.7, tint=paint, rail=0.22, trim=accent, grow=0.12, stripe=True)
    if large or era == 6:
        h.castle(m, 0.09, 0.22, 0.3 if era < 6 else 0.45, tint=paint, rail=0.22, trim=accent, grow=0.1)
    if large:                                                # Kampfturm
        z, y = h.z(0.32), h.floor(0.32)
        m.box(0, y, z, 0.95, 1.15, 0.85, "strake", 1.05, taper=0.06)
        m.box(0, y + 1.13, z, 1.1, 0.08, 1.0, "beam")
        for x in (-0.42, 0, 0.42):
            for d in (-0.44, 0.44):
                m.box(x, y + 1.2, z + d, 0.22, 0.24, 0.07, "strake", 0.95)
        for x in (-0.5, 0.5):
            m.box(x, y + 1.2, z, 0.07, 0.24, 0.3, "strake", 0.95)
        m.picture((0, y + 0.45, z - 0.43), kit.BACK, 0.3, 0.3, "port")
        zz, yy = h.z(0.7), h.floor(0.7)                      # Balliste
        m.box(0, yy + 0.16, zz, 0.3, 0.35, 0.7, "beam", 1.1)
        m.pipe([(0, yy + 0.6, zz + 0.5), (0, yy + 0.72, zz - 0.55)], 0.05)
        for s in (-1, 1):
            m.pipe([(0, yy + 0.7, zz - 0.4), (s * 0.55, yy + 0.72, zz - 0.15)], [0.05, 0.03])
            m.rope((s * 0.55, yy + 0.72, zz - 0.15), (0, yy + 0.63, zz + 0.3), 0.015)
    if not light:                                            # Schilde an der Reling
        for s in (-1, 1):
            for i in range(9 if large else 7):
                t = 0.27 + 0.5 * i / (8 if large else 6)
                x, y, z = h.point(t, 1.0, s, 0.02)
                m.disc(x, y + 0.02, z, 0.2, s, accent if i % 2 else (0.86, 0.8, 0.66), player=i % 2 == 0)
    # Besegelung
    tall = {"frigate": 3.2, "galley": 3.7, "battleship": 4.3}[kind] + (era - 3) * 0.15
    canvas = (1.0, 0.88, 0.7) if era == 3 else 1.0
    if era == 5:
        for z, k in ((-0.9, 1.0), (1.55, 0.75)) if not light else ((-0.3, 1.0),):
            m.lateen(z, h.floor(0.5), tall * k, tall * 1.12 * k, 0.72, stripe=lambda i, j: i in (2,), rake=0.2)
            m.pennant(0, h.floor(0.5) + tall * k + 0.12, z - 0.2)
    else:
        z = -0.35
        wide = beam * (1.12 if era < 6 else 1.2)
        look = {3: lambda i, j: j == 3, 4: lambda i, j: i in (2, 3), 6: lambda i, j: i in (1, 4)}[era]
        mast(m, z, h.floor(0.5), tall, 0.1)
        m.square_sail(h.floor(0.5) + tall * 0.9, z, wide * 1.05, wide * 1.12, tall * 0.62, 0.42, stripe=look, tint=canvas)
        m.pennant(0, h.floor(0.5) + tall + 0.02, z)
        for s in (-1, 1):
            m.rope((s * h.half(0.62), h.rail(0.62), h.z(0.62)), (0, h.floor(0.5) + tall * 0.92, z), 0.018)
        m.rope((0, h.rail(0.04), h.z(0.04)), (0, h.floor(0.5) + tall * 0.92, z), 0.018)
        if era == 6:
            crow(m, h.floor(0.5) + tall * 0.92, z)
            if large:
                m.lateen(h.z(0.8), h.rail(0.8) + 0.5, 2.3, 2.7, 0.75)


# --- Haendler und Fischer ---
def trader(m, name, era):
    beam = 2.9 if era == 3 else 3.1
    h = Hull(beam, 0.62, 0.5, -4.6, 4.7, 0.36, 0.55, 0.36, 0.4, 0.7, 0.75, 0.6, 0.35, 0.05, 0.25)
    h.build(m, [(0.4, "strake", 0.9), (0.56, "plaster", (0.24, 0.42, 0.44) if era == 4 else (0.75, 0.56, 0.3)), (0.84, "strake", 1.05), (1.0, "cloth", "player")], under=("strake", (0.5, 0.42, 0.38)))
    h.ledge(m, 0.02, 0.98, 0.4, 0.08)
    h.ledge(m, 0.02, 0.98, 0.84, 0.06)
    curl(m, 4.55, h.rail(1) - 0.15, 1, 1.0, 0.13)
    m.pipe([(0, h.rail(0) - 0.2, -4.45), (0, h.rail(0) + 0.45, -4.75), (0, h.rail(0) + 0.6, -4.7)], [0.14, 0.11, 0.09])
    eyes(m, h, 0.1, 0.66, 0.42)
    y = h.floor(0.4)
    m.plate(0, y + 0.02, -0.9, 1.3, 1.9, "grating")
    for x, z, s in ((-0.75, -2.4, 0.55), (0.0, -2.55, 0.5), (0.7, -2.35, 0.55), (-0.9, 0.9, 0.55), (0.9, 1.0, 0.55), (-0.85, 1.65, 0.5)):
        m.cargo(x, y, z, s)
    for x, z in ((0.85, 1.75), (0.45, 1.6), (-0.4, 1.5), (0.95, -1.5), (-0.95, -1.4)):
        m.keg(x, y, z, 0.2, 0.46)
    top = h.castle(m, 0.77, 0.95, 0.55, rail=0.2, windows=0, trim=(0.5, 0.34, 0.2))
    m.ensign(4.2, top, 1.0)
    tall = 3.9 + (era - 3) * 0.4
    mast(m, -0.4, y, tall, 0.11)
    m.square_sail(y + tall * 0.9, -0.4, beam * 1.0, beam * 1.08, tall * 0.6, 0.45, stripe=lambda i, j: i in (0, 5) if era == 4 else j == 1, tint=(1.0, 0.92, 0.78))
    m.pennant(0, y + tall, -0.4)
    shrouds(m, h, -0.2, y + tall * 0.88, 0.7, 2, 0)
    m.rope((0, h.rail(0.03), h.z(0.03)), (0, y + tall * 0.92, -0.4), 0.02)
    for s in (-1, 1):
        m.pipe([(s * (h.half(0.92) + 0.08), h.rail(0.92) + 0.3, h.z(0.9)), (s * (h.half(0.94) + 0.2), -0.2, h.z(0.98))], [0.035, 0.07])


def fisher(m, name, era):
    new = era >= 8
    beam = 2.9 if new else 2.7
    h = Hull(beam, 0.62, 0.5, -4.7 if not new else -4.0, 4.8, 0.45, 0.62, 0.35, 0.62 if new else 0.3, 0.7, 0.4, 0.5, 0.2, 0.03, 0.28)
    side = (0.22, 0.36, 0.42) if new else (0.92, 0.8, 0.64)
    h.build(m, [(0.5, "plaster" if new else "strake", side), (0.6, "plaster", (0.92, 0.88, 0.78)), (0.84, "strake", 1.0), (1.0, "cloth", "player")], under=("plaster", (0.45, 0.16, 0.12)) if new else ("strake", (0.5, 0.42, 0.38)))
    h.ledge(m, 0.02, 0.98, 0.84, 0.09)
    y = h.floor(0.55)
    for x, z in ((-0.6, 1.6), (0.65, 1.9)):                   # Netzhaufen, Koerbe, Fang
        m.lathe(x, y, z, [(0.55, 0), (0.45, 0.28), (0.2, 0.4), (0, 0.42)], "net", 1.0, 9, 3)
    for x, z in ((0.8, 0.7), (0.45, 0.45)):
        m.lathe(x, y, z, [(0.2, 0), (0.27, 0.3), (0.2, 0.32), (0.16, 0.24), (0, 0.24)], "reed", 0.95, 9, 2)
        for i in range(4):
            m.pipe([(x - 0.12 + 0.07 * i, y + 0.26, z - 0.1), (x - 0.08 + 0.05 * i, y + 0.34, z + 0.14)], [0.02, 0.05], "plaster", (0.64, 0.74, 0.8), 5)
    m.sheet([[(h.half(0.6 + 0.05 * i) + 0.06 + 0.05 * j, h.rail(0.6) + 0.05 - 0.28 * j - 0.06 * sin(i * 2), h.z(0.58 + 0.055 * i)) for i in range(6)] for j in range(3)], "net")
    if not new:
        tall = 3.6
        m.lateen(-0.7, y, tall, 4.3, 0.75, 0.4, (1.0, 0.86, 0.66), lambda i, j: i == 2, rake=0.15)
        m.pennant(0, y + tall + 0.1, -0.85)
        m.pipe([(0, h.rail(0) - 0.2, -4.6), (0, h.rail(0) + 0.42, -4.8)], [0.13, 0.09])
        eyes(m, h, 0.1, 0.62, 0.44)
        m.pipe([(0, h.rail(1) - 0.1, 4.7), (0, h.rail(1) + 0.4, 4.4), (0, h.rail(1) + 0.4, 3.7)], [0.05, 0.05, 0.035])
        return
    # Kutter mit Gaffelsegel, Focksegeln und kleinem Deckshaus
    tall = 4.6
    mast(m, -1.1, y, tall, 0.11)
    m.pipe([(0, h.rail(0) - 0.05, -3.4), (0, h.rail(0) + 0.35, -5.4)], [0.09, 0.05])
    tan = (0.86, 0.5, 0.32)
    boom, gaff = (0.25, y + 0.75, 2.6), (0.2, y + tall * 0.98, 1.1)
    m.pipe([(0, y + 0.75, -1.05), boom], 0.05)
    m.pipe([(0, y + tall * 0.7, -1.05), gaff], 0.04)
    rows = []
    for j in range(5):
        t = j / 4
        a = (0, y + tall * 0.7 + (0.8 - tall * 0.7) * t, -1.0)
        b = tuple(gaff[k] + (boom[k] - gaff[k]) * t for k in range(3))
        rows.append([tuple(a[k] + (b[k] - a[k]) * i / 5 + (0.3 * sin(pi * i / 5) * sin(pi * (0.15 + 0.7 * t)) if k == 0 else 0) for k in range(3)) for i in range(6)])
    m.sheet(rows, "sail", tan, lambda i, j: i == 3)
    m.tri_sail((0, y + tall * 0.86, -1.2), (0, h.rail(0) + 0.35, -5.3), (0.3, y + 0.55, -2.1), 0.3, tan)
    m.tri_sail((0, y + tall * 0.66, -1.2), (0, h.rail(0) + 0.1, -3.9), (0.25, y + 0.5, -1.4), 0.2, tan)
    m.pennant(0, y + tall + 0.05, -1.1)
    m.box(0, y, 3.0, 1.15, 0.72, 1.1, "plaster", (0.95, 0.92, 0.84))
    m.box(0, y + 0.72, 3.0, 1.35, 0.08, 1.3, "strake", 0.8)
    for right, dx, dz in ((kit.FRONT, 0, .56), (kit.BACK, 0, -.56), (EAST, .585, 0), (WEST, -.585, 0)):
        m.picture((dx, y + 0.3, 3.0 + dz), right, 0.7, 0.3, "bridge")
    m.plate(0, y + 0.015, -0.1, 0.9, 0.9, "grating")
    shrouds(m, h, -1.0, y + tall * 0.7, 0.6, 2, 3)


# --- Hochseesegler, Epoche 6 (gross) bis 9 ---
LOOK = {  # Rumpf, Zierstreifen, Unterwasser
    7: ((0.98, 0.9, 0.82), (0.62, 0.2, 0.14), (0.55, 0.45, 0.4)),
    8: ((0.86, 0.72, 0.6), (0.86, 0.62, 0.24), (0.5, 0.38, 0.3)),
    9: ((0.22, 0.21, 0.22), (0.94, 0.9, 0.8), (0.55, 0.3, 0.2))}


def tall_ship(m, name, era):
    kind = name.split("_")[0]
    old = era == 7
    line = kind == "battleship"
    galleon, trade = kind == "galleon", kind == "transport"
    beam = {"frigate": 2.05, "galleon": 2.6, "battleship": 2.75, "transport": 3.0}[kind]
    side, trim, under = LOOK[era]
    if trade:
        side, trim = (1.0, 0.88, 0.74), (0.3, 0.42, 0.4)
    if galleon and era == 9:                                 # Ostindienfahrer: Holzton mit breitem hellem Band
        side = (0.62, 0.42, 0.28)
    deck = {"frigate": 0.62, "galleon": 0.85, "battleship": 1.1, "transport": 0.8}[kind] + (0.1 if era == 9 else 0)
    h = Hull(beam, deck, 0.6, -3.85, 4.75, 0.34, 0.6, 0.38, 0.62 if not (galleon and old) else 0.52, 0.35, 0.5 if not era == 9 else 0.3, 0.55, 0.25, 0.14 if galleon else 0.09, 0.26, tip=0.05)
    if line:                                                 # Linienschiff: ein Band je Batteriedeck
        dark = mix(side, (0.12, 0.1, 0.1), 0.4) if era == 8 else side
        n = 3 if era == 9 else 2
        bands = [(0.2, "strake", dark)]
        for i in range(n):
            a = 0.2 + 0.62 * i / n
            bands += [(a + 0.62 / n * 0.62, "plaster", trim), (a + 0.62 / n, "strake", dark)]
        bands += [(1.0, "cloth", "player")]
    elif era == 9 and not trade:
        bands = [(0.42, "strake", side), (0.76, "plaster", trim), (0.88, "strake", side), (1.0, "cloth", "player")]
    else:
        bands = [(0.34, "strake", side), (0.44, "plaster", trim), (0.72, "strake", side), (0.86, "plaster", trim), (1.0, "cloth", "player")]
    h.build(m, bands, under=("plaster", under), transom=("strake", side))
    for f in (0.2, 0.86):
        h.ledge(m, 0.02, 0.98, f, 0.07)
    if line:
        n = 3 if era == 9 else 2
        for i in range(n):
            ports(m, h, 0.2 + 0.62 * (i + 0.31) / n, 0.2, 0.86, 10 if era == 9 else 9, 0.17)
    elif trade:
        ports(m, h, 0.6, 0.3, 0.8, 4, 0.16)
    else:
        ports(m, h, 0.58, 0.22, 0.84, 8 if not old else 6, 0.18)
    # Aufbauten
    high = {7: 0.55, 8: 0.42, 9: 0.26}[era] * (1.45 if galleon else 1.0)
    aft = h.castle(m, 0.66, 0.985, high, tint=side, rail=0.22, windows=5 if galleon or line else 4, trim=GOLD if era < 9 else trim, stripe=old)
    if galleon or line and era == 8:
        aft = h.castle(m, 0.8, 0.985, high * 0.85, tint=side, rail=0.22, windows=4, trim=GOLD, base=aft, stripe=True)
    fore = h.castle(m, 0.05, 0.2, high * (0.8 if galleon or old else 0.55), tint=side, rail=0.18, trim=GOLD if era < 9 else trim, grow=0.12 if old else 0.0)
    w = h.half(1)
    for i in range(3 if galleon or line else 1):             # Hecklaternen
        x = (i - (1 if galleon or line else 0)) * w * 0.55
        m.pipe([(x, aft + 0.15, 4.68), (x, aft + 0.42, 4.82)], 0.025, "plaster", GOLD, 4)
        m.lathe(x, aft + 0.4, 4.84, [(0.06, 0), (0.1, 0.05), (0.08, 0.22), (0, 0.32)], "plaster", (1.0, 0.8, 0.4), 6, 1)
    # Galion, Figur und Bugspriet
    nose = h.rail(0)
    m.pipe([(0, nose * 0.62, -3.6), (0, nose * 0.72, -4.2), (0, nose * 0.98, -4.7)], [0.16, 0.12, 0.08], "strake", side)
    for s in (-1, 1):
        m.pipe([(s * 0.3, nose * 0.95, -3.45), (s * 0.12, nose * 0.95, -4.3), (0, nose * 1.0, -4.7)], 0.03, "plaster", GOLD if era < 9 else trim, 4)
    m.pipe([(0, nose * 0.9, -4.62), (0, nose * 1.12, -4.76), (0, nose * 1.28, -4.72)], [0.09, 0.12, 0.07], "plaster", GOLD, 6)
    sprit = (0, nose + 1.15, -5.9)
    m.pipe([(0, fore - 0.15, -3.3), sprit], [0.095, 0.045])
    # Deck
    y = h.floor(0.45)
    m.plate(0, y + 0.015, h.z(0.33), 0.75, 0.9, "grating")
    m.plate(0, y + 0.015, h.z(0.58), 0.75, 0.6, "grating")
    if trade:
        for x, t, s in ((-0.85, 0.3, 0.5), (0.85, 0.32, 0.5), (-0.85, 0.42, 0.48), (0.9, 0.55, 0.5), (-0.9, 0.58, 0.45)):
            m.cargo(x, y, h.z(t), s)
        for x, t in ((0.85, 0.42), (0.95, 0.47), (-0.95, 0.5)):
            m.keg(x, y, h.z(t), 0.17, 0.4)
    else:
        deck_guns(m, h, [h.z(t) for t in (0.27, 0.37, 0.5, 0.6)], 0.85)
    boat(m, 0.0, y + 0.03, h.z(0.455), 1.5)
    # Masten und Segel
    big = {"frigate": 0.95, "galleon": 1.0, "battleship": 1.12, "transport": 0.95}[kind]
    foot = h.floor(0.5)
    flag = lambda i, j: i in (2, 3) if old else False
    if kind == "frigate" and old:                            # Karavelle
        for z, k in ((-1.3, 1.0), (0.9, 0.9), (2.9, 0.62)):
            m.lateen(z, h.floor(h.t(z)), 4.0 * k, 4.6 * k, 0.78, 0.38, stripe=(lambda i, j: i == 2) if k > 0.7 else None)
            m.pennant(0, h.floor(h.t(z)) + 4.0 * k + 0.1, z)
            shrouds(m, h, z, h.floor(h.t(z)) + 3.5 * k, 0.45, 2, 2)
        m.ensign(4.55, aft + 0.1, 0.9)
        return
    tiers = {7: 2, 8: 3 if not trade else 2, 9: 3}[era]
    plan = [(h.z(0.17), 0.88), (h.z(0.47), 1.0), (h.z(0.79), 0.76)]
    for number, (z, k) in enumerate(plan):
        base = fore if number == 0 else foot if number == 1 else h.rail(0.79)
        tall = (4.5 + 0.35 * tiers) * big * k
        top = foot + tall + (0.25 if number != 1 else 0)
        mast(m, z, base - 0.1, top - base + 0.1, 0.115 * k)
        wide = (2.75 + 0.2 * (tiers - 2)) * big * k
        if number == 2 and (old or trade):                   # Besan mit Lateinersegel
            m.lateen(z, base - 0.1, (top - base) * 0.78, 2.9 * big, 0.75)
            m.pennant(0, top, z, 0.6)
            shrouds(m, h, z, base + (top - base) * 0.6, 0.35, 2, 2)
            continue
        share = {2: (0.56, 0.44), 3: (0.42, 0.34, 0.24)}[tiers]
        low = foot + (0.62 if number else 0.75) + (0.35 if number == 2 else 0.0)
        room, y1 = top - 0.18 - low, low
        for level, part in enumerate(share):
            y1 += room * part
            shrink = 1 - 0.2 * level
            if number == 2 and level == 0:
                continue
            m.square_sail(y1, z, wide * (shrink - 0.12), wide * shrink, room * part * 0.93, 0.36 * shrink, 0.42, thick=0.055 * shrink,
                          stripe=(flag if old and level == 0 else (lambda i, j: j in (1, 2) and i in (2, 3)) if level == 1 and number < 2 and not trade else None))
        crow(m, low + room * share[0] + 0.05, z, 0.24 * k + 0.05)
        shrouds(m, h, z, low + room * share[0], 0.6 * k, 3, 5)
        m.pennant(0, top + 0.05, z, 0.85 if number == 1 else 0.6)
        if number == 2:                                      # Besan als Gaffelsegel
            a, b = base + 0.45, base + (top - base) * 0.48
            m.pipe([(0, b, z), (0.25, b + 0.55, z + 1.25)], 0.035)
            m.pipe([(0, a, z), (0.3, a + 0.05, z + 1.6)], 0.04)
            m.sheet([[(0.05 * i + 0.16 * sin(pi * i / 4), b + 0.137 * i - (b - a + 0.125 * i) * j / 4, z + 0.05 + (0.3 + 0.0875 * j) * i) for i in range(5)] for j in range(5)], "sail")
    z0, z1 = plan[0][0], plan[1][0]
    m.rope(sprit, (0, foot + 4.2 * big, z0), 0.02)
    m.rope((0, fore + 0.1, z0 - 0.2), (0, foot + 4.2 * big, z1), 0.02)
    if era >= 8:
        for k, d in ((1.0, 0.0), (0.72, 0.18)):
            tack = (0, nose + 0.2 + 0.95 * k, -3.6 - 2.2 * k)
            m.tri_sail((0, foot + (3.9 if k == 1.0 else 3.1) * big, z0 - 0.15 - d), tack, (0.3, fore + 0.75, z0 - 0.9 - 0.4 * k), 0.22)
    else:
        m.square_sail(nose + 0.75, -5.2, 1.15, 1.2, 0.7, 0.18, 0.3, thick=0.035)
    m.ensign(4.72, aft + 0.1, 1.05, 0.95, 0.6)


WOOD = {"war_raft": raft, "fishing_raft": raft, "transport_raft": raft}


def write(name, model):
    """Auf genau 10 Laenge bringen, mittig ueber dem Kiel, Wasserlinie bleibt y = 0."""
    points = [v[0] for part in model.parts.values() for v in part]
    low, high = min(p[2] for p in points), max(p[2] for p in points)
    k, mid = 10.0 / (high - low), (low + high) / 2
    model.parts = {part: [((p[0] * k, p[1] * k, (p[2] - mid) * k), n, uv, color) for p, n, uv, color in rows] for part, rows in model.parts.items()}
    model.extra = [(node, (at[0] * k, at[1] * k, at[2] * k), {part: [((p[0] * k, p[1] * k, (p[2] - mid) * k), n, uv, color) for p, n, uv, color in rows] for part, rows in parts.items()})
                   for node, at, parts in getattr(model, "extra", [])]
    model.centered = False
    kit.write(FOLDER / (name + ".glb"), model, "textures/schiffe.png")


def build(name, era):
    from textured_steelships import STEEL
    model = Ship()
    kind = name.split("_")[0]
    if name in STEEL:
        STEEL[name](model)
    elif name in WOOD:
        raft(model, name)
    elif kind == "transport" and era < 8:
        trader(model, name, era)
    elif kind == "fishing":
        fisher(model, name, era)
    elif era <= 6:
        galley(model, name, era)
    else:
        tall_ship(model, name, era)
    write(name, model)


if __name__ == "__main__":
    import json
    sys.modules["textured_ships"] = sys.modules["__main__"]
    units = json.loads((FOLDER.parents[1] / "data/units.json").read_text())
    fleet = {n: int(d["epoch"]) for n, d in units.items() if d.get("role") == "naval"}
    for wanted in sys.argv[1:] or fleet:
        build(wanted, fleet[wanted])
